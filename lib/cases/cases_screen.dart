import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/nav.dart';
import '../core/sfx.dart';
import '../core/theme.dart';
import '../harbouq/host/harbouq.dart';
import '../harbouq/widgets/rank_plate.dart';
import '../widgets/background_theme.dart';
import '../widgets/game_icon.dart';
import '../widgets/game_icon_button.dart';
import '../widgets/load_failed.dart';
import '../widgets/night_background.dart';
import '../widgets/scroll_shade.dart';
import '../widgets/show_title.dart';
import 'case_file.dart';
import 'case_folder.dart';
import 'case_screen.dart';

/// 🕵️ القضية الغامضة (once قضايا سلّوم), in عالم حربوق: the case files. Two are open at the start; each one
/// finished opens the next.
class CasesScreen extends ConsumerStatefulWidget {
  const CasesScreen({super.key});

  @override
  ConsumerState<CasesScreen> createState() => _CasesScreenState();
}

class _CasesScreenState extends ConsumerState<CasesScreen> {
  static const _hello = 'بكل قضية واحد يكذب… اكشفه من التناقض', _shut = 'هالملف مقفول… خلّص قضية عشان ينفتح لك الجاي';
  String _line = _hello;

  @override
  Widget build(BuildContext context) {
    final cases = ref.watch(casesProvider);
    final store = ref.watch(caseStoreProvider);
    return Scaffold(
      body: NightBackground(
        scene: GameScene.harbouq,
        ahead: (_) => [NightBackground.picture(GameScene.investigation), ...HarbouqMood.reactions],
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

  Future<void> _open(List<CaseFile> cases, int i, CaseStore store) async {
    if (!store.progress.isOpen(cases, i)) {
      Sfx.instance.play(Sound.wrong);
      setState(() => _line = _shut);
      return;
    }
    await pushScreen(context, CaseScreen(cases: cases, index: i, store: store));
    if (mounted) setState(() => _line = _hello);
  }

  Widget _list(List<CaseFile> cases, CaseStore store) {
    final p = store.progress;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          const SizedBox(height: 8),
          Row(
            children: [
              GameIconButton.back(context),
              const SizedBox(width: 8),
              const Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ScreenTitle('القضية الغامضة', art: GameArt.mystery, size: 31),
                ),
              ),
              const SizedBox(width: 8),
              CountPlate('\u2066${p.total}/${cases.length * 3}\u2069'),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ScrollShade(
              child: ListView.builder(
                padding: const EdgeInsets.only(top: 4, bottom: CaseFolder.under + 14),
                itemCount: cases.length,
                itemBuilder: (context, i) {
                  final c = cases[i];
                  return CaseFolder(
                    key: ValueKey('case-${c.id}'),
                    file: c,
                    number: i + 1,
                    open: p.isOpen(cases, i),
                    stars: p.isDone(c.id) ? p.starsFor(c.id) : null,
                    onTap: () => _open(cases, i, store),
                  ).animate(delay: (50 * i).ms).fadeIn(duration: 160.ms).slideY(begin: .35, curve: Curves.easeOutBack, duration: 380.ms);
                },
              ),
            ),
          ),
          HarbouqRow(mood: _line == _hello ? HarbouqMood.investigate : HarbouqMood.thinking, line: _line),
          const SizedBox(height: 14),
        ],
      ),
    );
  }
}
