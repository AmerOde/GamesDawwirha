import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../core/sfx.dart';
import '../core/theme.dart';
import '../features/host/salloum.dart';
import '../features/rounds/round_widgets.dart';
import '../game/titles.dart' show count;
import '../widgets/big_button.dart';
import '../widgets/category_look.dart';
import '../widgets/fit.dart';
import '../widgets/juice.dart';
import '../widgets/medal.dart';
import '../widgets/player_avatar.dart';
import '../widgets/show_title.dart';
import '../widgets/slab.dart';
import '../widgets/woven_title.dart';
import 'room_faces.dart';
import 'room_pieces.dart';
import 'room_state.dart';

/// مثّلها: one of them sees a word and acts it out on the call. The others see
/// whose turn it is.
class RoomAct extends StatelessWidget {
  const RoomAct({super.key, required this.asking, required this.me, required this.called, required this.onGot});
  final Asking asking;
  final String me;

  /// This word is done; the next one is on its way.
  final bool called;

  /// Who got it, or null for another word.
  final void Function(String? id) onGot;

  RoomState get _s => asking.s;

  @override
  Widget build(BuildContext context) {
    final actor = _s.player(_s.prompt!.actor!)!, guessed = _s.prompt!.guessed.length;
    return Column(
      children: [
        const SizedBox(height: 6),
        asking.steps,
        const SizedBox(height: 2),
        ...actor.id == me ? _acting(context) : _watching(context, actor),
        const SizedBox(height: 10),
        SizedBox(
          height: 40,
          child: guessed == 0
              ? null
              : _Guessed(guessed).animate(key: ValueKey(guessed)).scale(begin: const Offset(.6, .6), curve: Curves.easeOutBack, duration: 340.ms),
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  List<Widget> _acting(BuildContext context) {
    final p = _s.prompt!, look = CategoryLook.byLabel(p.label);
    final others = _s.players.where((x) => x.id != me).toList();
    return [
      AskedCard(
        color: look.color,
        label: CategoryLook.nameIn(p.label),
        art: look.art,
        time: asking.clock(),
        high: fitted(context, 186, 214),
        child: Column(
          children: [
            const SizedBox(height: 20),
            Text('مثّلها قدّام الكاميرا', style: AppText.small.copyWith(fontSize: 15, color: WovenTitle.ink)),
            Expanded(
              child: Center(
                child: FitText(p.word, style: AppText.logo.copyWith(fontSize: 58, height: 1.15, color: AppColors.ink)),
              ).animate(key: ValueKey(p.word)).flipH(duration: 350.ms),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      const WovenTitle('مين عرفها؟'),
      const SizedBox(height: 6),
      Expanded(
        child: PlayerGrid(
          players: [for (final (i, o) in others.indexed) asPlayer(o, i)],
          itemBuilder: (o, size) => PlayerPick(
            key: ValueKey('got-${others[o.id].id}'),
            player: o,
            size: size,
            dim: called,
            onTap: called
                ? null
                : () {
                    Sfx.instance
                      ..play(Sound.correct)
                      ..medium();
                    onGot(others[o.id].id);
                  },
          ),
        ),
      ),
      const SizedBox(height: 10),
      BigButton(
        label: 'صعبة! كلمة ثانية',
        icon: Icons.keyboard_double_arrow_left_rounded,
        color: const Color(0xFF6A3FC4),
        height: 56,
        onPressed: called
            ? null
            : () {
                Sfx.instance.play(Sound.flip);
                onGot(null);
              },
      ),
    ];
  }

  List<Widget> _watching(BuildContext context, RoomPlayer actor) => [
    asking.clock(),
    Expanded(
      child: Middle(
        children: [
          PortraitMedal(
            emoji: actor.emoji,
            avatar: actor.avatar,
            color: actor.tint,
            size: fitted(context, 150, 176),
          ).restless((a) => a.rotate(begin: -.012, end: .012, duration: 500.ms, curve: Curves.easeInOut)),
          const SizedBox(height: 14),
          ShowTitle('الدور على ${actor.name}!', size: 52, color: Color.lerp(actor.tint, Colors.white, .12)!, edge: SlabLook.deep(actor.tint, .6)),
        ],
      ),
    ),
    HostRow(mood: HostMood.happy, line: 'طالعوا الكاميرا وصيحوا الجواب بالمكالمة! 📞', size: fitted(context, 96, 108)),
  ];
}

/// How many words they have got in this turn.
class _Guessed extends StatelessWidget {
  const _Guessed(this.words);
  final int words;

  @override
  Widget build(BuildContext context) => Slab(
    look: SlabLook.right,
    radius: 19,
    depth: 4,
    padding: const EdgeInsetsDirectional.fromSTEB(6, 0, 15, 0),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Medal.icon(Icons.check_rounded, size: 25, look: SlabLook.gold),
        Text('عرفوا ${count(words, 'كلمة', 'كلمتين', 'كلمات')}', style: AppText.big.copyWith(fontSize: 18.5, height: 1.4, color: Colors.white)),
      ],
    ),
  );
}
