import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../content/content_file.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../widgets/content_pictures.dart';
import '../engine/game_spec.dart';
import '../harbouq_game.dart';

/// One thing placed on a scene. [x], [y] are its centre and [size] its width,
/// all as fractions of the scene's width (y of its height).
@immutable
class SceneThing {
  const SceneThing(this.look, this.x, this.y, this.size);

  factory SceneThing.fromJson(Map<String, dynamic> j) =>
      SceneThing(j.text('t'), (j['x'] as num).toDouble(), (j['y'] as num).toDouble(), (j['s'] as num? ?? .12).toDouble());

  /// An emoji, or an image file name (`*.webp` in
  /// `assets/images/harbouq/eye/`). An emoji with drawn art ([eyeArt]) is
  /// drawn as that picture; the emoji itself stays for the explanation.
  final String look;
  final double x, y, size;
}

/// The drawn picture for each emoji used in the scenes:
/// `assets/images/harbouq/eye/eye_<name>.webp`. One not here stays an emoji.
const eyeArt = <String, String>{
  '🐪': 'camel',
  '⛺': 'tent',
  '🔥': 'campfire',
  '🦅': 'falcon',
  '🐑': 'sheep',
  '🌵': 'cactus',
  '🌴': 'palm',
  '🐐': 'goat',
  '🐄': 'cow',
  '🐓': 'rooster',
  '🦜': 'parrot',
  '🐕': 'dog',
  '🐱': 'cat',
  '🐈': 'cat',
  '🥁': 'drum',
  '🌙': 'moon',
  '⭐': 'star',
  '🚗': 'car',
  '🚌': 'bus',
  '🚕': 'taxi',
  '🛵': 'scooter',
  '🚲': 'bicycle',
  '🚦': 'traffic_light',
  '🏢': 'building',
  '🏬': 'mall',
  '🕌': 'mosque',
  '✈️': 'airplane',
  '🚎': 'tram',
  '🛒': 'cart',
  '🧳': 'suitcase',
  '🎒': 'backpack',
  '🌳': 'tree',
  '☁️': 'cloud',
  '🍉': 'watermelon',
  '🍇': 'grapes',
  '🍒': 'cherries',
  '🍪': 'cookie',
  '🎈': 'balloon',
  '🎸': 'guitar',
  '⚽': 'football',
  '🏀': 'basketball',
  '🌷': 'tulip',
  '☀️': 'sun',
  '🔍': 'magnifier',
  '🎩': 'top_hat',
  '🖋️': 'pen',
  '🌟': 'sparkle',
  '🐶': 'puppy',
  '🏺': 'pot',
  '☕': 'finjan',
  '🕯️': 'candle',
  '🕰️': 'mantel_clock',
  '📚': 'books',
  '🎁': 'gift',
  '🧸': 'teddy',
  '🔑': 'key',
  '⏰': 'alarm_clock',
  '📻': 'radio',
  '🗝️': 'old_key',
  '🏮': 'lantern',
  '🧺': 'basket',
  '📷': 'camera',
  '✉️': 'envelope',
};

enum DiffKind {
  /// Not there in the second picture.
  gone('اختفى'),

  /// Something else in its place.
  swap('تبدّل'),

  /// Bigger in the second picture.
  big('كِبِر'),

  /// Facing the other way.
  flip('انقلب');

  const DiffKind(this.word);
  final String word;
}

@immutable
class SceneDiff {
  const SceneDiff(this.thing, this.kind, [this.to]);

  factory SceneDiff.fromJson(Map<String, dynamic> j) => SceneDiff(j['i'] as int, DiffKind.values.byName(j['kind'] as String), j['to'] as String?);

  /// Index into the scene's things.
  final int thing;
  final DiffKind kind;

  /// What it becomes, for [DiffKind.swap].
  final String? to;
}

/// One عين الصقر round: the same scene twice, a few differences in the
/// second. Tap them all with no more than [mistakes] wrong taps.
class EyeScene extends HarbouqChallenge {
  EyeScene({required this.id, required this.background, required this.things, required this.diffs, required this.mistakes});

  factory EyeScene.fromJson(Map<String, dynamic> j) {
    final things = [for (final t in j.objects('things')) SceneThing.fromJson(t)];
    final diffs = [for (final d in j.objects('diffs')) SceneDiff.fromJson(d)];
    must(diffs.isNotEmpty, 'ما في ولا فرق');
    must(diffs.map((d) => d.thing).toSet().length == diffs.length, 'نفس الشي تغيّر مرتين');
    must(diffs.every((d) => d.thing >= 0 && d.thing < things.length), 'في فرق بشي مش موجود بالصورة');
    must(diffs.every((d) => d.kind != DiffKind.swap || d.to != null), 'في شي بيتبدّل وما انكتب شو بصير');
    return EyeScene(id: j.text('id'), background: j.text('scene'), things: things, diffs: diffs, mistakes: j['mistakes'] as int? ?? 3);
  }

  @override
  final String id;

  /// A file in `assets/images/backgrounds/`, without `.webp`.
  final String background;
  final List<SceneThing> things;
  final List<SceneDiff> diffs;
  final int mistakes;

  /// Width / height of the scene.
  static const aspect = 1.6;

  /// How far from a difference's centre a tap still finds it, in scene widths.
  double reach(SceneDiff d) => max(things[d.thing].size * .75, .08);

  /// The difference a tap at ([x], [y]) (fractions of the scene) finds, if any.
  int? diffAt(double x, double y) {
    for (final (i, d) in diffs.indexed) {
      final t = things[d.thing];
      final dx = x - t.x, dy = (y - t.y) / aspect;
      if (sqrt(dx * dx + dy * dy) <= reach(d)) return i;
    }
    return null;
  }

  @override
  String get explanation => [for (final d in diffs) '${things[d.thing].look} ${d.kind.word}'].join('، ');

  /// Each hint points at the part of the picture where one difference hides.
  @override
  List<String> get hints => [
    for (final d in diffs.reversed.take(2)) 'فيه فرق ${things[d.thing].y < .5 ? 'فوق' : 'تحت'} على ${things[d.thing].x < .5 ? 'اليسار' : 'اليمين'}',
  ];
}

class EagleEyeSpec extends GameSpec<EyeScene> {
  const EagleEyeSpec();

  @override
  HarbouqGame get game => HarbouqGame.eagleEye;

  @override
  EyeScene parse(Map<String, dynamic> json) => EyeScene.fromJson(json);

  @override
  Widget build(BuildContext context, EyeScene challenge, ChallengeHandle handle) => _EyeView(key: ValueKey(challenge.id), scene: challenge, handle: handle);
}

class _EyeView extends StatefulWidget {
  const _EyeView({super.key, required this.scene, required this.handle});
  final EyeScene scene;
  final ChallengeHandle handle;

  @override
  State<_EyeView> createState() => _EyeViewState();
}

class _EyeViewState extends State<_EyeView> {
  final _found = <int>{};
  int _mistakes = 0;
  Offset? _miss;
  bool _done = false;

  void _tap(Offset local, Size size) {
    if (_done || widget.handle.answered) return;
    final s = widget.scene;
    final hit = s.diffAt(local.dx / size.width, local.dy / size.height);
    if (hit != null && !_found.contains(hit)) {
      Sfx.instance.play(Sound.pop);
      setState(() => _found.add(hit));
      if (_found.length == s.diffs.length) {
        _done = true;
        widget.handle.answer(true);
      }
      return;
    }
    if (hit != null) return; // already found: no penalty
    _mistakes++;
    Sfx.instance.play(Sound.wrong);
    setState(() => _miss = Offset(local.dx / size.width, local.dy / size.height));
    if (_mistakes > s.mistakes) {
      _done = true;
      widget.handle.answer(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.scene;
    final answered = widget.handle.answered;
    final left = s.mistakes - _mistakes;
    // Both pictures must fit between the header and حربوق's footer.
    final maxW = max(220.0, (MediaQuery.sizeOf(context).height - 400) / 2 * EyeScene.aspect);
    Widget fit(Widget p) => Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxW),
        child: p,
      ),
    );
    return ContentPictures(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('الفروق: ${_found.length} / ${s.diffs.length}', style: AppText.button.copyWith(fontSize: 17, color: AppColors.gold)),
              const Spacer(),
              if (!answered) Text('غلطات مسموحة: ${max(0, left)}', style: AppText.small.copyWith(color: left <= 0 ? AppColors.coral : AppColors.cream)),
            ],
          ),
          const SizedBox(height: 6),
          fit(_Picture(scene: s, changed: false, found: _found, showAll: answered)),
          const SizedBox(height: 4),
          Text(
            answered ? '' : '👇 اضغط على الفروق في الصورة الثانية',
            textAlign: TextAlign.center,
            style: AppText.small.copyWith(color: AppColors.gold),
          ),
          const SizedBox(height: 4),
          fit(_Picture(scene: s, changed: true, found: _found, showAll: answered, miss: _miss, missKey: _mistakes, onTap: _tap)),
        ],
      ),
    );
  }
}

/// The scene, as first drawn or with its differences, plus the rings of the
/// differences found (all of them, dimmer, once answered).
class _Picture extends StatelessWidget {
  const _Picture({required this.scene, required this.changed, required this.found, required this.showAll, this.miss, this.missKey = 0, this.onTap});
  final EyeScene scene;
  final bool changed;
  final Set<int> found;
  final bool showAll;
  final Offset? miss;
  final int missKey;
  final void Function(Offset local, Size size)? onTap;

  @override
  Widget build(BuildContext context) {
    final byThing = {for (final d in scene.diffs) d.thing: d};
    return AspectRatio(
      aspectRatio: EyeScene.aspect,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth, h = box.maxHeight;
          return GestureDetector(
            onTapDown: onTap == null ? null : (d) => onTap!(d.localPosition, Size(w, h)),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.gold, width: 3),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(child: Image.asset('assets/images/backgrounds/${scene.background}.webp', fit: BoxFit.cover)),
                    Positioned.fill(child: ColoredBox(color: Colors.black.withValues(alpha: .35))),
                    for (final (i, t) in scene.things.indexed)
                      if (!(changed && byThing[i]?.kind == DiffKind.gone))
                        _place(
                          w,
                          h,
                          t,
                          look: changed && byThing[i]?.kind == DiffKind.swap ? byThing[i]!.to! : t.look,
                          scale: changed && byThing[i]?.kind == DiffKind.big ? 1.45 : 1,
                          flip: changed && byThing[i]?.kind == DiffKind.flip,
                        ),
                    for (final (i, d) in scene.diffs.indexed)
                      if (found.contains(i) || showAll) _ring(w, h, d, found.contains(i)),
                    if (miss != null)
                      Positioned(
                        left: miss!.dx * w - 18,
                        top: miss!.dy * h - 18,
                        child: const Icon(
                          Icons.close_rounded,
                          color: AppColors.coral,
                          size: 36,
                        ).animate(key: ValueKey(missKey)).scale(begin: const Offset(1.6, 1.6), duration: 200.ms).then(delay: 500.ms).fadeOut(),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _place(double w, double h, SceneThing t, {required String look, double scale = 1, bool flip = false}) {
    final side = t.size * w * scale;
    final art = look.endsWith('.webp')
        ? look
        : switch (eyeArt[look]) {
            final n? => 'eye_$n.webp',
            null => null,
          };
    Widget pic = art != null
        ? Image.asset('assets/images/harbouq/eye/$art', width: side, height: side, fit: BoxFit.contain)
        : FittedBox(child: Text(look, style: const TextStyle(fontSize: 60)));
    if (flip) pic = Transform.flip(flipX: true, child: pic);
    // A soft light behind each thing, so it reads on a busy background.
    return Positioned(
      left: t.x * w - side / 2,
      top: t.y * h - side / 2,
      width: side,
      height: side,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              stops: const [0, .55, 1],
              colors: [Colors.white.withValues(alpha: .8), Colors.white.withValues(alpha: .35), Colors.white.withValues(alpha: 0)],
            ),
          ),
          child: pic,
        ),
      ),
    );
  }

  Widget _ring(double w, double h, SceneDiff d, bool found) {
    final t = scene.things[d.thing];
    final r = scene.reach(d) * w;
    return Positioned(
      left: t.x * w - r,
      top: t.y * h - r,
      width: r * 2,
      height: r * 2,
      child: IgnorePointer(
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: found ? AppColors.turquoise : AppColors.coral, width: 3.5),
          ),
        ).animate().scale(begin: const Offset(1.8, 1.8), duration: 250.ms, curve: Curves.easeOutBack),
      ),
    );
  }
}
