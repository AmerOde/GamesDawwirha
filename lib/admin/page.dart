import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'changes.dart';
import 'check_tab.dart';
import 'content.dart';
import 'desk.dart';
import 'edit_tab.dart';
import 'look.dart';
import 'publish.dart';
import 'publish_tab.dart';
import 'try_tab.dart';
import 'workbench.dart';

/// لوحة المحتوى: where the owner of the game changes its content, tries it out
/// and puts it out. For a computer, and for nobody else: the database lets only
/// the owner's Google account write (firestore.rules).
class ContentPage extends StatelessWidget {
  const ContentPage({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'محتوى دوّرها',
    debugShowCheckedModeBanner: false,
    theme: Look.theme(),
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: const _Gate(),
  );
}

class _Gate extends ConsumerWidget {
  const _Gate();

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (ref.watch(someoneProvider)) {
    AsyncError(:final error) => _Door(
      lines: ['$error'],
      actions: [FilledButton(onPressed: () => ref.invalidate(someoneProvider), child: const Text('جرّب كمان مرة'))],
    ),
    AsyncValue(hasValue: true, value: null) => _Door(
      lines: const ['من هون بتعدّل أسئلة اللعبة وباقاتها وبتنزّلها للناس، بدون تحديث للتطبيق.'],
      actions: [
        Builder(
          builder: (context) => FilledButton.icon(
            onPressed: () async {
              try {
                await ref.read(deskProvider).signIn();
              } catch (e) {
                if (context.mounted) say(context, '$e');
              }
            },
            icon: const Icon(Icons.login_rounded),
            label: const Text('ادخل بحساب جوجل'),
          ),
        ),
      ],
    ),
    AsyncValue(value: final Someone who?) =>
      who.owner
          ? const _Workbench()
          : _Door(
              lines: [
                'هالحساب (${who.name}) مش مسموح إله.',
                'إذا إنت صاحب اللعبة: بـFirebase Console افتح Firestore Database، واعمل وثيقة بمجموعة admins اسمها هالرمز، وبعدين حدّث الصفحة:',
                who.uid,
              ],
              actions: [
                FilledButton(
                  onPressed: () => Clipboard.setData(ClipboardData(text: who.uid)),
                  child: const Text('انسخ الرمز'),
                ),
                OutlinedButton(onPressed: () => ref.read(deskProvider).signOut(), child: const Text('ادخل بحساب ثاني')),
              ],
            ),
    _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
  };
}

class _Door extends StatelessWidget {
  const _Door({required this.lines, required this.actions});
  final List<String> lines;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Container(
        width: 552,
        padding: const EdgeInsets.all(16),
        child: Sheet(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('محتوى دوّرها', style: Look.title),
              const SizedBox(height: 10),
              for (final line in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SelectionArea(child: Text(line, style: Look.body)),
                ),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: actions),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Workbench extends ConsumerStatefulWidget {
  const _Workbench();

  @override
  ConsumerState<_Workbench> createState() => _WorkbenchState();
}

class _WorkbenchState extends ConsumerState<_Workbench> {
  final _picked = ValueNotifier<Picked>(('packs.json', top));
  var _tab = 0;

  @override
  void initState() {
    super.initState();
    // The draft that was left here, or what people have.
    ref.listenManual(liveProvider, fireImmediately: true, (_, live) {
      if (live case AsyncData(:final value)) ref.read(draftProvider.notifier).open(value);
    });
  }

  @override
  void dispose() {
    _picked.dispose();
    super.dispose();
  }

  Future<void> _startOver() async {
    final live = ref.read(liveProvider).value;
    if (live == null ||
        !await sure(context, title: 'نترك المسودة؟', text: 'كل اللي غيّرته بيروح، وبتبدأ من ${numbered(live.number)}، اللي عند الناس هلأ.', yes: 'اتركها')) {
      return;
    }
    ref.read(draftProvider.notifier).start(live);
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(draftProvider), live = ref.watch(liveProvider), busy = ref.watch(publishProvider.select((p) => p.busy));
    if (draft == null) {
      return switch (live) {
        AsyncError(:final error) => _Door(
          lines: ['ما قدرت أفتح المحتوى الشغّال عند الناس (${numbered(ref.watch(liveNumberProvider))}): $error'],
          actions: [
            FilledButton(onPressed: () => ref.invalidate(contentOfProvider), child: const Text('جرّب كمان مرة')),
            OutlinedButton(
              onPressed: () async => ref.read(draftProvider.notifier).open(await ref.read(contentOfProvider(0).future)),
              child: const Text('افتح اللي جوّا التطبيق'),
            ),
          ],
        ),
        _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
      };
    }
    final (mistakes, _) = ref.watch(checkProvider);
    final changes = ref.watch(changesProvider).fold(0, (n, c) => n + c.changes.length + (c.moved ? 1 : 0)) + ref.watch(newLooksProvider).length;
    void go(int tab) => setState(() => _tab = tab);
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              child: Row(
                children: [
                  const Text('محتوى دوّرها', style: Look.title),
                  const SizedBox(width: 24),
                  for (final (i, (icon, name, mark, color)) in [
                    (Icons.edit_note_rounded, 'المحتوى', null, Look.ink),
                    mistakes.isEmpty
                        ? (Icons.rule_rounded, 'الفحص والتغييرات', changes == 0 ? null : '$changes', Look.news)
                        : (Icons.rule_rounded, 'الفحص والتغييرات', '${mistakes.length} ⚠', Look.bad),
                    (Icons.phone_iphone_rounded, 'جرّبها', null, Look.ink),
                    (Icons.rocket_launch_rounded, 'النشر', null, Look.ink),
                  ].indexed)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: TextButton.icon(
                        onPressed: () => go(i),
                        style: TextButton.styleFrom(
                          backgroundColor: i == _tab ? Look.picked : null,
                          foregroundColor: Look.ink,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        ),
                        icon: Icon(icon, size: 20),
                        label: Row(
                          children: [
                            Text(name, style: Look.heading),
                            if (mark != null)
                              Padding(
                                padding: const EdgeInsetsDirectional.only(start: 8),
                                child: Tag(mark, color: color),
                              ),
                          ],
                        ),
                      ),
                    ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'خطوة لورا',
                    onPressed: draft.before.isEmpty || busy ? null : ref.read(draftProvider.notifier).undo,
                    icon: const Icon(Icons.undo_rounded),
                  ),
                  PopupMenuButton<VoidCallback>(
                    tooltip: 'كمان',
                    onSelected: (act) => act(),
                    itemBuilder: (_) => [
                      PopupMenuItem(value: _startOver, enabled: !busy, child: const Text('اترك المسودة وابدأ من جديد')),
                      PopupMenuItem(value: ref.read(deskProvider).signOut, child: Text('اطلع (${ref.read(someoneProvider).value?.name ?? ''})')),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 7),
            child: Text(
              [
                'عند الناس هلأ: ${numbered(ref.watch(liveNumberProvider))}',
                'مسودتك مبنية على ${numbered(draft.content.number)}، وبتنحفظ لحالها بهالمتصفح',
              ].join('   •   '),
              style: Look.small,
            ),
          ),
          if (live case AsyncError(:final error))
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
              child: Note(['ما قدرت أفتح اللي عند الناس، فما بقدر أقارن: $error'], color: Look.bad, icon: Icons.error_outline_rounded),
            ),
          const Divider(height: 1),
          Expanded(
            // What is on its way out stays as it is.
            child: AbsorbPointer(
              absorbing: busy,
              child: switch (_tab) {
                0 => EditTab(picked: _picked),
                1 => CheckTab(
                  onOpen: (at) {
                    _picked.value = at;
                    go(0);
                  },
                ),
                2 => const TryTab(),
                _ => PublishTab(onCheck: () => go(1)),
              },
            ),
          ),
        ],
      ),
    );
  }
}
