import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase/firebase_bootstrap.dart';
import '../domain/auth_models.dart';

abstract class AuthRepository {
  Stream<AuthUser?> userChanges();
  AuthUser? get currentUser;
  Future<void> register({required String email, required String password, String? displayName});
  Future<void> signIn({required String email, required String password});
  Future<void> signOut();
  Future<void> sendPasswordReset(String email);
  Future<void> sendEmailVerification();
  Future<AuthUser?> reloadUser();
  Future<void> updateDisplayName(String name);
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  if (!ref.watch(firebaseReadyProvider)) return const UnconfiguredAuthRepository();
  return FirebaseAuthRepository(FirebaseAuth.instance);
});

/// Used when Firebase is not configured: nobody is signed in and every action
/// fails with a clear, localised "not configured" message.
class UnconfiguredAuthRepository implements AuthRepository {
  const UnconfiguredAuthRepository();

  Never _fail() => throw const AuthException(AuthFailure.notConfigured);

  @override
  Stream<AuthUser?> userChanges() => Stream<AuthUser?>.value(null);
  @override
  AuthUser? get currentUser => null;
  @override
  Future<void> register({required String email, required String password, String? displayName}) async => _fail();
  @override
  Future<void> signIn({required String email, required String password}) async => _fail();
  @override
  Future<void> signOut() async {}
  @override
  Future<void> sendPasswordReset(String email) async => _fail();
  @override
  Future<void> sendEmailVerification() async => _fail();
  @override
  Future<AuthUser?> reloadUser() async => null;
  @override
  Future<void> updateDisplayName(String name) async => _fail();
}

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth);
  final FirebaseAuth _auth;

  static AuthUser? _map(User? u) => u == null
      ? null
      : AuthUser(
          uid: u.uid,
          email: u.email ?? '',
          emailVerified: u.emailVerified,
          displayName: u.displayName,
        );

  static AuthFailure _translate(String code) => switch (code) {
        'invalid-email' => AuthFailure.invalidEmail,
        'user-not-found' || 'wrong-password' || 'invalid-credential' || 'invalid-login-credentials' =>
          AuthFailure.invalidCredentials,
        'email-already-in-use' => AuthFailure.emailInUse,
        'weak-password' => AuthFailure.weakPassword,
        'too-many-requests' => AuthFailure.tooManyRequests,
        'network-request-failed' => AuthFailure.network,
        'user-disabled' => AuthFailure.userDisabled,
        _ => AuthFailure.unknown,
      };

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseAuthException catch (e) {
      throw AuthException(_translate(e.code));
    }
  }

  @override
  Stream<AuthUser?> userChanges() => _auth.userChanges().map(_map);

  @override
  AuthUser? get currentUser => _map(_auth.currentUser);

  @override
  Future<void> register({required String email, required String password, String? displayName}) {
    return _guard(() async {
      final cred = await _auth.createUserWithEmailAndPassword(email: email, password: password);
      final user = cred.user;
      final name = displayName?.trim();
      if (user != null && name != null && name.isNotEmpty) {
        await user.updateDisplayName(name);
      }
      try {
        await user?.sendEmailVerification();
      } on FirebaseAuthException {
        // The account exists; the user can resend from the verification screen.
      }
    });
  }

  @override
  Future<void> signIn({required String email, required String password}) {
    return _guard(() => _auth.signInWithEmailAndPassword(email: email, password: password));
  }

  @override
  Future<void> signOut() => _guard(_auth.signOut);

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      // Do not reveal whether an account exists for this address.
      if (e.code == 'user-not-found') return;
      throw AuthException(_translate(e.code));
    }
  }

  @override
  Future<void> sendEmailVerification() async {
    final user = _auth.currentUser;
    if (user == null) return;
    await _guard(user.sendEmailVerification);
  }

  @override
  Future<AuthUser?> reloadUser() async {
    await _guard(() async => _auth.currentUser?.reload());
    return _map(_auth.currentUser);
  }

  @override
  Future<void> updateDisplayName(String name) async {
    final user = _auth.currentUser;
    if (user == null) return;
    await _guard(() => user.updateDisplayName(name.trim()));
  }
}
