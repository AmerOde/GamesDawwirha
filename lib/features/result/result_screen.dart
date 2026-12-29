import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../game/game_controller.dart';
import '../../widgets/big_button.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/night_background.dart';
import 'result_card.dart';
import '../../widgets/game_icon_button.dart';
import '../../core/share.dart';
import '../../widgets/show_title.dart';
import '../../widgets/still_paint.dart';

/// Shows the story card and shares it as a 1080×1920 PNG.
class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.game});
  final GameState game;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  final _boundary = GlobalKey();
  final _date = DateTime.now();
  bool _busy = false;

  Future<Uint8List> _render() async {
    final box = _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    // The card is laid out at 360 wide whatever it is scaled to on screen.
    final image = await box.toImage(pixelRatio: 1080 / ResultCard.size.width);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  }

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    final origin = shareOrigin(context);
    try {
      final png = await _render();
      final name = 'dawwerha-${_date.millisecondsSinceEpoch}.png';
      await shareOut(
        'party_result',
        ShareParams(
          files: [XFile.fromData(png, mimeType: 'image/png', name: name)],
          fileNameOverrides: [name],
          text: 'سهرتنا على دوّرها 🎉 مين يتحدّانا؟',
          sharePositionOrigin: origin,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ما قدرنا نشارك البطاقة، جرّب مرة ثانية', style: AppText.body)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void initState() {
    super.initState();
    Sfx.instance.play(Sound.pop);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: NightBackground(
        scene: GameScene.majlis,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Column(
              children: [
                const SizedBox(height: 6),
                Row(
                  children: [
                    GameIconButton.back(context),
                    const Expanded(child: Center(child: ShowTitle('بطاقة السهرة', size: 38))),
                    const SizedBox(width: 48),
                  ],
                ),
                const Text('صوّروها للستوري وخلّوا الكل يشوف 📸', style: AppText.small),
                const SizedBox(height: 12),
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 9 / 16,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: const [BoxShadow(color: Color(0xAA000000), blurRadius: 24, offset: Offset(0, 10))],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: FittedBox(
                            child: RepaintBoundary(
                              key: _boundary,
                              child: DrawnLive(
                                child: ResultCard(game: widget.game, date: _date),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ).animate().scale(begin: const Offset(.85, .85), curve: Curves.easeOutBack, duration: 500.ms).fadeIn(),
                  ),
                ),
                const SizedBox(height: 16),
                BigButton(
                  label: _busy ? 'لحظة…' : 'شارك البطاقة',
                  icon: Icons.ios_share_rounded,
                  color: AppColors.turquoise,
                  textColor: AppColors.ink,
                  onPressed: _busy ? null : _share,
                ),
                const SizedBox(height: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
