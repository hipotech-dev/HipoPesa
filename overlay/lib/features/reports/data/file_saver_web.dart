import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

enum ShareOutcome { shared, cancelled, unsupported }

/// Starts a browser download of [bytes].
Future<void> saveFile(String name, Uint8List bytes, String mimeType) async {
  final blob = web.Blob(<JSAny>[bytes.toJS].toJS, web.BlobPropertyBag(type: mimeType));
  final url = web.URL.createObjectURL(blob);
  final link = web.document.createElement('a') as web.HTMLAnchorElement
    ..href = url
    ..download = name;
  web.document.body!.append(link);
  link.click();
  link.remove();
  web.URL.revokeObjectURL(url);
}

/// Opens the system share sheet with the file where the browser supports
/// sharing files (most phones). Returns [ShareOutcome.unsupported] otherwise so
/// the caller can fall back to a download.
Future<ShareOutcome> shareFile(String name, Uint8List bytes, String mimeType, String title) async {
  try {
    final file = web.File(<JSAny>[bytes.toJS].toJS, name, web.FilePropertyBag(type: mimeType));
    final data = web.ShareData(files: <web.File>[file].toJS, title: title);
    if (!web.window.navigator.canShare(data)) return ShareOutcome.unsupported;
    await web.window.navigator.share(data).toDart;
    return ShareOutcome.shared;
  } catch (e) {
    return e.toString().contains('AbortError') ? ShareOutcome.cancelled : ShareOutcome.unsupported;
  }
}
