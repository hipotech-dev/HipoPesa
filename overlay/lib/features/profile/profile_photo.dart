import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/settings/settings_controller.dart';
import '../auth/application/auth_controller.dart';

/// The signed-in user's profile photo, or null.
///
/// Stored on this device (SharedPreferences) as a small square PNG, one per
/// account, so it never touches financial data and works offline.
final profilePhotoProvider = NotifierProvider<ProfilePhotoController, Uint8List?>(ProfilePhotoController.new);

class ProfilePhotoController extends Notifier<Uint8List?> {
  static const _thumbnailSize = 256;

  String? _uid;

  String? get _key => _uid == null ? null : 'profile.photo.$_uid';

  @override
  Uint8List? build() {
    _uid = ref.watch(authControllerProvider.select((s) => s.user?.uid));
    final key = _key;
    if (key == null) return null;
    final stored = ref.watch(sharedPreferencesProvider).getString(key);
    if (stored == null) return null;
    try {
      return base64Decode(stored);
    } on FormatException {
      return null;
    }
  }

  /// Opens the gallery / file picker. Returns false if the user cancelled.
  /// Throws if the chosen file cannot be read as an image.
  Future<bool> pick() async {
    final key = _key;
    if (key == null) return false;
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1024, maxHeight: 1024);
    if (file == null) return false;
    final thumbnail = await squareThumbnail(await file.readAsBytes(), size: _thumbnailSize);
    await ref.read(sharedPreferencesProvider).setString(key, base64Encode(thumbnail));
    state = thumbnail;
    return true;
  }

  Future<void> remove() async {
    final key = _key;
    if (key == null) return;
    await ref.read(sharedPreferencesProvider).remove(key);
    state = null;
  }
}

/// Centre-crops [bytes] to a square and scales it to [size] pixels (PNG).
Future<Uint8List> squareThumbnail(Uint8List bytes, {int size = 256}) async {
  final codec = await ui.instantiateImageCodec(bytes);
  try {
    final frame = await codec.getNextFrame();
    final source = frame.image;
    final side = math.min(source.width, source.height).toDouble();
    final crop = ui.Rect.fromLTWH((source.width - side) / 2, (source.height - side) / 2, side, side);
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawImageRect(
      source,
      crop,
      ui.Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
      ui.Paint()..filterQuality = ui.FilterQuality.high,
    );
    final output = await recorder.endRecording().toImage(size, size);
    final data = await output.toByteData(format: ui.ImageByteFormat.png);
    source.dispose();
    output.dispose();
    return data!.buffer.asUint8List();
  } finally {
    codec.dispose();
  }
}
