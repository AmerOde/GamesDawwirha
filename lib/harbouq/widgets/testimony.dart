import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../widgets/slab.dart';

/// Someone's file: the photo, the name, and what they swear to.
class Testimony extends StatelessWidget {
  const Testimony({
    super.key,
    required this.photo,
    required this.name,
    this.color = AppColors.gold,
    this.role,
    required this.says,
    this.look = SlabLook.violet,
    this.rim,
    this.quiet = false,
    this.onTap,
  });

  /// [size] across.
  final Widget photo;
  final String name;

  /// That of the name.
  final Color color;

  /// Who they are, after the name.
  final String? role;
  final String says;
  final SlabLook look;
  final Color? rim;

  /// It does not matter any more.
  final bool quiet;
  final VoidCallback? onTap;

  /// How big the photo is.
  static const size = 68.0;

  @override
  Widget build(BuildContext context) => PressSlab(
    look: quiet ? SlabLook.off : look,
    rim: rim,
    quiet: true,
    onTap: onTap,
    padding: const EdgeInsets.fromLTRB(9, 5, 7, 5),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: size),
      child: Row(
        children: [
          photo,
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    text: name,
                    children: [
                      if (role case final role?)
                        TextSpan(
                          text: '  $role',
                          style: AppText.small.copyWith(fontSize: 13.5, color: quiet ? SlabLook.off.text : const Color(0xFFD9CBF5)),
                        ),
                    ],
                  ),
                  style: AppText.big.copyWith(fontSize: 20, height: 1.3, color: quiet ? SlabLook.off.text : color),
                ),
                Text('«$says»', style: AppText.body.copyWith(fontSize: 16.5, height: 1.4, color: quiet ? const Color(0xFFB5A8D4) : Colors.white)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
