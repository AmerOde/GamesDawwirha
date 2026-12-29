import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../core/sfx.dart';
import '../core/theme.dart';
import '../features/host/salloum.dart';
import '../widgets/art_image.dart';
import '../widgets/big_button.dart';
import '../widgets/countdown_ring.dart';
import '../widgets/game_icon.dart';
import '../widgets/juice.dart';
import '../widgets/medal.dart';
import '../widgets/player_avatar.dart';
import '../widgets/show_card.dart';
import '../widgets/slab.dart';
import '../widgets/step_coins.dart';
import 'room_faces.dart';
import 'room_state.dart';

/// What the views of a question need from the room, whatever it asks.
@immutable
class Asking {
  const Asking({required this.s, required this.done, required this.onTimeUp});
  final RoomState s;

  /// This phone has answered.
  final bool done;
  final VoidCallback onTimeUp;

  Widget clock([double size = AskedCard.clock]) => RoomClock(key: ValueKey(s.stepKey), s: s, size: size, onEnd: onTimeUp);

  /// Which one of the round it is.
  Widget get steps => s.steps > 1 ? StepCoins(count: s.steps, index: s.step, gap: s.steps > 6 ? 5 : 10) : const SizedBox.shrink();
  Widget get status => RoomStatus(s: s, done: done);
}

/// What everybody has to answer, on a card with the clock on its upper edge.
class AskedCard extends StatelessWidget {
  const AskedCard({
    super.key,
    required this.color,
    required this.label,
    this.art,
    required this.time,
    this.high,
    this.padding = const EdgeInsets.fromLTRB(14, 22, 14, 10),
    required this.child,
  });
  final Color color;
  final String label;
  final String? art;

  /// The clock, [clock] across.
  final Widget time;

  /// How high the card is. Without that it is as high as what is on it.
  final double? high;
  final EdgeInsetsGeometry padding;
  final Widget child;

  static const clock = 86.0, _over = 37.0;

  @override
  Widget build(BuildContext context) {
    final card = TopicCard(
      color: color,
      label: label,
      art: art,
      clock: clock + 4,
      padding: high == null ? padding : const EdgeInsets.fromLTRB(14, 8, 14, 6),
      fit: high == null ? CardFit.hug : CardFit.fill,
      child: child,
    );
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: _over),
          child: high == null ? card : SizedBox(height: high, child: card),
        ),
        time,
      ],
    );
  }
}

/// The top bar's sign for the room: its code.
class RoomKey extends StatelessWidget {
  const RoomKey(this.code, {super.key});
  final String code;

  @override
  Widget build(BuildContext context) => InfoChip(
    text: code,
    picture: SizedBox.square(
      dimension: InfoChip.pictureSize,
      child: const ArtImage(GameArt.key, height: InfoChip.pictureSize),
    ),
  );
}

/// A line on top about what everyone is waiting for.
class RoomNotice extends StatelessWidget {
  const RoomNotice(this.icon, this.text, {super.key});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: SizedBox(
      width: double.infinity,
      child: Slab(
        look: SlabLook.gold,
        radius: 17,
        depth: 4,
        padding: const EdgeInsets.fromLTRB(14, 5, 14, 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: [
            Icon(icon, size: 21, color: AppColors.ink),
            Flexible(
              child: Text(
                text,
                style: AppText.button.copyWith(fontSize: 16.5, height: 1.35, color: AppColors.ink),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Seconds left. Counted on this phone, and set by the host's clock whenever
/// the two drift apart: after a lost connection, or coming in mid-question.
class RoomClock extends StatefulWidget {
  const RoomClock({super.key, required this.s, required this.size, required this.onEnd});
  final RoomState s;
  final double size;
  final VoidCallback onEnd;

  @override
  State<RoomClock> createState() => _RoomClockState();
}

class _RoomClockState extends State<RoomClock> {
  /// What was left at [_since]; the clock stands still while that is null.
  late Duration _rest;
  DateTime? _since;
  late int _shown;
  Timer? _t;

  Duration get _left {
    final since = _since;
    final left = since == null ? _rest : _rest - clock.now().difference(since);
    return left.isNegative ? Duration.zero : left;
  }

  void _set(Duration left) {
    _rest = left;
    _since = widget.s.hostAway ? null : clock.now();
    _shown = (left.inMilliseconds / 1000).round();
  }

  static Duration? _hosts(RoomState s) => s.left == null ? null : Duration(milliseconds: s.left!);

  @override
  void initState() {
    super.initState();
    _set(_hosts(widget.s) ?? Duration(seconds: widget.s.seconds));
    _t = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void didUpdateWidget(RoomClock old) {
    super.didUpdateWidget(old);
    if (widget.s.version == old.s.version) return;
    final mine = _left, hosts = _hosts(widget.s) ?? mine;
    // A second or so is only the news travelling.
    _set((hosts - mine).inMilliseconds.abs() > 1500 ? hosts : mine);
  }

  void _tick() {
    final now = (_left.inMilliseconds / 1000).round();
    if (now == _shown) return;
    setState(() => _shown = now);
    if (now == 0) widget.onEnd();
    if (now <= 5 && now > 0) Sfx.instance.play(Sound.tickUrgent);
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.s.seconds, urgent = _shown <= 5;
    // The light goes on in small jumps, as the hand of a clock does: nothing
    // on this screen has to be drawn in between.
    return TweenAnimationBuilder<double>(
      tween: Tween(end: all <= 0 ? 0 : (_shown / all).clamp(0, 1)),
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      builder: (_, left, _) {
        final face = ClockFace(left: left, seconds: _shown, size: widget.size, urgent: urgent);
        return !urgent || _shown == 0 ? face : face.animate(key: ValueKey(_shown)).scaleXY(begin: 1.17, end: 1, duration: 340.ms, curve: Curves.easeOutCubic);
      },
    );
  }
}

/// Who has answered so far, and that this phone waits for the others.
class RoomStatus extends StatelessWidget {
  const RoomStatus({super.key, required this.s, required this.done});
  final RoomState s;
  final bool done;

  static const _face = 32.0;

  @override
  Widget build(BuildContext context) {
    final of = s.players.where((p) => s.answered.contains(p.id) || !s.away.contains(p.id)).length;
    return Slab(
      look: SlabLook.night,
      radius: 21,
      depth: 4,
      rim: done ? AppColors.turquoise : null,
      padding: const EdgeInsetsDirectional.fromSTEB(14, 4, 9, 4),
      child: SizedBox(
        height: _face + 5,
        child: Row(
          spacing: 10,
          children: [
            Text(
              done ? 'تم! ننتظر الباقين (${s.answered.length}/$of)' : 'جاوبوا ${s.answered.length} من $of',
              style: AppText.small.copyWith(fontSize: 15.5, height: 1.3, color: AppColors.cream),
            ),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerEnd,
                child: Row(
                  spacing: 5,
                  children: [for (final p in s.players) _Answered(p, there: s.answered.contains(p.id), away: s.away.contains(p.id))],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Somebody's face: in the light, with a check, as soon as they have answered.
class _Answered extends StatelessWidget {
  const _Answered(this.player, {required this.there, required this.away});
  final RoomPlayer player;
  final bool there, away;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: RoomStatus._face + 2,
    height: RoomStatus._face + 5,
    child: Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        AnimatedOpacity(
          opacity: there ? 1 : .36,
          duration: const Duration(milliseconds: 200),
          child: RoomAvatar(player, size: RoomStatus._face, away: away),
        ),
        if (there)
          PositionedDirectional(
            bottom: 0,
            start: -3,
            child: Medal.icon(
              Icons.check_rounded,
              size: 17,
              look: SlabLook.right,
            ).animate().scale(begin: const Offset(0, 0), curve: Curves.easeOutBack, duration: 320.ms),
          ),
      ],
    ),
  );
}

/// What goes on when the host says so: a button on their phone, and on the
/// others that everyone waits for them.
class HostGo extends StatelessWidget {
  const HostGo({super.key, required this.s, required this.isHost, required this.label, this.icon = Icons.arrow_forward_rounded, this.sign, this.onNext});
  final RoomState s;
  final bool isHost;
  final String label;
  final IconData icon;

  /// It ends something: a picture of what comes then, on gold.
  final String? sign;
  final VoidCallback? onNext;

  static const _high = 64.0;

  @override
  Widget build(BuildContext context) {
    if (isHost) {
      return BigButton(
        label: label,
        icon: sign == null ? icon : null,
        sign: sign,
        height: _high,
        color: sign == null ? AppColors.orange : AppColors.gold,
        textColor: sign == null ? Colors.white : AppColors.ink,
        onPressed: onNext,
      );
    }
    final host = s.player(s.hostId);
    return Slab(
      look: SlabLook.night,
      radius: 24,
      child: SizedBox(
        height: _high - 5,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 10,
          children: [
            const SizedBox(width: 2),
            if (host != null) RoomAvatar(host, size: 42),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('ننتظر ${host?.name ?? 'صاحب الغرفة'} يكمّل', style: AppText.body.copyWith(fontSize: 19)),
              ),
            ),
            const Waiting(size: 9),
            const SizedBox(width: 2),
          ],
        ),
      ),
    );
  }
}

/// Three small coins that jump one after the other: something is on its way.
class Waiting extends StatelessWidget {
  const Waiting({super.key, this.size = 18});
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: size * .5,
    children: [
      for (var i = 0; i < 3; i++)
        Medal(size: size).restless(
          back: false,
          (a) => a
              .moveY(begin: 0, end: -size * .62, delay: (130 * i).ms, duration: 230.ms, curve: Curves.easeOut)
              .then()
              .moveY(begin: 0, end: size * .62, duration: 230.ms, curve: Curves.easeIn)
              .then(delay: (620 - 130 * i).ms),
        ),
    ],
  );
}

/// Not in the game (yet, or any more): why, and the way back.
class RoomOutside extends StatelessWidget {
  const RoomOutside({super.key, required this.mood, required this.line, required this.onBack, this.waiting = false});
  final HostMood mood;
  final String line;
  final VoidCallback onBack;
  final bool waiting;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: Align(
          alignment: const Alignment(0, -.25),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Salloum(mood: mood, size: 200),
              const SizedBox(height: 4),
              Flexible(child: SpeechBubble(text: line, fromAbove: true, maxWidth: 320)),
              if (waiting) ...[const SizedBox(height: 34), const Waiting()],
            ],
          ),
        ),
      ),
      BigButton(label: 'ارجع', icon: Icons.home_rounded, color: const Color(0xFF6A3FC4), onPressed: onBack),
      const SizedBox(height: 14),
    ],
  );
}
