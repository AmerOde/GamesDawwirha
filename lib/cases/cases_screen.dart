import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/nav.dart';
import '../core/theme.dart';
import '../widgets/background_theme.dart';
import '../widgets/game_icon.dart';
import '../widgets/load_failed.dart';
import '../widgets/night_background.dart';
import '../widgets/player_avatar.dart';
import 'case_file.dart';
import 'case_screen.dart';
import '../widgets/game_icon_button.dart';
import '../widgets/show_title.dart';

/// 🕵️ القضية الغامضة (once قضايا سلّوم), in عالم حربوق: the case files. Two are open at the start; each one
/// finished opens the next.
class CasesScreen extends ConsumerStatefulWidget {
  const CasesScreen({super.key});

  @override
  ConsumerState<CasesScreen> createState() => _CasesScreenState();
}

class _CasesScreenState extends ConsumerState<CasesScreen> {
  @override
  Widget build(BuildContext context) {
    final cases = ref.watch(casesProvider);
    final store = ref.watch(caseStoreProvider);
    return Scaffold(
      body: NightBackground(
        scene: GameScene.harbouq,
        child: SafeArea(
          child: switch ((cases, store)) {
            (AsyncData(value: final c), AsyncData(value: final s)) => _list(c, s),
            (AsyncError(), _) || (_, AsyncError()) => LoadFailed(
              onRetry: () => ref
                ..invalidate(casesProvider)
                ..invalidate(caseStoreProvider),
            ),
            _ => const Center(child: CircularProgressIndicator(color: AppColors.gold)),
          },
        ),
      ),
    );
  }

  Widget _list(List<CaseFile> cases, CaseStore store) {
    final p = store.progress;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        children: [
          const SizedBox(height: 6),
          Row(
            children: [
              GameIconButton.back(context),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: const ScreenTitle('القضية الغامضة', art: GameArt.mystery, size: 32),
                ),
              ),
              InfoChip(text: '⭐ ${p.total}/${cases.length * 3}', color: AppColors.gold),
            ],
          ),
          Text('بكل قضية واحد يكذب… اكشفه من التناقض', style: AppText.small),
          const SizedBox(height: 10),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 18),
              itemCount: cases.length,
              itemBuilder: (context, i) {
                final c = cases[i];
                final open = p.isOpen(cases, i);
                return _CaseTile(
                  key: ValueKey('case-${c.id}'),
                  file: c,
                  number: i + 1,
                  open: open,
                  done: p.isDone(c.id),
                  stars: p.starsFor(c.id),
                  onTap: open
                      ? () async {
                          await pushScreen(context, CaseScreen(cases: cases, index: i, store: store));
                          if (mounted) setState(() {});
                        }
                      : null,
                ).animate(delay: (40 * i).ms).fadeIn().slideY(begin: .2);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CaseTile extends StatelessWidget {
  const _CaseTile({super.key, required this.file, required this.number, required this.open, required this.done, required this.stars, this.onTap});
  final CaseFile file;
  final int number;
  final bool open;
  final bool done;
  final int stars;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: open ? 1 : .45,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: done ? .06 : .1),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: open && !done ? AppColors.coral : Colors.white24, width: 2.5),
          ),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: open ? AppColors.cream : Colors.white12, borderRadius: BorderRadius.circular(16)),
                child: Text(open ? file.emoji : '🔒', style: const TextStyle(fontSize: 32)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('قضية $number', style: AppText.small.copyWith(fontSize: 13)),
                    Text(open ? file.title : '؟؟؟', style: AppText.button.copyWith(fontSize: 22, color: AppColors.cream)),
                  ],
                ),
              ),
              if (done) CaseStars(count: stars) else if (open) InfoChip(text: 'جديدة', color: AppColors.coral),
            ],
          ),
        ),
      ),
    );
  }
}
