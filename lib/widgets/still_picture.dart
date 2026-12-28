import 'dart:async';
import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Something that takes a lot of drawing and does not change: once it has come
/// to rest, one picture of it takes its place.
///
/// As long as anything on a screen moves, all of it is drawn anew for every
/// frame. A picture costs next to nothing then, whatever is on it.
class StillPicture extends StatefulWidget {
  const StillPicture({super.key, this.after, this.zoom = 1, required this.child});

  /// What brings it on: it rests when that is over. Null when it is just there.
  final Animation<double>? after;

  /// How much bigger than now it will ever be seen.
  final double zoom;

  /// What sticks out of its box is not on the picture.
  final Widget child;

  /// For as long as this nothing has happened, when the picture is taken.
  static const rest = Duration(seconds: 1);

  @override
  State<StillPicture> createState() => _StillPictureState();
}

class _StillPictureState extends State<StillPicture> {
  final _picture = SnapshotController();
  Timer? _soon;

  /// The pixels of the glass to one of its own units.
  double _sharp = 1;

  @override
  void initState() {
    super.initState();
    widget.after?.addStatusListener(_moved);
  }

  @override
  void didUpdateWidget(StillPicture old) {
    super.didUpdateWidget(old);
    if (old.after == widget.after) return;
    old.after?.removeStatusListener(_moved);
    widget.after?.addStatusListener(_moved);
    _wait();
  }

  /// In a window of another size it is drawn first, too.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _wait();
  }

  void _moved(AnimationStatus _) => _wait();

  void _wait() {
    _picture.allowSnapshotting = false;
    _soon?.cancel();
    if (widget.after?.isCompleted ?? true) _soon = Timer(StillPicture.rest, _take);
  }

  void _take() {
    final box = context.findRenderObject()! as RenderBox;
    if (!box.hasSize || !_loaded(box)) return _wait();
    final across = box.getTransformTo(null).storage;
    setState(() => _sharp = Offset(across[0], across[1]).distance * View.of(context).devicePixelRatio * widget.zoom);
    _picture.allowSnapshotting = true;
  }

  /// Whether all the pictures in it have been read.
  static bool _loaded(RenderObject o) {
    if (o is RenderImage && o.image == null) return false;
    var all = true;
    o.visitChildren((child) => all = all && _loaded(child));
    return all;
  }

  @override
  void dispose() {
    widget.after?.removeStatusListener(_moved);
    _soon?.cancel();
    _picture.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phone = MediaQuery.of(context);
    return RepaintBoundary(
      child: MediaQuery(
        data: phone.copyWith(devicePixelRatio: max(_sharp, .1)),
        child: SnapshotWidget(
          controller: _picture,
          autoresize: true,
          // For what is in it, nothing is different.
          child: MediaQuery(data: phone, child: widget.child),
        ),
      ),
    );
  }
}
