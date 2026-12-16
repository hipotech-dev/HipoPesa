import 'dart:async';

import 'package:hipopesa/features/auth/data/auth_repository.dart';
import 'package:hipopesa/features/auth/domain/auth_models.dart';

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({AuthUser? initial}) : _current = initial;

  static const verifiedUser = AuthUser(uid: 'u1', email: 'amina@example.com', emailVerified: true, displayName: 'Amina');
  static const unverifiedUser = AuthUser(uid: 'u2', email: 'new@example.com', emailVerified: false);

  AuthUser? _current;
  final _controller = StreamController<AuthUser?>.broadcast();

  AuthFailure? failNextWith;
  bool verifyAfterReload = false;
  int verificationsSent = 0;
  String? lastResetEmail;

  void _maybeFail() {
    final failure = failNextWith;
    if (failure != null) {
      failNextWith = null;
      throw AuthException(failure);
    }
  }

  void _emit(AuthUser? user) {
    _current = user;
    _controller.add(user);
  }

  @override
  Stream<AuthUser?> userChanges() async* {
    yield _current;
    yield* _controller.stream;
  }

  @override
  AuthUser? get currentUser => _current;

  @override
  Future<void> register({required String email, required String password, String? displayName}) async {
    _maybeFail();
    verificationsSent++;
    _emit(AuthUser(uid: 'new', email: email, emailVerified: false, displayName: displayName));
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    _maybeFail();
    _emit(AuthUser(uid: 'u1', email: email, emailVerified: true));
  }

  @override
  Future<void> signOut() async => _emit(null);

  @override
  Future<void> sendPasswordReset(String email) async {
    _maybeFail();
    lastResetEmail = email;
  }

  @override
  Future<void> sendEmailVerification() async {
    _maybeFail();
    verificationsSent++;
  }

  @override
  Future<AuthUser?> reloadUser() async {
    final user = _current;
    if (user != null && verifyAfterReload) _current = user.copyWith(emailVerified: true);
    return _current;
  }

  @override
  Future<void> updateDisplayName(String name) async {
    final user = _current;
    if (user != null) _current = user.copyWith(displayName: name);
  }
}
