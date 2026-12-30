import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/music.dart';
import '../../core/nav.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/fit.dart';
import '../../widgets/ink_stamp.dart';
import '../../widgets/juice.dart';
import '../../widgets/medal.dart';
import '../../widgets/music_spot.dart';
import '../../widgets/night_background.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../host/harbouq.dart';
import '../suspects.dart';
import 'road.dart';

/// The end of it all: everything that is known about the masked one, the
/// people it can have been, and the player says who. Nobody loses here: an
/// innocent one only leaves the circle, and حربوق says why.
class AccuseScreen extends StatefulWidget {
  const AccuseScreen({super.key, required this.road, required this.chapter, required this.next});
  final Road road;

  /// The one with those who can be accused.
  final Chapter chapter;

  /// Where it goes on when the player is right.
  final Widget next;

  @override
  State<AccuseScreen> createState() => _AccuseScreenState();
}

class _AccuseScreenState extends State<AccuseScreen> {
  late final _all = [...widget.chapter.accused]..shuffle();
  late final _many = _all.where((a) => a.isGuilty).length;
  final _picked = <Suspect>[], _cleared = <Suspect>{};
  final _shake = ShakeController();
  String _line = 'كل الأدلة قدّامك. فكّر زين، وقل لي مين هم.. أيوه، هم!';
  HarbouqMood _mood = HarbouqMood.investigate;
  bool _done = false;

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  void _pick(Suspect who) {
    if (_done || _cleared.contains(who)) return;
    Sfx.instance
      ..play(Sound.pop)
      ..tap();
    setState(() {
      if (_picked.remove(who)) return;
      if (_picked.length == _many) _picked.removeAt(0);
      _picked.add(who);
    });
  }

  Future<void> _accuse() async {
    final wrong = [
      for (final a in _all)
        if (_picked.contains(a.who) && !a.isGuilty) a,
    ];
    if (wrong.isEmpty) {
      Sfx.instance
        ..play(Sound.unlock)
        ..heavy();
      setState(() {
        _done = true;
        _mood = HarbouqMood.win;
        _line = 'هم! ما فيه غيرهم! وقّفوا الأنوار عليهم!';
      });
      await Future<void>.delayed(const Duration(milliseconds: 1700));
      if (mounted) replaceScreen(context, widget.next);
      return;
    }
    Sfx.instance
      ..play(Sound.wrong)
      ..medium();
    _shake.shake();
    setState(() {
      final some = wrong.length < _picked.length;
      _mood = some ? HarbouqMood.thinking : HarbouqMood.lose;
      _line = '${some ? 'واحد منهم صح! بس ' : ''}${wrong.first.says}';
      for (final a in wrong) {
        _picked.remove(a.who);
        _cleared.add(a.who);
      }
    });
  }

  @override
  Widget build(BuildContext context) => MusicSpot(
    MusicLevel.low,
    child: Scaffold(
      body: NightBackground(
        scene: widget.chapter.scene,
        veil: SceneVeil.normal,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
            child: Column(
              children: [
                const ShowTitle('مين ورا اللثام؟', size: 44).animate().scale(begin: const Offset(1.6, 1.6), curve: Curves.easeOutBack, duration: 450.ms),
                Expanded(
                  child: Middle(
                    children: [
                      _Evidence(widget.road, widget.chapter).animate(delay: 200.ms).fadeIn().slideY(begin: .1, curve: Curves.easeOutBack),
                      const SizedBox(height: 12),
                      Shaker(
                        controller: _shake,
                        child: Column(
                          spacing: 8,
                          children: [
                            for (var row = 0; row < _all.length; row += 4)
                              Row(
                                spacing: 8,
                                children: [
                                  for (final a in _all.skip(row).take(4))
                                    Expanded(
                                      child: _Face(
                                        a.who,
                                        picked: _picked.contains(a.who),
                                        cleared: _cleared.contains(a.who) || _done && !a.isGuilty,
                                        onTap: () => _pick(a.who),
                                      ),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ).animate(delay: 400.ms).fadeIn(),
                      const SizedBox(height: 8),
                      HarbouqRow(mood: _mood, line: _line, size: 88),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                BigButton(
                  label: _picked.length < _many ? 'اختر اثنين' : 'هذول هم!',
                  icon: _picked.length < _many ? null : Icons.gavel_rounded,
                  color: const Color(0xFFE0452F),
                  shine: _picked.length == _many && !_done,
                  onPressed: _picked.length == _many && !_done ? _accuse : null,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// What the chapters before told about him, on one sheet.
class _Evidence extends StatelessWidget {
  const _Evidence(this.road, this.chapter);
  final Road road;
  final Chapter chapter;

  @override
  Widget build(BuildContext context) => Slab(
    look: SlabLook.paper,
    radius: 20,
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
    child: Column(
      spacing: 5,
      children: [
        for (final c in road.chapters.takeWhile((c) => c.id != chapter.id))
          Row(
            spacing: 9,
            children: [
              Medal.text('${c.number}', size: 26, look: SlabLook.gold, core: SlabLook.violet),
              Expanded(
                child: Text(c.fact, style: AppText.body.copyWith(fontSize: 15.5, height: 1.3, color: AppColors.ink)),
              ),
            ],
          ),
      ],
    ),
  );
}

class _Face extends StatelessWidget {
  const _Face(this.who, {required this.picked, required this.cleared, required this.onTap});
  final Suspect who;
  final bool picked, cleared;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => PressScale(
      onTap: onTap,
      child: Semantics(
        button: true,
        selected: picked,
        label: who.name,
        excludeSemantics: true,
        child: AnimatedScale(
          scale: picked ? 1.06 : 1,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutBack,
          child: Slab(
            look: picked ? SlabLook.gold : SlabLook.night,
            rim: picked ? Colors.white : null,
            radius: 15,
            depth: 4,
            padding: const EdgeInsets.fromLTRB(5, 5, 5, 1),
            child: Column(
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    SuspectPhoto(suspect: who, size: box.maxWidth - 22, dim: cleared),
                    if (cleared) const InkStamp('بريء', size: 19),
                  ],
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(who.name, style: AppText.big.copyWith(fontSize: 16.5, height: 1.4, color: picked ? AppColors.ink : AppColors.cream)),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
