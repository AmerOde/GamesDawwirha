import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/numbers.dart';
import '../core/sfx.dart';
import '../core/theme.dart';
import '../features/host/host_lines.dart';
import '../features/host/salloum.dart';
import '../features/rounds/round_widgets.dart';
import '../game/models.dart';
import '../widgets/background_theme.dart';
import '../widgets/big_button.dart';
import '../widgets/fit.dart';
import '../widgets/game_icon.dart';
import '../widgets/juice.dart';
import '../widgets/medal.dart';
import '../widgets/name_plate.dart';
import '../widgets/night_background.dart';
import '../widgets/player_avatar.dart';
import '../widgets/slab.dart';
import 'rival.dart';
import 'solo_game.dart';

extension RivalLook on RivalForm {
  /// How he looks when nothing happens.
  HostMood get mood => switch (this) {
    RivalForm.calm => HostMood.sarcastic,
    RivalForm.keen => HostMood.celebrating,
    RivalForm.serious => HostMood.angry,
    RivalForm.sharp => HostMood.cool,
    RivalForm.legend => HostMood.normal,
  };

  /// سلّوم as somebody who plays, for what shows players.
  Player get player => Player(id: -1, name: 'سلّوم', emoji: '😎', color: Side.him.color, avatar: mood.asset);
}

extension SideLook on Side {
  /// The two sides keep their colors, whoever plays.
  Color get color => this == Side.me ? AppColors.turquoise : AppColors.orange;
  SlabLook get look => SlabLook.of(color, text: Colors.white);
}

extension SoloSides on SoloState {
  Player playerOf(Side side) => side == Side.me ? me : form.player;
}

/// The steps of a round on one line: each in the color of whoever took it.
class StepMarks extends StatelessWidget {
  const StepMarks({super.key, required this.count, required this.marks, this.lit = true, this.size = 22});
  final int count;
  final List<Side?> marks;
  final double size;

  /// Whether the step after the last mark is on already.
  final bool lit;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: '${marks.length} من $count',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) Container(width: 7, height: size * .2, color: i < marks.length + (lit ? 1 : 0) ? AppColors.gold : const Color(0xFF4A3478)),
          _coin(i),
        ],
      ],
    ),
  );

  Widget _coin(int i) {
    if (i > marks.length || (i == marks.length && !lit)) return Medal.text('${i + 1}', size: size, look: SlabLook.off);
    if (i == marks.length) {
      return Medal.text('${i + 1}', size: size * 1.25).restless((a) => a.scaleXY(begin: 1, end: 1.12, duration: 700.ms, curve: Curves.easeInOut));
    }
    final side = marks[i];
    return KeyedSubtree(
      key: ValueKey('mark-$i-$side'),
      child: side == null
          ? Medal.icon(Icons.remove_rounded, size: size, look: SlabLook.night)
          : Medal.icon(side == Side.me ? Icons.check_rounded : Icons.close_rounded, size: size, look: side.look),
    ).animate().scale(begin: const Offset(1.8, 1.8), duration: 320.ms, curve: Curves.easeOutBack);
  }
}

/// Both of them with their points, facing each other over the screen.
class SoloBar extends StatelessWidget {
  const SoloBar({super.key, required this.game, required this.mine, required this.his, this.myKey, this.hisKey, this.ready = const {}});
  final SoloState game;

  /// The points that show: what flies there has not landed yet.
  final int mine, his;
  final Key? myKey, hisKey;

  /// Who has locked an answer.
  final Set<Side> ready;

  @override
  Widget build(BuildContext context) => TopBar(children: [_plate(Side.me, mine, myKey), _plate(Side.him, his, hisKey)]);

  Widget _plate(Side side, int score, Key? key) {
    final p = game.playerOf(side), times = game.timesFor(side);
    return KeyedSubtree(
      key: key,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(end: score.toDouble()),
            duration: const Duration(milliseconds: 520),
            curve: Curves.easeOut,
            builder: (_, now, _) => NamePlate(emoji: p.emoji, avatar: p.avatar, name: p.name, color: side.color, score: now.round()),
          ),
          if (ready.contains(side))
            PositionedDirectional(
              start: -4,
              top: -4,
              child: Medal.icon(
                Icons.lock_rounded,
                size: 22,
                look: side.look,
              ).animate().scale(begin: const Offset(2, 2), curve: Curves.easeOutBack, duration: 300.ms),
            ),
          if (times > 1) PositionedDirectional(end: -6, bottom: -8, child: Medal.text('×$times', size: 25)),
        ],
      ),
    );
  }
}

/// Points to a side, big and in its color.
class SideFace extends StatelessWidget {
  const SideFace(this.game, this.side, {super.key, this.size = 40, this.mood});
  final SoloState game;
  final Side side;
  final double size;

  /// How he looks now.
  final HostMood? mood;

  @override
  Widget build(BuildContext context) {
    final p = game.playerOf(side);
    return PlayerAvatar(
      emoji: p.emoji,
      avatar: side == Side.him && mood != null ? mood!.asset : p.avatar,
      color: side == Side.me ? p.color : side.color,
      ring: side.color,
      size: size,
    );
  }
}

/// What the screens of all rounds against him share: both scores on top with
/// points that fly there, the coins of the steps, سلّوم who talks below, and
/// what happens a little later.
mixin SoloTable<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  SoloController get solo => ref.read(soloProvider.notifier);

  /// Also while the next screen comes on, when there may be no evening any more.
  late SoloState game = ref.read(soloProvider)!;

  final shake = ShakeController();
  final _mine = GlobalKey(), _his = GlobalKey();
  late int _shownMine = game.mine, _shownHis = game.his;
  HostMood mood = HostMood.normal;
  String line = '';
  final _timers = <Timer>{};

  /// The step on the table is over, and the next has not come yet.
  bool _between = false;

  /// Puts the next step on the table.
  void onTheTable(VoidCallback step) {
    _between = false;
    step();
  }

  void say(List<String> lines, HostMood look) => tell(HostLines.pick(lines, game.me.name), look);
  void tell(String words, HostMood look) => setState(() {
    line = words;
    mood = look;
  });

  /// Lets [then] happen in so many [ms], if this screen is still there.
  void later(int ms, VoidCallback then) {
    late final Timer t;
    t = Timer(Duration(milliseconds: ms), () {
      _timers.remove(t);
      if (mounted) then();
    });
    _timers.add(t);
  }

  /// Ends a step: the points are counted, and fly from [from] to both plates.
  ({int mine, int his}) pay({int mine = 0, int his = 0, bool? right, Offset? from, Offset? hisFrom}) {
    final got = solo.score(mine: mine, his: his, right: right);
    setState(() {
      game = ref.read(soloProvider)!;
      _between = true;
    });
    _fly(Side.me, got.mine, from);
    _fly(Side.him, got.his, hisFrom ?? from);
    return got;
  }

  void _fly(Side side, int points, Offset? from) {
    if (points == 0) return;
    void land() => setState(() => side == Side.me ? _shownMine = game.mine : _shownHis = game.his);
    final to = Juice.centerOf(side == Side.me ? _mine : _his);
    if (from == null || to == null) return land();
    if (side == Side.me) Juice.burst(context, from);
    Juice.flyText(context, from, '${points > 0 ? '+' : ''}$points', to: to, color: side == Side.me ? AppColors.gold : AppColors.orange);
    later(1050, () {
      land();
      Sfx.instance
        ..play(Sound.pop)
        ..light();
    });
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    shake.dispose();
    super.dispose();
  }

  /// The screen of a round: [child] has all the room between the scores and
  /// سلّوم, and [button] a place of its own at the bottom.
  Widget table({required Widget child, Widget? button, bool danger = false, Set<Side> ready = const {}}) => Material(
    type: MaterialType.transparency,
    child: NightBackground(
      scene: game.round.scene,
      veil: SceneVeil.strong,
      child: Shaker(
        controller: shake,
        flash: AppColors.coral,
        child: Stack(
          fit: StackFit.expand,
          children: [
            DangerEdge(on: danger),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    const SizedBox(height: 8),
                    SoloBar(game: game, mine: _shownMine, his: _shownHis, myKey: _mine, hisKey: _his, ready: ready),
                    SizedBox(height: fitted(context, 7, 12)),
                    SizedBox(
                      height: 28,
                      child: Center(
                        child: StepMarks(count: game.round.steps, marks: game.marks, lit: !_between),
                      ),
                    ),
                    Expanded(child: child),
                    const SizedBox(height: 4),
                    // As high as he ever gets: nothing above moves when he talks longer.
                    SizedBox(
                      height: fitted(context, 104, 118),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: HostRow(mood: mood, line: line, size: fitted(context, 88, 104)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(height: 66, child: button),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  /// On to the next step, or to the scores after the last.
  Widget nextButton({required bool last, required VoidCallback onNext, String label = 'اللي بعده'}) =>
      (last
              ? BigButton(label: 'النتيجة', sign: GameArt.trophy, color: AppColors.gold, textColor: AppColors.ink, height: 60, onPressed: solo.finishRound)
              : BigButton(label: label, icon: Icons.arrow_forward_rounded, height: 60, onPressed: onNext))
          .animate(key: ValueKey('next-${game.marks.length}'))
          .fadeIn(duration: 200.ms)
          .slideY(begin: .6, curve: Curves.easeOutBack);
}

/// How each round looks, and how he presents it.
extension SoloRoundLook on SoloRound {
  String get art => switch (this) {
    SoloRound.quiz => GameArt.trivia,
    SoloRound.riddle => GameArt.chat,
    SoloRound.proverb => GameArt.proverb,
    SoloRound.mind => GameArt.brain,
    SoloRound.dialect => GameArt.chat,
    SoloRound.finger => GameArt.fingers,
  };

  /// Its big picture, where there is one.
  String? get cover => switch (this) {
    SoloRound.quiz => GameArt.triviaCover,
    SoloRound.proverb => GameArt.proverbCover,
    SoloRound.dialect => GameArt.dialectCover,
    SoloRound.finger => GameArt.fingersCover,
    SoloRound.riddle || SoloRound.mind => null,
  };

  /// Its card, where the category of what is asked has none.
  Color get color => switch (this) {
    SoloRound.quiz => const Color(0xFF2B7BD6),
    SoloRound.riddle => const Color(0xFF8A3FC9),
    SoloRound.proverb => const Color(0xFFD9822B),
    SoloRound.mind => const Color(0xFFC83A78),
    SoloRound.dialect => const Color(0xFF13967E),
    SoloRound.finger => const Color(0xFF3C57C9),
  };

  GameScene get scene => switch (this) {
    SoloRound.quiz || SoloRound.dialect || SoloRound.proverb => GameScene.majlis,
    SoloRound.riddle => GameScene.courtyard,
    SoloRound.mind => GameScene.camp,
    SoloRound.finger => GameScene.camp,
  };

  List<String> get intro => switch (this) {
    SoloRound.quiz => const ['أسئلة؟ أنا موسوعة تمشي 📚', 'نفس السؤال لي ولك… وأسرع واحد أغنى 😏', 'اختار زين، ترا لي ملاعب ولك ملاعب'],
    SoloRound.riddle => const ['أقول لك كلام… وأنت تفهم قصدي. تقدر؟ 😏', 'الصندوق فيه 200، وكل ما تأخرت صار لي', 'أنا ألفّ وأدور بالكلام… هذي موهبتي'],
    SoloRound.proverb => const ['أمثال جدّي وجدّك… بس مخلوطة 📜', 'كمّل المثل قبل ما أكمّله أنا', 'كلمة دخيلة وحدة تخرّب المثل كله'],
    SoloRound.mind => const ['بدخل مخّك الحين… رتّبه شوي 🔮', 'اللي يعرف الثاني أكثر، يفوز', 'لا تفكّر بصوت عالي 🤫'],
    SoloRound.dialect => const ['كم لهجة تعرف؟ أنا أعرفها من أول كلمة 👂', 'اسمع زين… الحرف الواحد يفضح البلد', 'كل لهجة لها مفتاح. وين مفتاحها؟'],
    SoloRound.finger => const ['إصبعك ضد إصبعي… لا رحمة ✋', 'أربع تحديات، وإصبع واحد. سخّنه 🔥', 'أنا ما ألعب بالأصابع… ألعب بالأعصاب 😎'],
  };

  /// What to know about it, in few words.
  List<String> rules(SoloState game) => switch (this) {
    SoloRound.quiz => ['مرة تختار أنت السؤال، ومرة سلّوم', 'تجاوبون مع بعض، والأسرع ياخذ أكثر', '⭐ آخر سؤال ذهبي: نقاطه دبل'],
    SoloRound.riddle => [
      'سلّوم يوصف كلمة من ست كلمات',
      'كل تلميح زيادة أو جواب غلط: ${SoloNumbers.riddleStep} تروح له',
      'تعرفها من أول تلميح؟ ${SoloNumbers.riddlePot} كلها لك',
    ],
    SoloRound.proverb => ['سلّوم يقول أول المثل، وأنت ترتّب آخره', 'انتبه: بين الكلمات كلمات دخيلة', 'كل ما خلّصت أسرع، نقاطك أكثر'],
    SoloRound.mind => ['مرة سلّوم يتوقّع وش تختار، ومرة أنت تتوقّعه', 'اللي يحزر صح ياخذ ${SoloNumbers.mindPoints}', 'سلّوم يتعلّم عنك… غيّر أسلوبك!'],
    SoloRound.dialect => ['تسمع جملة، وتقول من وين', 'سلّوم يسمعها معك، والأسرع ياخذ أكثر', '🤫 الجوال صامت؟ الجملة تنكتب لك'],
    SoloRound.finger => [
      '⚡ مين إصبعه أسرع؟ • 💍 وين الخاتم؟',
      '⏱️ وقّف الساعة على ${SoloNumbers.stopAt} • 💣 مين يصمد أكثر؟',
      'كل تحدي بـ${SoloNumbers.fingerPoints} نقطة',
    ],
  };
}

/// What nobody has read yet.
const envelopeArt = 'assets/images/harbouq/eye/eye_envelope.webp';
