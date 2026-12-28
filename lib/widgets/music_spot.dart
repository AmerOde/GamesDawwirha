import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/music.dart';

/// While [child] is up the music is as loud as [level]. Of several, the last to
/// come decides: the screen on top, or the view inside it.
class MusicSpot extends StatefulWidget {
  const MusicSpot(this.level, {super.key, this.after = Duration.zero, required this.child});
  final MusicLevel level;

  /// Silence until then: a show with sounds of its own comes first.
  final Duration after;
  final Widget child;

  @override
  State<MusicSpot> createState() => _MusicSpotState();
}

class _MusicSpotState extends State<MusicSpot> {
  Timer? _later;

  @override
  void initState() {
    super.initState();
    if (widget.after > Duration.zero) {
      Music.instance.want(this, MusicLevel.none);
      _later = Timer(widget.after, _say);
    } else {
      _say();
    }
  }

  void _say() => Music.instance.want(this, widget.level);

  @override
  void didUpdateWidget(MusicSpot old) {
    super.didUpdateWidget(old);
    if (old.level != widget.level && !(_later?.isActive ?? false)) _say();
  }

  @override
  void dispose() {
    _later?.cancel();
    Music.instance.leave(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
