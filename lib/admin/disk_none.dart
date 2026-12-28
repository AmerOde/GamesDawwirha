import 'disk.dart';

/// The page is only for browsers. Tests bring a disk of their own.
Disk openDisk() => throw UnsupportedError('not in a browser');
