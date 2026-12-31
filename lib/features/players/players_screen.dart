import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/nav.dart';
import '../../core/numbers.dart';
import '../../core/remote.dart';
import '../../core/remote_control.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../game/models.dart';
import '../../game/setup_providers.dart';
import '../../harbouq/engine/progress.dart';
import '../../harbouq/engine/ranks.dart';
import '../../solo/solo_setup.dart';
import '../../widgets/ahead.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/medal.dart';
import '../../widgets/night_background.dart';
import '../../widgets/player_avatar.dart';
import '../../widgets/player_bust.dart';
import '../../widgets/portrait_frame.dart';
import '../../widgets/scroll_shade.dart';
import '../../widgets/seat_card.dart';
import '../../widgets/show_card.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../../widgets/woven_title.dart';
import '../host/host_lines.dart';
import '../host/salloum.dart';
import '../rounds/duel/duel_intro.dart';
import '../rounds/round_widgets.dart';
import '../setup/setup_screen.dart';

/// "مين معنا؟": add up to 10 players, each with a portrait (or emoji) and a
/// color. One alone goes on to an evening against سلّوم, more to a سهرة.
class PlayersScreen extends ConsumerStatefulWidget {
  const PlayersScreen({super.key, this.against});

  /// Set when it is only about who plays against سلّوم: what to do once there
  /// is a name.
  final VoidCallback? against;

  @override
  ConsumerState<PlayersScreen> createState() => _PlayersScreenState();
}

class _PlayersScreenState extends ConsumerState<PlayersScreen> {
  final _name = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  late String _line = switch (ref.read(rosterProvider)) {
    [] => widget.against != null ? 'قبل ما نبدأ… وش اسم خصمي؟ 😏' : HostLines.pick(HostLines.addPlayers),
    _ when widget.against != null => 'مين فيكم يبي يتحدّاني؟ 😏',
    [final one] => _alone(one),
    _ => 'نفس الشلّة؟ حيّاكم من جديد… زيدوا أو شيلوا اللي تبون 👇',
  };

  String _alone(Player one) => _solo ? 'هلا ${one.name}! لحالك؟ أنا خصمك الليلة 😏 أو ضيف الشلّة' : 'هلا ${one.name}! ضيف الشلّة ونبدأ 👋';

  /// Whether one alone can play.
  bool get _solo => ref.read(remoteProvider).isOn(Part.solo);
  HostMood _mood = HostMood.normal;

  /// The group before «امسح الكل», until someone new is added.
  List<Player>? _cleared;

  /// The look picked for the next player before adding them (null: the one
  /// that goes with their name).
  String? _newAvatar;
  String? _newEmoji;

  /// The look of whoever is called [name], if they are added now.
  ({String emoji, String? avatar, Color color}) _lookOf(String name) {
    final free = ref.read(rosterProvider.notifier).lookFor(name);
    return (emoji: _newEmoji ?? free.emoji, avatar: _newEmoji != null ? null : _newAvatar ?? free.avatar, color: free.color);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ahead();
  }

  /// The pictures that the next name may bring.
  void _ahead() => Ahead.read(context, [
    for (final face in ref.read(rosterProvider.notifier).nextPortraits) ...[
      PlayerAvatar.picture(context, face, _NameField.portrait),
      if (widget.against != null) AssetImage(face),
    ],
  ]);

  @override
  void dispose() {
    _name.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Whether that worked. When it did not, سلّوم says why.
  bool _add() {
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
          _ when widget.against != null => 'أهلاً $name! جاهز تخسر؟ 😏',
          1 => _alone(roster.last),
          2 => 'هلا $name! اثنين؟ يمشي… والأحلى ثلاثة وفوق 😉',
          _ => 'هلا $name! 👋',
        };
        Sfx.instance
          ..play(Sound.pop)
          ..tap();
      }
    });
    _focus.requestFocus();
    if (error == null) WidgetsBinding.instance.addPostFrameCallback((_) => _showNewest());
    return error == null;
  }

  /// The keyboard leaves little room for them.
  void _showNewest() {
    if (!mounted || !_scroll.hasClients) return;
    final p = _scroll.position, row = (ref.read(rosterProvider).length - 1) ~/ 2;
    final to = ((row + 1) * _Seats.row - p.viewportDimension + 8).clamp(0.0, p.maxScrollExtent);
    if (to > p.pixels || row * _Seats.row < p.pixels) p.animateTo(to, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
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
      takenArt: others.map((x) => x.portrait).toSet(),
    );
    if (picked != null) {
      Sfx.instance.play(Sound.pop);
      final roster = ref.read(rosterProvider.notifier);
      picked.startsWith(_art) ? roster.setAvatar(p, picked.substring(_art.length)) : roster.setEmoji(p, picked);
    }
  }

  /// The next player's look, picked before adding them.
  Future<void> _pickNew() async {
    final roster = ref.read(rosterProvider);
    final look = _lookOf(_name.text);
    final picked = await _chooseLook(
      title: 'اختار صورتك',
      emoji: look.emoji,
      avatar: look.avatar,
      color: look.color,
      taken: roster.map((x) => x.emoji).toSet(),
      takenArt: roster.map((x) => x.portrait).toSet(),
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
    final sheet = _LookSheet(title: title, emoji: emoji, avatar: avatar, color: color, taken: taken, takenArt: takenArt);
    return showModalBottomSheet<String>(isScrollControlled: true, context: context, backgroundColor: Colors.transparent, elevation: 0, builder: (_) => sheet);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(rosterProvider, (_, _) => _ahead());
    final roster = ref.watch(rosterProvider), against = widget.against;
    final solo = roster.isNotEmpty && (against != null || roster.length == 1 && ref.watch(remoteProvider).isOn(Part.solo));
    final ready = solo || roster.length >= PartyNumbers.minPlayers;
    // The very first name, for an evening against him.
    final first = against != null && roster.isEmpty;
    final full = roster.length >= PartyNumbers.maxPlayers;
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: NightBackground(
        scene: GameScene.courtyard,
        ahead: SetupScreen.pictures,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                const SizedBox(height: 8),
                Row(
                  children: [
                    GameIconButton.back(context),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Align(alignment: AlignmentDirectional.centerStart, child: ShowTitle(against != null ? 'مين خصمي؟' : 'مين معنا؟', size: 40)),
                    ),
                    if (roster.length > 1) ...[
                      GameIconButton(icon: Icons.delete_sweep_rounded, tooltip: 'امسح الكل', size: 42, onPressed: _clear),
                      const SizedBox(width: 8),
                    ],
                    if (!first) InfoChip(text: '${roster.length} من ${PartyNumbers.maxPlayers}', color: ready ? AppColors.turquoise : InfoChip.plain),
                  ],
                ),
                const SizedBox(height: 8),
                HostRow(mood: _mood, line: _line, size: 84),
                const SizedBox(height: 12),
                _NameField(
                  controller: _name,
                  focus: _focus,
                  enabled: !full,
                  onSubmit: _add,
                  onLook: _pickNew,
                  look: ValueListenableBuilder(
                    valueListenable: _name,
                    builder: (_, typed, _) {
                      final look = _lookOf(typed.text);
                      return _Turning(
                        child: PlayerAvatar(
                          key: ValueKey(look.avatar ?? look.emoji),
                          emoji: look.emoji,
                          avatar: look.avatar,
                          color: look.color,
                          size: _NameField.portrait,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ScrollShade(
                    // Scrolls in the sliver the keyboard leaves on small phones.
                    child: SingleChildScrollView(
                      controller: _scroll,
                      padding: const EdgeInsets.only(top: 4, bottom: 10),
                      child: Column(
                        children: [
                          if (roster.isEmpty) ...[
                            Text(
                              first ? 'اكتب اسمك، واختار صورتك 👆' : 'ضيف نفسك وتحدّى سلّوم… أو الشلّة كلها 👥',
                              style: AppText.body.copyWith(color: AppColors.cream),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 10),
                          ],
                          if (first)
                            ValueListenableBuilder(
                              valueListenable: _name,
                              builder: (_, typed, _) {
                                final look = _lookOf(typed.text);
                                return _Against(name: typed.text.trim(), emoji: look.emoji, avatar: look.avatar);
                              },
                            ),
                          if (roster.isEmpty && _cleared != null) ...[
                            PressSlab(
                              look: SlabLook.right,
                              radius: 17,
                              onTap: _bringBack,
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                spacing: 8,
                                children: [
                                  const Icon(Icons.undo_rounded, color: Colors.white),
                                  Text('رجّع الأسماء', style: AppText.button.copyWith(fontSize: 18, color: Colors.white)),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (!first)
                            _Seats(
                              roster: roster,
                              onLook: _pickEmoji,
                              onRemove: (p) {
                                Sfx.instance.play(Sound.whoosh);
                                ref.read(rosterProvider.notifier).remove(p);
                              },
                              onEmpty: _focus.requestFocus,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                ValueListenableBuilder(
                  valueListenable: _name,
                  builder: (_, typed, _) {
                    // A name that is still in the field: whoever forgot the + is not left behind.
                    final name = full ? '' : typed.text.trim();
                    if (against != null) {
                      return BigButton(
                        key: const ValueKey('solo'),
                        label: 'تحدّى سلّوم',
                        shine: !first,
                        sign: GameArt.duel,
                        onPressed: first && name.isEmpty
                            ? null
                            : () {
                                if (name.isEmpty || _add()) against();
                              },
                      );
                    }
                    if (name.isNotEmpty) {
                      return BigButton(
                        key: const ValueKey('add'),
                        label: 'ضيف $name',
                        icon: Icons.person_add_alt_1_rounded,
                        color: AppColors.turquoise,
                        textColor: AppColors.ink,
                        onPressed: _add,
                      );
                    }
                    return solo
                        ? BigButton(
                            key: const ValueKey('solo'),
                            label: 'تحدّى سلّوم',
                            shine: true,
                            sign: GameArt.duel,
                            onPressed: () => pushScreen(context, const SoloSetupScreen()),
                          )
                        : BigButton(
                            key: const ValueKey('group'),
                            label: ready ? 'التالي' : (roster.isEmpty ? 'ضيف لاعب' : 'ضيف لاعب ثاني'),
                            shine: ready,
                            icon: ready ? Icons.arrow_forward_rounded : null,
                            color: AppColors.turquoise,
                            textColor: AppColors.ink,
                            onPressed: ready ? () => pushScreen(context, const SetupScreen()) : null,
                          );
                  },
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

/// How it is going to be: whoever is being written down, against سلّوم.
class _Against extends StatelessWidget {
  const _Against({required this.name, required this.emoji, required this.avatar});
  final String name, emoji;
  final String? avatar;

  static const _high = 150.0;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const SizedBox(height: 8),
      SizedBox(
        height: _high,
        child: Stack(
          alignment: Alignment.bottomCenter,
          clipBehavior: Clip.none,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: _Turning(
                    from: Alignment.bottomCenter,
                    child: PlayerBust(key: ValueKey(avatar ?? emoji), emoji: emoji, avatar: avatar, high: _high, flip: true),
                  ),
                ),
                Expanded(
                  child: PlayerBust(emoji: '😎', avatar: HostMood.cool.asset, high: _high),
                ),
              ],
            ),
            const Positioned(bottom: 12, child: VersusBadge(size: 74)),
          ],
        ),
      ),
      const GoldLedge(),
      const SizedBox(height: 4),
      Row(
        children: [
          for (final who in [name.isEmpty ? '؟' : name, 'سلّوم'])
            Expanded(
              child: Center(
                child: FittedBox(fit: BoxFit.scaleDown, child: ShowTitle.cream(who, size: 31)),
              ),
            ),
        ],
      ),
    ],
  );
}

/// The picture of whoever is being written down: another name, and another one
/// pops up in its place.
class _Turning extends StatelessWidget {
  const _Turning({this.from = Alignment.center, required this.child});
  final Alignment from;

  /// Its key says which one it is.
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 260),
    transitionBuilder: (child, a) => ScaleTransition(
      scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
      alignment: from,
      child: FadeTransition(opacity: a, child: child),
    ),
    child: child,
  );
}

/// The portrait of a player, with a pencil: pressed, it can be changed.
class _Portrait extends StatelessWidget {
  const _Portrait({required this.onTap, required this.child});
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () {
      Sfx.instance
        ..play(Sound.pop)
        ..tap();
      onTap();
    },
    child: Stack(
      children: [
        child,
        const Positioned(
          bottom: 0,
          left: 0,
          child: Medal(
            size: 25,
            look: SlabLook.paper,
            child: Icon(Icons.edit_rounded, size: 13, color: AppColors.ink, semanticLabel: 'غيّر الصورة'),
          ),
        ),
      ],
    ),
  );
}

/// Where the next player is written down: their portrait, their name, and the
/// button that lets them in.
class _NameField extends StatelessWidget {
  const _NameField({required this.controller, required this.focus, required this.enabled, required this.onSubmit, required this.onLook, required this.look});
  final TextEditingController controller;
  final FocusNode focus;
  final bool enabled;
  final VoidCallback onSubmit;

  /// Opens the picker for the next player's portrait.
  final VoidCallback onLook;
  final Widget look;

  static const portrait = 68.0;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: portrait + 4,
    child: Stack(
      children: [
        PositionedDirectional(
          start: enabled ? portrait * .4 : 0,
          end: 0,
          top: 5,
          bottom: 0,
          child: Slab(
            look: SlabLook.paper,
            radius: 24,
            rim: AppColors.gold,
            wide: 2.6,
            gloss: false,
            padding: EdgeInsetsDirectional.only(start: enabled ? portrait * .6 + 8 : 18, end: 66),
            child: Center(
              child: TextField(
                controller: controller,
                focusNode: focus,
                enabled: enabled,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => onSubmit(),
                maxLength: NameNumbers.player,
                style: AppText.body.copyWith(fontSize: 22, color: AppColors.ink),
                cursorColor: AppColors.orange,
                decoration: InputDecoration(
                  counterText: '',
                  hintText: enabled ? 'اسم اللاعب' : 'اكتمل العدد 🎉',
                  hintStyle: AppText.body.copyWith(fontSize: 20, color: const Color(0xFFB08A5C)),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  border: InputBorder.none,
                ),
              ),
            ),
          ),
        ),
        if (enabled)
          PositionedDirectional(
            start: 0,
            top: 0,
            child: _Portrait(onTap: onLook, child: look),
          ),
        PositionedDirectional(
          end: 7,
          top: 11,
          width: 58,
          height: 54,
          child: PressSlab(
            look: enabled ? SlabLook.of(AppColors.orange, text: Colors.white) : SlabLook.off,
            radius: 18,
            depth: 5,
            onTap: enabled ? onSubmit : null,
            // What comes of it has a sound of its own.
            quiet: true,
            child: Center(
              child: Icon(Icons.add_rounded, color: enabled ? Colors.white : SlabLook.off.text, size: 36, semanticLabel: 'ضيفه'),
            ),
          ),
        ),
      ],
    ),
  );
}

/// The majlis: everyone who is in on a card in their color, two in a row, so
/// that all ten can be seen at once; and the seats that are still free.
class _Seats extends StatelessWidget {
  const _Seats({required this.roster, required this.onLook, required this.onRemove, required this.onEmpty});
  final List<Player> roster;
  final ValueChanged<Player> onLook, onRemove;
  final VoidCallback onEmpty;

  /// How high a card is, and that with what is between two of them.
  static const _high = 68.0, row = _high + 8, _between = 8.0;

  @override
  Widget build(BuildContext context) {
    final n = roster.length, seats = min(PartyNumbers.maxPlayers, max(6, (n + 2) ~/ 2 * 2));
    return LayoutBuilder(
      builder: (_, room) {
        final wide = (room.maxWidth - _between) / 2;
        return SizedBox(
          height: seats / 2 * row,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = n; i < seats; i++)
                PositionedDirectional(
                  key: ValueKey('seat $i'),
                  start: i % 2 * (wide + _between),
                  top: i ~/ 2 * row,
                  width: wide,
                  height: _high,
                  child: FreeSeat(onTap: onEmpty),
                ),
              // They move up when someone leaves.
              for (final (i, p) in roster.indexed)
                AnimatedPositionedDirectional(
                  key: ValueKey(p.id),
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  start: i % 2 * (wide + _between),
                  top: i ~/ 2 * row,
                  width: wide,
                  height: _high,
                  child: _PlayerCard(
                    player: p,
                    onLook: () => onLook(p),
                    onRemove: () => onRemove(p),
                  ).animate().fadeIn(duration: 160.ms).scale(begin: const Offset(.6, .6), curve: Curves.easeOutBack, duration: 320.ms),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _PlayerCard extends StatelessWidget {
  const _PlayerCard({required this.player, required this.onLook, required this.onRemove});
  final Player player;
  final VoidCallback onLook;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: SeatCard(
            name: player.name,
            color: player.color,
            portrait: _Portrait(
              onTap: onLook,
              child: PlayerAvatar(emoji: player.emoji, avatar: player.avatar, color: player.color, size: SeatCard.face),
            ),
          ),
        ),
        PositionedDirectional(
          end: 0,
          top: 0,
          child: Tooltip(
            message: 'شيل',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onRemove,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 16, bottom: 16),
                child: Medal.icon(Icons.close_rounded, size: 25, look: SlabLook.night),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Every portrait and every sign there is to pick from, and the frames that
/// were earned in عالم حربوق.
class _LookSheet extends ConsumerWidget {
  const _LookSheet({required this.title, required this.emoji, required this.avatar, required this.color, required this.taken, required this.takenArt});
  final String title;

  /// What the player has now: [emoji] without an [avatar].
  final String emoji;
  final String? avatar;
  final Color color;

  /// What the others have.
  final Set<String> taken;
  final Set<String?> takenArt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (portrait, frame) = avatar == null ? (null, null) : PortraitFrame.split(avatar!);
    String art(String portrait, PortraitFrame? frame) => _PlayersScreenState._art + PortraitFrame.put(portrait, frame);
    Widget choice({required String gives, required bool taken, required bool mine, required double size, String? avatar, String emoji = ''}) => GestureDetector(
      onTap: taken ? null : () => Navigator.pop(context, gives),
      child: SizedBox.square(
        dimension: size + 6,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Opacity(
              opacity: taken ? .28 : 1,
              child: PlayerAvatar(emoji: emoji, avatar: avatar, color: color, size: mine ? size + 4 : size, ring: mine ? AppColors.gold : null),
            ),
            if (mine) PositionedDirectional(bottom: 0, start: 0, child: Medal.icon(Icons.check_rounded, size: 24, look: SlabLook.right)),
          ],
        ),
      ),
    );
    Widget all(List<Widget> choices, {double gap = 8}) => Wrap(spacing: gap, runSpacing: 8, alignment: WrapAlignment.center, children: choices);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
        child: ShowCard(
          color: const Color(0xFF7A45D8),
          fit: CardFit.shrink,
          high: 58,
          padding: EdgeInsets.zero,
          band: Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 2),
            child: Center(child: ShowTitle.cream(title, size: 29)),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(8, 14, 8, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                all([
                  for (final a in playerAvatars)
                    choice(gives: art(a, frame), taken: takenArt.contains(a), mine: a == portrait, avatar: a, emoji: emoji, size: 68),
                ]),
                if (portrait != null) ...[
                  const Padding(padding: EdgeInsets.symmetric(vertical: 9), child: WovenTitle.onPaper('الإطار')),
                  _Frames(
                    portrait: portrait,
                    worn: frame,
                    color: color,
                    earned: ref.watch(harbouqStoreProvider).value?.progress.frames ?? const {},
                    onPick: (f) => Navigator.pop(context, art(portrait, f)),
                  ),
                ],
                const Padding(padding: EdgeInsets.symmetric(vertical: 9), child: WovenTitle.onPaper('أو رمز')),
                // Four in a row, like the portraits: no one is left over.
                SizedBox(
                  width: 292,
                  child: all(gap: 22, [
                    for (final e in playerEmojis) choice(gives: e, taken: taken.contains(e), mine: avatar == null && e == emoji, emoji: e, size: 50),
                  ]),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The frames for a portrait: none, those that were earned, and those that
/// still have to be, with the level of عالم حربوق that brings them.
class _Frames extends StatelessWidget {
  const _Frames({required this.portrait, required this.worn, required this.color, required this.earned, required this.onPick});
  final String portrait;
  final PortraitFrame? worn;
  final Color color;
  final Set<PortraitFrame> earned;
  final ValueChanged<PortraitFrame?> onPick;

  static const _size = 60.0;

  @override
  Widget build(BuildContext context) {
    Widget one(PortraitFrame? frame) {
      final open = frame == null || earned.contains(frame), mine = frame == worn;
      return GestureDetector(
        onTap: open ? () => onPick(frame) : null,
        child: Semantics(
          button: true,
          enabled: open,
          label: frame?.title ?? 'بدون إطار',
          child: SizedBox(
            width: _size + 8,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Opacity(
                      opacity: open ? 1 : .5,
                      child: PlayerAvatar(emoji: '', avatar: PortraitFrame.put(portrait, frame), color: color, size: _size),
                    ),
                    if (!open) Medal.icon(Icons.lock_rounded, size: 27, look: SlabLook.night),
                    if (mine) PositionedDirectional(bottom: -3, start: -3, child: Medal.icon(Icons.check_rounded, size: 24, look: SlabLook.right)),
                  ],
                ),
                const SizedBox(height: 3),
                FittedBox(
                  child: Text(
                    frame == null ? 'بدون' : (open ? frame.title.replaceFirst('إطار ', '') : 'مستوى ${levelOf(frame)}'),
                    style: AppText.small.copyWith(fontSize: 13.5, height: 1.2, color: AppColors.ink),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      spacing: 5,
      children: [
        // The crown stands out at the top.
        Wrap(spacing: 4, runSpacing: 13, alignment: WrapAlignment.center, children: [one(null), for (final f in PortraitFrame.values) one(f)]),
        if (earned.length < PortraitFrame.values.length)
          Text(
            'الإطارات تنفتح لك من «عالم حربوق»',
            textAlign: TextAlign.center,
            style: AppText.small.copyWith(fontSize: 14, color: const Color(0xFF8A5A1E)),
          ),
      ],
    );
  }
}
