import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/nav.dart';
import '../../core/numbers.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../game/models.dart';
import '../../game/setup_providers.dart';
import '../../widgets/big_button.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/fade_edges.dart';
import '../../widgets/night_background.dart';
import '../../widgets/player_avatar.dart';
import '../host/host_lines.dart';
import '../host/salloum.dart';
import '../setup/setup_screen.dart';
import '../../widgets/game_icon_button.dart';

/// "مين معنا؟": add 1–10 players, each with a portrait (or emoji) and a color.
class PlayersScreen extends ConsumerStatefulWidget {
  const PlayersScreen({super.key});

  @override
  ConsumerState<PlayersScreen> createState() => _PlayersScreenState();
}

class _PlayersScreenState extends ConsumerState<PlayersScreen> {
  final _name = TextEditingController();
  final _focus = FocusNode();
  late String _line = switch (ref.read(rosterProvider)) {
    [] => HostLines.pick(HostLines.addPlayers),
    [final one] => 'هلا ${one.name}! لحالك اليوم؟ أو ضيف الشلّة 👋',
    _ => 'نفس الشلّة؟ حيّاكم من جديد… زيدوا أو شيلوا اللي تبون 👇',
  };
  HostMood _mood = HostMood.normal;

  /// The group before «امسح الكل», until someone new is added.
  List<Player>? _cleared;

  /// The look picked for the next player before adding them (null: the
  /// first free one).
  String? _newAvatar;
  String? _newEmoji;

  @override
  void dispose() {
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _add() {
    final error = ref.read(rosterProvider.notifier).add(_name.text, avatar: _newAvatar, emoji: _newEmoji);
    setState(() {
      if (error != null) {
        _line = error;
        _mood = HostMood.shocked;
        Sfx.instance
          ..play(Sound.wrong)
          ..light();
      } else {
        _name.clear();
        _cleared = null;
        _newAvatar = null;
        _newEmoji = null;
        _mood = HostMood.happy;
        final roster = ref.read(rosterProvider);
        final name = roster.last.name;
        _line = switch (roster.length) {
          1 => 'هلا $name! تقدر تلعب لحالك… أو ضيف الشلّة 👋',
          2 => 'هلا $name! اثنين؟ يمشي… والأحلى ثلاثة وفوق 😉',
          _ => 'هلا $name! 👋',
        };
        Sfx.instance
          ..play(Sound.pop)
          ..tap();
      }
    });
    _focus.requestFocus();
  }

  void _clear() {
    final roster = ref.read(rosterProvider);
    ref.read(rosterProvider.notifier).clear();
    Sfx.instance.play(Sound.whoosh);
    setState(() {
      _cleared = roster;
      _line = 'بدينا من جديد… مين معنا الليلة؟';
      _mood = HostMood.normal;
    });
  }

  void _bringBack() {
    ref.read(rosterProvider.notifier).bringBack(_cleared!);
    Sfx.instance.play(Sound.pop);
    setState(() {
      _cleared = null;
      _line = 'رجعوا كلهم 😄';
      _mood = HostMood.happy;
    });
  }

  // A picked portrait comes back prefixed, so it can't be mistaken for an emoji.
  static const _art = 'art:';

  Future<void> _pickEmoji(Player p) async {
    final others = ref.read(rosterProvider).where((x) => x != p);
    final picked = await _chooseLook(
      title: 'اختار صورة لـ${p.name}',
      emoji: p.emoji,
      avatar: p.avatar,
      color: p.color,
      taken: others.map((x) => x.emoji).toSet(),
      takenArt: others.map((x) => x.avatar).toSet(),
    );
    if (picked != null) {
      Sfx.instance.play(Sound.pop);
      final roster = ref.read(rosterProvider.notifier);
      picked.startsWith(_art) ? roster.setAvatar(p, picked.substring(_art.length)) : roster.setEmoji(p, picked);
    }
  }

  /// The next player's look, picked before typing their name.
  Future<void> _pickNew() async {
    final roster = ref.read(rosterProvider);
    final look = ref.read(rosterProvider.notifier).nextLook;
    final picked = await _chooseLook(
      title: 'اختار صورتك',
      emoji: _newEmoji ?? look.emoji,
      avatar: _newEmoji != null ? null : _newAvatar ?? look.avatar,
      color: look.color,
      taken: roster.map((x) => x.emoji).toSet(),
      takenArt: roster.map((x) => x.avatar).toSet(),
    );
    if (picked == null || !mounted) return;
    Sfx.instance.play(Sound.pop);
    setState(() {
      if (picked.startsWith(_art)) {
        _newAvatar = picked.substring(_art.length);
        _newEmoji = null;
      } else {
        _newEmoji = picked;
        _newAvatar = null;
      }
      _line = 'حلوة! اكتب الاسم واكبس + 👇';
    });
    _focus.requestFocus();
  }

  Future<String?> _chooseLook({
    required String title,
    required String emoji,
    required String? avatar,
    required Color color,
    required Set<String> taken,
    required Set<String?> takenArt,
  }) {
    const art = _art;
    final p = (name: title, emoji: emoji, avatar: avatar, color: color);
    return showModalBottomSheet<String>(
      isScrollControlled: true,
      context: context,
      backgroundColor: AppColors.nightMid,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(p.name, style: AppText.big),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final a in playerAvatars)
                      GestureDetector(
                        onTap: takenArt.contains(a) ? null : () => Navigator.pop(context, '$art$a'),
                        child: Opacity(
                          opacity: takenArt.contains(a) ? .25 : 1,
                          child: PlayerAvatar(emoji: p.emoji, avatar: a, color: p.color, size: 64, ring: a == p.avatar ? AppColors.gold : null),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Text('أو رمز', style: AppText.small),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final e in playerEmojis)
                      GestureDetector(
                        onTap: taken.contains(e) ? null : () => Navigator.pop(context, e),
                        child: Opacity(
                          opacity: taken.contains(e) ? .25 : 1,
                          child: PlayerAvatar(emoji: e, color: p.color, size: 50, ring: p.avatar == null && e == p.emoji ? AppColors.gold : null),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final roster = ref.watch(rosterProvider);
    final ready = roster.length >= PartyNumbers.minPlayers;
    final full = roster.length >= PartyNumbers.maxPlayers;
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: NightBackground(
        scene: GameScene.courtyard,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Column(
              children: [
                const SizedBox(height: 8),
                Row(
                  children: [
                    GameIconButton.back(context),
                    const SizedBox(width: 4),
                    const Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text('مين معنا؟', style: AppText.title),
                      ),
                    ),
                    if (roster.length > 1) ...[
                      GameIconButton(icon: Icons.delete_sweep_rounded, tooltip: 'امسح الكل', size: 40, onPressed: _clear),
                      const SizedBox(width: 8),
                    ],
                    InfoChip(text: '${roster.length} من ${PartyNumbers.maxPlayers}', color: ready ? AppColors.turquoise : Colors.white24),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Salloum(mood: _mood, size: 84),
                    const SizedBox(width: 6),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: SpeechBubble(key: ValueKey(_line), text: _line, maxWidth: 400),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _NameField(
                  controller: _name,
                  focus: _focus,
                  enabled: !full,
                  onSubmit: _add,
                  onLook: _pickNew,
                  look: () {
                    final next = ref.read(rosterProvider.notifier).nextLook;
                    return PlayerAvatar(
                      emoji: _newEmoji ?? next.emoji,
                      avatar: _newEmoji != null ? null : _newAvatar ?? next.avatar,
                      color: next.color,
                      size: 52,
                    );
                  }(),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: roster.isEmpty
                      ? Center(
                          // Scrolls in the sliver the keyboard leaves on small phones.
                          child: SingleChildScrollView(
                            child: Column(
                              children: [
                                Text(
                                  'ضيف نفسك وتلعب لحالك… أو الشلّة كلها 👥',
                                  style: AppText.body.copyWith(color: AppColors.sand),
                                  textAlign: TextAlign.center,
                                ),
                                if (_cleared != null)
                                  TextButton.icon(
                                    onPressed: _bringBack,
                                    icon: const Icon(Icons.undo_rounded, color: AppColors.turquoise),
                                    label: Text('رجّع الأسماء', style: AppText.button.copyWith(fontSize: 18, color: AppColors.turquoise)),
                                  ),
                              ],
                            ),
                          ),
                        )
                      : FadeEdges(
                          child: ListView.separated(
                            padding: const EdgeInsets.only(top: 4, bottom: 28),
                            itemCount: roster.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (context, i) {
                              final p = roster[i];
                              return _PlayerTile(
                                key: ValueKey(p.id),
                                player: p,
                                onEmoji: () => _pickEmoji(p),
                                onRemove: () {
                                  Sfx.instance.play(Sound.whoosh);
                                  ref.read(rosterProvider.notifier).remove(p);
                                },
                              ).animate().fadeIn(duration: 200.ms).slideX(begin: .15, curve: Curves.easeOutBack);
                            },
                          ),
                        ),
                ),
                const SizedBox(height: 8),
                BigButton(
                  label: ready ? 'التالي' : 'ضيف لاعب',
                  shine: ready,
                  icon: ready ? Icons.arrow_forward_rounded : null,
                  color: AppColors.turquoise,
                  textColor: AppColors.ink,
                  onPressed: ready ? () => pushScreen(context, const SetupScreen()) : null,
                ),
                const SizedBox(height: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NameField extends StatelessWidget {
  const _NameField({required this.controller, required this.focus, required this.enabled, required this.onSubmit, required this.onLook, required this.look});
  final TextEditingController controller;
  final FocusNode focus;
  final bool enabled;
  final VoidCallback onSubmit;

  /// Opens the picker for the next player's portrait.
  final VoidCallback onLook;
  final Widget look;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (enabled) ...[
          GestureDetector(
            onTap: onLook,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                look,
                const Positioned(
                  bottom: -4,
                  left: -4,
                  child: CircleAvatar(
                    radius: 11,
                    backgroundColor: AppColors.cream,
                    child: Icon(Icons.edit_rounded, size: 13, color: AppColors.ink),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: TextField(
            controller: controller,
            focusNode: focus,
            enabled: enabled,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => onSubmit(),
            maxLength: 14,
            style: AppText.body.copyWith(fontSize: 22, color: AppColors.ink),
            cursorColor: AppColors.orange,
            decoration: InputDecoration(
              counterText: '',
              hintText: enabled ? 'اسم اللاعب' : 'اكتمل العدد 🎉',
              hintStyle: AppText.body.copyWith(fontSize: 20, color: AppColors.ink.withValues(alpha: .4)),
              filled: true,
              fillColor: AppColors.cream,
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
            ),
          ),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: enabled ? onSubmit : null,
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: enabled ? AppColors.orange : Colors.white24,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [BoxShadow(color: Color.lerp(AppColors.orange, Colors.black, .4)!, offset: const Offset(0, 4))],
            ),
            child: const Icon(Icons.add_rounded, color: Colors.white, size: 36),
          ),
        ),
      ],
    );
  }
}

class _PlayerTile extends StatelessWidget {
  const _PlayerTile({super.key, required this.player, required this.onEmoji, required this.onRemove});
  final Player player;
  final VoidCallback onEmoji;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: player.color.withValues(alpha: .7), width: 2),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: onEmoji,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                PlayerAvatar(emoji: player.emoji, avatar: player.avatar, color: player.color, size: 52),
                const Positioned(
                  bottom: -4,
                  left: -4,
                  child: CircleAvatar(
                    radius: 11,
                    backgroundColor: AppColors.cream,
                    child: Icon(Icons.edit_rounded, size: 13, color: AppColors.ink),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(child: Text(player.name, style: AppText.body.copyWith(fontSize: 22))),
          IconButton(
            onPressed: onRemove,
            icon: Icon(Icons.close_rounded, color: AppColors.cream.withValues(alpha: .7), size: 28),
            tooltip: 'شيل',
          ),
        ],
      ),
    );
  }
}
