import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../core/theme.dart';
import '../harbouq/widgets/evidence_board.dart';
import '../harbouq/widgets/testimony.dart';
import '../harbouq/widgets/thing.dart';
import '../widgets/game_icon.dart';
import '../widgets/ink_stamp.dart';
import '../widgets/medal.dart';
import '../widgets/paper.dart';
import '../widgets/show_card.dart';
import '../widgets/slab.dart';
import '../widgets/still_paint.dart';
import '../widgets/woven_title.dart';
import 'case_file.dart';

/// The ground behind each one of those who are suspected.
const suspectColors = [AppColors.orange, AppColors.turquoise, AppColors.gold, AppColors.coral];

/// Somebody in front of the wall that shows how tall they are. It takes all of
/// the room there is.
class LineUpWall extends StatelessWidget {
  const LineUpWall({super.key, required this.suspect, required this.color});
  final Suspect suspect;
  final Color color;

  @override
  Widget build(BuildContext context) => StillPaint(
    painter: _WallPainter(color),
    child: Center(
      child: FractionallySizedBox(
        widthFactor: .8,
        heightFactor: .76,
        child: FittedBox(child: Text(suspect.emoji, style: const TextStyle(fontSize: 60, height: 1.2))),
      ),
    ),
  );
}

class _WallPainter extends StillPainter {
  const _WallPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size, step = size.height / 6, line = Paint()..color = Colors.white.withValues(alpha: .3);
    canvas.drawRect(
      box,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(color, Colors.white, .3)!, color, SlabLook.deep(color, .72)],
          stops: const [0, .55, 1],
        ).createShader(box),
    );
    for (var i = 1; i < 6; i++) {
      canvas
        ..drawRect(Rect.fromLTWH(0, i * step, size.width, max(1, size.height * .012)), line)
        // The marks between the lines.
        ..drawRect(Rect.fromLTWH(0, (i - .5) * step, size.width * .1, max(1, size.height * .012)), line);
    }
  }

  @override
  Object get traits => color;

  @override
  double over(Size size) => 0;
}

/// The photo of somebody that the police took.
class MugShot extends StatelessWidget {
  const MugShot({super.key, required this.suspect, required this.color, this.size = 64, this.dim = false});
  final Suspect suspect;
  final Color color;
  final double size;
  final bool dim;

  @override
  Widget build(BuildContext context) => PaperPhoto(
    size: size,
    dim: dim,
    child: LineUpWall(suspect: suspect, color: color),
  );
}

/// A photo of what a case is about.
class CasePhoto extends StatelessWidget {
  const CasePhoto(this.file, {super.key, this.size = 64, this.closed = false});
  final CaseFile file;
  final double size;

  /// Nobody may see it yet.
  final bool closed;

  @override
  Widget build(BuildContext context) => PaperPhoto(
    size: size,
    dim: closed,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(colors: closed ? const [Color(0xFF7D6BAA), Color(0xFF46366F)] : const [Color(0xFFA77CF0), Color(0xFF4A2696)], radius: .75),
      ),
      child: Center(
        child: closed ? Icon(Icons.lock_rounded, size: size * .5, color: const Color(0xFFE9DDF8)) : Thing(file.emoji, size: size * .64),
      ),
    ),
  );
}

/// What is known for sure, on notes that are pinned to a board.
class ClueBoard extends StatelessWidget {
  const ClueBoard(this.evidence, {super.key});
  final List<Evidence> evidence;

  static const _papers = [Color(0xFFFFF8E8), Color(0xFFFFEFB4), Color(0xFFE6F3F1)], _turns = [-.011, .009, -.007];

  @override
  Widget build(BuildContext context) {
    final painted = Thing.allPainted([for (final e in evidence) e.emoji]);
    return CorkBoard(
      title: 'الأدلة',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(11, CorkBoard.under + 10, 11, 11),
        child: Column(
          spacing: 11,
          children: [
            for (final (i, e) in evidence.indexed)
              Transform.rotate(
                angle: _turns[i % _turns.length],
                child: StillPaint(
                  painter: PaperPainter(radius: 7, color: _papers[i % _papers.length], pin: Pin.colors[i % Pin.colors.length]),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 11, 10, 6),
                    child: Row(
                      children: [
                        Thing(e.emoji, size: 34, painted: painted),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Text(
                            e.text,
                            style: AppText.body.copyWith(color: AppColors.ink, fontSize: 17, height: 1.35, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ).animate(delay: (90 * i).ms).fadeIn(duration: 140.ms).scale(begin: const Offset(1.12, 1.12), curve: Curves.easeOutBack, duration: 340.ms),
          ],
        ),
      ),
    );
  }
}

/// What somebody says about it.
class StatementCard extends StatelessWidget {
  const StatementCard({super.key, required this.suspect, required this.color, this.cleared = false});
  final Suspect suspect;
  final Color color;

  /// It was not them.
  final bool cleared;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      Testimony(
        photo: MugShot(suspect: suspect, color: color, size: Testimony.size, dim: cleared),
        name: suspect.name,
        color: Color.lerp(color, Colors.white, .18)!,
        role: suspect.role,
        says: suspect.statement,
        quiet: cleared,
      ),
      if (cleared)
        PositionedDirectional(
          top: -6,
          end: 8,
          child: Transform.rotate(angle: -.12, child: const InkStamp('بريء', size: 21, ink: InkStamp.green)),
        ),
    ],
  );
}

/// Those who are suspected, on a board: one of them is to be picked.
class SuspectBoard extends StatelessWidget {
  const SuspectBoard({super.key, required this.suspects, required this.colorOf, this.cleared = const {}, required this.onTap});
  final List<Suspect> suspects;
  final Color Function(Suspect) colorOf;

  /// The ids of those who were accused, and did not do it.
  final Set<String> cleared;
  final ValueChanged<Suspect> onTap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) => Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: room.maxWidth,
          child: EvidenceBoard(
            title: 'مين اللي سواها؟',
            count: suspects.length,
            photo: (i) {
              final s = suspects[i], out = cleared.contains(s.id);
              return PinnedPhoto(
                key: ValueKey('suspect-${s.id}'),
                picture: LineUpWall(suspect: s, color: colorOf(s)),
                title: s.name,
                turn: const [1.3, -1.5, -1.1, 1.4][i % 4],
                stamp: out ? 'بريء' : null,
                ink: InkStamp.green,
                onTap: out ? null : () => onTap(s),
                below: Text(s.role, style: AppText.small.copyWith(fontSize: 15, height: 1.2, color: const Color(0xFF7A5A3A))),
              );
            },
          ),
        ),
      ),
    ),
  );
}

/// Who somebody accused, and whether that was right.
class AccusedRow extends StatelessWidget {
  const AccusedRow({super.key, required this.face, required this.name, required this.picked, required this.color, required this.right});

  /// Of the one who accuses, 42 across.
  final Widget face;
  final String name;
  final Suspect picked;

  /// That of whom they [picked].
  final Color color;
  final bool right;

  @override
  Widget build(BuildContext context) => Slab(
    look: right ? SlabLook.violet : SlabLook.off,
    rim: right ? AppColors.gold : null,
    radius: 18,
    padding: const EdgeInsets.fromLTRB(9, 4, 8, 4),
    child: Row(
      children: [
        face,
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(name, style: AppText.big.copyWith(fontSize: 19, height: 1.25)),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('اتّهم ${picked.name}', style: AppText.small.copyWith(fontSize: 14.5, height: 1.3)),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        MugShot(suspect: picked, color: color, size: 44),
        const SizedBox(width: 9),
        Medal.icon(right ? Icons.check_rounded : Icons.close_rounded, size: 34, look: right ? SlabLook.right : SlabLook.wrong),
      ],
    ),
  );
}

/// Who it was, and what gave them away.
class CulpritFacts extends StatelessWidget {
  const CulpritFacts({super.key, required this.suspect, required this.color, required this.solution, required this.caught});
  final Suspect suspect;
  final Color color;
  final String solution;

  /// Whether somebody found out.
  final bool caught;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 12,
    children: [
      Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              Transform.rotate(
                angle: .05,
                child: MugShot(suspect: suspect, color: color, size: 104),
              ),
              if (caught)
                Positioned(
                  bottom: -7,
                  child: Transform.rotate(
                    angle: -.13,
                    child: const InkStamp('تم القبض', size: 20),
                  ).animate(delay: 700.ms).fadeIn(duration: 90.ms).scale(begin: const Offset(2.4, 2.4), curve: Curves.easeInCubic, duration: 220.ms),
                ),
            ],
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(suspect.name, style: AppText.logo.copyWith(fontSize: 40, height: 1.25, color: AppColors.ink)),
                ),
                Text(suspect.role, style: AppText.small.copyWith(fontSize: 16, color: WovenTitle.ink)),
              ],
            ),
          ),
        ],
      ),
      DecoratedBox(
        decoration: BoxDecoration(color: const Color(0x1FA35A08), borderRadius: BorderRadius.circular(14)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 7, 12, 8),
          child: Text(
            solution,
            style: AppText.body.copyWith(color: AppColors.ink, fontSize: 17, height: 1.45, fontWeight: FontWeight.w800),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ],
  );
}

/// The end of a case for a group.
class CulpritCard extends StatelessWidget {
  const CulpritCard({super.key, required this.suspect, required this.color, required this.solution, required this.caught});
  final Suspect suspect;
  final Color color;
  final String solution;
  final bool caught;

  @override
  Widget build(BuildContext context) => TopicCard(
    color: const Color(0xFFD9404F),
    label: 'انكشفت الحقيقة!',
    art: GameArt.magnifier,
    fit: CardFit.hug,
    padding: const EdgeInsets.fromLTRB(14, 16, 14, 8),
    child: CulpritFacts(suspect: suspect, color: color, solution: solution, caught: caught),
  ).animate(delay: 150.ms).fadeIn(duration: 200.ms).scale(begin: const Offset(.85, .85), curve: Curves.easeOutBack, duration: 420.ms);
}
