import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cases/case_file.dart';
import '../content/packs.dart';
import '../content/question_bank.dart';
import '../core/nav.dart';
import '../core/numbers.dart';
import '../core/remote_control.dart';
import '../core/sfx.dart';
import '../core/telemetry.dart';
import '../core/theme.dart';
import '../features/host/salloum.dart';
import '../features/rounds/round_widgets.dart';
import '../game/models.dart';
import '../game/setup_providers.dart';
import '../widgets/background_theme.dart';
import '../widgets/big_button.dart';
import '../widgets/code_tiles.dart';
import '../widgets/fit.dart';
import '../widgets/game_dialog.dart';
import '../widgets/game_icon.dart';
import '../widgets/game_icon_button.dart';
import '../widgets/medal.dart';
import '../widgets/night_background.dart';
import '../widgets/player_avatar.dart';
import '../widgets/scroll_shade.dart';
import '../widgets/show_card.dart';
import '../widgets/show_title.dart';
import '../widgets/slab.dart';
import '../widgets/woven_title.dart';
import 'online_setup.dart';
import 'room_engine.dart';
import 'room_faces.dart';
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
  /// Whoever is first in the group on this phone is likely the one who holds it.
  late final Player? _first = ref.read(rosterProvider).firstOrNull;
  late final _name = TextEditingController(text: _first?.name ?? '');
  late String _face = _first == null ? RoomFaces.any() : RoomFaces.signOf(_first.portrait) ?? _first.emoji;

  /// The face was picked by hand. One that does not go with the name it came
  /// with must have been, so it stays too.
  bool _picked = false;
  final _faces = ScrollController();
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  String? _error;
  bool _busy = false;

  /// Which try [_busyWith] is on: one given up on must not open a room later.
  int _try = 0;

  /// The name or picture was changed here, so a saved one must not replace it.
  bool _touched = false;

  @override
  void initState() {
    super.initState();
    _picked = !RoomFaces.fits(_face, _name.text);
    _showFace();
    OnlineMe.load().then((me) {
      if (me == null || !mounted || _touched) return;
      setState(() {
        _name.text = me.name;
        if (RoomFaces.all.contains(me.emoji)) _face = me.emoji;
        _picked = !RoomFaces.fits(_face, me.name);
      });
      _showFace();
    });
  }

  /// The row of faces starts where the chosen one is.
  void _showFace() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_faces.hasClients) _faces.jumpTo(min(_WhoAreYou.placeOf(_face), _faces.position.maxScrollExtent));
  });

  @override
  void dispose() {
    _name.dispose();
    _faces.dispose();
    _code.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  /// Another name is being typed: a face that nobody picked goes with it.
  void _onName() {
    final other = !_picked && !RoomFaces.fits(_face, _name.text);
    setState(() {
      _touched = true;
      _error = null;
      if (other) _face = RoomFaces.any(_name.text);
    });
    if (other) _showFace();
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
      OnlineMe(_name.text.trim(), _face).save().ignore();
      error = await f(() => mounted && me == _try).timeout(const Duration(seconds: 15));
    } catch (e, st) {
      Telemetry.error(e, st, where: 'online entry');
      error = 'ما قدرنا نتصل 😕 تأكد من النت وجرّب مرة ثانية';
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
    final name = _name.text.trim(), emoji = _face;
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
    final code = _code.text.trim(), name = _name.text.trim(), emoji = _face;
    if (code.length != 4) return 'الكود أربع أرقام 😉';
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
  Widget build(BuildContext context) => Scaffold(
    body: NightBackground(
      scene: GameScene.city,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 2),
              child: Row(
                children: [
                  GameIconButton.back(context),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: ScreenTitle('العب عن بعد', art: GameArt.chat, size: 36),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ScrollShade(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
                  children: [
                    HostRow(mood: HostMood.happy, line: 'أصحابك بعيدين؟ افتحوا مكالمة واتساب، وكل واحد يلعب من جواله 📱', size: fitted(context, 88, 100)),
                    const SizedBox(height: 10),
                    _WhoAreYou(
                      name: _name,
                      face: _face,
                      faces: _faces,
                      onName: _onName,
                      onFace: (f) {
                        Sfx.instance.play(Sound.pop);
                        setState(() {
                          _touched = _picked = true;
                          _face = f;
                        });
                      },
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      child: _error == null ? const SizedBox(width: double.infinity) : _Trouble(_error!),
                    ),
                    const SizedBox(height: 12),
                    BigButton(
                      label: _busy ? 'لحظة...' : 'افتح غرفة',
                      icon: _busy ? null : Icons.add_home_rounded,
                      title: true,
                      shine: !_busy,
                      onPressed: _busy ? null : _open,
                    ),
                    const SizedBox(height: 14),
                    const WovenTitle('عندك كود؟', size: 27),
                    const SizedBox(height: 9),
                    Row(
                      spacing: 12,
                      children: [
                        Expanded(
                          child: _CodeField(controller: _code, focus: _codeFocus, onChanged: () => setState(() => _error = null), onDone: _join),
                        ),
                        SizedBox(
                          width: 104,
                          child: BigButton(label: 'ادخل', color: const Color(0xFF2FAE62), height: 58, onPressed: _busy ? null : _join),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _WhatIsPlayed(OnlineRound.offered(ref.watch(remoteProvider))),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The name and the face that the others see.
class _WhoAreYou extends StatelessWidget {
  const _WhoAreYou({required this.name, required this.face, required this.faces, required this.onName, required this.onFace});
  final TextEditingController name;
  final ScrollController faces;

  /// One of [RoomFaces.all].
  final String face;
  final VoidCallback onName;
  final ValueChanged<String> onFace;

  static const _color = Color(0xFF7A45D8), _size = 54.0;

  /// How far the row has to go for [face] to be in sight, two others before it.
  static double placeOf(String face) => max(0, RoomFaces.all.indexOf(face) - 2) * (_size + 6);

  @override
  Widget build(BuildContext context) => ShowCard(
    color: _color,
    high: 46,
    fit: CardFit.hug,
    padding: const EdgeInsets.only(top: 12, bottom: 9),
    band: const Center(child: ShowTitle.cream('مين أنت؟', size: 25)),
    child: Column(
      spacing: 11,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            spacing: 12,
            children: [
              PlayerAvatar(
                key: ValueKey(face),
                emoji: face,
                avatar: RoomFaces.portrait(face),
                color: _color,
                size: 74,
                ring: AppColors.gold,
              ).animate().scale(begin: const Offset(.75, .75), curve: Curves.easeOutBack, duration: 300.ms),
              Expanded(
                child: PaperField(controller: name, hint: 'اكتب اسمك', maxLength: NameNumbers.player, onChanged: (_) => onName()),
              ),
            ],
          ),
        ),
        SizedBox(
          height: _size + 4,
          child: ListView.builder(
            controller: faces,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 9),
            itemCount: RoomFaces.all.length,
            itemExtent: _size + 6,
            itemBuilder: (_, i) {
              final f = RoomFaces.all[i], mine = f == face;
              return Semantics(
                button: true,
                selected: mine,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onFace(f),
                  child: Center(
                    child: Stack(
                      children: [
                        PlayerAvatar(emoji: f, avatar: RoomFaces.portrait(f), color: _color, size: _size - 4, ring: mine ? AppColors.gold : null),
                        if (mine) PositionedDirectional(bottom: 0, start: 0, child: Medal.icon(Icons.check_rounded, size: 20, look: SlabLook.right)),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}

/// What is wrong.
class _Trouble extends StatelessWidget {
  const _Trouble(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: SizedBox(
      width: double.infinity,
      child: Slab(
        look: SlabLook.wrong,
        radius: 17,
        depth: 4,
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 5),
        child: Text(
          text,
          style: AppText.button.copyWith(fontSize: 17, height: 1.35, color: Colors.white),
          textAlign: TextAlign.center,
        ),
      ),
    ),
  );
}

/// Four pieces to write the code of a room on.
class _CodeField extends StatelessWidget {
  const _CodeField({required this.controller, required this.focus, required this.onChanged, required this.onDone});
  final TextEditingController controller;
  final FocusNode focus;
  final VoidCallback onChanged, onDone;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, room) {
      final size = min(54.0, room.maxWidth / 4.4), high = CodeTiles.high(size);
      return SizedBox(
        height: high,
        child: Stack(
          alignment: Alignment.center,
          children: [
            ListenableBuilder(
              listenable: Listenable.merge([controller, focus]),
              builder: (_, _) => CodeTiles.typing(controller.text, size: size, typing: focus.hasFocus),
            ),
            // The field itself lies on them, and nothing of it is seen.
            Positioned.fill(
              child: TextField(
                key: const ValueKey('code'),
                controller: controller,
                focusNode: focus,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                inputFormatters: const [CodeDigits()],
                showCursor: false,
                style: const TextStyle(fontSize: 24, height: 1, color: Colors.transparent),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  isCollapsed: true,
                  contentPadding: EdgeInsets.symmetric(vertical: (high - 24) / 2),
                  semanticCounterText: '',
                ),
                onChanged: (code) {
                  onChanged();
                  // The button is under the keyboard.
                  if (code.length == CodeTiles.digits) focus.unfocus();
                },
                onSubmitted: (_) => onDone(),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// The rounds there are from afar, and how many can play.
class _WhatIsPlayed extends StatelessWidget {
  const _WhatIsPlayed(this.rounds);
  final List<OnlineRound> rounds;

  @override
  Widget build(BuildContext context) => Center(
    child: Slab(
      look: SlabLook.night,
      radius: 22,
      depth: 4,
      padding: const EdgeInsetsDirectional.fromSTEB(12, 3, 16, 3),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 5,
          children: [
            for (final r in rounds) GameIcon(emoji: r.emoji, asset: r.art, size: 27),
            const SizedBox(width: 4),
            Text('من ${OnlineNumbers.minPlayers} لـ${OnlineNumbers.maxPlayers} لاعبين', style: AppText.small.copyWith(fontSize: 16, color: AppColors.cream)),
          ],
        ),
      ),
    ),
  );
}
