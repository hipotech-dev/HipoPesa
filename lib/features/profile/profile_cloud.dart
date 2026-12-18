import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase/firebase_bootstrap.dart';
import '../finance/application/finance_providers.dart';

/// Per-account preferences kept in the cloud so every device shows the same
/// profile photo and currency. Never holds financial data.
class CloudProfile {
  const CloudProfile({this.photoBase64, this.currency, this.photoTouched = false});

  /// Square PNG thumbnail, base64 encoded. Null means no photo.
  final String? photoBase64;
  final String? currency;

  /// True once any device has uploaded or removed the photo. Until then a
  /// device may publish the photo it already has (one-time migration).
  final bool photoTouched;
}

abstract class ProfileCloudRepository {
  Stream<CloudProfile?> watch(String uid);

  /// Only the given fields change. [removePhoto] deletes the stored photo.
  Future<void> save(String uid, {String? photoBase64, bool removePhoto = false, String? currency});
}

/// Used when Firebase is not configured: nothing to sync.
class UnavailableProfileCloud implements ProfileCloudRepository {
  const UnavailableProfileCloud();

  @override
  Stream<CloudProfile?> watch(String uid) => const Stream<CloudProfile?>.empty();

  @override
  Future<void> save(String uid, {String? photoBase64, bool removePhoto = false, String? currency}) async {}
}

class FirestoreProfileCloud implements ProfileCloudRepository {
  FirestoreProfileCloud(this._db);
  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _db.collection('users').doc(uid).collection('profile').doc('main');

  @override
  Stream<CloudProfile?> watch(String uid) => _doc(uid).snapshots().map((snap) {
        final m = snap.data();
        if (m == null) return null;
        return CloudProfile(
          photoBase64: m['photo'] as String?,
          currency: m['currency'] as String?,
          photoTouched: m['photoUpdatedAt'] != null,
        );
      });

  @override
  Future<void> save(String uid, {String? photoBase64, bool removePhoto = false, String? currency}) {
    final data = <String, Object?>{
      'updatedAt': FieldValue.serverTimestamp(),
      if (photoBase64 != null) ...{'photo': photoBase64, 'photoUpdatedAt': FieldValue.serverTimestamp()},
      if (removePhoto) ...{'photo': FieldValue.delete(), 'photoUpdatedAt': FieldValue.serverTimestamp()},
      if (currency != null) 'currency': currency,
    };
    return _doc(uid).set(data, SetOptions(merge: true));
  }
}

final profileCloudRepositoryProvider = Provider<ProfileCloudRepository>((ref) {
  if (!ref.watch(firebaseReadyProvider)) return const UnavailableProfileCloud();
  return FirestoreProfileCloud(FirebaseFirestore.instance);
});

/// The signed-in user's cloud profile. No value until the first snapshot
/// arrives; a null value means the user has no cloud profile yet.
final cloudProfileProvider = StreamProvider<CloudProfile?>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return const Stream<CloudProfile?>.empty();
  return ref.watch(profileCloudRepositoryProvider).watch(uid);
});
