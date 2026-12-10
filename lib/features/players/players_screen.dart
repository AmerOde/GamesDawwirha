import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/nav.dart';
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

/// "مين معنا؟": add 3–10 players, each with an emoji and a color.
class PlayersScreen extends ConsumerStatefulWidget {
  const PlayersScreen({super.key});

  @override
  ConsumerState<PlayersScreen> createState() => _PlayersScreenState();
}

class _PlayersScreenState extends ConsumerState<PlayersScreen> {
  final _name = TextEditingController();
  final _focus = FocusNode();
  late String _line = HostLines.pick(HostLines.addPlayers);
  HostMood _mood = HostMood.normal;

  @override
  void dispose() {
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _add() {
    final error = ref.read(rosterProvider.notifier).add(_name.text);
    setState(() {
      if (error != null) {
        _line = error;
        _mood = HostMood.shocked;
        Sfx.instance
          ..play(Sound.wrong)
          ..light();
      } else {
        _name.clear();
        _mood = HostMood.happy;
        final n = ref.read(rosterProvider).length;
        _line = n < minPlayers
            ? 'هلا ${ref.read(rosterProvider).last.name}! نبي ${minPlayers - n} بعد'
            : 'هلا ${ref.read(rosterProvider).last.name}! 👋';
        Sfx.instance
          ..play(Sound.pop)
          ..tap();
      }
    });
    _focus.requestFocus();
  }

  Future<void> _pickEmoji(Player p) async {
    final others = ref.read(rosterProvider).where((x) => x != p);
    final taken = others.map((x) => x.emoji).toSet();
    final takenArt = others.map((x) => x.avatar).toSet();
    // A picked portrait comes back prefixed, so it can't be mistaken for an emoji.
    const art = 'art:';
    final picked = await showModalBottomSheet<String>(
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
                Text('اختار صورة لـ${p.name}', style: AppText.big),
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
                          child: PlayerAvatar(
                            emoji: p.emoji,
                            avatar: a,
                            color: p.color,
                            size: 64,
                            ring: a == p.avatar ? AppColors.gold : null,
                          ),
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
                          child: PlayerAvatar(
                            emoji: e,
                            color: p.color,
                            size: 50,
                            ring: p.avatar == null && e == p.emoji ? AppColors.gold : null,
                          ),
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
    if (picked != null) {
      Sfx.instance.play(Sound.pop);
      final roster = ref.read(rosterProvider.notifier);
      picked.startsWith(art) ? roster.setAvatar(p, picked.substring(art.length)) : roster.setEmoji(p, picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final roster = ref.watch(rosterProvider);
    final ready = roster.length >= minPlayers;
    final full = roster.length >= maxPlayers;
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
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_rounded, color: AppColors.cream, size: 30),
                    ),
                    const SizedBox(width: 4),
                    const Text('مين معنا؟', style: AppText.title),
                    const Spacer(),
                    InfoChip(text: '${roster.length} من $maxPlayers', color: ready ? AppColors.turquoise : Colors.white24),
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
                _NameField(controller: _name, focus: _focus, enabled: !full, onSubmit: _add),
                const SizedBox(height: 12),
                Expanded(
                  child: roster.isEmpty
                      ? Center(
                          child: Text('ضيفوا $minPlayers لاعبين على الأقل', style: AppText.body.copyWith(color: AppColors.sand)),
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
                  label: ready ? 'التالي' : 'نبي ${minPlayers - roster.length} بعد',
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
  const _NameField({required this.controller, required this.focus, required this.enabled, required this.onSubmit});
  final TextEditingController controller;
  final FocusNode focus;
  final bool enabled;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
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
