import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// The folders with smaller files of each picture too, in `small/` and `tiny/`,
/// and how many pixels high those are. They are made by tool/small_pictures.mjs.
///
/// A browser shows a file as it is, without the steps in between that make a big
/// picture small. At less than about half its size it gets rough edges.
const smallArt = {'avatars': 204, 'salloum': 336, 'harbouq': 300, 'thief': 300, 'covers': 400, 'objects': 240};
const tinyArt = {'avatars': 102, 'objects': 120, 'eye': 120, 'rounds': 96, 'awards': 72};

/// The picture [asset] for a place on the screen that is so [wide], or so
/// [high]: from a smaller file where that will do.
ImageProvider artFor(BuildContext context, String asset, {double? wide, double? high}) {
  final sharp = MediaQuery.devicePixelRatioOf(context);
  int? pixels(double? size) => size == null ? null : (size * sharp).round();
  return artOf(asset, wide: pixels(wide), high: pixels(high));
}

/// The small file of [asset], for a place that is known to need no more.
ImageProvider smallArtOf(String asset) => artOf(asset, high: smallArt[_folder(asset)]);

String _folder(String asset) => asset.split('/').reversed.elementAt(1);

/// The same for a place of so many pixels. What is written behind a portrait
/// (see PortraitFrame) is not part of its name.
ImageProvider artOf(String asset, {int? wide, int? high}) {
  asset = asset.split('#').first;
  for (final (size, files) in const [('tiny', tinyArt), ('small', smallArt)]) {
    if (files[_folder(asset)] case final pixels? when high != null && high <= pixels * 1.05) {
      final at = asset.lastIndexOf('/');
      return AssetImage('${asset.substring(0, at)}/$size${asset.substring(at)}');
    }
  }
  // To make a picture smaller keeps a browser longer than to show all of it. A
  // phone reads no more of the file than it needs.
  return kIsWeb ? AssetImage(asset) : ResizeImage.resizeIfNeeded(wide, high, AssetImage(asset));
}

/// The picture [asset], [width] wide or [height] high on the screen. With both,
/// all of it is in the middle of that box.
class ArtImage extends StatelessWidget {
  const ArtImage(this.asset, {super.key, this.width, this.height});
  final String asset;
  final double? width, height;

  @override
  Widget build(BuildContext context) => Image(
    image: artFor(context, asset, wide: height == null ? width : null, high: height),
    width: width,
    height: height,
    fit: BoxFit.contain,
    filterQuality: FilterQuality.medium,
  );
}

/// A picture that fades in if it is not there yet when its place is.
class SoftImage extends StatefulWidget {
  const SoftImage(this.image, {super.key, this.width, this.height, this.fit, this.alignment = Alignment.center, this.instead});
  final ImageProvider image;
  final double? width, height;
  final BoxFit? fit;
  final Alignment alignment;

  /// What is there if the picture can't be read.
  final Widget? instead;

  @override
  State<SoftImage> createState() => _SoftImageState();
}

class _SoftImageState extends State<SoftImage> with SingleTickerProviderStateMixin {
  late final _light = AnimationController(vsync: this, duration: const Duration(milliseconds: 260));

  @override
  void dispose() {
    _light.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Image(
    image: widget.image,
    width: widget.width,
    height: widget.height,
    fit: widget.fit,
    alignment: widget.alignment,
    gaplessPlayback: true,
    filterQuality: FilterQuality.medium,
    // This way it needs no layer of its own.
    opacity: _light,
    frameBuilder: (context, picture, frame, there) {
      if (frame != null && _light.isDismissed) there || MediaQuery.disableAnimationsOf(context) ? _light.value = 1 : _light.forward();
      return picture;
    },
    errorBuilder: widget.instead == null ? null : (_, _, _) => widget.instead!,
  );
}
