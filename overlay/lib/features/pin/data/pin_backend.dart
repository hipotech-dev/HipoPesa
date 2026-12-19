import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/pin_models.dart';
import 'pin_hasher.dart';

/// Everything the PIN feature needs from the backend. [FirebasePinBackend] talks to
/// Firestore directly (no server code, so it works on the free Spark plan); tests
/// use a fake. The security itself is enforced by firestore.rules.
abstract class PinBackend {
  Future<PinStatus> status();

  /// Makes sure this sign-in has a session record. True when it was just created.
  Future<bool> ensureSession();
  Future<void> setupPin(String pin, int windowSec);
  Future<PinVerifyResult> verifyPin(String pin, int windowSec);
  Future<bool> extendUnlock(int windowSec);
  Future<void> lockNow();

  /// Proves control of the account again with the password. Needed (within 5
  /// minutes) to reset the PIN or remove another device.
  Future<void> confirmPassword(String password);
  Future<void> resetPin(String newPin, int windowSec);
  Future<void> revokeSession(String sessionId);
  Future<String?> currentSessionId();
  Stream<List<SessionInfo>> watchSessions();
  Stream<List<SecurityEvent>> watchEvents();
}

final pinHasherProvider = Provider<PinHasher>((ref) => const Pbkdf2PinHasher());
final pinBackendProvider = Provider<PinBackend>((ref) => FirebasePinBackend(ref.watch(pinHasherProvider)));

class FirebasePinBackend implements PinBackend {
  FirebasePinBackend(this._hasher);
  final PinHasher _hasher;

  static final _epoch = Timestamp.fromMillisecondsSinceEpoch(0);
  static const _server = GetOptions(source: Source.server);

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  User get _user => FirebaseAuth.instance.currentUser!;

  DocumentReference<Map<String, dynamic>> _doc(String path) => _db.doc('users/${_user.uid}/$path');
  DocumentReference<Map<String, dynamic>> _gate() => _doc('security/gate');
  DocumentReference<Map<String, dynamic>> _pin() => _doc('security/pin');
  DocumentReference<Map<String, dynamic>> _attempt() => _doc('security/attempt');
  DocumentReference<Map<String, dynamic>> _session(String sid) => _doc('pinSessions/$sid');
  DocumentReference<Map<String, dynamic>> _event() => _db.collection('users/${_user.uid}/securityEvents').doc();

  /// The sign-in time inside the ID token. The rules use the same value to name this
  /// sign-in's session, so the app and the rules always agree on which one is "this".
  Future<int> _authTime({bool refresh = false}) async {
    final token = await _user.getIdTokenResult(refresh);
    final value = token.claims?['auth_time'];
    if (value is! num) throw const PinException(PinFailure.unknown);
    return value.toInt();
  }

  // A little under the 5 minutes the rules allow, to absorb clock differences.
  bool _recent(int authTime) => DateTime.now().millisecondsSinceEpoch ~/ 1000 - authTime < 270;

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PinException {
      rethrow;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') throw const PinException(PinFailure.recentSignInRequired);
      throw const PinException(PinFailure.network);
    }
  }

  bool _unlockedNow(Map<String, dynamic> s) {
    if (s['revoked'] == true) return false;
    final unlocked = (s['unlockedAt'] as Timestamp?)?.toDate();
    final locked = (s['lockedAt'] as Timestamp?)?.toDate();
    final window = (s['windowSec'] as num?)?.toInt() ?? 0;
    if (unlocked == null || locked == null) return false;
    return unlocked.isAfter(locked) && DateTime.now().isBefore(unlocked.add(Duration(seconds: window)));
  }

  int _retryAfter(Map<String, dynamic> gate) {
    final failed = (gate['failed'] as num?)?.toInt() ?? 0;
    final last = (gate['lastAttemptAt'] as Timestamp?)?.toDate();
    if (last == null) return 0;
    final remaining = cooldownSeconds(failed) - DateTime.now().difference(last).inSeconds;
    return remaining > 0 ? remaining : 0;
  }

  @override
  Future<PinStatus> status() => _guard(() async {
        final sid = await _authTime();
        final gate = await _gate().get(_server);
        final session = await _session('$sid').get(_server);
        final g = gate.data();
        final s = session.data();
        final failed = (g?['failed'] as num?)?.toInt() ?? 0;
        return PinStatus(
          hasPin: gate.exists,
          pinDisabled: gate.exists && failed >= pinMaxFailures,
          sessionExists: session.exists,
          sessionRevoked: s?['revoked'] == true,
          unlocked: s != null && _unlockedNow(s),
          retryAfterSec: g == null ? 0 : _retryAfter(g),
        );
      });

  Map<String, Object?> _newSession({required bool unlocked}) => {
        'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
        'name': kIsWeb ? 'Web browser' : defaultTargetPlatform.name,
        'createdAt': FieldValue.serverTimestamp(),
        'unlockedAt': unlocked ? FieldValue.serverTimestamp() : _epoch,
        'lockedAt': _epoch,
        'windowSec': 300,
        'revoked': false,
      };

  Future<void> _createSession(int sid, {required bool unlocked}) async {
    final batch = _db.batch()
      ..set(_session('$sid'), _newSession(unlocked: unlocked))
      ..set(_event(), {'eventType': 'session_added', 'at': FieldValue.serverTimestamp()});
    await batch.commit();
  }

  @override
  Future<bool> ensureSession() => _guard(() async {
        final sid = await _authTime();
        if (_recent(sid)) {
          try {
            await _createSession(sid, unlocked: true);
            return true;
          } on FirebaseException catch (e) {
            if (e.code != 'permission-denied') rethrow;
            // Clock skew can make the server judge the sign-in as not recent. Fall through.
          }
        }
        await _createSession(sid, unlocked: false);
        return true;
      });

  @override
  Future<void> setupPin(String pin, int windowSec) => _guard(() async {
        final sid = await _authTime();
        final salt = _hasher.newSalt();
        final iterations = _hasher.iterations;
        final verifier = await _hasher.hash(pin, salt, iterations);
        final batch = _db.batch()
          ..set(_gate(), {'salt': salt, 'iter': iterations, 'failed': 0, 'lastAttemptAt': _epoch, 'v': 1})
          ..set(_pin(), {'pinHash': verifier})
          ..update(_session('$sid'), {'unlockedAt': FieldValue.serverTimestamp(), 'windowSec': windowSec})
          ..set(_event(), {'eventType': 'pin_created', 'at': FieldValue.serverTimestamp()});
        try {
          await batch.commit();
        } on FirebaseException catch (e) {
          if (e.code == 'permission-denied') throw const PinException(PinFailure.unknown);
          rethrow;
        }
      });

  @override
  Future<PinVerifyResult> verifyPin(String pin, int windowSec) async {
    try {
      final sid = await _authTime();
      final gateSnap = await _gate().get(_server);
      final gate = gateSnap.data();
      if (gate == null) throw const PinException(PinFailure.unknown);
      final failed = (gate['failed'] as num).toInt();
      if (failed >= pinMaxFailures) return const PinVerifyResult.failed(PinFailure.disabled);
      final wait = _retryAfter(gate);
      if (wait > 0) return PinVerifyResult.failed(PinFailure.cooldown, retryAfterSec: wait);

      final guess = await _hasher.hash(pin, gate['salt'] as String, (gate['iter'] as num).toInt());

      // Step 1: record the guess as a failed attempt. The rules require this for every guess,
      // so a wrong PIN can never be retried without waiting.
      try {
        final record = _db.batch()
          ..set(_attempt(), {'guess': guess, 'at': FieldValue.serverTimestamp(), 'sid': '$sid'})
          ..update(_gate(), {'failed': failed + 1, 'lastAttemptAt': FieldValue.serverTimestamp()});
        await record.commit();
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied') rethrow;
        final fresh = (await _gate().get(_server)).data();
        final f = (fresh?['failed'] as num?)?.toInt() ?? failed;
        if (f >= pinMaxFailures) return const PinVerifyResult.failed(PinFailure.disabled);
        final w = fresh == null ? 0 : _retryAfter(fresh);
        return PinVerifyResult.failed(PinFailure.cooldown, retryAfterSec: w > 0 ? w : 5);
      }

      // Step 2: ask the rules to unlock. They allow it only if the guess equals the verifier.
      try {
        final unlock = _db.batch()
          ..update(_session('$sid'), {'unlockedAt': FieldValue.serverTimestamp(), 'windowSec': windowSec})
          ..update(_gate(), {'failed': 0});
        await unlock.commit();
        return const PinVerifyResult.success();
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied') rethrow;
        final n = failed + 1;
        if (n >= pinMaxFailures) return const PinVerifyResult.failed(PinFailure.disabled);
        final c = cooldownSeconds(n);
        return c > 0 ? PinVerifyResult.failed(PinFailure.cooldown, retryAfterSec: c) : const PinVerifyResult.failed(PinFailure.incorrect);
      }
    } on PinException {
      rethrow;
    } on FirebaseException {
      throw const PinException(PinFailure.network);
    }
  }

  @override
  Future<bool> extendUnlock(int windowSec) async {
    try {
      final sid = await _authTime();
      await _session('$sid').update({'unlockedAt': FieldValue.serverTimestamp(), 'windowSec': windowSec});
      return true;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') return false;
      throw const PinException(PinFailure.network);
    }
  }

  @override
  Future<void> lockNow() => _guard(() async {
        final sid = await _authTime();
        await _session('$sid').update({'lockedAt': FieldValue.serverTimestamp()});
      });

  @override
  Future<void> confirmPassword(String password) async {
    final email = _user.email;
    if (email == null) throw const PinException(PinFailure.unknown);
    try {
      final oldSid = await _authTime();
      await _user.reauthenticateWithCredential(EmailAuthProvider.credential(email: email, password: password));
      final newSid = await _authTime(refresh: true);
      if (newSid == oldSid) return;
      // A fresh sign-in is a new session for the rules. Carry this device over to it
      // (unlocked, because the password was just entered) and retire the old record.
      final oldSession = await _session('$oldSid').get(_server);
      final batch = _db.batch()
        ..set(_session('$newSid'), _newSession(unlocked: true))
        ..set(_event(), {'eventType': 'session_added', 'at': FieldValue.serverTimestamp()});
      if (oldSession.exists) batch.update(_session('$oldSid'), {'revoked': true});
      await batch.commit();
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'wrong-password':
        case 'invalid-credential':
        case 'invalid-login-credentials':
          throw const PinException(PinFailure.wrongPassword);
        default:
          throw const PinException(PinFailure.network);
      }
    } on PinException {
      rethrow;
    } on FirebaseException {
      throw const PinException(PinFailure.recentSignInRequired);
    }
  }

  @override
  Future<void> resetPin(String newPin, int windowSec) => _guard(() async {
        final gate = (await _gate().get(_server)).data();
        if (gate == null) throw const PinException(PinFailure.unknown);
        final salt = _hasher.newSalt();
        final iterations = _hasher.iterations;
        final verifier = await _hasher.hash(newPin, salt, iterations);
        final batch = _db.batch()
          ..update(_pin(), {'pinHash': verifier})
          ..update(_gate(), {
            'salt': salt,
            'iter': iterations,
            'failed': 0,
            'lastAttemptAt': _epoch,
            'v': (gate['v'] as num).toInt() + 1,
          })
          ..set(_event(), {'eventType': 'pin_changed', 'at': FieldValue.serverTimestamp()});
        await batch.commit();
      });

  @override
  Future<void> revokeSession(String sessionId) => _guard(() async {
        final batch = _db.batch()
          ..update(_session(sessionId), {'revoked': true})
          ..set(_event(), {'eventType': 'session_revoked', 'at': FieldValue.serverTimestamp()});
        await batch.commit();
      });

  @override
  Future<String?> currentSessionId() async {
    try {
      return '${await _authTime()}';
    } on PinException {
      return null;
    }
  }

  @override
  Stream<List<SessionInfo>> watchSessions() {
    return _db.collection('users/${_user.uid}/pinSessions').snapshots().map((snap) {
      final list = [
        for (final doc in snap.docs)
          if (doc.data()['revoked'] != true)
            SessionInfo(
              id: doc.id,
              name: (doc.data()['name'] as String?) ?? 'Device',
              platform: (doc.data()['platform'] as String?) ?? '',
              createdAt: (doc.data()['createdAt'] as Timestamp?)?.toDate(),
            ),
      ];
      list.sort((a, b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));
      return list;
    });
  }

  @override
  Stream<List<SecurityEvent>> watchEvents() {
    return _db
        .collection('users/${_user.uid}/securityEvents')
        .orderBy('at', descending: true)
        .limit(10)
        .snapshots()
        .map((snap) => [
              for (final doc in snap.docs)
                if (doc.data()['at'] is Timestamp)
                  SecurityEvent(type: (doc.data()['eventType'] as String?) ?? '', at: (doc.data()['at'] as Timestamp).toDate()),
            ]);
  }
}
