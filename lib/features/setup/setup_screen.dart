import 'dart:math';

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
import '../../widgets/game_icon.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/fade_edges.dart';
import '../../widgets/night_background.dart';
import '../../widgets/player_avatar.dart';
import '../game/game_screen.dart';
import '../host/host_lines.dart';
import '../host/salloum.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/setting_rows.dart';
import '../rounds/registry.dart';

/// "إعداد السهرة": solo or teams, length, which rounds, the wheel, pack.
class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key});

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

  void _say(String line) => setState(() => _line = line);

  /// An iPhone follows five fingers at once; an iPad and Android phones ten.
  int? get _touches => defaultTargetPlatform == TargetPlatform.iOS && MediaQuery.sizeOf(context).shortestSide < 600 ? 5 : null;

  /// [s] with only what this group can play on this phone now.
  GameSettings _fit(GameSettings s) => s.fitTo(ref.read(rosterProvider).length, touches: _touches, remote: ref.read(remoteProvider));

  Future<void> _start() async {
    if (_starting) return;
    setState(() => _starting = true);
    final picked = _fit(ref.read(settingsProvider));
    try {
      final packs = await ref.read(packsProvider.future);
      final settings = picked.copyWith(pack: packToPlay(packs, picked.pack).id);
      final bank = await ref.read(questionBankProvider.future);
      final seen = await ref.read(seenStoreProvider.future);
      ref.read(gameProvider.notifier).start(roster: ref.read(rosterProvider), settings: settings, teams: ref.read(teamsProvider), bank: bank, seen: seen);
      if (mounted) replaceScreen(context, const GameScreen());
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
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
                child: Row(
                  children: [
                    GameIconButton.back(context),
                    const SizedBox(width: 4),
                    const Text('إعداد السهرة', style: AppText.title),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Salloum(mood: HostMood.happy, size: 80),
                    const SizedBox(width: 6),
                    // A fixed height, so a longer line doesn't push the list
                    // (and the button under the finger) down: it shrinks to fit.
                    Expanded(
                      child: SizedBox(
                        height: 100,
                        child: LayoutBuilder(
                          builder: (context, box) => AnimatedSwitcher(
                            duration: const Duration(milliseconds: 250),
                            layoutBuilder: (current, previous) => Stack(alignment: Alignment.bottomCenter, children: [...previous, ?current]),
                            child: FittedBox(
                              key: ValueKey(_line),
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.bottomCenter,
                              child: ConstrainedBox(
                                constraints: BoxConstraints(maxWidth: box.maxWidth),
                                child: SpeechBubble(text: _line, maxWidth: 400),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                // The list fades out above the start button instead of being
                // cut under it.
                child: FadeEdges(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(22, 14, 22, 36),
                    children: [
                      if (group) ...[
                        const _SectionTitle('نوع السهرة'),
                        Row(
                          children: [
                            Expanded(
                              child: _ChoiceCard(
                                icon: _Face(playerAvatars[2], AppColors.gold),
                                label: 'كل واحد لحاله',
                                selected: s.mode == GameMode.solo,
                                onTap: () => settings.update((x) => x.copyWith(mode: GameMode.solo)),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _ChoiceCard(
                                icon: SizedBox(
                                  width: 74,
                                  height: 48,
                                  child: Stack(
                                    children: [
                                      Positioned(left: 0, child: _Face(playerAvatars[4], Team.tea.color)),
                                      Positioned(right: 0, child: _Face(playerAvatars[0], Team.coffee.color)),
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
                          const SizedBox(height: 14),
                          _TeamsEditor(roster: roster, teams: teams).animate().fadeIn().slideY(begin: -.1),
                        ],
                        const SizedBox(height: 22),
                      ],
                      const _SectionTitle('طول السهرة'),
                      Row(
                        children: [
                          for (final (i, l) in GameLength.values.indexed) ...[
                            if (i > 0) const SizedBox(width: 10),
                            Expanded(
                              child: _ChoiceCard(
                                label: l.label,
                                sub: '${remote[l.rounds]} جولات',
                                selected: s.length == l,
                                onTap: () => settings.update((x) => x.copyWith(length: l)),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 22),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: AlignmentDirectional.centerStart,
                                child: Row(
                                  children: [
                                    Text('الفقرات', style: AppText.big.copyWith(fontSize: 24, color: AppColors.sand)),
                                    const SizedBox(width: 8),
                                    Text('(${s.rounds.length} من ${ok.length})', style: AppText.small.copyWith(color: AppColors.turquoise)),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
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
                      _RoundPicker(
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
                          emoji: '🎡',
                          art: GameArt.wheel,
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
                          emoji: '⚔️',
                          art: GameArt.duel,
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
                          emoji: '💰',
                          art: GameArt.bet,
                          title: 'رهان الجولة الأخيرة',
                          sub: 'كل واحد يراهن سرّاً على الفايز بآخر جولة',
                          value: s.bets,
                          onChanged: (v) {
                            settings.update((x) => x.copyWith(bets: v));
                            _say(v ? 'الرهان رجع… اللي ورا عنده أمل 💰' : 'بلا رهان؟ النتيجة على حالها 😌');
                          },
                        ),
                      ],
                      const SizedBox(height: 22),
                      const _SectionTitle('الباقة'),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final p in packs)
                            if (p.shown)
                              _PackChip(pack: p, selected: p == packToPlay(packs, s.pack), featured: p.id == remote.featuredPack, onTap: () => _pickPack(p)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 18),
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

/// A small pill button next to a section title (select all / clear).
class _MiniToggle extends StatelessWidget {
  const _MiniToggle({required this.label, required this.icon, required this.active, required this.onTap});
  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: active
          ? null
          : () {
              Sfx.instance
                ..play(Sound.pop)
                ..tap();
              onTap();
            },
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: active ? .45 : 1,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .07),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.turquoise.withValues(alpha: .8), width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: AppColors.turquoise),
              const SizedBox(width: 4),
              Text(label, style: AppText.small.copyWith(fontSize: 14, color: AppColors.cream)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(text, style: AppText.big.copyWith(fontSize: 24, color: AppColors.sand)),
  );
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({required this.label, required this.selected, required this.onTap, this.icon, this.sub});
  final String label;

  /// A picture above the label.
  final Widget? icon;
  final String? sub;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (!selected) {
          Sfx.instance
            ..play(Sound.pop)
            ..tap();
        }
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.orange : Colors.white.withValues(alpha: .07),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? AppColors.gold : Colors.white24, width: 2),
          boxShadow: selected ? [BoxShadow(color: AppColors.orange.withValues(alpha: .45), blurRadius: 16)] : null,
        ),
        child: Column(
          children: [
            if (icon != null) ...[icon!, const SizedBox(height: 6)],
            Text(label, style: AppText.button.copyWith(fontSize: 19, color: selected ? Colors.white : AppColors.cream)),
            if (sub != null) Text(sub!, style: AppText.small.copyWith(color: selected ? Colors.white : AppColors.sand)),
          ],
        ),
      ),
    );
  }
}

class _TeamsEditor extends ConsumerWidget {
  const _TeamsEditor({required this.roster, required this.teams});
  final List<Player> roster;
  final Map<int, Team> teams;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, t) in Team.values.indexed) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: t.color.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: t.color, width: 2),
                  ),
                  child: Column(
                    children: [
                      Text('${t.emoji} ${t.label}', style: AppText.button.copyWith(fontSize: 18, color: t.color)),
                      const SizedBox(height: 8),
                      for (final p in roster.where((p) => teams[p.id] == t))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: GestureDetector(
                            onTap: () {
                              Sfx.instance
                                ..play(Sound.pop)
                                ..tap();
                              ref.read(teamsProvider.notifier).toggle(p);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .08), borderRadius: BorderRadius.circular(14)),
                              child: Row(
                                children: [
                                  PlayerAvatar(emoji: p.emoji, avatar: p.avatar, color: p.color, size: 30),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: AlignmentDirectional.centerStart,
                                      child: Text(p.name, style: AppText.body.copyWith(fontSize: 16)),
                                    ),
                                  ),
                                  Icon(Icons.swap_horiz_rounded, size: 18, color: AppColors.cream.withValues(alpha: .6)),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
        TextButton.icon(
          onPressed: () {
            Sfx.instance.play(Sound.whoosh);
            ref.read(teamsProvider.notifier).shuffle();
          },
          icon: const Icon(Icons.shuffle_rounded, color: AppColors.gold),
          label: Text('خلط الفرق', style: AppText.button.copyWith(fontSize: 17, color: AppColors.gold)),
        ),
      ],
    );
  }
}

class _PackChip extends StatelessWidget {
  const _PackChip({required this.pack, required this.selected, required this.featured, required this.onTap});
  final ContentPack pack;
  final bool selected;

  /// The one to look at now: it gets a star and a gold rim.
  final bool featured;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = Text(
      '${pack.art == null ? '${pack.emoji} ' : ''}${pack.name}${pack.on ? '' : ' 🔒'}',
      style: AppText.body.copyWith(fontSize: 17, color: selected ? AppColors.ink : AppColors.cream),
    );
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: pack.on ? 1 : .55,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: selected ? AppColors.turquoise : Colors.white.withValues(alpha: .07),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: featured
                      ? AppColors.gold
                      : selected
                      ? AppColors.turquoise
                      : Colors.white24,
                  width: 2,
                ),
              ),
              child: switch (pack.art) {
                null => name,
                final art => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ContentPictures(
                      child: GameIcon(emoji: pack.emoji, asset: art, size: 20),
                    ),
                    const SizedBox(width: 6),
                    name,
                  ],
                ),
              },
            ),
            if (featured) PositionedDirectional(top: -10, start: -8, child: Image.asset(GameArt.star, width: 26, height: 26)),
          ],
        ),
      ),
    );
  }
}

/// The round types this group can play, as toggles, two per row.
class _RoundPicker extends StatelessWidget {
  const _RoundPicker({required this.types, required this.selected, required this.onTap});
  final Set<RoundType> types;
  final Set<RoundType> selected;
  final ValueChanged<RoundType> onTap;

  @override
  Widget build(BuildContext context) {
    final types = this.types.toList();
    Widget tile(RoundType t) {
      final on = selected.contains(t);
      return Expanded(
        child: GestureDetector(
          onTap: () {
            Sfx.instance
              ..play(Sound.pop)
              ..tap();
            onTap(t);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: on ? AppColors.turquoise.withValues(alpha: .22) : Colors.white.withValues(alpha: .05),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: on ? AppColors.turquoise : Colors.white24, width: 2),
            ),
            child: Row(
              children: [
                Opacity(
                  opacity: on ? 1 : .45,
                  child: GameIcon(emoji: t.emoji, asset: t.spec.art, size: 26),
                ),
                const SizedBox(width: 8),
                Expanded(
                  // On two lines before it gets too small to read.
                  child: LayoutBuilder(
                    builder: (context, room) => FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: max(room.maxWidth, MediaQuery.textScalerOf(context).scale(92))),
                        child: Text(
                          t.label,
                          style: AppText.button.copyWith(fontSize: 18, height: 1.15, color: on ? AppColors.cream : AppColors.cream.withValues(alpha: .5)),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Icon(on ? Icons.check_circle_rounded : Icons.circle_outlined, color: on ? AppColors.turquoise : Colors.white38, size: 24),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        for (var r = 0; r < types.length; r += 2) ...[
          if (r > 0) const SizedBox(height: 10),
          Row(
            children: [
              tile(types[r]),
              if (r + 1 < types.length) ...[const SizedBox(width: 10), tile(types[r + 1])],
            ],
          ),
        ],
      ],
    );
  }
}

/// A player's face in a coloured ring, for the mode cards.
class _Face extends StatelessWidget {
  const _Face(this.asset, this.ring);
  final String asset;
  final Color ring;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: ring,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 6, offset: Offset(0, 2))],
      ),
      child: ClipOval(child: Image.asset(asset, fit: BoxFit.cover)),
    );
  }
}
