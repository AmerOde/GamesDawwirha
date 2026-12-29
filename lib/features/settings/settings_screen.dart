import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../ads/ads.dart';
import '../../content/release/content_control.dart';
import '../../core/music.dart';
import '../../core/nav.dart';
import '../../core/sfx.dart';
import '../../core/telemetry_firebase.dart';
import '../../core/theme.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/night_background.dart';
import '../../widgets/setting_rows.dart';
import '../../widgets/show_card.dart';
import '../../widgets/show_title.dart';
import '../../widgets/woven_title.dart';
import 'privacy_text.dart';

/// «الإعدادات والخصوصية»: sound, what the app may count, the ad choices where
/// the law gives them, the privacy policy, and how to reach us.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _adChoices = false;
  bool _copied = false;
  String? _version;

  @override
  void initState() {
    super.initState();
    Ads.instance.hasPrivacyChoices.then((yes) {
      if (mounted && yes) setState(() => _adChoices = true);
    });
    _readVersion();
  }

  Future<void> _readVersion() async {
    try {
      final i = await PackageInfo.fromPlatform();
      if (mounted) setState(() => _version = '${i.version} (${i.buildNumber})');
    } catch (_) {
      // Only a line at the bottom of the screen.
    }
  }

  Future<void> _copyEmail() async {
    await Clipboard.setData(const ClipboardData(text: contactEmail));
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) => _Page(
    title: 'الإعدادات والخصوصية',
    children: [
      const WovenTitle('الصوت', size: 27),
      const SizedBox(height: 8),
      ValueListenableBuilder(
        valueListenable: Sfx.instance.mutedNotifier,
        builder: (_, muted, _) => Column(
          spacing: _between,
          children: [
            SwitchRow(
              icon: Icons.volume_up_rounded,
              color: const Color(0xFF2B78D6),
              title: 'أصوات اللعبة',
              sub: 'الاهتزاز يبقى شغّال',
              value: !muted,
              onChanged: (on) => Sfx.instance.setMuted(!on),
            ),
            ValueListenableBuilder(
              valueListenable: Music.instance.enabled,
              builder: (_, on, _) => SwitchRow(
                icon: Icons.music_note_rounded,
                color: const Color(0xFFD24A7C),
                title: 'الموسيقى',
                sub: 'هادية بين الأدوار، وتسكت وقت اللعب',
                value: on && !muted,
                onChanged: muted ? null : Music.instance.enable,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      const WovenTitle('الخصوصية', size: 27),
      const SizedBox(height: 8),
      ValueListenableBuilder(
        valueListenable: UsageStats.on,
        builder: (_, on, _) => on == null
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.only(bottom: _between),
                child: SwitchRow(
                  icon: Icons.bar_chart_rounded,
                  color: const Color(0xFF109C8C),
                  title: 'إحصائيات وتقارير أعطال',
                  sub: 'بدون أسماء ولا أي شي تكتبه. تساعدنا نصلّح ونطوّر',
                  value: on,
                  onChanged: UsageStats.choose,
                ),
              ),
      ),
      if (_adChoices) ...[
        ActionRow(
          icon: Icons.tv_rounded,
          color: const Color(0xFFD9691B),
          title: 'خيارات الإعلانات',
          sub: 'غيّر موافقتك متى ما بغيت',
          onTap: Ads.instance.showPrivacyChoices,
        ),
        const SizedBox(height: _between),
      ],
      ActionRow(
        icon: Icons.lock_rounded,
        color: const Color(0xFF7A45D8),
        title: 'سياسة الخصوصية',
        sub: 'وش ينحفظ ووين، بكلام واضح',
        onTap: () => pushScreen(context, const PrivacyScreen()),
      ),
      const SizedBox(height: 18),
      const WovenTitle('عن اللعبة', size: 27),
      const SizedBox(height: 8),
      ActionRow(
        icon: Icons.mail_rounded,
        color: const Color(0xFFC4314F),
        title: _copied ? 'انتسخ البريد ✅' : 'راسلنا',
        sub: contactEmail,
        end: _copied ? Icons.check_rounded : Icons.copy_rounded,
        onTap: _copyEmail,
      ),
      const SizedBox(height: _between),
      ActionRow(
        icon: Icons.description_rounded,
        color: const Color(0xFF2E9A44),
        title: 'الرخص',
        sub: 'الخطوط والبرمجيات المفتوحة اللي نستخدمها',
        onTap: () => showLicensePage(context: context, applicationName: 'دوّرها', applicationVersion: _version),
      ),
      const SizedBox(height: 24),
      Image.asset(GameArt.logoWord, height: 58, filterQuality: FilterQuality.medium),
      const SizedBox(height: 4),
      Consumer(
        builder: (_, ref, _) => Text(
          [
            if (_version != null) 'الإصدار $_version',
            if (ref.watch(contentProvider).number case final n when n > 0) 'المحتوى $n',
            if (kIsWeb) 'نسخة الويب',
          ].join(' • '),
          style: AppText.small.copyWith(color: AppColors.sand),
          textAlign: TextAlign.center,
        ),
      ),
    ],
  );

  /// From one row to the next.
  static const _between = 9.0;
}

/// The privacy policy, readable without a connection.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = AppText.body.copyWith(fontSize: 16, height: 1.65, color: AppColors.ink);
    return SelectionArea(
      child: _Page(
        title: 'سياسة الخصوصية',
        children: [
          Text(
            'آخر تحديث: $privacyUpdated',
            style: AppText.small.copyWith(color: AppColors.cream),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          ShowCard(
            color: const Color(0xFF7A45D8),
            fit: CardFit.hug,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Text(privacyIntro, style: text),
          ),
          for (final (title, lines) in privacySections) ...[
            const SizedBox(height: 14),
            ShowCard(
              color: const Color(0xFF7A45D8),
              fit: CardFit.hug,
              high: 48,
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
              band: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Center(child: ShowTitle.cream(title, size: 24)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  for (final l in lines)
                    if (l.startsWith('• '))
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('•  ', style: text.copyWith(color: const Color(0xFFC07A1E))),
                          Expanded(child: Text(l.substring(2), style: text)),
                        ],
                      )
                    else
                      Text(l, style: text),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A page of text and rows: its name at the top, and all of it scrolls on
/// behind the bars of the phone.
class _Page extends StatelessWidget {
  const _Page({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final bars = MediaQuery.paddingOf(context);
    return Scaffold(
      body: NightBackground(
        scene: GameScene.courtyard,
        veil: SceneVeil.strong,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, bars.top + 8, 16, bars.bottom + 24),
          children: [
            Row(
              spacing: 8,
              children: [
                GameIconButton.back(context),
                Expanded(child: ShowTitle(title, size: 34)),
              ],
            ),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }
}
