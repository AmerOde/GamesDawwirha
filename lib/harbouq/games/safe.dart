import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../content/content_file.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../widgets/juice.dart';
import '../../widgets/medal.dart';
import '../../widgets/slab.dart';
import '../engine/game_spec.dart';
import '../harbouq_game.dart';
import '../scene/prop.dart';
import '../scene/scene_view.dart';
import '../widgets/note_card.dart';
import '../widgets/safe_door.dart';

/// One try at a combination, and what the safe says to it.
@immutable
class SafeTry {
  const SafeTry(this.code, this.placed, this.elsewhere);

  /// What it says to [guess] when [code] opens it.
  factory SafeTry.of(List<int> guess, List<int> code) {
    final said = saidTo(guess, code);
    return SafeTry(guess, said ~/ one, said % one);
  }

  /// The same in one number, for looking through thousands of them.
  static int saidTo(List<int> guess, List<int> code) {
    var said = 0;
    for (var i = 0; i < guess.length; i++) {
      for (var k = 0; k < code.length; k++) {
        if (guess[i] == code[k]) said += i == k ? one : 1;
      }
    }
    return said;
  }

  /// What one in its place is worth in that number.
  static const one = 10;

  final List<int> code;

  /// How many are right and where they belong, and how many belong elsewhere.
  final int placed, elsewhere;

  int get hits => placed + elsewhere;
  (int, int) get says => (placed, elsewhere);
  int get said => placed * one + elsewhere;

  /// That in words. [sign] when there are pictures in place of the digits;
  /// [short] beside a long combination, where there is less room for it.
  String words({bool sign = false, bool short = false}) {
    if (short && hits > 1) {
      final there = '$placed ${placed > 1 ? 'بمكانهم' : 'بمكانه'}';
      return elsewhere == 0 ? there : (placed == 0 ? '$elsewhere بغير مكانهم' : '$there و$elsewhere لا');
    }
    final (one, two) = sign ? ('رمز', 'رمزين') : ('رقم', 'رقمين');
    String many(int n) => switch (n) {
      2 => 'اثنين',
      3 => 'ثلاثة',
      _ => 'أربعة',
    };
    return switch (says) {
      (0, 0) => 'ولا $one صح',
      (1, 0) => '$one صح وبمكانه',
      (0, 1) => '$one صح بغير مكانه',
      (2, 0) => '$two صح وبمكانهم',
      (0, 2) => '$two صح بغير مكانهم',
      (1, 1) => 'واحد بمكانه وواحد لا',
      (final p, 0) => '${many(p)} صح وبمكانهم',
      (0, final e) => '${many(e)} صح بغير مكانهم',
      (1, final e) => 'واحد بمكانه و${many(e)} لا',
      (final p, 1) => '${many(p)} بمكانهم وواحد لا',
      (final p, final e) => '${many(p)} بمكانهم و${many(e)} لا',
    };
  }
}

/// One «افتح الخزنة»: the thief has tried some combinations, and what the safe
/// said to each of them leaves only one that can be right.
class SafePuzzle extends HarbouqChallenge {
  SafePuzzle({required this.id, required this.code, required this.guesses, this.signs, required this.loot, this.lie, this.attempts = 3, this.count = 10});

  factory SafePuzzle.fromJson(Map<String, dynamic> j) {
    final signs = j['signs'] == null ? null : [for (final s in j.texts('signs')) Prop.of(s)];
    List<int> digits(String text) => [for (final c in text.split('')) int.parse(c)];
    final lie = j['lie'] as Map<String, dynamic>?;
    final safe = SafePuzzle(
      id: j.text('id'),
      code: digits(j.text('code')),
      guesses: [for (final t in j.texts('tries')) digits(t)],
      signs: signs,
      loot: Prop.read(j, 'loot'),
      lie: lie == null ? null : (row: lie['i'] as int, placed: lie['placed'] as int, elsewhere: lie['elsewhere'] as int),
      attempts: j['attempts'] as int? ?? 3,
      count: signs?.length ?? j['digits'] as int? ?? 10,
    );
    must(safe.code.toSet().length == safe.code.length, 'في رقم مكرر بالرقم السري');
    must(safe.guesses.every((g) => g.length == safe.code.length && g.toSet().length == g.length), 'في محاولة طولها غلط أو فيها رقم مكرر');
    must([...safe.code, for (final g in safe.guesses) ...g].every((n) => n < safe.count), 'في رمز مش موجود عالخزنة');
    must(safe.solutions.length == 1, 'المحاولات بتترك ${safe.solutions.length} احتمال، ولازم واحد بس');
    return safe;
  }

  @override
  final String id;
  final List<int> code;

  /// What he tried.
  final List<List<int>> guesses;

  /// Pictures in place of digits: the numbers in [code] are their places here.
  final List<Prop>? signs;

  /// What is in it.
  final Prop loot;

  /// One of the rows says something wrong, if there is one: which, and what.
  final ({int row, int placed, int elsewhere})? lie;

  /// How often the player may try.
  final int attempts;

  /// How many digits or signs there are to pick from.
  final int count;

  @override
  Map<String, dynamic> toJson() => {
    'type': HarbouqGame.safe.id,
    'id': id,
    'code': code.join(),
    'tries': [for (final g in guesses) g.join()],
    if (signs case final signs?) 'signs': [for (final s in signs) s.id] else if (count != 10) 'digits': count,
    'loot': loot.id,
    if (lie case final lie?) 'lie': {'i': lie.row, 'placed': lie.placed, 'elsewhere': lie.elsewhere},
    if (attempts != 3) 'attempts': attempts,
  };

  late final List<SafeTry> tries = [
    for (final (i, g) in guesses.indexed)
      if (lie case final lie? when lie.row == i) SafeTry(g, lie.placed, lie.elsewhere) else SafeTry.of(g, code),
  ];

  /// Every combination that all the rows allow (all but one of them, when one
  /// lies).
  late final List<List<int>> solutions = [
    for (final so in codes(code.length, count))
      if (tries.where((t) => SafeTry.saidTo(t.code, so) != t.said).length == (lie == null ? 0 : 1)) so,
  ];

  /// Every combination of so many out of [count].
  static List<List<int>> codes(int length, int count) => _codes[(length, count)] ??= () {
    final all = <List<int>>[];
    void build(List<int> so) {
      if (so.length == length) return all.add(so);
      for (var n = 0; n < count; n++) {
        if (!so.contains(n)) build([...so, n]);
      }
    }

    build(const []);
    return all;
  }();
  static final _codes = <(int, int), List<List<int>>>{};

  /// Those that somebody tried although they are not in it.
  late final List<int> strangers = {
    for (final g in guesses)
      for (final n in g)
        if (!code.contains(n)) n,
  }.toList();

  String _name(int n) => signs?[n].title ?? '$n';

  static const _place = ['الأول', 'الثاني', 'الثالث', 'الرابع'];
  static const _row = ['الأولى', 'الثانية', 'الثالثة', 'الرابعة', 'الخامسة', 'السادسة', 'السابعة'];

  @override
  bool get hard => code.length > 3 || lie != null;

  @override
  String get explanation {
    // Written together, or the digits would turn round between Arabic words.
    final open = signs == null ? 'الرقم السري ${code.join()}' : 'الرموز من اليسار: ${code.map(_name).join('، ')}';
    return switch (lie) {
      final l? => '$open. المحاولة ${_row[l.row]} كانت الكاذبة.',
      null => '$open. الأخضر بمكانه، والأصفر بغير مكانه.',
    };
  }

  /// What the lens finds out: two that are not in it, then where one belongs.
  @override
  List<String> get hints => [
    if (strangers.length > 1) 'انسَ ${_name(strangers[0])} و${_name(strangers[1])}، مو بالخزنة',
    '${_place[_given]} من اليسار: ${_name(code[_given])}',
  ];

  /// The place the last hint gives away.
  int get _given => code.length ~/ 2;

  /// What [shown] hints have crossed out, and which place they have filled.
  ({Set<int> out, int? place}) known(int shown) {
    final two = strangers.length > 1;
    return (out: two && shown > 0 ? strangers.take(2).toSet() : const {}, place: shown > (two ? 1 : 0) ? _given : null);
  }
}

class SafeSpec extends GameSpec<SafePuzzle> {
  const SafeSpec();

  @override
  HarbouqGame get game => HarbouqGame.safe;

  @override
  bool get tall => true;

  @override
  SafePuzzle parse(Map<String, dynamic> json) => SafePuzzle.fromJson(json);

  @override
  Widget build(BuildContext context, SafePuzzle challenge, ChallengeHandle handle) => _SafeView(key: ValueKey(challenge.id), safe: challenge, handle: handle);
}

class _SafeView extends StatefulWidget {
  const _SafeView({super.key, required this.safe, required this.handle});
  final SafePuzzle safe;
  final ChallengeHandle handle;

  @override
  State<_SafeView> createState() => _SafeViewState();
}

class _SafeViewState extends State<_SafeView> {
  final _door = SafeDoorController(), _shake = ShakeController();

  /// What the player crossed out in the notes.
  final _out = <int>{};

  /// What the player tried.
  final _mine = <SafeTry>[];

  SafePuzzle get _safe => widget.safe;
  int get _attempts => _safe.attempts + widget.handle.spare;

  @override
  void didUpdateWidget(_SafeView old) {
    super.didUpdateWidget(old);
    final (before, now) = (_safe.known(old.handle.hints), _safe.known(widget.handle.hints));
    _out.addAll(now.out);
    if (now.place case final place? when before.place == null) _door.set(place, _safe.code[place]);
    // It gives itself away in the end.
    if (widget.handle.answered && !old.handle.answered && !_open) _door.show(_safe.code);
  }

  bool get _open => _mine.isNotEmpty && listEquals(_mine.last.code, _safe.code);

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  void _try() {
    if (widget.handle.answered) return;
    final code = _door.code;
    if (code.toSet().length < code.length) {
      Sfx.instance.play(Sound.pop);
      _shake.shake(.5);
      return _door.say('كل واحد يجي مرة وحدة بس');
    }
    if (_mine.any((t) => listEquals(t.code, code)) || _safe.guesses.any((g) => listEquals(g, code))) {
      Sfx.instance.play(Sound.pop);
      _shake.shake(.5);
      return _door.say('هذي مجرّبة من قبل');
    }
    setState(() => _mine.add(SafeTry.of(code, _safe.code)));
    if (_open) {
      Sfx.instance.play(Sound.unlock);
      return widget.handle.answer(true);
    }
    Sfx.instance
      ..play(Sound.clank)
      ..medium();
    _shake.shake();
    if (_mine.length >= _attempts) return widget.handle.answer(false);
    _door.say(_mine.last.words(sign: _safe.signs != null));
  }

  void _cross(int n) {
    if (widget.handle.answered) return;
    Sfx.instance
      ..play(Sound.pop)
      ..tap();
    setState(() => _out.remove(n) || _out.add(n));
  }

  @override
  Widget build(BuildContext context) {
    final s = _safe, answered = widget.handle.answered, left = _attempts - _mine.length + (_open ? 1 : 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Shaker(
          controller: _shake,
          child: SafeDoor(
            controller: _door,
            length: s.code.length,
            signs: s.signs,
            count: s.count,
            loot: s.loot,
            open: _open,
            over: answered,
            fixed: s.known(widget.handle.hints).place,
            left: left,
            of: _attempts,
            onTry: _try,
          ),
        ).animate().fadeIn(duration: 200.ms).scale(begin: const Offset(.92, .92), curve: Curves.easeOutBack, duration: 380.ms),
        const SizedBox(height: 4),
        NoteCard(
          color: const Color(0xFF2B78D6),
          label: s.lie == null ? 'محاولات الملثّم' : 'وحدة من المحاولات كاذبة!',
          padding: const EdgeInsets.fromLTRB(10, 17, 10, 4),
          child: Column(
            spacing: 4,
            children: [
              for (final (i, t) in s.tries.indexed)
                _Row(
                  t,
                  signs: s.signs,
                  out: _out,
                  code: answered ? s.code : null,
                  lied: answered && s.lie?.row == i,
                  onTap: answered ? null : _cross,
                ).animate(delay: (90 * i).ms).fadeIn(duration: 200.ms).slideX(begin: .12, curve: Curves.easeOutCubic),
              for (final t in _mine)
                if (!listEquals(t.code, s.code))
                  _Row(t, signs: s.signs, out: _out, code: answered ? s.code : null, mine: true, onTap: answered ? null : _cross)
                      .animate(key: ValueKey(t.code.join()))
                      .fadeIn(duration: 160.ms)
                      .scale(begin: const Offset(1.12, 1.12), curve: Curves.easeOutBack, duration: 260.ms),
            ],
          ),
        ).animate(delay: 80.ms).fadeIn(duration: 200.ms).slideY(begin: .12, curve: Curves.easeOutBack),
      ],
    );
  }
}

/// One try in the notes: the digits, and what the safe said. A digit can be
/// crossed out, here and in every other row.
class _Row extends StatelessWidget {
  const _Row(this.tried, {this.signs, required this.out, this.code, this.mine = false, this.lied = false, this.onTap});
  final SafeTry tried;
  final List<Prop>? signs;
  final Set<int> out;

  /// What opens it, once that is known: then each digit shows how right it was.
  final List<int>? code;

  /// It was the player's.
  final bool mine;

  /// It said something wrong.
  final bool lied;
  final void Function(int n)? onTap;

  /// Four of them leave less room for the words.
  double get _side => tried.code.length > 3 ? 31 : 33;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: lied ? const Color(0x38E93F52) : (mine ? const Color(0x3022CDB8) : const Color(0x14A35A08)),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(5, 3, 8, 3),
      child: Row(
        children: [
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(spacing: 4, children: [for (final (i, n) in tried.code.indexed) _digit(i, n)]),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                tried.words(sign: signs != null, short: tried.code.length > 3),
                style: AppText.body.copyWith(
                  fontSize: 15.5,
                  height: 1.3,
                  fontWeight: FontWeight.w800,
                  color: tried.hits == 0 ? const Color(0xFFB32438) : AppColors.ink,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          _Lamps(tried),
        ],
      ),
    ),
  );

  Widget _digit(int i, int n) {
    final crossed = out.contains(n) && code == null;
    final look = switch (code) {
      final code? when code[i] == n => SlabLook.right,
      final code? when code.contains(n) => SlabLook.gold,
      _? => SlabLook.off,
      null => crossed ? SlabLook.off : SlabLook.paper,
    };
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap == null ? null : () => onTap!(n),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Slab(
            look: look,
            radius: 9,
            depth: 3,
            shadow: false,
            gloss: false,
            child: SizedBox(
              width: _side - 5,
              height: _side - 8,
              child: Center(
                child: signs == null
                    ? Text(
                        '$n',
                        textScaler: TextScaler.noScaling,
                        style: AppText.big.copyWith(fontSize: 22, height: 1.25, color: look.text),
                      )
                    : Opacity(
                        opacity: crossed ? .45 : 1,
                        child: PropPicture(signs![n], size: _side - 11),
                      ),
              ),
            ),
          ),
          if (crossed) const Icon(Icons.close_rounded, size: 31, color: Color(0xFFE93F52)),
        ],
      ),
    );
  }
}

/// A green lamp for each that is where it belongs, a yellow one for each that
/// belongs elsewhere.
class _Lamps extends StatelessWidget {
  const _Lamps(this.tried);
  final SafeTry tried;

  @override
  Widget build(BuildContext context) {
    final size = tried.hits > 2 ? 18.0 : 21.0;
    return Row(
      spacing: tried.hits > 2 ? 1 : 2,
      children: [
        if (tried.hits == 0) Medal.icon(Icons.close_rounded, size: size, look: SlabLook.wrong),
        for (var i = 0; i < tried.placed; i++) Medal.icon(Icons.check_rounded, size: size, look: SlabLook.right),
        for (var i = 0; i < tried.elsewhere; i++) Medal.icon(Icons.swap_horiz_rounded, size: size),
      ],
    );
  }
}
