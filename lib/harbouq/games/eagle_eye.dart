import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../content/content_file.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../widgets/content_pictures.dart';
import '../../widgets/gold_frame.dart';
import '../../widgets/medal.dart';
import '../../widgets/slab.dart';
import '../../widgets/still_paint.dart';
import '../engine/game_spec.dart';
import '../harbouq_game.dart';
import '../scene/place.dart';
import '../scene/scene.dart';
import '../scene/scene_view.dart';
import '../widgets/board_bar.dart';

/// One عين الصقر round: the same scene twice, with a few differences in the
/// second. Tap them all with no more than [mistakes] wrong taps.
class EyePuzzle extends HarbouqChallenge {
  EyePuzzle({required this.id, required this.scene, required this.changes, this.mistakes = 3, this.camera = false});

  factory EyePuzzle.fromJson(Map<String, dynamic> j) {
    final scene = Scene.fromJson(j), changes = [for (final d in j.objects('diffs')) SceneChange.fromJson(d)];
    must(changes.isNotEmpty, 'ما في ولا فرق');
    must(changes.map((d) => d.thing).toSet().length == changes.length, 'نفس الشي تغيّر مرتين');
    must(changes.every((d) => d.thing >= 0 && d.thing < scene.things.length), 'في فرق بشي مش موجود بالصورة');
    must(changes.every((d) => d.kind != ChangeKind.swap || d.to != null), 'في شي بيتبدّل وما انكتب شو بصير');
    must(changes.every((d) => d.kind != ChangeKind.move || (d.x != null && d.y != null)), 'في شي بيتحرّك وما انكتب لوين');
    return EyePuzzle(id: j.text('id'), scene: scene, changes: changes, mistakes: j['mistakes'] as int? ?? 3, camera: j['camera'] as bool? ?? false);
  }

  @override
  final String id;

  /// All the things there are in either picture.
  final Scene scene;
  final List<SceneChange> changes;
  final int mistakes;

  /// One picture instead of two: the camera of the watchman jumps between
  /// before and after.
  final bool camera;

  @override
  Map<String, dynamic> toJson() => {
    'type': HarbouqGame.eagleEye.id,
    'id': id,
    ...scene.toJson(),
    'diffs': [for (final c in changes) c.toJson()],
    if (mistakes != 3) 'mistakes': mistakes,
    if (camera) 'camera': true,
  };

  late final Map<int, SceneChange> _byThing = {for (final c in changes) c.thing: c};

  /// The scene as it was, and as it is.
  late final Scene before = Scene(scene.place, [
    for (final (i, t) in scene.things.indexed)
      if (_byThing[i]?.kind != ChangeKind.extra) t,
  ]);
  late final Scene after = Scene(scene.place, [for (final (i, t) in scene.things.indexed) ?(_byThing[i] == null ? t : _byThing[i]!.apply(t))]);

  /// Everywhere the thing [i] is in one of the pictures, as shares of them.
  List<Rect> placesOf(int i) {
    final t = scene.things[i], now = _byThing[i]?.apply(t);
    return [scene.shareOf(t), if (now != null && now != t) scene.shareOf(now)];
  }

  /// How far beside a thing a tap is still meant for it, in scene widths.
  static const reach = .045;

  /// The change a tap at ([x], [y]) finds: that of the thing it is on, or
  /// closest to. Null when that one is as it was, or nothing is near.
  int? changeAt(double x, double y) {
    int? best;
    var least = double.infinity;
    for (var i = 0; i < scene.things.length; i++) {
      for (final r in placesOf(i)) {
        final dx = max(0.0, max(r.left - x, x - r.right)), dy = max(0.0, max(r.top - y, y - r.bottom)) / ScenePlace.aspect;
        final beside = sqrt(dx * dx + dy * dy);
        if (beside > reach) continue;
        // On two at once: the one whose middle is nearer.
        final middle = Offset(r.center.dx - x, (r.center.dy - y) / ScenePlace.aspect).distance;
        final far = beside * 10 + middle;
        if (far < least) (least, best) = (far, i);
      }
    }
    final at = changes.indexWhere((c) => c.thing == best);
    return best == null || at < 0 ? null : at;
  }

  @override
  bool get hard => changes.length > 4 || camera;

  /// «الدلّة اختفت»
  String told(SceneChange c) => '${scene.things[c.thing].what.title} ${c.kind.of(scene.things[c.thing].what)}';

  @override
  String get explanation => [for (final c in changes) told(c)].join('، ');

  /// Each hint points at the part of the picture where one difference hides.
  @override
  List<String> get hints => [for (final c in changes.reversed.take(2)) _hint(scene.shareOf(scene.things[c.thing]).center)];

  static String _hint(Offset at) {
    final down = at.dy < .55 ? 'ورا' : 'قدّام', side = at.dx < .37 ? 'على اليسار' : (at.dx > .63 ? 'على اليمين' : 'بالنص');
    return 'ركّز $down $side';
  }
}

class EagleEyeSpec extends GameSpec<EyePuzzle> {
  const EagleEyeSpec();

  @override
  HarbouqGame get game => HarbouqGame.eagleEye;

  @override
  EyePuzzle parse(Map<String, dynamic> json) => EyePuzzle.fromJson(json);

  @override
  Widget build(BuildContext context, EyePuzzle challenge, ChallengeHandle handle) => _EyeView(key: ValueKey(challenge.id), puzzle: challenge, handle: handle);
}

class _EyeView extends StatefulWidget {
  const _EyeView({super.key, required this.puzzle, required this.handle});
  final EyePuzzle puzzle;
  final ChallengeHandle handle;

  @override
  State<_EyeView> createState() => _EyeViewState();
}

class _EyeViewState extends State<_EyeView> {
  /// How far the plate sticks out above the second picture.
  static const _plate = 21.0;

  final _found = <int>{};
  int _mistakes = 0;
  int get _allowed => widget.puzzle.mistakes + widget.handle.spare;
  Offset? _miss;
  bool _done = false;

  void _tap(Offset local, Size size) {
    if (_done || widget.handle.answered) return;
    final p = widget.puzzle, at = Offset(local.dx / size.width, local.dy / size.height);
    final hit = p.changeAt(at.dx, at.dy);
    if (hit != null) {
      // Found already: no harm done.
      if (!_found.add(hit)) return;
      Sfx.instance.play(Sound.pop);
      setState(() => _miss = null);
      if (_found.length == p.changes.length) {
        _done = true;
        widget.handle.answer(true);
      }
      return;
    }
    _mistakes++;
    Sfx.instance.play(Sound.wrong);
    setState(() => _miss = at);
    if (_mistakes > _allowed) {
      _done = true;
      widget.handle.answer(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.puzzle, answered = widget.handle.answered;
    const frame = 6.0;
    final bar = BoardBar(label: 'الفروق', found: _found.length, of: p.changes.length, left: max(0, _allowed - _mistakes));
    Widget framed(Widget picture, double high) => Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: high * ScenePlace.aspect + 2 * frame),
        child: GoldFrame(wide: frame, radius: 19, child: picture),
      ),
    );
    _Picture picture({required bool after, bool touch = false}) =>
        _Picture(puzzle: p, after: after, found: _found, showAll: answered, miss: touch ? _miss : null, missKey: _mistakes, onTap: touch ? _tap : null);

    if (p.camera) {
      final high = max(150.0, widget.handle.room - 2 - BoardBar.high - 11 - 2 * frame - GoldFrame.depth);
      return ContentPictures(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 2),
            bar,
            const SizedBox(height: 11),
            framed(_Camera(before: picture(after: false, touch: true), after: picture(after: true, touch: true), still: answered), high),
          ],
        ),
      );
    }
    // Both pictures are in sight, under the bar.
    const around = 2 + BoardBar.high + 11 + 9 + _plate + 2 * (2 * frame + GoldFrame.depth);
    final high = max(130.0, (widget.handle.room - around) / 2);
    return ContentPictures(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 2),
          bar,
          const SizedBox(height: 11),
          framed(picture(after: false), high).animate().fadeIn(duration: 200.ms).slideY(begin: -.1),
          const SizedBox(height: 9),
          Stack(
            alignment: Alignment.topCenter,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: _plate),
                child: framed(picture(after: true, touch: true), high),
              ),
              if (!answered)
                Slab(
                  look: SlabLook.gold,
                  radius: 13,
                  depth: 4,
                  padding: const EdgeInsetsDirectional.fromSTEB(10, 0, 14, 0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 5,
                    children: [
                      const Icon(Icons.touch_app_rounded, size: 21, color: AppColors.ink),
                      Text('اضغط على الفروق هنا', style: AppText.big.copyWith(fontSize: 17.5, height: 1.45, color: AppColors.ink)),
                    ],
                  ),
                ),
            ],
          ).animate(delay: 100.ms).fadeIn(duration: 200.ms).slideY(begin: .1),
        ],
      ),
    );
  }
}

/// The scene, as it was or as it is, plus the rings of the differences found
/// (all of them, once answered).
class _Picture extends StatelessWidget {
  const _Picture({required this.puzzle, required this.after, required this.found, required this.showAll, this.miss, this.missKey = 0, this.onTap});
  final EyePuzzle puzzle;
  final bool after;
  final Set<int> found;
  final bool showAll;
  final Offset? miss;
  final int missKey;
  final void Function(Offset local, Size size)? onTap;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: ScenePlace.aspect,
    child: LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        return GestureDetector(
          onTapDown: onTap == null ? null : (d) => onTap!(d.localPosition, size),
          child: Stack(
            children: [
              Positioned.fill(child: SceneView(after ? puzzle.after : puzzle.before)),
              for (final (i, c) in puzzle.changes.indexed)
                if (found.contains(i) || showAll) _ring(size, c, found.contains(i)),
              if (miss case final miss?)
                Positioned(
                  // The rings come before it, one after the other.
                  key: const ValueKey('miss'),
                  left: miss.dx * size.width - 17,
                  top: miss.dy * size.height - 17,
                  child: IgnorePointer(
                    child: Medal.icon(Icons.close_rounded, size: 34, look: SlabLook.wrong)
                        .animate(key: ValueKey(missKey))
                        .scale(begin: const Offset(1.7, 1.7), duration: 200.ms, curve: Curves.easeOutBack)
                        .then(delay: 500.ms)
                        .scale(end: Offset.zero, duration: 160.ms, curve: Curves.easeIn),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );

  /// Around where it is in this picture, or was in the other one.
  Widget _ring(Size size, SceneChange c, bool found) {
    final places = puzzle.placesOf(c.thing), r = after ? places.last : places.first;
    final side = max(38.0, max(r.width * size.width, r.height * size.height) + 12);
    return Positioned(
      key: ValueKey('ring ${c.thing}'),
      left: r.center.dx * size.width - side / 2,
      top: r.center.dy * size.height - side / 2,
      width: side,
      height: side,
      child: IgnorePointer(
        child: StillPaint(
          painter: RingPainter(found ? SlabLook.right : SlabLook.wrong),
        ).animate().scale(begin: const Offset(1.8, 1.8), duration: 300.ms, curve: Curves.easeOutBack),
      ),
    );
  }
}

/// The watchman's camera: it jumps between the two pictures, and in between
/// there is nothing to see for a moment.
class _Camera extends StatefulWidget {
  const _Camera({required this.before, required this.after, required this.still});
  final Widget before, after;

  /// It stops at the second picture.
  final bool still;

  @override
  State<_Camera> createState() => _CameraState();
}

class _CameraState extends State<_Camera> {
  static const _shown = Duration(milliseconds: 1150), _blank = Duration(milliseconds: 170);
  bool _after = false, _dark = false;
  Timer? _next;

  @override
  void initState() {
    super.initState();
    _turn();
  }

  void _turn() => _next = Timer(_dark ? _blank : _shown, () {
    if (!mounted || widget.still) return;
    setState(() {
      if (_dark) _after = !_after;
      _dark = !_dark;
    });
    _turn();
  });

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final after = _after || widget.still, dark = _dark && !widget.still;
    return Stack(
      children: [
        // Both are always there, so that nothing has to be made anew.
        Visibility(visible: !after, maintainState: true, maintainAnimation: true, maintainSize: true, child: widget.before),
        Positioned.fill(
          child: Visibility(visible: after, maintainState: true, maintainAnimation: true, maintainSize: true, child: widget.after),
        ),
        if (dark) const Positioned.fill(child: ColoredBox(color: Color(0xFF0B0520))),
        PositionedDirectional(
          top: 7,
          start: 8,
          child: Slab(
            look: after ? SlabLook.gold : SlabLook.night,
            radius: 10,
            depth: 3,
            shadow: false,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(after ? 'بعد' : 'قبل', style: AppText.big.copyWith(fontSize: 16, height: 1.4, color: after ? AppColors.ink : AppColors.cream)),
          ),
        ),
        if (!widget.still)
          PositionedDirectional(
            top: 13,
            end: 12,
            child: Container(
              width: 11,
              height: 11,
              decoration: const BoxDecoration(color: Color(0xFFFF3B4B), shape: BoxShape.circle),
            ).animate(onPlay: (c) => c.repeat()).fadeOut(delay: 500.ms, duration: 60.ms).then(delay: 440.ms),
          ),
      ],
    );
  }
}

/// A thick ring around something that has been found.
class RingPainter extends StillPainter {
  const RingPainter(this.look);
  final SlabLook look;

  @override
  void paint(Canvas canvas, Size size) {
    final at = size.center(Offset.zero), r = size.shortestSide / 2 - 4;
    Paint pen(Color color, double wide) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = wide
      ..color = color;
    canvas
      ..drawCircle(at, r, pen(Slab.ink, 8))
      ..drawCircle(at + const Offset(0, .8), r, pen(look.face, 4.6))
      ..drawCircle(at - const Offset(0, .8), r, pen(look.light, 2.2));
  }

  @override
  Object get traits => look;
}
