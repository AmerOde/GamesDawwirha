import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../content/packs.dart';
import '../../content/question_bank.dart';
import '../../content/seen_store.dart';
import '../../core/nav.dart';
import '../../core/numbers.dart';
import '../../core/remote.dart';
import '../../core/remote_control.dart';
import '../../core/sfx.dart';
import '../../core/telemetry.dart';
import '../../core/theme.dart';
import '../../core/times.dart';
import '../../game/game_controller.dart';
import '../../game/models.dart';
import '../../game/setup_providers.dart';
import '../../widgets/big_button.dart';
import '../../widgets/content_pictures.dart';
import '../../widgets/cover_picture.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/art_image.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/medal.dart';
import '../../widgets/night_background.dart';
import '../../widgets/player_avatar.dart';
import '../../widgets/wheel_wipe.dart';
import '../game/game_screen.dart';
import '../host/host_lines.dart';
import '../host/salloum.dart';
import '../rounds/registry.dart';
import '../rounds/round_widgets.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/scroll_shade.dart';
import '../../widgets/setting_rows.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../../widgets/woven_title.dart';
import 'round_tiles.dart';

/// "إعداد السهرة": solo or teams, length, which rounds, the wheel, pack.
class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key});

  /// What it opens with, for the screen before it: see [NightBackground.ahead].
  static List<ImageProvider> pictures(BuildContext context) => [
    smallArtOf(HostMood.happy.asset),
    for (final face in const [2, 4, 0]) PlayerAvatar.picture(context, playerAvatars[face], _face),
    for (final type in RoundType.values) smallArtOf(type.spec.cover),
    smallArtOf(GameArt.duelCover),
  ];

  /// How big the faces are that stand for the two kinds of a night.
  static const _face = 50.0;

  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  late String _line = switch (ref.read(rosterProvider).length) {
    1 => 'لحالك الليلة؟ جهّزتلك الفقرات اللي تنلعب فردي 😎',
    2 => 'اثنين بس؟ جهّزتلكم الفقرات اللي تمشي على اثنين ⚔️',
    _ => HostLines.pick(HostLines.setup),
  };
  bool _starting = false;

  /// The questions come while the group still picks, so the night begins at
  /// once. Not before the screen has come on.
  late final Timer _early;

  @override
  void initState() {
    super.initState();
    _early = Timer(const Duration(milliseconds: 600), () => ref.read(questionBankProvider));
  }

  @override
  void dispose() {
    _early.cancel();
    super.dispose();
  }

  void _say(String line) => setState(() => _line = line);

  /// What the first turns show: سلّوم, and whose turn it is.
  List<ImageProvider> _next(BuildContext context) => [
    for (final mood in const [HostMood.announcing, HostMood.pointing]) smallArtOf(mood.asset),
    for (final p in ref.read(rosterProvider))
      if (p.avatar case final avatar?) ...[PortraitMedal.picture(context, avatar, PersonNext.atTurn), PlayerAvatar.picture(context, avatar, 38)],
    for (final mood in const [HostMood.celebrating, HostMood.sad, HostMood.facepalm, HostMood.shocked, HostMood.thinking]) smallArtOf(mood.asset),
  ];

  /// What is between two things in a row.
  static const _between = 9.0;

  /// An iPhone follows five fingers at once; an iPad and Android phones ten.
  int? get _touches => defaultTargetPlatform == TargetPlatform.iOS && MediaQuery.sizeOf(context).shortestSide < 600 ? 5 : null;

  /// [s] with only what this group can play on this phone now.
  GameSettings _fit(GameSettings s) => s.fitTo(ref.read(rosterProvider).length, touches: _touches, remote: ref.read(remoteProvider));

  Future<void> _start() async {
    if (_starting) return;
    setState(() => _starting = true);
    final picked = _fit(ref.read(settingsProvider));
    // Questions that did not load early are asked for again. Without the packs
    // the group has not seen what there is: that is said below.
    if (ref.read(questionBankProvider).hasError && !ref.read(packCardsProvider).hasError) ref.invalidate(questionBankProvider);
    try {
      final packs = await ref.read(packsProvider.future);
      final settings = picked.copyWith(pack: packToPlay(packs, picked.pack).id);
      final bank = await ref.read(questionBankProvider.future);
      final seen = await ref.read(seenStoreProvider.future);
      ref.read(gameProvider.notifier).start(roster: ref.read(rosterProvider), settings: settings, teams: ref.read(teamsProvider), bank: bank, seen: seen);
      // The wheel opens on the first poster, as on every one after it.
      if (mounted) WheelWipe.over(context, () => mounted ? swapScreen(context, const GameScreen()) : null);
    } catch (e, st) {
      Telemetry.error(e, st, where: 'party start');
      ref
        ..invalidate(packCardsProvider)
        ..invalidate(questionBankProvider);
      if (mounted) _say('ما قدرت أجهّز الأسئلة 😕 جرّبوا مرة ثانية');
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  void _pickPack(ContentPack p) {
    if (p.on) {
      ref.read(settingsProvider.notifier).update((x) => x.copyWith(pack: p.id));
      return _say(p.line);
    }
    Sfx.instance.play(Sound.wrong);
    final name = 'باقة ${p.name} ${p.emoji}';
    _say(
      p.needsUpdate
          ? '$name تحتاج نسخة أحدث من اللعبة… حدّثوها وتلقونها 😉'
          : p.opensAt == null
          ? '$name جاية قريب… اصبروا علينا 😉'
          : '$name تفتح ${whenIs(p.opensAt!.toLocal(), clock.now())}… اصبروا علينا 😉',
    );
  }

  @override
  Widget build(BuildContext context) {
    final roster = ref.watch(rosterProvider);
    final n = roster.length;
    final remote = ref.watch(remoteProvider);
    // What this group can play; the stored settings keep the rest for later.
    final s = _fit(ref.watch(settingsProvider));
    final ok = GameSettings.roundsFor(n, touches: _touches, remote: remote);
    final group = n >= PartyNumbers.groupMinPlayers;
    final settings = ref.read(settingsProvider.notifier);
    final teams = ref.watch(teamsProvider);
    final teamsValid = s.mode == GameMode.solo || Team.values.every((t) => roster.any((p) => teams[p.id] == t));
    final packs = ref.watch(packsProvider).value ?? const <ContentPack>[];

    return Scaffold(
      body: NightBackground(
        scene: GameScene.courtyard,
        veil: SceneVeil.strong,
        ahead: _next,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Row(
                  spacing: 8,
                  children: [
                    GameIconButton.back(context),
                    const Expanded(
                      child: Align(alignment: AlignmentDirectional.centerStart, child: ShowTitle('إعداد السهرة', size: 40)),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                // A fixed height, so a longer line doesn't push the list (and the
                // button under the finger) down: it shrinks to fit.
                child: SizedBox(
                  height: 100,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: HostRow(mood: HostMood.happy, line: _line, size: 80),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: ScrollShade(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                    children: [
                      if (group) ...[
                        const _SectionTitle('نوع السهرة'),
                        Row(
                          spacing: _between,
                          children: [
                            Expanded(
                              child: _Choice(
                                picture: PlayerAvatar(emoji: '', avatar: playerAvatars[2], color: AppColors.gold, size: SetupScreen._face),
                                label: 'كل واحد لحاله',
                                selected: s.mode == GameMode.solo,
                                onTap: () => settings.update((x) => x.copyWith(mode: GameMode.solo)),
                              ),
                            ),
                            Expanded(
                              child: _Choice(
                                picture: SizedBox(
                                  width: 86,
                                  height: SetupScreen._face,
                                  child: Stack(
                                    children: [
                                      Positioned(
                                        left: 0,
                                        child: PlayerAvatar(emoji: '', avatar: playerAvatars[4], color: Team.tea.color, size: SetupScreen._face),
                                      ),
                                      Positioned(
                                        right: 0,
                                        child: PlayerAvatar(emoji: '', avatar: playerAvatars[0], color: Team.coffee.color, size: SetupScreen._face),
                                      ),
                                    ],
                                  ),
                                ),
                                label: 'فريقين',
                                selected: s.mode == GameMode.teams,
                                onTap: () {
                                  settings.update((x) => x.copyWith(mode: GameMode.teams));
                                  _say(HostLines.pick(HostLines.teams));
                                },
                              ),
                            ),
                          ],
                        ),
                        if (s.mode == GameMode.teams) ...[
                          const SizedBox(height: 12),
                          _TeamsEditor(roster: roster, teams: teams).animate().fadeIn().slideY(begin: -.1),
                        ],
                        const SizedBox(height: 18),
                      ],
                      const _SectionTitle('طول السهرة'),
                      Row(
                        spacing: _between,
                        children: [
                          for (final l in GameLength.values)
                            Expanded(
                              child: _Choice(
                                label: l.label,
                                sub: '${remote[l.rounds]} جولات',
                                selected: s.length == l,
                                onTap: () => settings.update((x) => x.copyWith(length: l)),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      const _SectionTitle('الفقرات'),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text('(${s.rounds.length} من ${ok.length})', style: AppText.button.copyWith(fontSize: 17, color: AppColors.cream)),
                            ),
                            _MiniToggle(
                              label: 'الكل',
                              icon: Icons.done_all_rounded,
                              active: s.rounds.length == ok.length,
                              onTap: () {
                                settings.update((x) => x.pick(ok, offered: ok));
                                _say('كل الفقرات! هذي السهرة الكاملة 🔥');
                              },
                            ),
                            const SizedBox(width: 8),
                            _MiniToggle(
                              label: 'إلغاء',
                              icon: Icons.remove_done_rounded,
                              active: s.rounds.length == 1,
                              onTap: () {
                                // At least one round must stay, so the first one does.
                                settings.update((x) => x.pick({ok.first}, offered: ok));
                                _say('خلّيت لكم فقرة وحدة… اختاروا اللي تبونه 👇');
                              },
                            ),
                          ],
                        ),
                      ),
                      RoundTiles(
                        types: ok,
                        selected: s.rounds,
                        onTap: (t) {
                          if (s.rounds.length == 1 && s.rounds.contains(t)) {
                            Sfx.instance.play(Sound.wrong);
                            _say('لازم فقرة وحدة على الأقل… وإلا وش نلعب؟ 😅');
                            return;
                          }
                          settings.update((x) => x.pick(_fit(x).toggleRound(t).rounds, offered: ok));
                          final picked = _fit(ref.read(settingsProvider)).rounds.length;
                          _say(
                            picked == 1
                                ? 'فقرة وحدة بس؟ تمام… بس لا تملّون 😏'
                                : picked == ok.length
                                ? 'كل الفقرات! هذي السهرة الكاملة 🔥'
                                : 'اختيار موفّق 👌',
                          );
                        },
                      ),
                      if (_touches case final t? when n > t && remote.isOn(RoundType.fingers))
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            '${RoundType.fingers.emoji} «${RoundType.fingers.label}» على الآيفون لين $t لاعبين',
                            style: AppText.small,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      const SizedBox(height: 12),
                      if (n >= RoundType.wheel.minPlayers && remote.isOn(RoundType.wheel))
                        SwitchRow(
                          picture: const CoverPicture(GameArt.wheelCover, emoji: '🎡', art: GameArt.wheel),
                          title: 'عجلة الحكم',
                          sub: 'أقل واحد نقاط يلفّ كل جولتين',
                          value: s.wheel,
                          onChanged: (v) {
                            settings.update((x) => x.copyWith(wheel: v));
                            _say(v ? 'العجلة رجعت… الله يستر 😈' : 'بلا عجلة؟ ارتحتوا منها هالمرة 😅');
                          },
                        ),
                      if (group && remote.isOn(Part.duels)) ...[
                        const SizedBox(height: 10),
                        SwitchRow(
                          picture: const CoverPicture(GameArt.duelCover, emoji: '⚔️', art: GameArt.duel),
                          title: 'الثأر',
                          sub: 'أقرب اثنين بالنقاط يتواجهون بسؤال',
                          value: s.duels,
                          onChanged: (v) {
                            settings.update((x) => x.copyWith(duels: v));
                            _say(v ? 'الثأر شغّال… اللي متقاربين يجهّزون نفسهم ⚔️' : 'بلا ثأر؟ سلام ومحبة 🤝');
                          },
                        ),
                      ],
                      if (group && remote.isOn(Part.bets)) ...[
                        const SizedBox(height: 10),
                        SwitchRow(
                          // It has no big picture yet.
                          picture: const CoverPicture(null, emoji: '💰', art: GameArt.bet),
                          title: 'رهان الجولة الأخيرة',
                          sub: 'كل واحد يراهن سرّاً على الفايز بآخر جولة',
                          value: s.bets,
                          onChanged: (v) {
                            settings.update((x) => x.copyWith(bets: v));
                            _say(v ? 'الرهان رجع… اللي ورا عنده أمل 💰' : 'بلا رهان؟ النتيجة على حالها 😌');
                          },
                        ),
                      ],
                      const SizedBox(height: 18),
                      const _SectionTitle('الباقة'),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 9,
                        runSpacing: 9,
                        children: [
                          for (final p in packs)
                            if (p.shown)
                              PackChip(pack: p, selected: p == packToPlay(packs, s.pack), featured: p.id == remote.featuredPack, onTap: () => _pickPack(p)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                child: BigButton(
                  label: _starting ? 'لحظة…' : 'يلا نبدأ',
                  shine: !_starting,
                  icon: Icons.local_fire_department_rounded,
                  onPressed: teamsValid && !_starting ? _start : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small button for all the rounds at once. Its light is off when that is
/// how it stands already.
class _MiniToggle extends StatelessWidget {
  const _MiniToggle({required this.label, required this.icon, required this.active, required this.onTap});
  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final look = active ? SlabLook.off : SlabLook.violet;
    return PressSlab(
      look: look,
      radius: 14,
      depth: 4,
      onTap: active ? null : onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          Icon(icon, size: 18, color: active ? look.text : AppColors.gold),
          Text(label, style: AppText.button.copyWith(fontSize: 16, color: look.text)),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 9), child: WovenTitle(text, size: 27));
}

/// One of two or three to pick from. The one that is picked is lit.
class _Choice extends StatelessWidget {
  const _Choice({required this.label, required this.selected, required this.onTap, this.picture, this.sub});
  final String label;
  final Widget? picture;
  final String? sub;
  final bool selected;
  final VoidCallback onTap;

  static final _lit = SlabLook.of(AppColors.orange, text: Colors.white);

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: PressSlab(
      look: selected ? _lit : SlabLook.night,
      rim: selected ? AppColors.gold : null,
      radius: 20,
      quiet: selected,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 8),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: [
            if (picture case final picture?) ...[picture, const SizedBox(height: 4)],
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, style: AppText.big.copyWith(fontSize: 21, height: 1.3, color: selected ? Colors.white : AppColors.cream)),
            ),
            if (sub case final sub?) Text(sub, style: AppText.small.copyWith(fontSize: 14.5, height: 1.25, color: selected ? Colors.white : AppColors.sand)),
          ],
        ),
      ),
    ),
  );
}

/// Who is in which team: a tap sends someone over to the other.
class _TeamsEditor extends ConsumerWidget {
  const _TeamsEditor({required this.roster, required this.teams});
  final List<Player> roster;
  final Map<int, Team> teams;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    spacing: 10,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 9,
        children: [
          for (final t in Team.values)
            Expanded(
              child: Stack(
                alignment: Alignment.topCenter,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 15),
                    child: Slab(
                      look: SlabLook.night,
                      rim: t.color,
                      radius: 22,
                      gloss: false,
                      padding: const EdgeInsets.fromLTRB(7, 26, 7, 7),
                      child: Column(
                        spacing: 6,
                        children: [
                          for (final p in roster.where((p) => teams[p.id] == t))
                            _TeamMember(key: ValueKey(p.id), player: p, onTap: () => ref.read(teamsProvider.notifier).toggle(p)),
                        ],
                      ),
                    ),
                  ),
                  Slab(
                    look: SlabLook.of(t.color, text: AppColors.ink),
                    radius: 15,
                    depth: 4,
                    padding: const EdgeInsets.symmetric(horizontal: 13),
                    child: Text('${t.emoji} ${t.label}', style: AppText.button.copyWith(fontSize: 17, height: 1.6, color: AppColors.ink)),
                  ),
                ],
              ),
            ),
        ],
      ),
      PressSlab(
        look: SlabLook.gold,
        radius: 17,
        depth: 5,
        quiet: true,
        onTap: () {
          Sfx.instance.play(Sound.whoosh);
          ref.read(teamsProvider.notifier).shuffle();
        },
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 7,
          children: [
            const Icon(Icons.shuffle_rounded, color: AppColors.ink, size: 22),
            Text('خلط الفرق', style: AppText.button.copyWith(fontSize: 17.5, color: AppColors.ink)),
          ],
        ),
      ),
    ],
  );
}

class _TeamMember extends StatelessWidget {
  const _TeamMember({super.key, required this.player, required this.onTap});
  final Player player;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PressSlab(
    radius: 17,
    depth: 4,
    onTap: onTap,
    padding: const EdgeInsetsDirectional.fromSTEB(3, 2, 8, 2),
    child: Row(
      spacing: 7,
      children: [
        PlayerAvatar(emoji: player.emoji, avatar: player.avatar, color: player.color, size: 36),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(player.name, style: AppText.big.copyWith(fontSize: 18, height: 1.3)),
          ),
        ),
        const Icon(Icons.swap_horiz_rounded, size: 20, color: AppColors.gold),
      ],
    ),
  );
}

/// A pack of questions: its sign on a coin, and its name.
class PackChip extends StatelessWidget {
  const PackChip({super.key, required this.pack, required this.selected, required this.featured, required this.onTap});
  final ContentPack pack;
  final bool selected;

  /// The one to look at now: it gets a star and a gold rim.
  final bool featured;
  final VoidCallback onTap;

  static const _coin = 40.0;

  @override
  Widget build(BuildContext context) {
    final look = !pack.on
        ? SlabLook.off
        : selected
        ? SlabLook.right
        : SlabLook.violet;
    return Semantics(
      button: true,
      selected: selected,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          PressSlab(
            look: look,
            rim: featured ? AppColors.gold : null,
            radius: 19,
            depth: 5,
            // What says that it is closed has a sound of its own.
            quiet: !pack.on,
            onTap: onTap,
            padding: const EdgeInsetsDirectional.fromSTEB(5, 3, 13, 3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 7,
              children: [
                Medal(
                  size: _coin,
                  look: pack.on ? SlabLook.gold : SlabLook.off,
                  core: SlabLook.night,
                  child: pack.art == null
                      ? Text(pack.emoji, textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 18, height: 1.2))
                      : ContentPictures(
                          child: GameIcon(emoji: pack.emoji, asset: pack.art, size: 23, light: pack.on ? 1 : .5),
                        ),
                ),
                Text(pack.name, style: AppText.big.copyWith(fontSize: 19, height: 1.3, color: look.text)),
                if (!pack.on) Icon(Icons.lock_rounded, size: 18, color: look.text),
              ],
            ),
          ),
          if (featured) PositionedDirectional(top: -10, start: -6, child: IgnorePointer(child: ArtImage(GameArt.star, width: 26, height: 26))),
        ],
      ),
    );
  }
}
