import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../content/content_file.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/ink_stamp.dart';
import '../../widgets/fit.dart';
import '../../widgets/juice.dart';
import '../../widgets/medal.dart';
import '../../widgets/slab.dart';
import '../engine/game_spec.dart';
import '../harbouq_game.dart';
import '../scene/prop.dart';
import '../scene/scene_view.dart';
import '../suspects.dart';
import '../widgets/board_bar.dart';
import '../widgets/note_card.dart';

/// Where somebody can have been, with a picture that stands for it.
enum Spot {
  market('السوق', Prop.basket),
  farm('المزرعة', Prop.palm),
  camp('المخيّم', Prop.tent),
  garage('الكراج', Prop.car),
  kitchen('المطبخ', Prop.pot),
  garden('الحديقة', Prop.tree),
  mall('المول', Prop.mall),
  airport('المطار', Prop.airplane),
  station('المحطة', Prop.tram),
  pitch('الملعب', Prop.football),
  office('المكتب', Prop.building),
  cafe('المقهى', Prop.finjan),
  barn('الحظيرة', Prop.sheep),
  street('الشارع', Prop.trafficLight),
  library('المكتبة', Prop.books),
  toys('محل الألعاب', Prop.teddy);

  const Spot(this.title, this.sign);

  /// «السوق»: every one of them takes a «بـ» in front of it.
  final String title;
  final Prop sign;

  /// «بالسوق»
  String get at => 'ب$title';

  static Spot of(String id) => values.asNameMap()[id] ?? (throw FormatException('ما في مكان اسمه "$id"'));
}

/// What can be said about each of the people: where they were, what they had
/// with them, and when they came.
enum Column3 { spot, prop, turn }

/// One value of a column: [index] is its place in the list of the case (for a
/// turn, 0 is the first to come).
typedef Value = ({Column3 column, int index});

/// Something حربوق found out. [holds] says whether a solution goes with it.
@immutable
sealed class Clue {
  const Clue();

  factory Clue.fromJson(Map<String, dynamic> j) {
    Value value(String key) {
      final m = RegExp(r'^([spt])(\d)$').firstMatch(j.text(key)) ?? (throw FormatException('"$key" مش مكتوب صح'));
      return (column: Column3.values['spt'.indexOf(m[1]!)], index: int.parse(m[2]!));
    }

    int person(String key) => j[key] as int;
    return switch (j.text('clue')) {
      'is' => IsClue(person('who'), value('has'), yes: !(j['not'] as bool? ?? false)),
      'pair' => PairClue(value('a'), value('b'), yes: !(j['not'] as bool? ?? false)),
      'either' => EitherClue(person('who'), value('a'), value('b')),
      'one' => OneOfClue(person('who'), person('or'), value('has')),
      'before' => BeforeClue(value('a'), value('b'), next: j['next'] as bool? ?? false),
      'beforeMe' => BeforeMeClue(value('a'), person('who'), after: j['after'] as bool? ?? false),
      final other => throw FormatException('ما في دليل اسمه "$other"'),
    };
  }

  Map<String, dynamic> toJson();

  /// [so] has for each column the index each person has in it.
  bool holds(List<List<int>> so);

  static String _code(Value v) => '${'spt'[v.column.index]}${v.index}';

  /// The place of the person who has [v].
  static int who(List<List<int>> so, Value v) => so[v.column.index].indexOf(v.index);
}

/// «سارة كانت بالسوق»، «سارة ما كانت بالسوق»
class IsClue extends Clue {
  const IsClue(this.person, this.value, {this.yes = true});
  final int person;
  final Value value;
  final bool yes;
  @override
  bool holds(List<List<int>> so) => (so[value.column.index][person] == value.index) == yes;
  @override
  Map<String, dynamic> toJson() => {'clue': 'is', 'who': person, 'has': Clue._code(value), if (!yes) 'not': true};
}

/// «اللي كان بالسوق معه الفانوس»
class PairClue extends Clue {
  const PairClue(this.a, this.b, {this.yes = true});
  final Value a, b;
  final bool yes;
  @override
  bool holds(List<List<int>> so) => (Clue.who(so, a) == Clue.who(so, b)) == yes;
  @override
  Map<String, dynamic> toJson() => {'clue': 'pair', 'a': Clue._code(a), 'b': Clue._code(b), if (!yes) 'not': true};
}

/// «سارة كانت يا بالسوق يا بالمزرعة»
class EitherClue extends Clue {
  const EitherClue(this.person, this.a, this.b);
  final int person;
  final Value a, b;
  @override
  bool holds(List<List<int>> so) => so[a.column.index][person] == a.index || so[b.column.index][person] == b.index;
  @override
  Map<String, dynamic> toJson() => {'clue': 'either', 'who': person, 'a': Clue._code(a), 'b': Clue._code(b)};
}

/// «الفانوس مع سارة أو مع ماجد»
class OneOfClue extends Clue {
  const OneOfClue(this.person, this.other, this.value);
  final int person, other;
  final Value value;
  @override
  bool holds(List<List<int>> so) => so[value.column.index][person] == value.index || so[value.column.index][other] == value.index;
  @override
  Map<String, dynamic> toJson() => {'clue': 'one', 'who': person, 'or': other, 'has': Clue._code(value)};
}

/// «اللي معه الفانوس وصل قبل اللي كان بالسوق»
class BeforeClue extends Clue {
  const BeforeClue(this.a, this.b, {this.next = false});
  final Value a, b;

  /// With nobody in between.
  final bool next;
  @override
  bool holds(List<List<int>> so) {
    final turns = so[Column3.turn.index], first = turns[Clue.who(so, a)], second = turns[Clue.who(so, b)];
    return next ? second == first + 1 : first < second;
  }

  @override
  Map<String, dynamic> toJson() => {'clue': 'before', 'a': Clue._code(a), 'b': Clue._code(b), if (next) 'next': true};
}

/// «اللي معه الفانوس وصل قبل سارة»
class BeforeMeClue extends Clue {
  const BeforeMeClue(this.a, this.person, {this.after = false});
  final Value a;
  final int person;
  final bool after;
  @override
  bool holds(List<List<int>> so) {
    final turns = so[Column3.turn.index], other = turns[Clue.who(so, a)], mine = turns[person];
    return after ? other > mine : other < mine;
  }

  @override
  Map<String, dynamic> toJson() => {'clue': 'beforeMe', 'a': Clue._code(a), 'who': person, if (after) 'after': true};
}

/// One «اربط الخيوط»: some people, where each of them was, what each of them
/// had, perhaps when they came, and clues that leave only one way.
class ThreadsPuzzle extends HarbouqChallenge {
  ThreadsPuzzle({
    required this.id,
    required this.people,
    required this.spots,
    required this.props,
    this.order = false,
    required this.truth,
    required this.clues,
    required this.guilty,
    this.outcome,
    this.mistakes = 2,
  });

  factory ThreadsPuzzle.fromJson(Map<String, dynamic> j) {
    final people = [for (final p in j.texts('people')) Suspect.byId(p)], n = people.length;
    final truth = [for (final row in j['truth'] as List) List<int>.from(row as List)];
    final p = ThreadsPuzzle(
      id: j.text('id'),
      people: people,
      spots: [for (final s in j.texts('spots')) Spot.of(s)],
      props: [for (final s in j.texts('props')) Prop.of(s)],
      order: truth.length > 2,
      truth: truth,
      clues: [for (final c in j.objects('clues')) Clue.fromJson(c)],
      guilty: j['guilty'] as int,
      outcome: j.containsKey('outcome') ? j.text('outcome') : null,
      mistakes: j['mistakes'] as int? ?? 2,
    );
    must(p.spots.length == n && p.props.length == n, 'لازم عدد الأماكن والأغراض مثل عدد الناس');
    must(truth.every((row) => setEquals(row.toSet(), {for (var i = 0; i < n; i++) i})), 'الحل مش مكتوب صح');
    must(p.guilty >= 0 && p.guilty < n, 'الفاعل مش من الناس');
    must(p.props.toSet().intersection({for (final s in p.spots) s.sign}).isEmpty, 'في غرض صورته مثل صورة مكان');
    final all = p.solutions;
    must(all.length == 1 && p._same(all.single, truth), 'الأدلة بتترك ${all.length} حلول، ولازم واحد');
    return p;
  }

  @override
  final String id;

  final List<Suspect> people;
  final List<Spot> spots;
  final List<Prop> props;

  /// Whether it also matters when they came.
  final bool order;

  /// For each column, what each of the people has in it.
  final List<List<int>> truth;
  final List<Clue> clues;

  /// The one it was all about, and what came out about them.
  final int guilty;
  final String? outcome;
  final int mistakes;

  @override
  Map<String, dynamic> toJson() => {
    'type': HarbouqGame.threads.id,
    'id': id,
    'people': [for (final p in people) p.id],
    'spots': [for (final s in spots) s.name],
    'props': [for (final p in props) p.id],
    'truth': truth,
    'clues': [for (final c in clues) c.toJson()],
    'guilty': guilty,
    'outcome': ?outcome,
    if (mistakes != 2) 'mistakes': mistakes,
  };

  /// The same, but it was about [outcome].
  ThreadsPuzzle about(String outcome) => ThreadsPuzzle(
    id: id,
    people: people,
    spots: spots,
    props: props,
    order: order,
    truth: truth,
    clues: clues,
    guilty: guilty,
    outcome: outcome,
    mistakes: mistakes,
  );

  int get columns => order ? 3 : 2;

  bool _same(List<List<int>> a, List<List<int>> b) => [for (var i = 0; i < columns; i++) listEquals(a[i], b[i])].every((same) => same);

  /// Everything that goes with all the clues.
  late final List<List<List<int>>> solutions = _solve(clues);

  List<List<List<int>>> _solve(List<Clue> clues) {
    final ways = _orders(people.length), found = <List<List<int>>>[];
    for (final s in ways) {
      for (final p in ways) {
        if (!order) {
          final so = [s, p];
          if (clues.every((c) => c.holds(so))) found.add(so);
          continue;
        }
        for (final t in ways) {
          final so = [s, p, t];
          if (clues.every((c) => c.holds(so))) found.add(so);
        }
      }
    }
    return found;
  }

  /// Whether [clues] would be enough, too.
  bool enough(List<Clue> clues) => _solve(clues).length == 1;

  static final _known = <int, List<List<int>>>{};
  static List<List<int>> _orders(int n) => _known[n] ??= () {
    final all = <List<int>>[];
    void go(List<int> so) {
      if (so.length == n) return all.add(so);
      for (var i = 0; i < n; i++) {
        if (!so.contains(i)) go([...so, i]);
      }
    }

    go(const []);
    return all;
  }();

  static const _turns = ['أول واحد', 'الثاني', 'الثالث', 'الرابع', 'الخامس'];
  static const _herTurns = ['أول وحدة', 'الثانية', 'الثالثة', 'الرابعة', 'الخامسة'];

  /// «بالسوق»، «معه الفانوس»، «وصل الثاني»
  String _say(Value v, {required bool she}) => switch (v.column) {
    Column3.spot => '${she ? 'كانت' : 'كان'} ${spots[v.index].at}',
    Column3.prop => '${she ? 'معها' : 'معه'} ${props[v.index].title}',
    Column3.turn => she ? 'وصلت ${_herTurns[v.index]}' : 'وصل ${_turns[v.index]}',
  };

  /// «اللي كان بالسوق»
  String _that(Value v) => 'اللي ${_say(v, she: false)}';

  /// The clue as it stands on its card.
  String words(Clue clue) {
    switch (clue) {
      case IsClue(:final person, :final value, :final yes):
        final p = people[person];
        if (yes) return '${p.name} ${_say(value, she: p.she)}';
        return switch (value.column) {
          Column3.prop => '${p.name} ما ${p.she ? 'كان معها' : 'كان معه'} ${props[value.index].title}',
          _ => '${p.name} ما ${_say(value, she: p.she)}',
        };
      case PairClue(:final a, :final b, :final yes):
        if (yes) return '${_that(a)} ${_say(b, she: false)}';
        return '${_that(a)} ما ${b.column == Column3.prop ? 'كان معه ${props[b.index].title}' : _say(b, she: false)}';
      case EitherClue(:final person, :final a, :final b):
        final p = people[person];
        if (a.column == b.column && a.column == Column3.spot) return '${p.name} ${p.she ? 'كانت' : 'كان'} يا ${spots[a.index].at} يا ${spots[b.index].at}';
        if (a.column == b.column && a.column == Column3.prop) {
          return '${p.name} ${p.she ? 'معها' : 'معه'} يا ${props[a.index].title} يا ${props[b.index].title}';
        }
        return '${p.name} يا ${_say(a, she: p.she)} يا ${_say(b, she: p.she)}';
      case OneOfClue(:final person, :final other, :final value):
        final (p, o) = (people[person].name, people[other].name);
        return switch (value.column) {
          Column3.prop => '${props[value.index].title} مع $p أو مع $o',
          Column3.spot => '${_that(value)}: $p أو $o',
          Column3.turn => '${_that(value)}: $p أو $o',
        };
      case BeforeClue(:final a, :final b, :final next):
        return '${_that(a)} وصل قبل ${_that(b)}${next ? ' على طول' : ''}';
      case BeforeMeClue(:final a, :final person, :final after):
        return '${_that(a)} وصل ${after ? 'بعد' : 'قبل'} ${people[person].name}';
    }
  }

  @override
  bool get hard => people.length > 3 || order;

  @override
  String get explanation {
    final p = people[guilty];
    return '${p.name} ${_say((column: Column3.spot, index: truth[0][guilty]), she: p.she)}، و${_say((column: Column3.prop, index: truth[1][guilty]), she: p.she)}. '
        '${outcome ?? (p.she ? 'هي اللي ندوّر عليها!' : 'هو اللي ندوّر عليه!')}';
  }

  /// What the lens fills in: where the first and the last one were.
  @override
  List<String> get hints => [
    for (final i in {0, people.length - 1}) '${people[i].name} ${_say((column: Column3.spot, index: truth[0][i]), she: people[i].she)}',
  ];

  /// The people whose place is known after [shown] hints.
  List<int> known(int shown) => {0, people.length - 1}.take(shown).toList();
}

class ThreadsSpec extends GameSpec<ThreadsPuzzle> {
  const ThreadsSpec();

  @override
  HarbouqGame get game => HarbouqGame.threads;

  @override
  bool get tall => true;

  @override
  ThreadsPuzzle parse(Map<String, dynamic> json) => ThreadsPuzzle.fromJson(json);

  @override
  Widget build(BuildContext context, ThreadsPuzzle challenge, ChallengeHandle handle) =>
      _ThreadsView(key: ValueKey(challenge.id), puzzle: challenge, handle: handle);
}

class _ThreadsView extends StatefulWidget {
  const _ThreadsView({super.key, required this.puzzle, required this.handle});
  final ThreadsPuzzle puzzle;
  final ChallengeHandle handle;

  @override
  State<_ThreadsView> createState() => _ThreadsViewState();
}

class _ThreadsViewState extends State<_ThreadsView> {
  /// What the player put down so far, for each column and person.
  late final _so = [for (var c = 0; c < _p.columns; c++) List<int?>.filled(_p.people.length, null)];

  /// The place that is being filled.
  late (int column, int person)? _at = (0, 0);

  /// Clues that are used up.
  final _done = <int>{};
  int _mistakes = 0;
  int get _allowed => _p.mistakes + widget.handle.spare;
  final _shake = ShakeController();

  ThreadsPuzzle get _p => widget.puzzle;
  bool get _full => _so.every((c) => c.every((v) => v != null));

  /// Those the lens has filled stay as they are.
  bool _fixed(int column, int person) => column == 0 && _p.known(widget.handle.hints).contains(person);

  @override
  void didUpdateWidget(_ThreadsView old) {
    super.didUpdateWidget(old);
    if (widget.handle.hints == old.handle.hints) return;
    for (final i in _p.known(widget.handle.hints)) {
      _put(0, i, _p.truth[0][i]);
    }
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  /// [value] can only be with one of them.
  void _put(int column, int person, int value) {
    final before = _so[column].indexOf(value);
    if (before >= 0) _so[column][before] = null;
    _so[column][person] = value;
  }

  void _pick(int value) {
    final at = _at;
    if (at == null || widget.handle.answered) return;
    final (column, person) = at;
    final had = _so[column].indexOf(value);
    if (had >= 0 && _fixed(column, had)) return;
    Sfx.instance
      ..play(Sound.link)
      ..tap();
    setState(() {
      if (_so[column][person] == value) {
        _so[column][person] = null;
        return;
      }
      _put(column, person, value);
      // On to the next one in the row that is empty.
      _at = null;
      for (var i = 0; i < _p.people.length && _at == null; i++) {
        final k = (person + i) % _p.people.length;
        for (var c = 0; c < _p.columns; c++) {
          if (_so[c][k] == null) {
            _at = (c, k);
            break;
          }
        }
      }
    });
  }

  void _check() {
    if (widget.handle.answered) return;
    var wrong = 0;
    for (var c = 0; c < _p.columns; c++) {
      for (var i = 0; i < _p.people.length; i++) {
        if (_so[c][i] != _p.truth[c][i]) wrong++;
      }
    }
    if (wrong == 0) return widget.handle.answer(true);
    _mistakes++;
    Sfx.instance
      ..play(Sound.wrong)
      ..medium();
    _shake.shake();
    setState(() => _said = wrong == 2 ? 'في خيطين غلط' : 'في $wrong خيوط غلط');
    if (_mistakes > _allowed) widget.handle.answer(false);
  }

  /// What came out of the last try.
  String? _said;

  @override
  Widget build(BuildContext context) {
    final p = _p, answered = widget.handle.answered;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 2),
        // Once it is answered there is nothing left to count, and less room.
        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.bottomCenter,
          child: answered
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: BoardBar(
                    label: 'الخيوط',
                    found: [for (final c in _so) ...c.nonNulls].length,
                    of: p.columns * p.people.length,
                    left: max(0, _allowed - _mistakes),
                  ),
                ),
        ),
        NoteCard(
          color: const Color(0xFF2E9A44),
          label: 'الأدلة',
          art: GameArt.magnifier,
          padding: const EdgeInsets.fromLTRB(9, 17, 9, 2),
          child: Column(
            children: [
              for (final (i, c) in p.clues.indexed)
                _ClueRow(
                  text: p.words(c),
                  done: _done.contains(i),
                  onTap: answered
                      ? null
                      : () {
                          Sfx.instance.play(Sound.pop);
                          setState(() => _done.remove(i) || _done.add(i));
                        },
                ).animate(delay: (70 * i).ms).fadeIn(duration: 180.ms).slideX(begin: .08),
            ],
          ),
        ),
        const SizedBox(height: 7),
        Shaker(
          controller: _shake,
          child: Row(
            spacing: p.people.length > 3 ? 5 : 7,
            children: [
              for (final (i, who) in p.people.indexed)
                Expanded(
                  child: _Person(
                    key: i == p.guilty ? widget.handle.place : null,
                    who: who,
                    guilty: answered && i == p.guilty,
                    slots: [
                      for (var c = 0; c < p.columns; c++)
                        _Slot(
                          face: _faceOf(c, answered ? p.truth[c][i] : _so[c][i], she: who.she),
                          empty: const ['وين؟', 'معه؟', 'متى؟'][c].replaceFirst('معه', who.she ? 'معها' : 'معه'),
                          high: p.people.length < 4
                              ? 38
                              : ([for (final s in p.spots) s.title, for (final x in p.props) x.title].any((t) => t.contains(' ')) ? 51 : 42),
                          narrow: p.people.length > 3,
                          lit: !answered && _at == (c, i),
                          good: answered ? _so[c][i] == p.truth[c][i] : null,
                          fixed: _fixed(c, i),
                          onTap: answered || _fixed(c, i)
                              ? null
                              : () {
                                  Sfx.instance.play(Sound.pop);
                                  setState(() => _at = (c, i));
                                },
                        ),
                    ],
                  ).animate(delay: (60 * i).ms).fadeIn(duration: 160.ms).slideY(begin: .12, curve: Curves.easeOutBack),
                ),
            ],
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          child: answered ? const SizedBox(width: double.infinity, height: 3) : Padding(padding: const EdgeInsets.only(top: 7), child: _tray()),
        ),
      ],
    );
  }

  _Face? _faceOf(int column, int? value, {bool she = false}) => value == null
      ? null
      : switch (Column3.values[column]) {
          Column3.spot => _Face(_p.spots[value].title, _p.spots[value].sign, null),
          Column3.prop => _Face(_p.props[value].title, _p.props[value], null),
          Column3.turn => _Face((she ? ThreadsPuzzle._herTurns : ThreadsPuzzle._turns)[value], null, value + 1),
        };

  /// What can go into the place that is being filled, or the button when there
  /// is none left.
  Widget _tray() {
    final said = _said;
    return Column(
      spacing: 6,
      children: [
        if (_at case (final column, final person))
          Row(
            spacing: 6,
            children: [
              for (var v = 0; v < _p.people.length; v++)
                Expanded(
                  child: _Option(
                    face: _faceOf(column, v, she: _p.people[person].she)!,
                    here: _so[column][person] == v,
                    used: _so[column].contains(v),
                    onTap: () => _pick(v),
                  ),
                ),
            ],
          ).animate(key: ValueKey('$column.$person')).fadeIn(duration: 130.ms).slideY(begin: .12, curve: Curves.easeOutCubic),
        if (_full)
          PressSlab(
            look: SlabLook.gold,
            quiet: true,
            radius: 18,
            onTap: _check,
            padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 3),
            child: Text('اربط الخيوط!', style: AppText.big.copyWith(fontSize: 24, height: 1.4, color: AppColors.ink)),
          ).animate().fadeIn(duration: 140.ms).scale(begin: const Offset(.8, .8), curve: Curves.easeOutBack),
        if (said != null && _full) Text(said, style: AppText.body.copyWith(fontSize: 16, color: const Color(0xFFFF9BA0))),
      ],
    );
  }
}

/// A place, a thing or a turn: its name and its picture.
@immutable
class _Face {
  const _Face(this.title, this.picture, this.number);
  final String title;
  final Prop? picture;
  final int? number;

  Widget sign(double size) => picture == null ? Medal.text('$number', size: size * 1.06) : PropPicture(picture!, size: size);
}

/// One clue; a tap strikes it out.
class _ClueRow extends StatelessWidget {
  const _ClueRow({required this.text, required this.done, required this.onTap});
  final String text;
  final bool done;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        children: [
          Icon(
            done ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
            size: 19,
            color: done ? const Color(0xFF13A57F) : const Color(0xFFB08A5A),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                text,
                style: AppText.body.copyWith(
                  fontSize: 16,
                  height: 1.3,
                  fontWeight: FontWeight.w800,
                  color: done ? const Color(0xFFA9967B) : AppColors.ink,
                  decoration: done ? TextDecoration.lineThrough : null,
                  decorationColor: const Color(0xFFA9967B),
                  decorationThickness: 2,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Somebody in the line-up, and under them what is known about them.
class _Person extends StatelessWidget {
  const _Person({super.key, required this.who, required this.slots, required this.guilty});
  final Suspect who;
  final List<Widget> slots;
  final bool guilty;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      Slab(
        look: guilty ? SlabLook.wrong : SlabLook.night,
        rim: guilty ? AppColors.gold : null,
        radius: 17,
        depth: 3,
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
        child: Column(
          children: [
            SuspectPhoto(suspect: who, size: 48),
            SizedBox(
              height: 21,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(who.name, style: AppText.big.copyWith(fontSize: 17, height: 1.25, color: guilty ? Colors.white : AppColors.gold)),
              ),
            ),
            Column(spacing: 4, children: slots),
          ],
        ),
      ),
      if (guilty)
        PositionedDirectional(
          top: -8,
          start: 2,
          child: Transform.rotate(
            angle: -.14,
            child: InkStamp(who.she ? 'هي!' : 'هو!', size: 21),
          ).animate(delay: 350.ms).fadeIn(duration: 90.ms).scale(begin: const Offset(2.4, 2.4), curve: Curves.easeInCubic, duration: 220.ms),
        ),
    ],
  );
}

/// A place for something that has to be found out.
class _Slot extends StatelessWidget {
  const _Slot({
    required this.face,
    required this.empty,
    required this.high,
    required this.narrow,
    required this.lit,
    required this.good,
    required this.fixed,
    required this.onTap,
  });
  final _Face? face;
  final String empty;
  final double high;

  /// There is no room for the name beside the picture.
  final bool narrow;

  /// It is being filled.
  final bool lit;

  /// Whether what the player put there was right, once that is known.
  final bool? good;

  /// It is right for sure.
  final bool fixed;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final face = this.face;
    final look = lit
        ? SlabLook.gold
        : good == true || fixed
        ? SlabLook.right
        : face == null
        ? SlabLook.off
        : SlabLook.violet;
    return PressSlab(
      look: look,
      rim: good == false ? const Color(0xFFFF8E94) : null,
      quiet: true,
      radius: 13,
      depth: 4,
      onTap: onTap,
      child: SizedBox(
        height: high,
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: switch (face) {
            null => Center(
              child: Text(empty, style: AppText.big.copyWith(fontSize: 18, height: 1.3, color: lit ? AppColors.ink : SlabLook.off.text)),
            ),
            final face when narrow => Column(
              children: [
                face.sign(23),
                Expanded(child: _name(face, look, 14.5)),
              ],
            ),
            final face => Row(
              spacing: 2,
              children: [
                face.sign(30),
                Expanded(child: _name(face, look, 15)),
              ],
            ),
          },
        ),
      ),
    );
  }

  Widget _name(_Face face, SlabLook look, double size) => Center(
    child: FitText(
      face.title,
      style: AppText.small.copyWith(fontSize: size, height: 1.15, fontWeight: FontWeight.w800, color: look.text),
    ),
  );
}

/// Something to put there.
class _Option extends StatelessWidget {
  const _Option({required this.face, required this.here, required this.used, required this.onTap});
  final _Face face;

  /// It is what stands there now; or it is with somebody already.
  final bool here, used;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PressSlab(
    look: here ? SlabLook.right : (used ? SlabLook.off : SlabLook.paper),
    quiet: true,
    radius: 15,
    onTap: onTap,
    padding: const EdgeInsets.fromLTRB(4, 3, 4, 1),
    child: Column(
      children: [
        Opacity(
          opacity: used && !here ? .5 : 1,
          child: SizedBox(height: 40, child: Center(child: face.sign(40))),
        ),
        SizedBox(
          height: 20,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              face.title,
              style: AppText.small.copyWith(
                fontSize: 14,
                height: 1.3,
                fontWeight: FontWeight.w800,
                color: here ? Colors.white : (used ? SlabLook.off.text : AppColors.ink),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
