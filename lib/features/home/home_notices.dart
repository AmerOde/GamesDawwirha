import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../content/packs.dart';
import '../../content/release/content_control.dart';
import '../../core/nav.dart';
import '../../core/remote.dart';
import '../../core/remote_control.dart';
import '../../core/telemetry.dart';
import '../../core/theme.dart';
import '../../core/times.dart';
import '../../game/setup_providers.dart';
import '../../harbouq/screens/world_screen.dart';
import '../../widgets/big_button.dart';
import '../../widgets/gold_panel.dart';
import '../../widgets/medal.dart';
import '../../widgets/player_avatar.dart';
import '../../widgets/slab.dart';
import '../players/players_screen.dart';

/// Something special is on: Ramadan, a final, a weekend of double XP. It leads
/// to a سهرة with its pack, or to عالم حربوق when it is only about XP.
class EventCard extends ConsumerWidget {
  const EventCard(this.event, {super.key});
  final RemoteEvent event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final packs = ref.watch(packsProvider).value ?? const <ContentPack>[];
    final world = event.xpTimes > 1 && ref.watch(remoteProvider).isOn(Part.harbouq);
    void open() {
      Telemetry.event('event_open', {'pack': event.pack ?? 'none', 'xp': event.xpTimes});
      final id = event.pack;
      if (id == null) {
        pushScreen(context, const HarbouqWorldScreen());
        return;
      }
      if (packs.any((p) => p.on && p.id == id)) ref.read(settingsProvider.notifier).update((s) => s.copyWith(pack: id));
      pushScreen(context, const PlayersScreen());
    }

    final leads = event.pack != null || world;
    return PressSlab(
      look: SlabLook.of(const Color(0xFFB02F7C), text: Colors.white),
      rim: AppColors.gold,
      radius: 22,
      onTap: leads ? open : null,
      padding: const EdgeInsetsDirectional.fromSTEB(8, 7, 9, 7),
      child: Row(
        spacing: 10,
        children: [
          Medal(
            size: 58,
            core: SlabLook.night,
            child: Text(event.emoji, textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 27, height: 1.2)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Row(
                  spacing: 6,
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(event.title, style: AppText.big.copyWith(fontSize: 22, height: 1.2, color: const Color(0xFFFFDC7A))),
                      ),
                    ),
                    if (event.xpTimes > 1)
                      Slab(
                        look: SlabLook.gold,
                        radius: 12,
                        depth: 3,
                        padding: const EdgeInsets.symmetric(horizontal: 9),
                        child: Text('\u2066XP ×${event.xpTimes}\u2069', style: AppText.big.copyWith(fontSize: 15.5, height: 1.3, color: AppColors.ink)),
                      ),
                  ],
                ),
                Text(event.line, style: AppText.small.copyWith(fontSize: 14, height: 1.25, color: const Color(0xFFFFEFF8))),
              ],
            ),
          ),
          if (leads)
            const Icon(
              Icons.arrow_forward_ios_rounded,
              color: Color(0xFFFFDC7A),
              size: 19,
            ).animate(onPlay: (c) => c.repeat(reverse: true)).moveX(begin: 0, end: -5, duration: 600.ms),
        ],
      ),
    );
  }
}

/// In place of the buttons while the game is closed. It opens by itself.
class ClosedNotice extends StatelessWidget {
  const ClosedNotice(this.closed, {super.key});
  final Maintenance closed;

  @override
  Widget build(BuildContext context) {
    return GoldPanel(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        children: [
          Text(
            'نرجع لكم ${whenIs(closed.to.toLocal(), clock.now())}',
            style: AppText.big.copyWith(color: AppColors.gold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            'خلّوا اللعبة عندكم، تفتح لحالها ✨',
            style: AppText.body.copyWith(color: AppColors.cream),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// Only in a browser tab that tries a release out: see [triedReleaseProvider].
class TryoutNotice extends ConsumerWidget {
  const TryoutNotice(this.number, {super.key});
  final int number;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playing = ref.watch(contentProvider).number == number, refused = ref.read(contentProvider.notifier).refused;
    return InfoChip(
      text: playing
          ? '🧪 تجربة المحتوى $number'
          : refused
          ? '🧪 المحتوى $number ما يشتغل هنا'
          : '🧪 نجيب المحتوى $number…',
      color: refused && !playing ? AppColors.coral : AppColors.turquoise,
    );
  }
}

/// In place of the buttons when this version is too old to go on.
class UpdateNotice extends StatelessWidget {
  const UpdateNotice(this.link, {super.key});

  /// Where to get it. Without one: the app's page on Google Play, and on an
  /// iPhone only the words.
  final Uri? link;

  Future<void> _open() async {
    try {
      final page = link ?? Uri.https('play.google.com', '/store/apps/details', {'id': (await PackageInfo.fromPlatform()).packageName});
      await launchUrl(page, mode: LaunchMode.externalApplication);
    } catch (e, st) {
      Telemetry.error(e, st, where: 'open store');
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = defaultTargetPlatform == TargetPlatform.iOS ? 'App Store' : 'Google Play';
    return Column(
      children: [
        if (link != null || defaultTargetPlatform == TargetPlatform.android) ...[
          BigButton(label: 'حدّث اللعبة', icon: Icons.system_update_rounded, shine: true, onPressed: _open),
          const SizedBox(height: 8),
        ],
        Text('أو افتح $store وابحث عن «دوّرها»', style: AppText.small, textAlign: TextAlign.center),
      ],
    );
  }
}
