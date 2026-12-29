import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'gold_frame.dart';
import 'lit_picture.dart';
import 'medal.dart';
import 'slab.dart';

/// A setting with a picture, a line of explanation and a switch: all of it can
/// be pressed. Without [onChanged] its light is off and it stays as it is.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    this.icon = Icons.tune_rounded,
    this.color = const Color(0xFF7A45D8),
    this.picture,
    required this.title,
    required this.sub,
    required this.value,
    required this.onChanged,
  });
  final IconData icon;

  /// Of the [icon]'s medal.
  final Color color;

  /// In place of the icon: three wide to two high, and lit while the switch
  /// is on.
  final Widget? picture;
  final String title;
  final String sub;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final change = onChanged;
    return MergeSemantics(
      child: Semantics(
        toggled: value,
        enabled: change != null,
        child: _Row(
          look: change == null
              ? SlabLook.off
              : value
              ? SlabLook.violet
              : SlabLook.night,
          onTap: change == null ? null : () => change(!value),
          start: switch (picture) {
            null => _Sign(icon, color),
            final p => GoldFrame(
              wide: 4.5,
              radius: 14,
              child: SizedBox(
                width: 80,
                height: 52,
                child: LitPicture(on: value, child: p),
              ),
            ),
          },
          title: title,
          sub: sub,
          end: GameSwitch(value, enabled: change != null),
        ),
      ),
    );
  }
}

/// The same, for something that opens.
class ActionRow extends StatelessWidget {
  const ActionRow({
    super.key,
    required this.icon,
    this.color = const Color(0xFF7A45D8),
    required this.title,
    required this.sub,
    required this.onTap,
    this.end = Icons.arrow_forward_ios_rounded,
  });
  final IconData icon, end;
  final Color color;
  final String title;
  final String sub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: _Row(
      look: SlabLook.violet,
      onTap: onTap,
      start: _Sign(icon, color),
      title: title,
      sub: sub,
      end: SizedBox(width: 34, child: Icon(end, size: 21, color: AppColors.gold)),
    ),
  );
}

class _Sign extends StatelessWidget {
  const _Sign(this.icon, this.color);
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Medal.icon(icon, size: 48, core: SlabLook.of(color, text: Colors.white));
}

class _Row extends StatelessWidget {
  const _Row({required this.look, required this.onTap, required this.start, required this.title, required this.sub, required this.end});
  final SlabLook look;
  final VoidCallback? onTap;
  final Widget start;
  final String title;
  final String sub;
  final Widget end;

  @override
  Widget build(BuildContext context) {
    final off = look == SlabLook.off;
    return PressSlab(
      look: look,
      radius: 21,
      depth: 5,
      onTap: onTap,
      padding: const EdgeInsetsDirectional.fromSTEB(9, 7, 10, 7),
      child: Row(
        spacing: 12,
        children: [
          start,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.big.copyWith(fontSize: 21, height: 1.25, color: off ? look.text : Colors.white)),
                Text(sub, style: AppText.small.copyWith(fontSize: 14, height: 1.3, color: off ? look.text : const Color(0xFFE9DDF8))),
              ],
            ),
          ),
          end,
        ],
      ),
    );
  }
}

/// A switch with a coin that slides in a groove. It only shows how it stands:
/// what it lies on is pressed.
class GameSwitch extends StatelessWidget {
  const GameSwitch(this.value, {super.key, this.enabled = true});
  final bool value, enabled;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value ? 1 : 0),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (_, on, _) => CustomPaint(
        size: const Size(62, 36),
        painter: _SwitchPainter(on, enabled: enabled, rtl: rtl),
      ),
    );
  }
}

class _SwitchPainter extends CustomPainter {
  const _SwitchPainter(this.on, {required this.enabled, required this.rtl});

  /// 0 to 1.
  final double on;
  final bool enabled, rtl;

  static const _dark = Color(0xFF1A0D33);

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size, groove = RRect.fromRectAndRadius(box.deflate(3), Radius.circular(size.height));
    final color = Color.lerp(_dark, enabled ? SlabLook.right.face : SlabLook.off.light, on)!;
    canvas
      ..drawRRect(groove.inflate(2), Paint()..color = Slab.ink)
      ..drawRRect(
        groove,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(color, Colors.black, .4)!, color],
            stops: const [0, .45],
          ).createShader(box),
      )
      ..drawRRect(
        groove,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = Colors.white.withValues(alpha: .16),
      );
    // On is where one reads to.
    final along = rtl ? 1 - on : on, coin = size.height;
    canvas
      ..save()
      ..translate(along * (size.width - coin), -1);
    MedalPainter(
      look: !enabled
          ? SlabLook.off
          : SlabLook.lerp(const SlabLook(light: Color(0xFFD8CCEE), face: Color(0xFF9C8CC4), side: Color(0xFF4A3A72)), SlabLook.gold, on),
    ).paint(canvas, Size.square(coin));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SwitchPainter old) => old.on != on || old.enabled != enabled || old.rtl != rtl;
}
