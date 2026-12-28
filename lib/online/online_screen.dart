import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cases/case_file.dart';
import '../content/packs.dart';
import '../content/question_bank.dart';
import '../core/nav.dart';
import '../core/numbers.dart';
import '../core/remote_control.dart';
import '../core/telemetry.dart';
import '../core/theme.dart';
import '../features/host/salloum.dart';
import '../features/rounds/round_widgets.dart';
import '../game/models.dart';
import '../game/setup_providers.dart';
import '../widgets/big_button.dart';
import '../widgets/background_theme.dart';
import '../widgets/night_background.dart';
import 'online_setup.dart';
import 'room_engine.dart';
import 'room_screen.dart';
import 'room_session.dart';
import 'room_state.dart';
import '../widgets/game_icon_button.dart';
import '../widgets/show_title.dart';

/// 🌐 Friends far away: open a room, or join one with its code. Everyone
/// talks over their own WhatsApp call; the game runs on each phone.
class OnlineScreen extends ConsumerStatefulWidget {
  const OnlineScreen({super.key});

  @override
  ConsumerState<OnlineScreen> createState() => _OnlineScreenState();
}

class _OnlineScreenState extends ConsumerState<OnlineScreen> {
  late final _name = TextEditingController(text: _firstRosterName());
  final _code = TextEditingController();
  String _emoji = playerEmojis.first;
  String? _error;
  bool _busy = false;

  /// Which try [_busyWith] is on: one given up on must not open a room later.
  int _try = 0;

  /// The name or picture was changed here, so a saved one must not replace it.
  bool _touched = false;

  @override
  void initState() {
    super.initState();
    OnlineMe.load().then((me) {
      if (me == null || !mounted || _touched) return;
      setState(() {
        _name.text = me.name;
        if (playerEmojis.contains(me.emoji)) _emoji = me.emoji;
      });
    });
  }

  String _firstRosterName() {
    final r = ref.read(rosterProvider);
    return r.isEmpty ? '' : r.first.name;
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  bool _checkName() {
    final n = _name.text.trim();
    final error = n.isEmpty ? 'اكتب اسمك أول' : (n.length > NameNumbers.player ? 'الاسم طويل شوي، اختصره' : null);
    setState(() => _error = error);
    return error == null;
  }

  /// Runs [f] with the busy flag up. It returns what to tell the player, if
  /// anything; a failure becomes "no connection". [f] gets a check for
  /// whether anyone still waits for it.
  Future<void> _busyWith(Future<String?> Function(bool Function() wanted) f) async {
    if (!_checkName() || _busy) return;
    setState(() => _busy = true);
    final me = ++_try;
    String? error;
    try {
      OnlineMe(_name.text.trim(), _emoji).save().ignore();
      error = await f(() => mounted && me == _try).timeout(const Duration(seconds: 15));
    } catch (e, st) {
      Telemetry.error(e, st, where: 'online entry');
      error = 'ما قدرنا نتصل 📶 تأكد من النت وجرّب مرة ثانية';
      _try++;
      // Whatever it was that didn't come, the next try asks for it again.
      if (mounted) {
        ref
          ..invalidate(onlineProvider)
          ..invalidate(packCardsProvider)
          ..invalidate(questionBankProvider)
          ..invalidate(casesProvider);
      }
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  Future<void> _open() => _busyWith((wanted) async {
    final picked = ref.read(settingsProvider);
    final name = _name.text.trim(), emoji = _emoji;
    final packs = ref.read(packsProvider.future), bank = ref.read(questionBankProvider.future), cases = ref.read(casesProvider.future);
    final conn = await ref.read(onlineProvider.future);
    final settings = picked.copyWith(pack: packToPlay(await packs, picked.pack).id);
    final content = RoomContent(bank: await bank, cases: await cases, settings: settings);
    final host = await RoomHost.open(conn.backend, RoomPlayer(id: conn.uid, name: name, emoji: emoji), content);
    if (!wanted() || !mounted) {
      unawaited(host.close());
      return null;
    }
    replaceScreen(context, RoomScreen(client: host.seat, host: host, cases: content.cases, bots: conn.local));
    return null;
  });

  Future<void> _join() => _busyWith((wanted) async {
    final code = _code.text.trim(), name = _name.text.trim(), emoji = _emoji;
    if (code.length != 4) return 'الكود أربع أرقام 🔢';
    final cases = ref.read(casesProvider.future);
    final conn = await ref.read(onlineProvider.future);
    final json = await conn.backend.peek(code);
    if (json == null) return 'ما لقينا غرفة بهالكود 🤔 تأكد منه';
    // Full, started, or from another version: the room screen says so.
    final screen = RoomScreen(client: RoomClient(conn.backend, code, conn.uid), cases: await cases, name: name, emoji: emoji);
    if (wanted() && mounted) replaceScreen(context, screen);
    return null;
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: NightBackground(
        scene: GameScene.city,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              const SizedBox(height: 6),
              Row(
                children: [
                  GameIconButton.back(context),
                  const SizedBox(width: 4),
                  const ScreenTitle('العب عن بعد', icon: Icons.public_rounded, size: 32),
                ],
              ),
              const SizedBox(height: 6),
              const HostRow(mood: HostMood.happy, line: 'أصحابك بعيدين؟ افتحوا مكالمة واتساب، وكل واحد يلعب من جواله 📱', size: 84),
              const SizedBox(height: 14),
              Text('اسمك', style: AppText.small),
              const SizedBox(height: 4),
              TextField(
                controller: _name,
                textAlign: TextAlign.center,
                style: AppText.big.copyWith(color: AppColors.ink, fontSize: 24),
                decoration: _field('مثلاً: أبو فهد'),
                onChanged: (_) => setState(() {
                  _touched = true;
                  _error = null;
                }),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 54,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final e in playerEmojis)
                      GestureDetector(
                        onTap: () => setState(() {
                          _touched = true;
                          _emoji = e;
                        }),
                        child: Container(
                          width: 50,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: e == _emoji ? AppColors.gold.withValues(alpha: .3) : Colors.white10,
                            shape: BoxShape.circle,
                            border: Border.all(color: e == _emoji ? AppColors.gold : Colors.transparent, width: 2.5),
                          ),
                          child: Text(e, style: const TextStyle(fontSize: 26)),
                        ),
                      ),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Center(
                  child: Text(_error!, style: AppText.body.copyWith(color: AppColors.coral)),
                ),
              ],
              const SizedBox(height: 16),
              BigButton(label: _busy ? 'لحظة… 📶' : 'افتح غرفة', icon: Icons.add_home_rounded, onPressed: _busy ? null : _open),
              const SizedBox(height: 18),
              Row(
                children: [
                  const Expanded(child: Divider(color: Colors.white24, thickness: 2)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text('أو عندك كود؟', style: AppText.small),
                  ),
                  const Expanded(child: Divider(color: Colors.white24, thickness: 2)),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('code'),
                      controller: _code,
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.ltr,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: AppText.big.copyWith(color: AppColors.ink, fontSize: 28, letterSpacing: 8),
                      decoration: _field('1234').copyWith(counterText: ''),
                      onChanged: (_) => setState(() => _error = null),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 130,
                    child: BigButton(label: 'ادخل', color: AppColors.turquoise, textColor: AppColors.ink, height: 60, onPressed: _busy ? null : _join),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                'الجولات عن بعد: ${OnlineRound.offered(ref.watch(remoteProvider)).map((r) => r.emoji).join(' ')}\nمن ${OnlineNumbers.minPlayers} لـ${OnlineNumbers.maxPlayers} لاعبين',
                style: AppText.small,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _field(String hint) => InputDecoration(
    hintText: hint,
    hintStyle: AppText.body.copyWith(color: Colors.black26),
    filled: true,
    fillColor: AppColors.cream,
    contentPadding: const EdgeInsets.symmetric(vertical: 12),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
  );
}
