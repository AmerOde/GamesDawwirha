/// The numbers the game runs on: points, seconds, how many questions, how
/// often. They are all here, so changing one is changing one line: the
/// engines, the screens and the texts read them from this file.
///
/// Some texts say a number in words (سلّوم's «ستين ثانية من الجنون»). Those are
/// listed in test/numbers_test.dart, which fails when a number changes and its
/// words were left behind. A change to points or questions also changes the
/// saved games in test/recordings: that is their job, see recording.dart.
///
/// Not here: how long an animation takes, and what a challenge of عالم حربوق
/// allows (the time for each game is with the games, and what is different
/// about one challenge is in its content file).
library;

/// The most letters in a name: a player's, in a سهرة and in an online room,
/// and the one friends know the player by in عالم حربوق.
abstract final class NameNumbers {
  static const player = 14;
  static const friend = 20;
}

/// The سهرة: one phone, the whole majlis (GAME_DESIGN.md §4).
abstract final class PartyNumbers {
  /// One alone plays against سلّوم: [SoloNumbers].
  static const minPlayers = 2;
  static const maxPlayers = 10;

  /// Teams, ⚔️ duels and 💰 bets need a real group.
  static const groupMinPlayers = 3;

  /// Rounds in a قصيرة, عادية and طويلة سهرة.
  static const shortRounds = 3;
  static const normalRounds = 5;
  static const longRounds = 8;

  /// A pack plays only what it has of its own when that is so many kinds of
  /// rounds. With fewer the base one fills in.
  static const leastKinds = 3;

  /// Turns each for two, in a round where the phone goes round.
  static const pairTurns = 2;

  // Points, all on the scale of ~100 a hit.

  /// The last round counts this many times, so nobody is out until the end.
  static const lastRoundTimes = 2;

  /// تحدي المعلومات and تحدي اللهجات: a right answer, plus so much for every
  /// second left. [triviaFast] is how soon an answer counts as a quick one.
  static const triviaSeconds = 15;
  static const triviaOptions = 4;
  static const triviaPoints = 100;
  static const triviaPerSecond = 10;
  static const triviaFast = 3;

  /// The ⭐ golden question counts this many times.
  static const goldenTimes = 2;

  /// مين فينا؟
  static const whoMinPlayers = 3;
  static const whoQuestions = 3;
  static const whoPoints = 100;

  /// مثّلها: points per word, more under a 🎲 twist, which comes up in this
  /// share of the turns.
  static const actMinPlayers = 2;
  static const actSeconds = 60;
  static const actPoints = 100;
  static const twistPoints = 150;
  static const twistChance = .4;

  /// كمّل المثل
  static const proverbsPerRound = 5;
  static const proverbPoints = 150;

  /// ✋ حطّ إصبعك: what each kind of challenge pays.
  static const fingersMinPlayers = 2;
  static const fingerReactionPoints = 150;
  static const fingerBombPoints = 150;
  static const fingerLuckPoints = 100;

  /// عجلة الحكم comes after every so many rounds, with so many dares on it;
  /// «أعفيني» costs [skipDareCost].
  static const wheelMinPlayers = 2;
  static const wheelEvery = 2;
  static const wheelDares = 8;
  static const skipDareCost = 100;

  /// ⚔️ The duel's winner gets this, and the loser loses as much (not below 0).
  static const duelSeconds = 20;
  static const duelPoints = 100;

  /// 💰 A player with no points bets this for free. The other amounts are
  /// rounded to [betStep].
  static const freeBet = 100;
  static const betStep = 10;
}

/// «تحدّى سلّوم»: an evening for one player, against him. As long as a سهرة of
/// the same name (see [PartyNumbers]), but every round has steps of its own.
abstract final class SoloNumbers {
  /// Evenings to win against one of him before the next one comes.
  static const winsToOpen = 2;

  /// How many rounds an evening has. The wheel of luck comes after every
  /// second one, and the last one counts [lastRoundTimes].
  static const shortRounds = 3;
  static const normalRounds = 5;
  static const longRounds = 8;

  /// A pack has to bring so many kinds of rounds, or the others come in too.
  static const leastKinds = 3;

  /// How many steps a round has.
  static const quizSteps = 5;
  static const proverbSteps = 4;
  static const dialectSteps = 4;
  static const riddleSteps = 4;
  static const mindSteps = 5;
  static const fingerSteps = 4;

  /// A question by its level, 1 to 3, and so much more for every second left.
  /// A clip in a dialect counts as one of level 2.
  static const quizPoints = [100, 150, 200];
  static const quizPerSecond = 10;
  static const goldenTimes = 2;

  /// The end of a proverb, put together word by word: a wrong word costs
  /// [proverbSlip].
  static const proverbSeconds = 30;
  static const proverbPoints = 150;
  static const proverbPerSecond = 5;
  static const proverbSlip = 25;

  /// What is in the pot for a word سلّوم talks around, and what goes over to
  /// him with every clue after the first and every wrong guess.
  static const riddlePot = 200;
  static const riddleStep = 50;

  /// For whoever was right about what the other one takes.
  static const mindPoints = 150;

  /// For whoever wins a ✋ challenge, and how many seconds to stop the clock at.
  static const fingerPoints = 150;
  static const stopAt = 5;

  /// Everything in the last round counts so many times.
  static const lastRoundTimes = 2;
}

/// Online rooms, a phone each. The room's rules (firestore.rules) hold the
/// most players a room takes as well.
abstract final class OnlineNumbers {
  static const minPlayers = 2;
  static const maxPlayers = 10;

  /// Time for a question or a turn.
  static const triviaSeconds = 15;
  static const proverbSeconds = 12;
  static const whoSeconds = 20;
  static const actSeconds = 60;
  static const mysterySeconds = 180;

  /// Questions in a round, and how many players get to act in one.
  static const triviaQuestions = 5;
  static const proverbQuestions = 5;
  static const whoQuestions = 3;
  static const maxActors = 6;

  static const options = 4;

  /// Trivia and proverbs: a right answer, plus so much for every second left.
  static const choicePoints = 100;
  static const choicePerSecond = 10;
  static const whoPoints = 100;
  static const actPoints = 100;
  static const mysteryPoints = 200;

  /// Questions in a row a phone may stay silent before the others stop
  /// waiting for it. A phone that is there but has no answer says so
  /// (`here`), so only a lost one ever gets this far.
  static const missesBeforeAway = 2;
}

/// القضية الغامضة, alone.
abstract final class CaseNumbers {
  /// Open from the start; each case finished opens one more.
  static const openAtStart = 2;

  /// This many wrong accusations and the culprit gets away.
  static const maxWrong = 2;

  /// For a clean solve; the hint and each wrong accusation cost one.
  static const stars = 3;
}

/// لغز اليوم
abstract final class DailyNumbers {
  static const clues = 5;

  /// Letters on the board: so many at least, and so many more than the answer.
  static const minTiles = 12;
  static const extraTiles = 4;
}

/// عالم حربوق
abstract final class HarbouqNumbers {
  /// A right answer: [points], up to [speedPoints] more for speed, [hintCost]
  /// less per hint, and never below [leastPoints].
  static const points = 100;
  static const speedPoints = 50;
  static const hintCost = 25;
  static const leastPoints = 40;

  /// Stars: none under [passShare] right answers; then by the share of the
  /// highest score.
  static const passShare = .5;
  static const twoStarsShare = .6;
  static const threeStarsShare = .8;

  /// XP for a level or a daily: so much per right answer, up to a cap.
  static const xpPerCorrect = 2;
  static const xpCorrectCap = 20;
  static const xpPerNewStar = 15;
  static const xpFirstClear = 25;

  /// The player's level n starts at [xpStep]·n·(n−1) XP: 0, 100, 300, 600…
  static const xpStep = 50;

  /// تحدي اليوم: five games, one question each, and so many hints for all of
  /// them that cost no lens.
  static const dailyQuestions = 5;
  static const dailyHints = 2;
  static const xpDaily = 30;

  /// For each day in a row, up to a week of them.
  static const xpDailyStreak = 5;
  static const dailyStreakCap = 7;

  /// A friend's challenge: for playing it, and for winning it on top.
  static const xpDuel = 15;
  static const xpDuelWin = 25;

  /// تحدي الداهية, or one game without an end: so many hearts, stars for so
  /// many solved, and each of them pays this many times the usual, with no cap.
  static const runLives = 3;
  static const runStars = [5, 10, 20];
  static const xpRunTimes = 2;

  /// العدسات: what a player starts with, what there are at least on a new day,
  /// and what تحدي اليوم brings. A hint takes one.
  static const lenses = 5;
  static const lensesADay = 3;
  static const dailyLenses = 1;

  /// What the rank «نفَس أطول» adds to every challenge.
  static const extraSeconds = 15;
}

/// Ads (GAME_DESIGN.md §9): they never interrupt play.
abstract final class AdNumbers {
  /// Never two within so many minutes of each other.
  static const gapMinutes = 10;

  /// One on the way out of every so many سهرات.
  static const everyParties = 2;

  /// One every so many levels of عالم حربوق, and none in the first few.
  static const everyLevels = 3;
  static const freeLevels = 3;
}
