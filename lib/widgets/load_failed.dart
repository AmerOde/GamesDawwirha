import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../features/host/salloum.dart';
import '../features/rounds/round_widgets.dart';
import 'big_button.dart';
import 'game_icon_button.dart';

/// Stands in for a screen's content that could not be loaded. On the web the
/// files come over the network, so another try often helps.
class LoadFailed extends StatelessWidget {
  const LoadFailed({super.key, required this.onRetry, this.back = true});
  final VoidCallback onRetry;

  /// Off where the screen still shows its own way back.
  final bool back;

  static const line = kIsWeb ? 'ما قدرت أجيبها 😕 شيّك على النت وجرّب مرة ثانية' : 'ما قدرت أفتحها 😕 جرّب مرة ثانية';

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      child: Column(
        children: [
          if (back) Align(alignment: AlignmentDirectional.centerStart, child: GameIconButton.back(context)),
          const Spacer(),
          const HostRow(mood: HostMood.sad, line: line),
          const SizedBox(height: 20),
          BigButton(label: 'جرّب مرة ثانية', icon: Icons.refresh_rounded, onPressed: onRetry),
          const Spacer(flex: 2),
        ],
      ),
    );
  }
}
