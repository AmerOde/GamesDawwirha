import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../content/content_file.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../widgets/juice.dart';
import '../../widgets/slab.dart';
import '../../widgets/still_paint.dart';
import '../engine/game_spec.dart';
import '../harbouq_game.dart';
import '../scene/prop.dart';
import '../scene/scene_view.dart';
import '../widgets/board_bar.dart';
import '../widgets/note_card.dart';

/// The letters there are keys for, in the order of the alphabet.
const cipherKeys = [
  'ا',
  'ب',
  'ت',
  'ث',
  'ج',
  'ح',
  'خ',
  'د',
  'ذ',
  'ر',
  'ز',
  'س',
  'ش',
  'ص',
  'ض',
  'ط',
  'ظ',
  'ع',
  'غ',
  'ف',
  'ق',
  'ك',
  'ل',
  'م',
  'ن',
  'ه',
  'و',
  'ي',
  'ة',
  'ء',
];

/// The key a letter is found under: «أ» is an «ا» with a hat on.
String cipherKeyOf(String letter) => switch (letter) {
  'أ' || 'إ' || 'آ' => 'ا',
  'ى' || 'ئ' => 'ي',
  'ؤ' => 'و',
  _ => letter,
};

/// Who wrote it: it stands on the note.
enum CipherFrom {
  thief('رسالة الملثّم'),
  proverb('مثل مشفّر'),
  riddle('لغز مشفّر'),
  fact('معلومة مشفّرة');

  const CipherFrom(this.title);
  final String title;
}

/// One «فك الشفرة»: a sentence with a picture in place of each letter, always
/// the same one for the same letter.
class CipherPuzzle extends HarbouqChallenge {
  CipherPuzzle({
    required this.id,
    required this.text,
    this.given = const {},
    required this.meaning,
    this.from = CipherFrom.thief,
    this.mistakes = 3,
    this.hard = false,
  });

  factory CipherPuzzle.fromJson(Map<String, dynamic> j) {
    final text = j.text('text'), given = {for (final c in (j['given'] as String? ?? '').split('')) cipherKeyOf(c)};
    final puzzle = CipherPuzzle(
      id: j.text('id'),
      text: text,
      given: given,
      meaning: j.text('meaning'),
      from: CipherFrom.values.asNameMap()[j['from'] ?? 'thief'] ?? (throw FormatException('ما في نوع رسالة اسمه "${j['from']}"')),
      mistakes: j['mistakes'] as int? ?? 3,
      hard: j['hard'] as bool? ?? false,
    );
    must(text.split('').every((c) => c == ' ' || cipherKeys.contains(cipherKeyOf(c))), 'الجملة لازم تكون حروف عربية ومسافات بس');
    must(puzzle.letters.length <= signs.length, 'الجملة فيها حروف كثيرة');
    must(puzzle.rows <= _most, 'الجملة طويلة، ما بتوسع عالشاشة');
    must(puzzle.letters.difference(given).isNotEmpty, 'كل الحروف مكشوفة');
    return puzzle;
  }

  @override
  final String id;
  final String text;

  /// The letters that are known from the start.
  final Set<String> given;

  /// What it says or where it leads: shown when it is solved.
  final String meaning;
  final CipherFrom from;
  final int mistakes;
  @override
  final bool hard;

  @override
  Map<String, dynamic> toJson() => {
    'type': HarbouqGame.cipher.id,
    'id': id,
    'text': text,
    if (given.isNotEmpty) 'given': given.join(),
    'meaning': meaning,
    if (from != CipherFrom.thief) 'from': from.name,
    if (mistakes != 3) 'mistakes': mistakes,
    if (hard) 'hard': true,
  };

  /// The words, each as its letters.
  late final List<List<String>> words = [
    for (final w in text.split(' '))
      if (w.isNotEmpty) w.split(''),
  ];

  /// Every key that is in it, in the order they first come.
  late final Set<String> letters = {
    for (final w in words)
      for (final c in w) cipherKeyOf(c),
  };

  /// How many lines it takes, of which there is room for [_most].
  int get rows {
    var rows = 1, at = 0.0;
    final cell = min(_CipherViewState.widest, _wide / words.map((w) => w.length).reduce(max));
    for (final w in words) {
      final long = w.length * cell, from = at == 0 ? 0.0 : at + _CipherViewState.gap;
      if (from + long <= _wide + .5) {
        at = from + long;
      } else {
        rows++;
        at = long;
      }
    }
    return rows;
  }

  static const _most = 4, _wide = 284.0;

  int countOf(String key) => [
    for (final w in words)
      for (final c in w)
        if (cipherKeyOf(c) == key) c,
  ].length;

  /// Pictures that nobody takes for one another, however small they are.
  static const signs = [
    Prop.camel, Prop.falcon, Prop.dallah, Prop.lantern, Prop.palm, Prop.cactus, Prop.moon, Prop.star, Prop.sun, Prop.drum, Prop.oldKey, Prop.pot, //
    Prop.tent, Prop.football, Prop.watermelon, Prop.grapes, Prop.cookie, Prop.tulip, Prop.camera, Prop.envelope, Prop.cat, Prop.rooster, Prop.sheep, //
    Prop.guitar, Prop.topHat, Prop.airplane, Prop.balloon, Prop.gift, Prop.finjan, Prop.car,
  ];

  /// The picture of each letter: others in every message, always the same in
  /// one.
  late final Map<String, Prop> signOf = () {
    final mixed = [...signs]..shuffle(Random(text.codeUnits.fold<int>(17, (a, c) => (a * 31 + c) & 0x3FFFFFFF)));
    return {for (final (i, k) in letters.indexed) k: mixed[i]};
  }();

  @override
  String get explanation => '«$text»\n$meaning';

  @override
  List<String> get hints => const ['كشفت لك الحرف اللي اخترته', 'وهذا حرف ثاني، والباقي عليك'];
}

class CipherSpec extends GameSpec<CipherPuzzle> {
  const CipherSpec();

  @override
  HarbouqGame get game => HarbouqGame.cipher;

  @override
  bool get tall => true;

  @override
  CipherPuzzle parse(Map<String, dynamic> json) => CipherPuzzle.fromJson(json);

  @override
  Widget build(BuildContext context, CipherPuzzle challenge, ChallengeHandle handle) =>
      _CipherView(key: ValueKey(challenge.id), puzzle: challenge, handle: handle);
}

class _CipherView extends StatefulWidget {
  const _CipherView({super.key, required this.puzzle, required this.handle});
  final CipherPuzzle puzzle;
  final ChallengeHandle handle;

  @override
  State<_CipherView> createState() => _CipherViewState();
}

class _CipherViewState extends State<_CipherView> {
  /// Of a letter, and between two words.
  static const widest = 33.0, gap = 13.0;

  late final _known = {...widget.puzzle.given.intersection(widget.puzzle.letters)};

  /// The letter whose picture is being asked about.
  late String _at = _next();

  /// The keys that were tried for a picture and are not it.
  final _not = <String, Set<String>>{};
  int _mistakes = 0;
  int get _allowed => _p.mistakes + widget.handle.spare;
  final _shake = ShakeController();

  CipherPuzzle get _p => widget.puzzle;

  /// The first one after [from] in the text that is not known yet.
  String _next([String? from]) {
    final all = [
      for (final w in _p.words)
        for (final c in w) cipherKeyOf(c),
    ];
    final start = from == null ? 0 : all.indexOf(from);
    for (var i = 0; i < all.length; i++) {
      final k = all[(start + i) % all.length];
      if (!_known.contains(k)) return k;
    }
    return all.first;
  }

  @override
  void didUpdateWidget(_CipherView old) {
    super.didUpdateWidget(old);
    if (widget.handle.hints > old.handle.hints && !widget.handle.answered) WidgetsBinding.instance.addPostFrameCallback((_) => _read(_at));
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  void _pick(String key) {
    if (widget.handle.answered || _known.contains(key)) return;
    Sfx.instance
      ..play(Sound.pop)
      ..tap();
    setState(() => _at = key);
  }

  /// The picture of [key] turns into its letter, wherever it is.
  void _read(String key) {
    if (!mounted || widget.handle.answered || !_known.add(key)) return;
    Sfx.instance
      ..play(Sound.decode)
      ..tap();
    final done = _known.length == _p.letters.length;
    setState(() {
      if (!done) _at = _next(key);
    });
    if (done) widget.handle.answer(true);
  }

  void _type(String key) {
    if (widget.handle.answered || _known.contains(key) || (_not[_at]?.contains(key) ?? false)) return;
    if (key == _at) return _read(key);
    _mistakes++;
    Sfx.instance
      ..play(Sound.wrong)
      ..medium();
    _shake.shake(.6);
    setState(() => (_not[_at] ??= {}).add(key));
    if (_mistakes > _allowed) widget.handle.answer(false);
  }

  @override
  Widget build(BuildContext context) {
    final p = _p, answered = widget.handle.answered;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 2),
        BoardBar(label: 'الحروف', found: _known.length, of: p.letters.length, left: max(0, _allowed - _mistakes)),
        const SizedBox(height: 6),
        Shaker(
          controller: _shake,
          child: NoteCard(
            color: const Color(0xFF7A3FC4),
            label: p.from.title,
            padding: const EdgeInsets.fromLTRB(9, 20, 9, 8),
            child: LayoutBuilder(builder: (context, box) => _sentence(box.maxWidth, answered)),
          ),
        ).animate().fadeIn(duration: 200.ms).slideY(begin: -.1, curve: Curves.easeOutBack),
        AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          child: answered
              ? const SizedBox(width: double.infinity, height: 4)
              : Padding(
                  padding: const EdgeInsets.only(top: 9),
                  child: Column(children: [_asked(), const SizedBox(height: 7), _keyboard()]),
                ),
        ),
      ],
    );
  }

  Widget _sentence(double wide, bool answered) {
    final longest = _p.words.map((w) => w.length).reduce(max);
    final cell = min(widest, wide / longest);
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: gap,
        runSpacing: _p.rows > 3 ? 4 : 7,
        children: [
          for (final (i, w) in _p.words.indexed)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (k, letter) in w.indexed)
                  _Cell(
                    key: ValueKey('$i.$k'),
                    letter: letter,
                    sign: _p.signOf[cipherKeyOf(letter)]!,
                    wide: cell,
                    known: _known.contains(cipherKeyOf(letter)),
                    missed: answered && !_known.contains(cipherKeyOf(letter)),
                    lit: !answered && cipherKeyOf(letter) == _at,
                    whole: w.every((c) => _known.contains(cipherKeyOf(c))),
                    onTap: () => _pick(cipherKeyOf(letter)),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  /// The picture it is about, and how often it is there.
  Widget _asked() => Slab(
    look: SlabLook.night,
    radius: 16,
    depth: 3,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PropPicture(_p.signOf[_at]!, size: 36).animate(key: ValueKey(_at)).scale(begin: const Offset(.5, .5), duration: 260.ms, curve: Curves.easeOutBack),
        const SizedBox(width: 9),
        Text('وش الحرف؟', style: AppText.big.copyWith(fontSize: 21, height: 1.4, color: AppColors.gold)),
        const SizedBox(width: 12),
        Text(switch (_p.countOf(_at)) {
          1 => 'مرة وحدة',
          2 => 'مرتين',
          final n && < 11 => '$n مرات',
          final n => '$n مرة',
        }, style: AppText.small.copyWith(fontSize: 15, color: AppColors.cream)),
      ],
    ),
  );

  Widget _keyboard() => Column(
    spacing: 5,
    children: [
      for (var row = 0; row < 3; row++)
        Row(
          spacing: 4,
          children: [
            for (final key in cipherKeys.skip(row * 10).take(10))
              Expanded(
                child: _Key(key, used: _known.contains(key), not: _not[_at]?.contains(key) ?? false, onTap: () => _type(key)),
              ),
          ],
        ),
    ],
  );
}

/// The place of one letter: the picture it is written as, and over it the
/// letter, once it is known.
class _Cell extends StatelessWidget {
  const _Cell({
    super.key,
    required this.letter,
    required this.sign,
    required this.wide,
    required this.known,
    required this.missed,
    required this.lit,
    required this.whole,
    required this.onTap,
  });
  final String letter;
  final Prop sign;
  final double wide;
  final bool known;

  /// It never came out.
  final bool missed;

  /// It is asked about.
  final bool lit;

  /// All of its word is known.
  final bool whole;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: known || missed ? null : onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1.2),
      child: StillPaint(
        painter: _CellPainter(lit ? _Look.lit : (missed ? _Look.missed : (whole ? _Look.whole : (known ? _Look.known : _Look.empty)))),
        child: SizedBox(
          width: wide - 2.4,
          height: 52,
          child: Column(
            children: [
              SizedBox(
                height: 27,
                child: known || missed
                    ? Text(
                        letter,
                        textScaler: TextScaler.noScaling,
                        style: AppText.big.copyWith(
                          fontSize: 24,
                          height: 1.2,
                          color: missed ? const Color(0xFFD9364A) : (whole ? const Color(0xFF0B6B52) : AppColors.ink),
                        ),
                      ).animate(key: ValueKey(missed)).scale(begin: const Offset(1.9, 1.9), duration: 260.ms, curve: Curves.easeOutBack).fadeIn(duration: 90.ms)
                    : null,
              ),
              PropPicture(sign, size: min(24, wide - 5)),
            ],
          ),
        ),
      ),
    ),
  );
}

enum _Look { empty, lit, known, whole, missed }

class _CellPainter extends StillPainter {
  const _CellPainter(this.look);
  final _Look look;

  @override
  void paint(Canvas canvas, Size size) {
    final all = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8));
    final (Color fill, Color line) = switch (look) {
      _Look.empty => (const Color(0x17A35A08), const Color(0x59A35A08)),
      _Look.lit => (const Color(0xFFFFE08A), const Color(0xFFE08A12)),
      _Look.known => (const Color(0x22482594), const Color(0x59482594)),
      _Look.whole => (const Color(0x3A13B58F), const Color(0x9913B58F)),
      _Look.missed => (const Color(0x24E93F52), const Color(0x99E93F52)),
    };
    canvas
      ..drawRRect(all, Paint()..color = fill)
      ..drawRRect(
        all.deflate(.8),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = look == _Look.lit ? 2.4 : 1.4
          ..color = line,
      )
      // The line the letter is written on.
      ..drawLine(
        Offset(5, 27.5),
        Offset(size.width - 5, 27.5),
        Paint()
          ..strokeWidth = 1.6
          ..color = line,
      );
  }

  @override
  Object get traits => look;
}

/// One key: a letter that can still be somewhere, or is known already.
class _Key extends StatelessWidget {
  const _Key(this.letter, {required this.used, required this.not, required this.onTap});
  final String letter;

  /// It has its place already.
  final bool used;

  /// It is not behind this picture.
  final bool not;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PressSlab(
    look: used || not ? SlabLook.off : SlabLook.paper,
    rim: not ? const Color(0xFFE93F52) : null,
    radius: 10,
    depth: 4,
    quiet: true,
    onTap: used || not ? null : onTap,
    child: SizedBox(
      height: 31,
      child: Center(
        child: Text(
          letter,
          textScaler: TextScaler.noScaling,
          style: AppText.big.copyWith(fontSize: 22, height: 1.15, color: used || not ? SlabLook.off.text : AppColors.ink),
        ),
      ),
    ),
  );
}
