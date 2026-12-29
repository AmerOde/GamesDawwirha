import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../core/numbers.dart';
import '../core/remote_control.dart';
import '../core/share.dart';
import '../core/theme.dart';
import '../features/host/salloum.dart';
import '../features/rounds/round_widgets.dart';
import '../widgets/big_button.dart';
import '../widgets/code_tiles.dart';
import '../widgets/cover_tile.dart';
import '../widgets/game_icon.dart';
import '../widgets/scroll_shade.dart';
import '../widgets/seat_card.dart';
import '../widgets/show_card.dart';
import '../widgets/slab.dart';
import '../widgets/woven_title.dart';
import 'room_faces.dart';
import 'room_state.dart';

/// Before a game: the code to send to the others, who is in, and what the host
/// wants to play.
class RoomLobby extends ConsumerStatefulWidget {
  const RoomLobby({super.key, required this.s, required this.isHost, required this.onStart, this.onBot});
  final RoomState s;
  final bool isHost;
  final ValueChanged<List<OnlineRound>> onStart;
  final VoidCallback? onBot;

  @override
  ConsumerState<RoomLobby> createState() => _RoomLobbyState();
}

class _RoomLobbyState extends ConsumerState<RoomLobby> {
  /// Last game's rounds, when this is not the first.
  late final _rounds = (widget.s.plan.isEmpty ? OnlineRound.values : widget.s.plan).toSet();

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final offered = OnlineRound.offered(ref.watch(remoteProvider));
    if (_rounds.intersection(offered.toSet()).isEmpty) _rounds.addAll(offered);
    final picked = offered.where(_rounds.contains).toList();
    final enough = s.players.length >= OnlineNumbers.minPlayers;
    return Column(
      children: [
        Expanded(
          child: ScrollShade(
            child: ListView(
              padding: const EdgeInsets.only(top: 18, bottom: 14),
              children: [
                _CodeCard(s.code),
                const SizedBox(height: 12),
                WovenTitle('اللاعبين (${s.players.length})', size: 27),
                const SizedBox(height: 4),
                _Seats(s: s, onBot: widget.onBot),
                if (widget.isHost) ...[
                  const SizedBox(height: 12),
                  const WovenTitle('الجولات', size: 27),
                  const SizedBox(height: 7),
                  _Rounds(
                    offered: offered,
                    picked: _rounds,
                    onTap: (r) => setState(() => _rounds.contains(r) ? (picked.length > 1 ? _rounds.remove(r) : null) : _rounds.add(r)),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (widget.isHost)
          BigButton(
            label: enough ? 'يلا نبدأ!' : 'ننتظر أصحابك يدخلون…',
            icon: enough ? Icons.play_arrow_rounded : null,
            shine: enough,
            onPressed: enough ? () => widget.onStart(picked) : null,
          )
        else
          HostRow(mood: HostMood.happy, line: 'دخلت! 🎉 ننتظر ${s.player(s.hostId)?.name ?? ''} يبدأ', size: 84),
        const SizedBox(height: 14),
      ],
    );
  }
}

/// The code, to be read out loud or sent.
class _CodeCard extends StatelessWidget {
  const _CodeCard(this.code);
  final String code;

  @override
  Widget build(BuildContext context) => TopicCard(
    color: const Color(0xFF3F63D8),
    label: 'كود الغرفة',
    art: GameArt.key,
    artHigh: 76,
    fit: CardFit.hug,
    padding: const EdgeInsets.fromLTRB(12, 14, 12, 9),
    child: Column(
      children: [
        LayoutBuilder(builder: (_, room) => CodeTiles(code, size: min(64, (room.maxWidth - 6) / 4.45))),
        const SizedBox(height: 13),
        PressSlab(
          look: SlabLook.right,
          radius: 18,
          onTap: () => shareOut(
            'room_invite',
            ShareParams(
              text: 'تعال العب معنا دوّرها 🎉\nافتح اللعبة ← العب عن بعد، واكتب الكود: $code\nونتكلم بمكالمة واتساب 📞',
              sharePositionOrigin: shareOrigin(context),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 9,
              children: [
                const Icon(Icons.ios_share_rounded, color: Colors.white, size: 24),
                Text('ابعت الكود لأصحابك', style: AppText.button.copyWith(fontSize: 20, color: Colors.white)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 9),
        Text(
          'وافتحوا مكالمة واتساب جماعية قبل لا تبدأون',
          style: AppText.small.copyWith(fontSize: 14.5, height: 1.3, color: const Color(0xFF6B4A33)),
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );
}

/// Whoever is in, two in a row, and the places of those who are still missing.
class _Seats extends StatelessWidget {
  const _Seats({required this.s, this.onBot});
  final RoomState s;

  /// Dev builds: a free place takes a bot.
  final VoidCallback? onBot;

  static const _least = 4;

  @override
  Widget build(BuildContext context) {
    final n = s.players.length, places = min(OnlineNumbers.maxPlayers, max(_least, onBot == null ? n + n % 2 : (n + 2) ~/ 2 * 2));
    return LayoutBuilder(
      builder: (_, room) => Wrap(
        spacing: 8,
        runSpacing: 5,
        children: [
          for (var i = 0; i < places; i++)
            SizedBox(
              key: ValueKey(i < n ? s.players[i].id : 'free $i'),
              width: (room.maxWidth - 8) / 2,
              height: SeatCard.high,
              child: i < n ? _seat(s.players[i]) : FreeSeat(onTap: onBot),
            ),
        ],
      ),
    );
  }

  Widget _seat(RoomPlayer p) => Stack(
    clipBehavior: Clip.none,
    fit: StackFit.expand,
    children: [
      SeatCard(
        name: p.name,
        color: p.tint,
        portrait: RoomAvatar(p, size: SeatCard.face, away: s.away.contains(p.id)),
      ),
      if (p.id == s.hostId)
        PositionedDirectional(
          top: -9,
          start: 30,
          child: IgnorePointer(
            child: Transform.rotate(
              angle: .22,
              child: const GameIcon(emoji: '👑', asset: GameArt.crown, size: 25),
            ),
          ),
        ),
    ],
  ).animate().fadeIn(duration: 160.ms).scale(begin: const Offset(.6, .6), curve: Curves.easeOutBack, duration: 340.ms);
}

/// The rounds of the evening by their pictures, three in a row.
class _Rounds extends StatelessWidget {
  const _Rounds({required this.offered, required this.picked, required this.onTap});
  final List<OnlineRound> offered;
  final Set<OnlineRound> picked;
  final ValueChanged<OnlineRound> onTap;

  static const _gap = 7.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, room) {
      final across = max(3, (room.maxWidth / 190).floor()), wide = (room.maxWidth - _gap * (across - 1)) / across;
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: _gap,
        runSpacing: _gap,
        children: [
          for (final r in offered)
            SizedBox(
              width: wide,
              height: wide / 1.5,
              child: CoverTile(label: r.label, cover: r.cover, art: r.art, emoji: r.emoji, on: picked.contains(r), onTap: () => onTap(r)),
            ),
        ],
      );
    },
  );
}
