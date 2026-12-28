import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/times.dart';
import '../core/version.dart';
import 'changes.dart';
import 'desk.dart';
import 'look.dart';
import 'publish.dart';
import 'workbench.dart';

/// Puts the draft out, and has what went out before.
class PublishTab extends ConsumerStatefulWidget {
  const PublishTab({super.key, required this.onCheck});

  /// Goes to what the checker says.
  final VoidCallback onCheck;

  @override
  ConsumerState<PublishTab> createState() => _PublishTabState();
}

class _PublishTabState extends ConsumerState<PublishTab> {
  final _note = TextEditingController();
  late final TextEditingController _app;

  @override
  void initState() {
    super.initState();
    _app = TextEditingController(text: ref.read(draftProvider)!.content.app);
  }

  @override
  void dispose() {
    _note.dispose();
    _app.dispose();
    super.dispose();
  }

  /// What is still in the way, or null.
  String? get _missing {
    try {
      if (olderThan(_app.text.trim())) return 'ما في نسخة ${_app.text.trim()} من التطبيق لسا. هالصفحة من نسخة $appVersion';
    } on FormatException {
      return 'أقدم نسخة بتنكتب هيك: 1.0.0';
    }
    if (_note.text.trim().isEmpty) return 'اكتب بسطر شو الجديد، عشان تعرف الإصدار بعدين';
    return null;
  }

  Future<void> _publish() async {
    final next = (ref.read(publishedProvider).value?.firstOrNull?.release.number ?? 0) + 1;
    final yes = await sure(
      context,
      title: 'ننزّل الإصدار $next؟',
      text: 'الإصدار بعد ما ينزل ما بيتغيّر ولا بينمحى. ما حدا رح يشوفه لحد ما تكتب رقمه بـRemote Config.',
      yes: 'نزّله',
    );
    if (!yes) return;
    ref.read(draftProvider.notifier).change((now) => now.copyWith(app: _app.text.trim()));
    await ref.read(publishProvider.notifier).publish(_note.text.trim());
    if (mounted && ref.read(publishProvider).number != null) _note.clear();
  }

  @override
  Widget build(BuildContext context) {
    final going = ref.watch(publishProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 60),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('إصدار جديد', style: Look.title),
                const SizedBox(height: 8),
                if (going.number case final number?) ...[_Done(number), const SizedBox(height: 14)],
                _form(going),
                const SizedBox(height: 28),
                Row(
                  children: [
                    const Expanded(child: Text('الإصدارات اللي نزلت', style: Look.title)),
                    TextButton.icon(
                      onPressed: () => ref.invalidate(publishedProvider),
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('حدّث'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const _History(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _form(Publishing going) {
    final (mistakes, _) = ref.watch(checkProvider);
    final base = ref.watch(draftProvider.select((d) => d!.content.number)), warnings = ref.watch(cautionsProvider);
    final same = ref.watch(changesProvider).isEmpty && ref.watch(newLooksProvider).isEmpty;
    final nothingNew = same || base > 0 && ref.watch(untouchedProvider);
    if (going.busy) {
      return Sheet(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(going.all == 0 ? 'بنجهّز الإصدار…' : 'بنرفع الملفات: ${going.done} من ${going.all}', style: Look.heading),
            const SizedBox(height: 10),
            LinearProgressIndicator(value: going.all == 0 ? null : going.done / going.all),
            const SizedBox(height: 8),
            const Text('لا تسكّر الصفحة.', style: Look.small),
          ],
        ),
      );
    }
    if (mistakes.isNotEmpty) {
      return Note(
        ['في ${mistakes.length} غلط لازم يتصلّح قبل النشر'],
        color: Look.bad,
        icon: Icons.error_outline_rounded,
        action: FilledButton(onPressed: widget.onCheck, child: const Text('شوف وين')),
      );
    }
    if (nothingNew) {
      return Sheet(
        child: Text(
          'مسودتك نفس ${same ? 'اللي عند الناس' : '${numbered(base)}، وهو نازل'}، فما في شي جديد ينزل. غيّر إشي بصفحة «المحتوى» أول.',
          style: Look.body,
        ),
      );
    }
    return Sheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (going.trouble case final trouble?) ...[
            Note(['ما نزل: $trouble'], color: Look.bad, icon: Icons.error_outline_rounded),
            const SizedBox(height: 14),
          ],
          if (warnings.isNotEmpty) ...[Note(warnings, icon: Icons.warning_amber_rounded), const SizedBox(height: 14)],
          TextField(
            controller: _note,
            maxLength: 300,
            style: Look.body,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'شو الجديد؟', helperText: 'إلك إنت، بس أي حدا شاطر بيقدر يقراها، فلا تكتب إشي خاص'),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: 420,
            child: TextField(
              controller: _app,
              style: Look.body,
              textDirection: TextDirection.ltr,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'أقدم نسخة تطبيق بتقدر تشغّله',
                helperText: 'خلّيها متل ما هي، إلا إذا فيه شي ما بتعرفه إلا نسخة أحدث من التطبيق. اللي معه أقدم بيضل على اللي عنده',
                helperMaxLines: 3,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              FilledButton.icon(
                onPressed: _missing == null ? _publish : null,
                icon: const Icon(Icons.rocket_launch_rounded, size: 19),
                label: const Text('نزّل الإصدار'),
              ),
              const SizedBox(width: 14),
              Expanded(child: Text(_missing ?? '', style: Look.small)),
            ],
          ),
        ],
      ),
    );
  }
}

const _game = 'https://dawwirha-game.firebaseapp.com';
final _console = Uri.parse('https://console.firebase.google.com/project/dawwirha-game/config');

Future<void> _copy(BuildContext context, String text) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) say(context, 'انتسخ: $text');
}

/// What is left to do once a release is out.
class _Done extends StatelessWidget {
  const _Done(this.number);
  final int number;

  @override
  Widget build(BuildContext context) => Note(
    [
      'الإصدار $number نزل، ولسا ما حدا بيشوفه.',
      '1. جرّبه على جوالك: افتح $_game/?release=$number',
      '2. لما ترتاح له: بـRemote Config غيّر content_release لـ$number، وبعدين Publish changes. عادةً بيوصل خلال دقايق للي معه نت، وأبعد شي ساعة. واللي بنص سهرة ما بيتأثر.',
      '3. إذا صار شي: رجّع الرقم القديم بنفس المكان.',
    ],
    color: Look.good,
    icon: Icons.check_circle_outline_rounded,
    action: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        FilledButton(onPressed: () => launchUrl(_console), child: const Text('افتح Remote Config')),
        OutlinedButton(onPressed: () => _copy(context, '$number'), child: Text('انسخ الرقم $number')),
        OutlinedButton(onPressed: () => _copy(context, '$_game/?release=$number'), child: const Text('انسخ رابط التجربة')),
      ],
    ),
  );
}

class _History extends ConsumerWidget {
  const _History();

  Future<void> _start(BuildContext context, WidgetRef ref, int number) async {
    if (!ref.read(untouchedProvider) &&
        !await sure(context, title: 'نترك المسودة؟', text: 'التغييرات اللي فيها بتروح، وبتبدأ وحدة جديدة من ${numbered(number)}.', yes: 'اتركها')) {
      return;
    }
    try {
      ref.read(draftProvider.notifier).start(await ref.read(contentOfProvider(number).future));
      if (context.mounted) say(context, 'مسودتك هلأ من ${numbered(number)}');
    } catch (e) {
      if (context.mounted) say(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveNumberProvider), all = ref.watch(publishedProvider);
    Widget row(int number, {String note = '', DateTime? at, String? app}) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Sheet(
        color: number == live ? Look.picked : Colors.white,
        child: Row(
          children: [
            SizedBox(width: 56, child: Text('$number', style: Look.title)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(child: Text(note, style: Look.body)),
                      if (number == live)
                        const Padding(
                          padding: EdgeInsetsDirectional.only(start: 10),
                          child: Tag('شغّال هلأ', color: Look.good),
                        ),
                    ],
                  ),
                  Text([if (at != null) cardDate(at.toLocal()), if (app != null) 'من نسخة $app وفوق'].join(' • '), style: Look.small),
                ],
              ),
            ),
            TextButton(onPressed: () => _start(context, ref, number), child: const Text('ابدأ مسودة منه')),
            TextButton(onPressed: () => _copy(context, '$number'), child: const Text('انسخ رقمه')),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...switch (all) {
          AsyncValue(value: final all?) => [for (final Published(:release, :note, :at) in all) row(release.number, note: note, at: at, app: release.app)],
          AsyncError(:final error) => [
            Note(['$error'], color: Look.bad, icon: Icons.error_outline_rounded),
            const SizedBox(height: 8),
          ],
          _ => const [LinearProgressIndicator(), SizedBox(height: 8)],
        },
        row(0, note: 'المحتوى اللي جوّا التطبيق نفسه (ملفات GitHub)'),
      ],
    );
  }
}
