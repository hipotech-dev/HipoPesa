import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/settings/settings_controller.dart';
import '../auth/application/auth_controller.dart';
import 'profile_cloud.dart';

/// The signed-in user's profile photo, or null.
///
/// The cloud copy (users/{uid}/profile/main) is the source of truth, so the same
/// account shows the same photo on every device. A copy is also cached on this
/// device (SharedPreferences) so it shows instantly and works offline.
final profilePhotoProvider = NotifierProvider<ProfilePhotoController, Uint8List?>(ProfilePhotoController.new);

class ProfilePhotoController extends Notifier<Uint8List?> {
  static const _thumbnailSize = 256;

  String? _uid;

  /// Whether the last upload or removal reached the user's account. False means
  /// the photo is only on this device so far (offline, or the rules do not allow it).
  bool lastSyncOk = true;

  String? get _key => _uid == null ? null : 'profile.photo.$_uid';

  @override
  Uint8List? build() {
    final uid = ref.watch(authControllerProvider.select((s) => s.user?.uid));
    _uid = uid;
    final key = _key;
    if (uid == null || key == null) return null;

    final prefs = ref.watch(sharedPreferencesProvider);
    final cloudRepo = ref.watch(profileCloudRepositoryProvider);
    final cloudState = ref.watch(cloudProfileProvider);
    final stored = prefs.getString(key);
    final local = _decode(stored);

    if (cloudState.hasValue) {
      final cloud = cloudState.value;
      if (cloud != null && cloud.photoTouched) {
        // Another device (or this one) set or removed the photo: follow it.
        final bytes = _decode(cloud.photoBase64);
        Future.microtask(() {
          if (bytes == null) {
            prefs.remove(key);
          } else if (stored != cloud.photoBase64) {
            prefs.setString(key, cloud.photoBase64!);
          }
        });
        return bytes;
      }
      // Nothing in the cloud yet: publish the photo this device already has.
      if (stored != null && local != null) {
        Future.microtask(() => _safeSave(cloudRepo, uid, photoBase64: stored));
      }
    }
    return local;
  }

  static Uint8List? _decode(String? value) {
    if (value == null) return null;
    try {
      return base64Decode(value);
    } on FormatException {
      return null;
    }
  }

  /// True when the cloud accepted the change.
  static Future<bool> _safeSave(ProfileCloudRepository repo, String uid,
      {String? photoBase64, bool removePhoto = false}) async {
    try {
      await repo.save(uid, photoBase64: photoBase64, removePhoto: removePhoto);
      return true;
    } catch (_) {
      // Offline or rules not published yet: the local copy still works, and the
      // upload is retried the next time the profile loads.
      return false;
    }
  }

  /// Opens the gallery / file picker. Returns false if the user cancelled.
  /// Throws if the chosen file cannot be read as an image.
  Future<bool> pick() async {
    final uid = _uid;
    final key = _key;
    if (uid == null || key == null) return false;
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1024, maxHeight: 1024);
    if (file == null) return false;
    final thumbnail = await squareThumbnail(await file.readAsBytes(), size: _thumbnailSize);
    final encoded = base64Encode(thumbnail);
    await ref.read(sharedPreferencesProvider).setString(key, encoded);
    state = thumbnail;
    lastSyncOk = await _safeSave(ref.read(profileCloudRepositoryProvider), uid, photoBase64: encoded);
    return true;
  }

  Future<void> remove() async {
    final uid = _uid;
    final key = _key;
    if (uid == null || key == null) return;
    await ref.read(sharedPreferencesProvider).remove(key);
    state = null;
    lastSyncOk = await _safeSave(ref.read(profileCloudRepositoryProvider), uid, removePhoto: true);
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
