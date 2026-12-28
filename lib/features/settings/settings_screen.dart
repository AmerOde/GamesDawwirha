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
import '../../widgets/fade_edges.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/night_background.dart';
import '../../widgets/setting_rows.dart';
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
  Widget build(BuildContext context) {
    return Scaffold(
      body: NightBackground(
        scene: GameScene.courtyard,
        veil: SceneVeil.strong,
        child: SafeArea(
          child: Column(
            children: [
              const _Header('الإعدادات والخصوصية'),
              Expanded(
                child: FadeEdges(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(22, 16, 22, 36),
                    children: [
                      ValueListenableBuilder(
                        valueListenable: Sfx.instance.mutedNotifier,
                        builder: (_, muted, _) => Column(
                          children: [
                            SwitchRow(
                              emoji: '🔊',
                              title: 'أصوات اللعبة',
                              sub: 'الاهتزاز يبقى شغّال',
                              value: !muted,
                              onChanged: (on) => Sfx.instance.setMuted(!on),
                            ),
                            const SizedBox(height: 10),
                            ValueListenableBuilder(
                              valueListenable: Music.instance.enabled,
                              builder: (_, on, _) => SwitchRow(
                                emoji: '🎵',
                                title: 'الموسيقى',
                                sub: 'هادية بين الأدوار، وتسكت وقت اللعب',
                                value: on && !muted,
                                onChanged: muted ? null : Music.instance.enable,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ValueListenableBuilder(
                        valueListenable: UsageStats.on,
                        builder: (_, on, _) => on == null
                            ? const SizedBox.shrink()
                            : Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: SwitchRow(
                                  emoji: '📊',
                                  title: 'إحصائيات وتقارير أعطال',
                                  sub: 'بدون أسماء ولا أي شي تكتبه. تساعدنا نصلّح ونطوّر',
                                  value: on,
                                  onChanged: UsageStats.choose,
                                ),
                              ),
                      ),
                      if (_adChoices) ...[
                        const SizedBox(height: 10),
                        ActionRow(emoji: '📺', title: 'خيارات الإعلانات', sub: 'غيّر موافقتك متى ما بغيت', onTap: Ads.instance.showPrivacyChoices),
                      ],
                      const SizedBox(height: 10),
                      ActionRow(
                        emoji: '🔒',
                        title: 'سياسة الخصوصية',
                        sub: 'وش ينحفظ ووين، بكلام واضح',
                        onTap: () => pushScreen(context, const PrivacyScreen()),
                      ),
                      const SizedBox(height: 10),
                      ActionRow(
                        emoji: '✉️',
                        title: _copied ? 'انتسخ البريد ✅' : 'راسلنا',
                        sub: contactEmail,
                        icon: _copied ? Icons.check_rounded : Icons.copy_rounded,
                        onTap: _copyEmail,
                      ),
                      const SizedBox(height: 10),
                      ActionRow(
                        emoji: '📄',
                        title: 'الرخص',
                        sub: 'الخطوط والبرمجيات المفتوحة اللي نستخدمها',
                        onTap: () => showLicensePage(context: context, applicationName: 'دوّرها', applicationVersion: _version),
                      ),
                      const SizedBox(height: 22),
                      Consumer(
                        builder: (_, ref, _) => Text(
                          [
                            'دوّرها',
                            if (_version != null) 'الإصدار $_version',
                            if (ref.watch(contentProvider).number case final n when n > 0) 'المحتوى $n',
                            if (kIsWeb) 'نسخة الويب',
                          ].join(' • '),
                          style: AppText.small.copyWith(color: AppColors.sand),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The privacy policy, readable without a connection.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = AppText.body.copyWith(fontSize: 16, height: 1.7);
    return Scaffold(
      body: NightBackground(
        scene: GameScene.courtyard,
        veil: SceneVeil.strong,
        child: SafeArea(
          child: Column(
            children: [
              const _Header('سياسة الخصوصية'),
              Expanded(
                child: FadeEdges(
                  child: SelectionArea(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(22, 10, 22, 36),
                      children: [
                        Text('آخر تحديث: $privacyUpdated', style: AppText.small.copyWith(color: AppColors.sand)),
                        const SizedBox(height: 10),
                        Text(privacyIntro, style: text),
                        for (final (title, lines) in privacySections) ...[
                          const SizedBox(height: 22),
                          Text(title, style: AppText.big.copyWith(fontSize: 21, color: AppColors.gold)),
                          for (final l in lines)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: l.startsWith('• ')
                                  ? Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('•  ', style: text.copyWith(color: AppColors.gold)),
                                        Expanded(child: Text(l.substring(2), style: text)),
                                      ],
                                    )
                                  : Text(l, style: text),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
      child: Row(
        children: [
          GameIconButton.back(context),
          const SizedBox(width: 8),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(title, style: AppText.title.copyWith(fontSize: 30)),
            ),
          ),
        ],
      ),
    );
  }
}
