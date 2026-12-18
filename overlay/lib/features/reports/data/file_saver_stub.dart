import 'dart:typed_data';

enum ShareOutcome { shared, cancelled, unsupported }

/// This app targets the web. On other platforms saving is not wired up.
Future<void> saveFile(String name, Uint8List bytes, String mimeType) async =>
    throw UnsupportedError('Saving files is only available on the web build.');

Future<ShareOutcome> shareFile(String name, Uint8List bytes, String mimeType, String title) async =>
    ShareOutcome.unsupported;
