import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../content/content_file.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../widgets/cork.dart';
import '../../widgets/fill_bar.dart';
import '../../widgets/gold_frame.dart';
import '../../widgets/medal.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../../widgets/still_paint.dart';
import '../engine/game_spec.dart';
import '../harbouq_game.dart';
import '../scene/place.dart';
import '../scene/prop.dart';
import '../scene/scene.dart';
import '../scene/scene_view.dart';
import '../suspects.dart';
import '../widgets/board_bar.dart';
import 'eagle_eye.dart' show EyePuzzle, RingPainter;

/// What حربوق asks a witness once the lights are off.
enum AskKind {
  /// Where something stood.
  where,

  /// Which of four things was there, and which was not.
  there,
  absent,

  /// How many there were of something.
  count,

  /// The lights are on again, and one thing is not as it was.
  changed,

  /// Who had something with them, and what somebody had.
  who,
  what,
}

/// One question. What the right answer is follows from what there was to see.
@immutable
class Ask {
  const Ask(this.kind, {this.thing, this.of, this.person, this.change, this.options = const [], this.numbers = const []});

  factory Ask.fromJson(Map<String, dynamic> j) {
    final kind = AskKind.values.asNameMap()[j.text('ask')] ?? (throw FormatException('ما في سؤال اسمه "${j['ask']}"'));
    return Ask(
      kind,
      thing: j['i'] as int?,
      of: j['of'] == null ? null : Prop.read(j, 'of'),
      person: j['who'] == null ? null : Suspect.byId(j.text('who')),
      change: kind == AskKind.changed ? SceneChange.fromJson(j) : null,
      options: kind == AskKind.count || !j.containsKey('options') ? const [] : [for (final o in j.texts('options')) Prop.of(o)],
      numbers: kind == AskKind.count ? List<int>.from(j['options'] as List) : const [],
    );
  }

  final AskKind kind;

  /// The place of a thing in the scene.
  final int? thing;
  final Prop? of;
  final Suspect? person;
  final SceneChange? change;
  final List<Prop> options;
  final List<int> numbers;

  Map<String, dynamic> toJson() => {
    ...?change?.toJson(),
    'ask': kind.name,
    'i': ?thing,
    if (of != null) 'of': of!.id,
    if (person != null) 'who': person!.id,
    if (options.isNotEmpty) 'options': [for (final o in options) o.id],
    if (numbers.isNotEmpty) 'options': numbers,
  };
}

/// Someone on the photos of the watchman, and what they had with them.
typedef Seen = ({Suspect who, Prop has});

/// One «شاهد عيان»: a scene, or photos of people, to look at for a few seconds,
/// and some questions about it afterwards.
class WitnessPuzzle extends HarbouqChallenge {
  WitnessPuzzle({required this.id, this.scene, this.people = const [], required this.look, required this.asks, this.mistakes = 1});

  factory WitnessPuzzle.fromJson(Map<String, dynamic> j) {
    final p = WitnessPuzzle(
      id: j.text('id'),
      scene: j.containsKey('place') ? Scene.fromJson(j) : null,
      people: [
        if (j.containsKey('people'))
          for (final o in j.objects('people')) (who: Suspect.byId(o.text('who')), has: Prop.read(o, 'has')),
      ],
      look: j['look'] as int? ?? 8,
      asks: [for (final q in j.objects('asks')) Ask.fromJson(q)],
      mistakes: j['mistakes'] as int? ?? 1,
    );
    must(p.scene != null || p.people.length > 1, 'ما في شي ينشاف');
    must(p.people.map((s) => s.who).toSet().length == p.people.length && p.people.map((s) => s.has).toSet().length == p.people.length, 'في واحد أو غرض مكرر');
    must(p.asks.isNotEmpty, 'ما في ولا سؤال');
    for (final (i, a) in p.asks.indexed) {
      must(p.fits(a), 'السؤال ${i + 1} ما إله جواب واحد بس');
    }
    return p;
  }

  @override
  final String id;
  final Scene? scene;
  final List<Seen> people;

  /// Seconds before the lights go off.
  final int look;
  final List<Ask> asks;
  final int mistakes;

  @override
  Map<String, dynamic> toJson() => {
    'type': HarbouqGame.witness.id,
    'id': id,
    ...?scene?.toJson(),
    if (people.isNotEmpty)
      'people': [
        for (final s in people) {'who': s.who.id, 'has': s.has.id},
      ],
    'look': look,
    'asks': [for (final a in asks) a.toJson()],
    if (mistakes != 1) 'mistakes': mistakes,
  };

  int countOf(Prop p) => scene!.things.where((t) => t.what == p).length;

  /// Which of the options are right.
  List<int> rightOf(Ask a) => [
    for (final (i, o) in a.options.indexed)
      if (switch (a.kind) {
        AskKind.there => countOf(o) > 0,
        AskKind.absent => countOf(o) == 0,
        AskKind.what => people.any((s) => s.who == a.person && s.has == o),
        _ => false,
      })
        i,
  ];

  /// Whether it can be answered, and in one way only.
  bool fits(Ask a) => switch (a.kind) {
    AskKind.where => scene != null && a.thing != null && a.thing! < scene!.things.length && countOf(scene!.things[a.thing!].what) == 1,
    AskKind.there || AskKind.absent => scene != null && a.options.length == 4 && rightOf(a).length == 1,
    AskKind.count => scene != null && a.of != null && a.numbers.toSet().length == a.numbers.length && a.numbers.contains(countOf(a.of!)),
    AskKind.changed => scene != null && a.change!.kind != ChangeKind.gone && a.change!.kind != ChangeKind.extra && a.change!.thing < scene!.things.length,
    AskKind.who => people.any((s) => s.has == a.of),
    AskKind.what => a.options.length > 1 && rightOf(a).length == 1,
  };

  /// The question in words.
  String words(Ask a) => switch (a.kind) {
    AskKind.where => 'وين ${_was(scene!.things[a.thing!].what)} ${scene!.things[a.thing!].what.title}؟',
    AskKind.there => 'أي واحد من هذي كان بالمكان؟',
    AskKind.absent => 'وش من هذي ما كان بالمكان؟',
    AskKind.count => 'كم ${a.of!.one} ${_was(a.of!)} بالمكان؟',
    AskKind.changed => 'رجعت الأنوار.. وش اللي تغيّر؟',
    AskKind.who => 'مين كان معه ${a.of!.title}؟',
    AskKind.what => 'وش كان مع ${a.person!.name}؟',
  };

  static String _was(Prop p) => p.she ? 'كانت' : 'كان';

  /// What was right, as a sentence.
  String _told(Ask a) => switch (a.kind) {
    AskKind.where => '${scene!.things[a.thing!].what.title} ${_whereabouts(scene!.things[a.thing!])}',
    AskKind.there => '${a.options[rightOf(a).single].title} ${_was(a.options[rightOf(a).single])} موجود${a.options[rightOf(a).single].she ? 'ة' : ''}',
    AskKind.absent => '${a.options[rightOf(a).single].title} ما ${_was(a.options[rightOf(a).single])} موجود${a.options[rightOf(a).single].she ? 'ة' : ''}',
    AskKind.count => '${a.of!.title}: ${countOf(a.of!)}',
    AskKind.changed => '${scene!.things[a.change!.thing].what.title} ${a.change!.kind.of(scene!.things[a.change!.thing].what)}',
    AskKind.who => '${a.of!.title} مع ${people.firstWhere((s) => s.has == a.of).who.name}',
    AskKind.what => '${a.options[rightOf(a).single].title} مع ${a.person!.name}',
  };

  String _whereabouts(Placed t) {
    final lines = scene!.place.lines, middle = (lines.first.y + lines.last.y) / 2;
    final deep = t.what.home == Home.sky ? 'بالسما' : (t.y < middle ? 'ورا' : 'قدّام');
    return '$deep ${t.x < .37 ? 'على اليسار' : (t.x > .63 ? 'على اليمين' : 'بالنص')}';
  }

  @override
  String get explanation => [for (final a in asks) _told(a)].join('، ');

  @override
  bool get hard => asks.length > 3 || look < 7;

  @override
  List<String> get hints => const ['نظرة ثانية.. بسرعة!', 'وهذي آخر نظرة'];
}

class WitnessSpec extends GameSpec<WitnessPuzzle> {
  const WitnessSpec();

  @override
  HarbouqGame get game => HarbouqGame.witness;

  @override
  WitnessPuzzle parse(Map<String, dynamic> json) => WitnessPuzzle.fromJson(json);

  @override
  Widget build(BuildContext context, WitnessPuzzle challenge, ChallengeHandle handle) =>
      WitnessView(key: ValueKey(challenge.id), puzzle: challenge, handle: handle);
}

class WitnessView extends StatefulWidget {
  const WitnessView({super.key, required this.puzzle, required this.handle});
  final WitnessPuzzle puzzle;
  final ChallengeHandle handle;

  @override
  State<WitnessView> createState() => _WitnessViewState();
}

class _WitnessViewState extends State<WitnessView> with SingleTickerProviderStateMixin {
  /// How long the look lasts; the lights are on while it runs.
  late final AnimationController _look;
  bool _dark = false;

  /// A second look, for a hint.
  bool _glimpse = false;
  int _at = 0, _right = 0, _mistakes = 0;
  int get _allowed => _p.mistakes + widget.handle.spare;

  /// What was picked for the question that is asked now, and whether it was
  /// right.
  int? _picked;
  bool? _good;
  Timer? _next, _shut;

  WitnessPuzzle get _p => widget.puzzle;
  Ask get _ask => _p.asks[_at];
  bool get _over => widget.handle.answered;

  @override
  void initState() {
    super.initState();
    _look =
        AnimationController(
            vsync: this,
            duration: Duration(seconds: widget.puzzle.look),
          )
          ..addStatusListener((s) {
            if (s == AnimationStatus.completed) _lightsOff();
          })
          ..forward();
  }

  @override
  void didUpdateWidget(WitnessView old) {
    super.didUpdateWidget(old);
    if (widget.handle.hints > old.handle.hints && _dark && !_over) {
      _shut?.cancel();
      _glimpse = true;
      _shut = Timer(const Duration(milliseconds: 1500), () {
        if (!mounted) return;
        Sfx.instance.play(Sound.dark);
        setState(() => _glimpse = false);
      });
    }
    // The clock has run out.
    if (_over) _look.stop();
  }

  @override
  void dispose() {
    _next?.cancel();
    _shut?.cancel();
    _look.dispose();
    super.dispose();
  }

  void _lightsOff() {
    if (_dark || _over) return;
    _look.stop();
    Sfx.instance
      ..play(Sound.dark)
      ..medium();
    setState(() => _dark = true);
  }

  void _answer(int pick, bool good) {
    if (_over || _picked != null || !_dark) return;
    Sfx.instance
      ..play(good ? Sound.pop : Sound.wrong)
      ..tap();
    setState(() {
      _picked = pick;
      _good = good;
      good ? _right++ : _mistakes++;
    });
    final last = _at + 1 >= _p.asks.length, lost = _mistakes > _allowed;
    _next = Timer(Duration(milliseconds: good ? 700 : 1200), () {
      if (!mounted || _over) return;
      if (lost) return widget.handle.answer(false);
      if (last) return widget.handle.answer(true);
      setState(() {
        _at++;
        _picked = null;
        _good = null;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final high = max(150.0, min(widget.handle.room - 2 - BoardBar.high - 10 - 17 - (_over ? 0 : 172), 260.0));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 2),
        BoardBar(label: 'الأسئلة', found: _right, of: _p.asks.length, left: max(0, _allowed - _mistakes)),
        const SizedBox(height: 10),
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: high * ScenePlace.aspect + 12),
            child: GoldFrame(
              wide: 6,
              radius: 19,
              child: AspectRatio(aspectRatio: ScenePlace.aspect, child: _p.scene == null ? _photos() : _scene()),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          child: _over
              ? const SizedBox(width: double.infinity, height: 4)
              : !_dark
              ? _Looking(left: _look, onDone: _lightsOff)
              : _Asked(
                  key: ValueKey('ask $_at'),
                  text: _p.words(_ask),
                  child: switch (_ask.kind) {
                    AskKind.where => const _Tip('اضغط على المكان بالصورة'),
                    AskKind.changed => const _Tip('اضغط على اللي تغيّر'),
                    AskKind.who => const _Tip('اضغط على صورته'),
                    AskKind.count => _numbers(),
                    _ => _things(),
                  },
                ),
        ),
      ],
    );
  }

  // What there is to see. ----------------------------------------------------

  Widget _scene() {
    final scene = _p.scene!, changed = _dark && _ask.kind == AskKind.changed ? _ask.change : null;
    final lit = !_dark || _glimpse || _over;
    final now = changed == null || _glimpse || _over
        ? scene
        : Scene(scene.place, [for (final (i, t) in scene.things.indexed) ?(i == changed.thing ? changed.apply(t) : t)]);
    return LayoutBuilder(
      builder: (context, box) => GestureDetector(
        onTapDown: changed == null || _picked != null || _over || _glimpse ? null : (d) => _tapChanged(now, d.localPosition, box.biggest),
        child: Stack(
          children: [
            Positioned.fill(child: SceneView(now)),
            // The same place in the night, with nothing in it: however bright
            // the phone is, there is no more to be seen.
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: lit || changed != null ? 0 : 1,
                  duration: const Duration(milliseconds: 220),
                  child: SceneView(scene, dark: true),
                ),
              ),
            ),
            if (_dark && !lit && _ask.kind == AskKind.where) ..._pads(scene, box.biggest),
            if (changed != null && _picked != null && !_over) _ring(now.shareOf(now.things[changed.thing]), box.biggest, true),
          ],
        ),
      ),
    );
  }

  void _tapChanged(Scene now, Offset at, Size size) {
    final x = at.dx / size.width, y = at.dy / size.height;
    int? best;
    var least = double.infinity;
    for (final (i, t) in now.things.indexed) {
      final r = now.shareOf(t).inflate(EyePuzzle.reach);
      if (!r.contains(Offset(x, y))) continue;
      final far = (r.center - Offset(x, y)).distance;
      if (far < least) (least, best) = (far, i);
    }
    if (best != null) _answer(best, best == _ask.change!.thing);
  }

  Widget _ring(Rect r, Size size, bool good) {
    final side = max(40.0, max(r.width * size.width, r.height * size.height) + 12);
    return Positioned(
      left: r.center.dx * size.width - side / 2,
      top: r.center.dy * size.height - side / 2,
      width: side,
      height: side,
      child: IgnorePointer(
        child: StillPaint(
          painter: RingPainter(good ? SlabLook.right : SlabLook.wrong),
        ).animate().scale(begin: const Offset(1.7, 1.7), duration: 260.ms, curve: Curves.easeOutBack),
      ),
    );
  }

  /// How far one of them is from the next, in scene widths: they are as wide
  /// as a finger, and none lies on another.
  static const _apart = .152;

  /// The places it may have stood: its own and some others, far apart.
  List<int> get _spots {
    final things = _p.scene!.things, mine = _ask.thing!, sky = things[mine].what.home;
    final picked = [mine],
        rest = [
          for (var i = 0; i < things.length; i++)
            if (i != mine && things[i].what.home == sky) i,
        ];
    Offset at(int i) {
      final r = _p.scene!.shareOf(things[i]);
      return Offset(r.center.dx, r.center.dy / ScenePlace.aspect);
    }

    double near(int i) => [for (final k in picked) (at(i) - at(k)).distance].reduce(min);
    while (picked.length < 6 && rest.isNotEmpty) {
      rest.sort((a, b) => near(b).compareTo(near(a)));
      if (near(rest.first) < _apart) break;
      picked.add(rest.removeAt(0));
    }
    return picked..sort();
  }

  List<Widget> _pads(Scene scene, Size size) => [
    for (final i in _spots)
      () {
        final r = scene.shareOf(scene.things[i]), mine = i == _ask.thing, shown = _picked != null;
        const side = 46.0;
        return Positioned(
          left: r.center.dx * size.width - side / 2,
          top: (r.center.dy * size.height - side / 2).clamp(1, size.height - side - 1),
          width: side,
          height: side,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _answer(i, mine),
            child: shown && (mine || i == _picked)
                ? Stack(
                    alignment: Alignment.center,
                    children: [
                      Medal(size: 42, look: mine ? SlabLook.right : SlabLook.wrong),
                      if (mine) PropPicture(scene.things[i].what, size: 34) else const Icon(Icons.close_rounded, color: Colors.white, size: 30),
                    ],
                  ).animate().scale(begin: const Offset(.6, .6), duration: 260.ms, curve: Curves.easeOutBack)
                : Opacity(
                    opacity: shown ? .35 : 1,
                    child: Medal.text('؟', size: 38, look: SlabLook.gold),
                  ).animate(delay: (40 * i).ms).fadeIn(duration: 120.ms).scale(begin: const Offset(.4, .4), duration: 240.ms, curve: Curves.easeOutBack),
          ),
        );
      }(),
  ];

  /// The people on the watchman's photos; in the dark only their faces, in
  /// another order.
  Widget _photos() {
    final lit = !_dark || _glimpse || _over, asked = _dark && !_glimpse && !_over && _ask.kind == AskKind.who;
    final order = asked ? ([..._p.people]..shuffle(Random(_at + _p.id.hashCode % 97))) : _p.people;
    final cols = order.length > 4 ? 3 : 2;
    return CustomPaint(
      painter: const _CorkPainter(),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedOpacity(
              opacity: lit ? 0 : .8,
              duration: const Duration(milliseconds: 220),
              child: const ColoredBox(color: Color(0xFF0B0520)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
            child: Column(
              children: [
                for (var r = 0; r < order.length; r += cols)
                  Expanded(
                    child: Row(
                      children: [
                        for (final s in order.skip(r).take(cols))
                          Expanded(
                            child: _photo(s, lit: lit, asked: asked),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _photo(Seen s, {required bool lit, required bool asked}) {
    final i = _p.people.indexOf(s), mine = asked && s.has == _ask.of, shown = asked && _picked != null;
    if (!lit && !asked) {
      return const Center(
        child: Opacity(opacity: .3, child: Icon(Icons.person_rounded, size: 46, color: AppColors.cream)),
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final side = min(box.maxHeight - 24, box.maxWidth * .57);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: asked ? () => _answer(i, mine) : null,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      SuspectPhoto(suspect: s.who, size: side, dim: shown && !mine),
                      if (shown && (mine || i == _picked))
                        Medal.icon(mine ? Icons.check_rounded : Icons.close_rounded, size: 40, look: mine ? SlabLook.right : SlabLook.wrong),
                    ],
                  ),
                  if (lit || (shown && mine)) PropPicture(s.has, size: side * .72),
                ],
              ),
              Slab(
                look: SlabLook.night,
                radius: 8,
                depth: 2,
                shadow: false,
                padding: const EdgeInsets.symmetric(horizontal: 9),
                child: Text(
                  s.who.name,
                  textScaler: TextScaler.noScaling,
                  style: AppText.small.copyWith(fontSize: 12.5, height: 1.35, color: AppColors.cream),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // What there is to pick from. ----------------------------------------------

  Widget _things() {
    final right = _p.rightOf(_ask).single;
    return Row(
      spacing: 7,
      children: [
        for (final (i, o) in _ask.options.indexed)
          Expanded(
            child: _Choice(
              look: _lookOf(i, right),
              onTap: _picked == null ? () => _answer(i, i == right) : null,
              child: Column(
                children: [
                  PropPicture(o, size: 52),
                  SizedBox(
                    height: 21,
                    child: FittedBox(
                      child: Text(o.title, style: AppText.small.copyWith(fontSize: 14, height: 1.3, color: _lookOf(i, right).text)),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _numbers() {
    final right = _ask.numbers.indexOf(_p.countOf(_ask.of!));
    return Row(
      spacing: 9,
      children: [
        for (final (i, n) in _ask.numbers.indexed)
          Expanded(
            child: _Choice(
              look: _lookOf(i, right),
              onTap: _picked == null ? () => _answer(i, i == right) : null,
              child: SizedBox(
                height: 58,
                child: Center(
                  child: Text('$n', style: AppText.logo.copyWith(fontSize: 40, height: 1.25, color: _lookOf(i, right).text)),
                ),
              ),
            ),
          ),
      ],
    );
  }

  SlabLook _lookOf(int i, int right) => _picked == null
      ? SlabLook.paper
      : i == right
      ? SlabLook.right
      : (i == _picked && _good == false ? SlabLook.wrong : SlabLook.off);
}

/// While the lights are on: how long they still are, and a way to go on.
class _Looking extends StatelessWidget {
  const _Looking({required this.left, required this.onDone});
  final Animation<double> left;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(
      children: [
        const ShowTitle('احفظ كل شي تشوفه!', size: 27),
        const SizedBox(height: 8),
        AnimatedBuilder(
          animation: left,
          builder: (_, _) => FillBar(1 - left.value, color: left.value > .7 ? AppColors.coral : AppColors.turquoise),
        ),
        const SizedBox(height: 12),
        PressSlab(
          look: SlabLook.violet,
          quiet: true,
          radius: 17,
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 5),
          onTap: onDone,
          child: Text('حفظته، طفّي الأنوار', style: AppText.button.copyWith(fontSize: 18, color: AppColors.cream)),
        ),
      ],
    ),
  );
}

class _Asked extends StatelessWidget {
  const _Asked({super.key, required this.text, required this.child});
  final String text;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 11),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 40,
          child: Center(child: FittedBox(child: ShowTitle(text, size: 28))),
        ),
        const SizedBox(height: 9),
        child,
      ],
    ),
  ).animate().fadeIn(duration: 160.ms).slideY(begin: .12, curve: Curves.easeOutCubic);
}

class _Tip extends StatelessWidget {
  const _Tip(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    spacing: 6,
    children: [
      const Icon(Icons.touch_app_rounded, size: 24, color: AppColors.gold),
      Text(text, style: AppText.body.copyWith(fontSize: 17, color: AppColors.cream)),
    ],
  );
}

class _CorkPainter extends CustomPainter {
  const _CorkPainter();

  @override
  void paint(Canvas canvas, Size size) => Cork.paint(canvas, Offset.zero & size);

  @override
  bool shouldRepaint(_CorkPainter old) => false;
}

class _Choice extends StatelessWidget {
  const _Choice({required this.look, required this.onTap, required this.child});
  final SlabLook look;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => PressSlab(
    look: look,
    quiet: true,
    radius: 17,
    onTap: onTap,
    padding: const EdgeInsets.fromLTRB(5, 5, 5, 3),
    child: Center(child: child),
  );
}
