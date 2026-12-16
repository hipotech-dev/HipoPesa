enum AuthFailure {
  invalidEmail,
  invalidCredentials,
  emailInUse,
  weakPassword,
  tooManyRequests,
  network,
  userDisabled,
  notConfigured,
  unknown,
}

class AuthException implements Exception {
  const AuthException(this.failure);
  final AuthFailure failure;

  @override
  String toString() => 'AuthException(${failure.name})';
}

class AuthUser {
  const AuthUser({
    required this.uid,
    required this.email,
    required this.emailVerified,
    this.displayName,
  });

  final String uid;
  final String email;
  final bool emailVerified;
  final String? displayName;

  AuthUser copyWith({bool? emailVerified, String? displayName}) => AuthUser(
        uid: uid,
        email: email,
        emailVerified: emailVerified ?? this.emailVerified,
        displayName: displayName ?? this.displayName,
      );
}

enum AuthStatus { unknown, signedOut, signedIn }

class AuthState {
  const AuthState.unknown()
      : status = AuthStatus.unknown,
        user = null;
  const AuthState.signedOut()
      : status = AuthStatus.signedOut,
        user = null;
  const AuthState.signedIn(AuthUser this.user) : status = AuthStatus.signedIn;

  final AuthStatus status;
  final AuthUser? user;
}
