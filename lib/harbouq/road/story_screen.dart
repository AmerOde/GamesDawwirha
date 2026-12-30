import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/music.dart';
import '../../core/nav.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../features/host/salloum.dart' show Said;
import '../../widgets/art_image.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/fit.dart';
import '../../widgets/juice.dart';
import '../../widgets/music_spot.dart';
import '../../widgets/night_background.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../engine/content.dart';
import '../engine/progress.dart';
import '../screens/play_screen.dart';
import '../suspects.dart';
import 'accuse_screen.dart';
import 'road.dart';

/// What comes after the last stop of [chapter]: its ending, and before that,
/// where there is somebody to accuse, that. [last] when no chapter follows.
Widget endingOf(Road road, Chapter chapter) {
  final story = StoryScreen(chapter: chapter, ending: true, last: road.chapters.last.id == chapter.id);
  return chapter.accused.isEmpty ? story : AccuseScreen(road: road, chapter: chapter, next: story);
}

/// Goes to [stop]: past the story its chapter begins with, when that has not
/// been told yet.
Future<void> openStop(BuildContext context, WidgetRef ref, Road road, HarbouqLevel stop, {bool replace = false}) async {
  final p = (await ref.read(harbouqStoreProvider.future)).progress, chapter = road.chapterOf(stop);
  if (!context.mounted) return;
  final play = HarbouqPlayScreen.road(stop.id);
  final screen = stop.number == 1 && !p.told.contains(chapter.openingId) ? StoryScreen(chapter: chapter, next: play) : play;
  if (replace) return replaceScreen(context, screen);
  await pushScreen(context, screen);
  ref.invalidate(harbouqStoreProvider);
}

/// A part of the story, said by those who are in it: what happened before the
/// first stop of a [chapter], or after the last one. A tap goes on.
class StoryScreen extends ConsumerStatefulWidget {
  const StoryScreen({super.key, required this.chapter, this.ending = false, this.next, this.last = false});
  final Chapter chapter;

  /// After the chapter, not before it: then what was stolen is back.
  final bool ending;

  /// Where it goes on. Without that, back to where it came from.
  final Widget? next;

  /// There is no chapter after this one.
  final bool last;

  @override
  ConsumerState<StoryScreen> createState() => _StoryScreenState();
}

class _StoryScreenState extends ConsumerState<StoryScreen> with SingleTickerProviderStateMixin {
  /// -1 is the card with the name of the chapter; after the last one of an
  /// ending comes the treasure.
  late int _at = widget.ending ? 0 : -1;
  late final _voice = AnimationController(vsync: this);

  List<Beat> get _beats => widget.ending ? widget.chapter.ending : widget.chapter.opening;
  bool get _treasure => widget.ending && _at >= _beats.length;

  @override
  void initState() {
    super.initState();
    if (_at >= 0) _speak();
  }

  @override
  void dispose() {
    _voice.dispose();
    super.dispose();
  }

  void _speak() => _voice
    ..duration = Duration(milliseconds: (_beats[_at].text.length * 26).clamp(300, 2600))
    ..forward(from: 0);

  void _tap() {
    if (_treasure) return;
    // The first tap lets them finish.
    if (_at >= 0 && _voice.isAnimating) {
      _voice.value = 1;
      return;
    }
    Sfx.instance.tap();
    _go(_at + 1);
  }

  void _go(int to) {
    if (to >= _beats.length && !widget.ending) return _leave();
    setState(() => _at = to);
    if (_treasure) {
      Sfx.instance
        ..play(Sound.win)
        ..heavy();
    } else {
      _speak();
    }
  }

  void _leave() {
    final c = widget.chapter, id = widget.ending ? c.endingId : c.openingId;
    ref.read(harbouqStoreProvider.future).then((s) => s.update((p) => p.hearing(id)));
    if (widget.next case final next?) return replaceScreen(context, next);
    Navigator.of(context).pop();
  }

  /// The last one who spoke on a side, up to now.
  Beat? _on({required bool harbouq}) => _at < 0 ? null : _beats.take(_at + 1).where((b) => b.name != null && harbouq == (b.mood != null)).lastOrNull;

  @override
  Widget build(BuildContext context) {
    final c = widget.chapter, now = _at >= 0 && _at < _beats.length ? _beats[_at] : null;
    return MusicSpot(
      MusicLevel.low,
      child: Scaffold(
        body: NightBackground(
          scene: c.scene,
          veil: now == null ? SceneVeil.normal : SceneVeil.soft,
          ahead: (context) => [
            for (final b in _beats)
              if (b.asset case final asset?) AssetImage(asset),
          ],
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _tap,
            child: SafeArea(
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  if (!_treasure)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        children: [
                          Expanded(
                            child: now == null ? const SizedBox() : Align(alignment: AlignmentDirectional.centerStart, child: ShowTitle(c.title, size: 27)),
                          ),
                          PressSlab(
                            look: SlabLook.night,
                            radius: 14,
                            depth: 4,
                            onTap: () => widget.ending ? _go(_beats.length) : _leave(),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 4,
                              children: [
                                Text('تخطّي', style: AppText.button.copyWith(fontSize: 16.5, color: AppColors.cream)),
                                const Icon(Icons.fast_forward_rounded, size: 20, color: AppColors.gold),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: now != null
                        ? _Stage(harbouq: _on(harbouq: true), other: _on(harbouq: false), now: now)
                        : _treasure
                        ? _Treasure(c, last: widget.last, onLeave: _leave)
                        : _ChapterCard(c),
                  ),
                  if (now != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                      child: _Words(now, voice: _voice),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Those who are talking: حربوق on the right, whoever is with him on the left.
/// The one who is silent stands back in the dark.
class _Stage extends StatelessWidget {
  const _Stage({required this.harbouq, required this.other, required this.now});
  final Beat? harbouq, other;
  final Beat now;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // One alone takes the middle.
      final both = harbouq != null && other != null, wide = both ? box.maxWidth * .62 : box.maxWidth * .86;
      Widget person(Beat beat, {required bool right}) {
        final speaks = identical(beat, now) || (beat.mood != null) == (now.mood != null) && now.name != null, high = box.maxHeight * (speaks ? .97 : .84);
        final asset = beat.asset!;
        // The four with a photo have no picture of all of them.
        final photo = beat.who != null && beat.who!.back == null;
        final picture = photo
            ? Padding(
                padding: const EdgeInsets.only(bottom: 26),
                child: SuspectPhoto(suspect: beat.who!, size: wide * .74, dim: !speaks),
              )
            : Image(
                key: ValueKey(asset),
                image: artFor(context, asset, high: high),
                height: high,
                fit: BoxFit.contain,
                alignment: Alignment.bottomCenter,
                color: speaks ? null : const Color(0x8C150A2E),
                colorBlendMode: BlendMode.srcATop,
                filterQuality: FilterQuality.medium,
              );
        return AnimatedPositioned(
          key: ValueKey(right),
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          bottom: 0,
          top: 0,
          width: wide,
          left: both ? (right ? box.maxWidth - wide + 6 : -6) : (box.maxWidth - wide) / 2,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            layoutBuilder: (child, before) => Stack(alignment: Alignment.bottomCenter, children: [...before, ?child]),
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween(begin: Offset(right ? .12 : -.12, 0), end: Offset.zero).animate(a),
                child: child,
              ),
            ),
            child: Align(key: ValueKey((asset, speaks)), alignment: Alignment.bottomCenter, child: picture),
          ),
        );
      }

      return Stack(
        clipBehavior: Clip.none,
        children: [
          // Whoever speaks is in front.
          for (final (beat, right) in now.mood != null ? [(other, false), (harbouq, true)] : [(harbouq, true), (other, false)])
            if (beat != null) person(beat, right: right),
        ],
      );
    },
  );
}

/// What is said, on paper with the name of who says it; or what is only told.
class _Words extends StatelessWidget {
  const _Words(this.beat, {required this.voice});
  final Beat beat;
  final Animation<double> voice;

  static const _high = 136.0;

  @override
  Widget build(BuildContext context) {
    final told = beat.name == null, thief = beat.pose != null;
    final style = AppText.body.copyWith(fontSize: 21, height: 1.45, color: told || thief ? AppColors.cream : AppColors.ink);
    final far = MediaQuery.disableAnimationsOf(context) ? kAlwaysCompleteAnimation : voice;
    return SizedBox(
      height: _high + 20,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            top: 16,
            child: Slab(
              look: told || thief ? SlabLook.night : SlabLook.paper,
              radius: 24,
              rim: thief ? const Color(0xFFB57CFF) : AppColors.gold,
              padding: EdgeInsets.fromLTRB(18, told ? 6 : 16, 18, 6),
              child: Center(
                child: ShrinkToFit(
                  child: Said(
                    beat.text,
                    far: far,
                    child: Text(beat.text, textAlign: TextAlign.center, style: style),
                  ),
                ),
              ),
            ),
          ),
          if (beat.name case final name?)
            Positioned(
              top: 0,
              right: beat.mood != null ? 20 : null,
              left: beat.mood == null ? 20 : null,
              child: Slab(
                look: thief ? SlabLook.of(const Color(0xFF6A35B8), text: Colors.white) : SlabLook.gold,
                radius: 13,
                depth: 4,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(name, style: AppText.big.copyWith(fontSize: 20, height: 1.45, color: thief ? Colors.white : AppColors.ink)),
              ).animate(key: ValueKey(name)).scale(begin: const Offset(.7, .7), curve: Curves.easeOutBack, duration: 260.ms),
            ),
          PositionedDirectional(
            end: 16,
            bottom: 12,
            child: AnimatedBuilder(
              animation: voice,
              builder: (_, sign) => Visibility(visible: voice.value >= 1, maintainState: true, child: sign!),
              child: Icon(
                Icons.arrow_drop_down_circle_rounded,
                size: 24,
                color: told || thief ? AppColors.gold : const Color(0xFFC48E4E),
              ).restless((a) => a.moveY(begin: 0, end: 4, duration: 500.ms, curve: Curves.easeInOut)),
            ),
          ),
        ],
      ),
    );
  }
}

/// «الفصل الأول»
String chapterName(int number) =>
    'الفصل ${const ['الأول', 'الثاني', 'الثالث', 'الرابع', 'الخامس', 'السادس', 'السابع', 'الثامن', 'التاسع', 'العاشر'].elementAtOrNull(number - 1) ?? number}';

/// The name of the chapter, before anybody says anything.
class _ChapterCard extends StatelessWidget {
  const _ChapterCard(this.chapter);
  final Chapter chapter;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Text(
        chapterName(chapter.number),
        style: AppText.big.copyWith(fontSize: 27, color: AppColors.gold),
      ).animate(delay: 150.ms).fadeIn(duration: 300.ms).slideY(begin: -.4),
      ShowTitle(
        chapter.title,
        size: 58,
      ).animate(delay: 250.ms).fadeIn(duration: 150.ms).scale(begin: const Offset(1.9, 1.9), curve: Curves.easeOutBack, duration: 460.ms),
      const SizedBox(height: 16),
      ArtImage(
        ThiefPose.sneak.asset,
        height: 210,
      ).animate(delay: 500.ms).fadeIn(duration: 250.ms).slideX(begin: -.9, curve: Curves.easeOutCubic, duration: 900.ms),
      const SizedBox(height: 18),
      Text('اضغط للمتابعة', style: AppText.small.copyWith(color: AppColors.cream)).animate(delay: 1300.ms).fadeIn(),
    ],
  );
}

/// What was stolen is back, and there is one more line in the notebook.
class _Treasure extends StatelessWidget {
  const _Treasure(this.chapter, {required this.last, required this.onLeave});
  final Chapter chapter;
  final bool last;
  final VoidCallback onLeave;

  static const _rays = 470.0, _picture = 128.0;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
    child: Column(
      children: [
        Expanded(
          child: Middle(
            children: [
              const ShowTitle('رجع الكنز!', size: 50).animate().fadeIn(duration: 200.ms).slideY(begin: -.5, curve: Curves.easeOutBack, duration: 450.ms),
              SizedBox(
                height: 208,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                      height: _rays,
                      top: (208 - _rays) / 2,
                      left: 0,
                      right: 0,
                      child: const OverflowBox(
                        maxWidth: _rays,
                        child: SunRays(size: _rays, rays: 16),
                      ),
                    ),
                    ArtImage(chapter.treasure.asset, height: _picture)
                        .animate(delay: 200.ms)
                        .fadeIn(duration: 120.ms)
                        .scale(begin: const Offset(.2, .2), curve: Curves.elasticOut, duration: 1100.ms)
                        .restless((a) => a.moveY(begin: 0, end: -8, duration: 1100.ms, curve: Curves.easeInOut)),
                  ],
                ),
              ),
              Slab(
                look: SlabLook.gold,
                radius: 18,
                depth: 6,
                padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 2),
                child: Text(chapter.lost, style: AppText.big.copyWith(fontSize: 28, height: 1.45, color: AppColors.ink)),
              ).animate(delay: 450.ms).fadeIn(duration: 150.ms).scale(begin: const Offset(.6, .6), curve: Curves.easeOutBack),
              const SizedBox(height: 20),
              ThiefNote(number: chapter.number, fact: chapter.fact).animate(delay: 900.ms).fadeIn().slideY(begin: .3, curve: Curves.easeOutBack),
            ],
          ),
        ),
        const SizedBox(height: 12),
        BigButton(
          label: last ? 'تمّت القضية!' : 'كمّل الرحلة',
          icon: Icons.fast_forward_rounded,
          color: const Color(0xFF3FBF6B),
          shine: true,
          onPressed: onLeave,
        ).animate(delay: 1200.ms).fadeIn(),
      ],
    ),
  );
}

/// A line of the notebook about the masked one: what is known since a chapter.
class ThiefNote extends StatelessWidget {
  const ThiefNote({super.key, required this.number, this.fact});
  final int number;

  /// Null while it is not known yet.
  final String? fact;

  @override
  Widget build(BuildContext context) => Slab(
    look: fact == null ? SlabLook.night : SlabLook.paper,
    radius: 18,
    depth: 4,
    padding: const EdgeInsetsDirectional.fromSTEB(8, 7, 14, 8),
    child: Row(
      spacing: 10,
      children: [
        ArtImage(ThiefPose.idle.asset, height: 54),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'دفتر الملثّم • دليل $number',
                style: AppText.small.copyWith(fontSize: 14.5, color: fact == null ? AppColors.sand : const Color(0xFF8A5A1E)),
              ),
              Text(fact ?? 'ما عرفناه لسا', style: AppText.body.copyWith(fontSize: 17.5, height: 1.35, color: fact == null ? AppColors.cream : AppColors.ink)),
            ],
          ),
        ),
      ],
    ),
  );
}
