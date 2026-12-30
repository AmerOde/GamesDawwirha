import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../content/packs.dart';
import '../content/question_bank.dart';
import '../content/seen_store.dart';
import '../core/nav.dart';
import '../core/remote_control.dart';
import '../core/sfx.dart';
import '../core/telemetry.dart';
import '../core/theme.dart';
import '../core/times.dart';
import '../features/host/host_lines.dart';
import '../features/host/salloum.dart';
import '../features/players/players_screen.dart';
import '../features/rounds/round_widgets.dart';
import '../features/setup/setup_pieces.dart';
import '../game/models.dart';
import '../game/setup_providers.dart';
import '../widgets/art_image.dart';
import '../widgets/background_theme.dart';
import '../widgets/big_button.dart';
import '../widgets/game_dialog.dart';
import '../widgets/game_icon.dart';
import '../widgets/game_icon_button.dart';
import '../widgets/juice.dart';
import '../widgets/medal.dart';
import '../widgets/night_background.dart';
import '../widgets/player_avatar.dart';
import '../widgets/player_bust.dart';
import '../widgets/scroll_shade.dart';
import '../widgets/show_title.dart';
import '../widgets/slab.dart';
import '../widgets/wheel_wipe.dart';
import 'rival.dart';
import 'solo_game.dart';
import 'solo_lines.dart';
import 'solo_record.dart';
import 'solo_screen.dart';
import 'solo_widgets.dart';

/// Begins an evening for [me] against [form], the way the player likes it.
Future<void> beginSolo(WidgetRef ref, Player me, RivalForm form) async {
  final r = ref.read(soloRecordProvider);
  final packs = await ref.read(packsProvider.future);
  final bank = await ref.read(questionBankProvider.future);
  final seen = await ref.read(seenStoreProvider.future);
  ref.read(soloProvider.notifier).start(me: me, form: form, length: r.length, bank: bank, pack: packToPlay(packs, r.pack).id, off: r.off, seen: seen);
}

/// تحدّى سلّوم: which of him, how long, which pack and which rounds. For one
/// name on the players' screen this is what سهرة means.
class SoloSetupScreen extends ConsumerStatefulWidget {
  const SoloSetupScreen({super.key});

  @override
  ConsumerState<SoloSetupScreen> createState() => _SoloSetupScreenState();
}

class _SoloSetupScreenState extends ConsumerState<SoloSetupScreen> {
  late RivalForm _form = ref.read(soloRecordProvider).rival;
  late String _line = _opening();
  bool _starting = false;
  late final Timer _early;

  String _opening() => HostLines.pick(SoloLines.opening(_form), ref.read(soloMeProvider)?.name ?? 'بطل');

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
  void _keep(SoloRecord Function(SoloRecord) change) => ref.read(soloRecordProvider.notifier).update(change);

  void _choose(RivalForm form) {
    final record = ref.read(soloRecordProvider);
    if (record.isOpen(form)) {
      Sfx.instance.play(Sound.whoosh);
      setState(() {
        _form = form;
        _line = _opening();
      });
      return _keep((r) => r.copyWith(against: form));
    }
    Sfx.instance.play(Sound.wrong);
    // The first one that is still in the way.
    final before = RivalForm.values.firstWhere((f) => record.winsLeft(f) > 0), left = record.winsLeft(before);
    _say('${form.title} ما يلعب مع أي أحد 😏 اغلب ${before.title} ${left == 1 ? 'مرة ثانية' : 'مرتين'}، وبعدها نتفاهم');
  }

  Future<void> _start() async {
    final me = ref.read(soloMeProvider);
    if (me == null) return _names();
    if (_starting) return;
    setState(() => _starting = true);
    if (ref.read(questionBankProvider).hasError && !ref.read(packCardsProvider).hasError) ref.invalidate(questionBankProvider);
    try {
      await beginSolo(ref, me, _form);
      if (mounted) WheelWipe.over(context, () => mounted ? swapScreen(context, const SoloScreen()) : null);
    } catch (e, st) {
      Telemetry.error(e, st, where: 'solo start');
      ref
        ..invalidate(packCardsProvider)
        ..invalidate(questionBankProvider);
      if (mounted) _say('ما قدرت أجهّز الأسئلة 😕 جرّب مرة ثانية');
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  /// Someone else on this phone wants to play.
  Future<void> _who() async {
    final roster = ref.read(rosterProvider), me = ref.read(soloMeProvider);
    Sfx.instance.play(Sound.pop);
    if (roster.length < 2) return _names();
    final picked = await showDialog<Player>(
      context: context,
      builder: (context) => _Who(roster: roster, me: me, onNames: _names),
    );
    if (picked == null || !mounted) return;
    Sfx.instance.play(Sound.whoosh);
    _keep((r) => r.copyWith(me: picked.name));
    setState(() => _line = _opening());
  }

  /// To the names, and back here: whoever is new among them plays.
  void _names() {
    final before = {for (final p in ref.read(rosterProvider)) p.name};
    pushScreen(
      context,
      PlayersScreen(
        against: () {
          Navigator.of(context).pop();
          if (ref.read(rosterProvider).where((p) => !before.contains(p.name)).lastOrNull case final someone?) _keep((r) => r.copyWith(me: someone.name));
          setState(() => _line = _opening());
        },
      ),
    );
  }

  void _pickPack(ContentPack p) {
    if (p.on) {
      _keep((r) => r.copyWith(pack: p.id));
      return _say(p.line);
    }
    Sfx.instance.play(Sound.wrong);
    final name = 'باقة ${p.name} ${p.emoji}';
    _say(
      p.needsUpdate
          ? '$name تحتاج نسخة أحدث من اللعبة… حدّثها وتلقاها 😉'
          : p.opensAt == null
          ? '$name جاية قريب… اصبر علينا 😉'
          : '$name تفتح ${whenIs(p.opensAt!.toLocal(), clock.now())}… اصبر علينا 😉',
    );
  }

  void _toggle(SoloRound round, List<SoloRound> offered) {
    final off = {...ref.read(soloRecordProvider).off};
    if (!off.remove(round)) off.add(round);
    if (offered.every(off.contains)) {
      Sfx.instance.play(Sound.wrong);
      return _say('لازم جولة وحدة على الأقل… وإلا وش نلعب؟ 😅');
    }
    _keep((r) => r.copyWith(off: off));
  }

  @override
  Widget build(BuildContext context) {
    final record = ref.watch(soloRecordProvider), remote = ref.watch(remoteProvider), me = ref.watch(soloMeProvider);
    final packs = ref.watch(packsProvider).value ?? const <ContentPack>[];
    final theme = packs.isEmpty ? null : packToPlay(packs, record.pack);
    final able = SoloRound.offered(remote), offered = SoloRound.offered(remote, theme: theme);
    return Scaffold(
      body: NightBackground(
        scene: GameScene.stage,
        veil: SceneVeil.strong,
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
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: FittedBox(fit: BoxFit.scaleDown, child: ShowTitle('تحدّى سلّوم', size: 40)),
                      ),
                    ),
                    if (me != null) _Me(me, onTap: _who),
                  ],
                ),
              ),
              Expanded(
                child: ScrollShade(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
                    children: [
                      _Him(form: _form, line: _line, tally: record.tally(_form)),
                      const SizedBox(height: 14),
                      _Ladder(record: record, now: _form, onTap: _choose),
                      const SizedBox(height: 20),
                      const SetupTitle('طول التحدي'),
                      Row(
                        spacing: 9,
                        children: [
                          for (final l in SoloLength.values)
                            Expanded(
                              child: SetupChoice(
                                label: l.label,
                                sub: '${l.rounds} جولات',
                                selected: record.length == l,
                                onTap: () => _keep((r) => r.copyWith(length: l)),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      const SetupTitle('الباقة'),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 9,
                        runSpacing: 9,
                        children: [
                          for (final p in packs)
                            if (p.shown) PackChip(pack: p, selected: p == theme, featured: p.id == remote.featuredPack, onTap: () => _pickPack(p)),
                        ],
                      ),
                      const SizedBox(height: 18),
                      const SetupTitle('الجولات'),
                      for (var i = 0; i < offered.length; i += 2)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: Row(
                            spacing: 9,
                            children: [
                              for (final r in offered.skip(i).take(2))
                                Expanded(
                                  child: _RoundChip(round: r, on: !record.off.contains(r), onTap: () => _toggle(r, offered)),
                                ),
                            ],
                          ),
                        ),
                      if (theme != null)
                        for (final r in able)
                          if (!offered.contains(r)) Text('${r.emoji} «${r.label}» مو من باقة ${theme.name}', style: AppText.small, textAlign: TextAlign.center),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                child: BigButton(label: _starting ? 'لحظة…' : 'تحدّاه!', shine: !_starting, sign: GameArt.duel, onPressed: _starting ? null : _start),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Who plays against him: pressed, it can be somebody else.
class _Me extends StatelessWidget {
  const _Me(this.me, {required this.onTap});
  final Player me;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'غيّر اللاعب',
    child: PressSlab(
      look: Side.me.look,
      radius: 21,
      depth: 4,
      onTap: onTap,
      padding: const EdgeInsetsDirectional.fromSTEB(4, 3, 9, 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          PlayerAvatar(emoji: me.emoji, avatar: me.avatar, color: me.color, size: 33),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 78),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(me.name, style: AppText.big.copyWith(fontSize: 18, height: 1.3, color: Colors.white)),
            ),
          ),
          const Icon(Icons.unfold_more_rounded, size: 18, color: Colors.white),
        ],
      ),
    ),
  );
}

/// All the names on this phone, to pick one from.
class _Who extends StatelessWidget {
  const _Who({required this.roster, required this.me, required this.onNames});
  final List<Player> roster;
  final Player? me;
  final VoidCallback onNames;

  @override
  Widget build(BuildContext context) => GameDialog(
    title: 'مين يتحدّى سلّوم؟',
    color: Side.him.color,
    choices: [
      DialogChoice.quiet('عدّل الأسماء', () {
        Navigator.pop(context);
        onNames();
      }),
    ],
    child: Wrap(
      alignment: WrapAlignment.center,
      spacing: 9,
      runSpacing: 11,
      children: [
        for (final p in roster)
          SizedBox(
            width: 92,
            height: 106,
            child: PlayerPick(player: p, selected: p == me, size: 56, onTap: () => Navigator.pop(context, p)),
          ),
      ],
    ),
  );
}

/// The one who is chosen: as big as life, with what he can do.
class _Him extends StatelessWidget {
  const _Him({required this.form, required this.line, required this.tally});
  final RivalForm form;
  final String line;
  final Tally tally;

  static const _high = 158.0;
  static int _pips(double x) => (1 + (x * 4).round()).clamp(1, 5);

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SizedBox(
        height: _high + 10,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            SizedBox(
              width: 152,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.bottomCenter,
                children: [
                  const Positioned(
                    bottom: -90,
                    child: IgnorePointer(child: SunRays(size: 330, rays: 16, color: AppColors.orange)),
                  ),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    transitionBuilder: (child, a) => ScaleTransition(
                      scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
                      alignment: Alignment.bottomCenter,
                      child: FadeTransition(opacity: a, child: child),
                    ),
                    child: PlayerBust(key: ValueKey(form), emoji: '😎', avatar: form.mood.asset, high: _high),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Align(alignment: const AlignmentDirectional(-1, -.2), child: Talk(line)),
            ),
          ],
        ),
      ),
      const GoldLedge(),
      const SizedBox(height: 6),
      FittedBox(fit: BoxFit.scaleDown, child: ShowTitle(form.full, size: 40)),
      Text(
        form.about,
        style: AppText.body.copyWith(fontSize: 18.5, height: 1.25, color: AppColors.cream),
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 9),
      Row(
        spacing: 8,
        children: [
          _meter('معلومات', _pips(form.skill), AppColors.turquoise),
          _meter('سرعة', _pips(form.pace), AppColors.gold),
          _meter('أعصاب', _pips(form.nerve), AppColors.coral),
        ],
      ),
      if (tally != SoloRecord.none) ...[
        const SizedBox(height: 8),
        Text(
          'فزت عليه ${tally.won} • فاز عليك ${tally.lost}${tally.drawn > 0 ? ' • تعادل ${tally.drawn}' : ''}',
          style: AppText.button.copyWith(fontSize: 17, color: AppColors.sand),
        ),
      ],
    ],
  );

  Widget _meter(String label, int n, Color color) => Expanded(
    child: Semantics(
      label: '$label $n من 5',
      excludeSemantics: true,
      child: Slab(
        look: SlabLook.night,
        radius: 16,
        depth: 3,
        padding: const EdgeInsets.fromLTRB(6, 1, 6, 6),
        child: Column(
          children: [
            Text(label, style: AppText.button.copyWith(fontSize: 16, height: 1.4, color: AppColors.cream)),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 4,
              children: [
                for (var i = 0; i < 5; i++)
                  AnimatedContainer(
                    duration: Duration(milliseconds: 160 + 60 * i),
                    width: 14,
                    height: 8,
                    decoration: BoxDecoration(color: i < n ? color : Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(4)),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// All five of him: those that have not come yet stand in the dark.
class _Ladder extends StatelessWidget {
  const _Ladder({required this.record, required this.now, required this.onTap});
  final SoloRecord record;
  final RivalForm now;
  final ValueChanged<RivalForm> onTap;

  @override
  Widget build(BuildContext context) => Row(children: [for (final f in RivalForm.values) Expanded(child: _one(f))]);

  Widget _one(RivalForm f) {
    final open = record.isOpen(f), on = f == now, beaten = record.winsLeft(f) == 0;
    const size = 58.0;
    return Semantics(
      button: true,
      selected: on,
      label: open ? f.full : '${f.full}، مقفول',
      excludeSemantics: true,
      child: PressScale(
        onTap: () => onTap(f),
        child: Column(
          spacing: 3,
          children: [
            AnimatedScale(
              scale: on ? 1.13 : 1,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Medal(
                    size: size,
                    look: on ? SlabLook.gold : (open ? Side.him.look : SlabLook.off),
                    core: open ? const SlabLook(light: Color(0xFF5B3A9E), face: Color(0xFF3A2170), side: Color(0xFF1B0C38)) : SlabLook.off,
                    child: open
                        ? SizedBox.square(
                            dimension: size * .74,
                            child: ClipOval(
                              child: Salloum(mood: f.mood, size: size * .74),
                            ),
                          )
                        : const Icon(Icons.lock_rounded, size: 25, color: Color(0xFF8F7FB5)),
                  ),
                  if (beaten) PositionedDirectional(end: -5, bottom: -3, child: Medal.icon(Icons.check_rounded, size: 23, look: SlabLook.right)),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  f.title,
                  style: AppText.small.copyWith(fontSize: 14.5, height: 1.2, color: on ? AppColors.gold : (open ? AppColors.cream : const Color(0xFF9A8BC0))),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundChip extends StatelessWidget {
  const _RoundChip({required this.round, required this.on, required this.onTap});
  final SoloRound round;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    toggled: on,
    child: PressSlab(
      look: on ? SlabLook.violet : SlabLook.off,
      radius: 19,
      depth: 5,
      onTap: onTap,
      padding: const EdgeInsetsDirectional.fromSTEB(8, 5, 8, 5),
      child: Row(
        spacing: 7,
        children: [
          Opacity(opacity: on ? 1 : .4, child: ArtImage(round.art, width: 36, height: 36)),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(round.label, style: AppText.big.copyWith(fontSize: 19, height: 1.3, color: on ? AppColors.cream : SlabLook.off.text)),
            ),
          ),
          on ? Medal.icon(Icons.check_rounded, size: 24, look: SlabLook.right) : Medal.icon(Icons.remove_rounded, size: 24, look: SlabLook.off),
        ],
      ),
    ),
  );
}
