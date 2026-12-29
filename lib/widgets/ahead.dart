import 'dart:async';

import 'package:flutter/material.dart';

/// Reads the pictures of what comes after a screen while people are still busy
/// with it, so that they are there when it opens.
class Ahead extends StatefulWidget {
  const Ahead(this.pictures, {super.key, required this.child});

  /// The ones that are needed first come first.
  final List<ImageProvider> Function(BuildContext context) pictures;
  final Widget child;

  /// How long the screen itself has to come on before.
  static const after = Duration(milliseconds: 1100);

  /// One after the other: all at once would be felt by who is scrolling here.
  static Future<void> read(BuildContext context, List<ImageProvider> pictures) async {
    for (final picture in pictures) {
      if (!context.mounted) return;
      await precacheImage(picture, context, onError: (_, _) {});
    }
  }

  @override
  State<Ahead> createState() => _AheadState();
}

class _AheadState extends State<Ahead> {
  late final Timer _soon;

  @override
  void initState() {
    super.initState();
    _soon = Timer(Ahead.after, () => Ahead.read(context, widget.pictures(context)));
  }

  @override
  void dispose() {
    _soon.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
