import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cases/case_file.dart';
import '../content/question_bank.dart';
import '../core/nav.dart';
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
    final error = n.isEmpty ? 'اكتب اسمك أول' : (n.length > 14 ? 'الاسم طويل شوي، اختصره' : null);
    setState(() => _error = error);
    return error == null;
  }

  /// Runs [f] with the busy flag up; a network failure becomes a message.
  Future<void> _busyWith(Future<void> Function() f) async {
    if (!_checkName() || _busy) return;
    setState(() => _busy = true);
    try {
      await f().timeout(const Duration(seconds: 15));
    } catch (e) {
      debugPrint('Online: $e');
      if (mounted) setState(() => _error = 'ما قدرنا نتصل 📶 تأكد من النت وجرّب مرة ثانية');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open() => _busyWith(() async {
    final bank = await ref.read(questionBankProvider.future);
    final cases = await ref.read(casesProvider.future);
    final conn = await ref.read(onlineProvider.future);
    final me = RoomPlayer(id: conn.uid, name: _name.text.trim(), emoji: _emoji);
    final host = await RoomHost.open(conn.backend, me, RoomContent(bank: bank, cases: cases, settings: ref.read(settingsProvider)));
    if (!mounted) return;
    replaceScreen(context, RoomScreen(client: RoomClient(conn.backend, host.code, conn.uid), host: host, cases: cases, bots: conn.local));
  });

  Future<void> _join() => _busyWith(() async {
    final code = _code.text.trim();
    final conn = await ref.read(onlineProvider.future);
    if (code.length != 4 || !await conn.backend.exists(code)) {
      if (mounted) setState(() => _error = 'ما لقينا غرفة بهالكود 🤔 تأكد منه');
      return;
    }
    final cases = await ref.read(casesProvider.future);
    final client = RoomClient(conn.backend, code, conn.uid);
    await client.join(_name.text.trim(), _emoji);
    if (!mounted) return;
    replaceScreen(context, RoomScreen(client: client, cases: cases));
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
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_forward_rounded, color: AppColors.cream, size: 30),
                  ),
                  Text('🌐 العب عن بعد', style: AppText.title.copyWith(fontSize: 30)),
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
                onChanged: (_) => setState(() => _error = null),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 54,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final e in playerEmojis)
                      GestureDetector(
                        onTap: () => setState(() => _emoji = e),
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
              BigButton(label: 'افتح غرفة', icon: Icons.add_home_rounded, onPressed: _busy ? null : _open),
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
                    child: BigButton(
                      label: 'ادخل',
                      color: AppColors.turquoise,
                      textColor: AppColors.ink,
                      height: 60,
                      onPressed: _busy ? null : _join,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                'الجولات عن بعد: ${OnlineRound.values.map((r) => r.emoji).join(' ')}\nمن ${RoomEngine.minPlayers} لـ${RoomEngine.maxPlayers} لاعبين',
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
