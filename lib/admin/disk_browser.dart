import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart';

import 'disk.dart';

Disk openDisk() => const _BrowserDisk();

class _BrowserDisk implements Disk {
  const _BrowserDisk();

  @override
  Future<List<(String, Uint8List)>> pick() async {
    final input = HTMLInputElement()
      ..type = 'file'
      ..multiple = true
      ..accept = '.json,.webp,.png,.jpg,.mp3';
    final picked = Completer<void>();
    input
      ..onchange = ((Event _) => picked.complete()).toJS
      ..oncancel = ((Event _) => picked.complete()).toJS
      ..click();
    await picked.future;
    final files = input.files;
    return [
      for (var i = 0; i < (files?.length ?? 0); i++)
        if (files!.item(i) case final file?) (file.name, (await file.arrayBuffer().toDart).toDart.asUint8List()),
    ];
  }

  @override
  void save(String name, Uint8List bytes) {
    final link = URL.createObjectURL(Blob([bytes.toJS].toJS));
    HTMLAnchorElement()
      ..href = link
      ..download = name
      ..click();
    // By then the browser has it.
    Timer(const Duration(minutes: 1), () => URL.revokeObjectURL(link));
  }
}
