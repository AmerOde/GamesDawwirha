import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../content/release/content_control.dart';

/// Where the content names a picture: every `Image.asset` in [child] also finds
/// those that came with a release.
class ContentPictures extends ConsumerWidget {
  const ContentPictures({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => DefaultAssetBundle(bundle: ref.watch(contentProvider), child: child);
}
