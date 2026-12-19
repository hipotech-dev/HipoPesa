import 'package:firebase_core/firebase_core.dart';

/// Environment configuration, supplied at build time with --dart-define
/// (or --dart-define-from-file=env/dev.json). No secrets live in source.
abstract final class Env {
  static const appEnv = String.fromEnvironment('APP_ENV', defaultValue: 'dev');
  static const useEmulators = bool.fromEnvironment('USE_EMULATORS');

  /// PIN protection rollout: `off` (default, nothing changes for anyone), `optional`
  /// (users are offered a PIN and may skip), `required` (setup cannot be skipped).
  /// Publish firestore.rules (and let its tests pass) BEFORE leaving `off`.
  static const pinMode = String.fromEnvironment('PIN_MODE', defaultValue: 'off');


  static const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const _appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const _senderId = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const _authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
  static const _storageBucket = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');

  static bool get hasFirebaseConfig =>
      _apiKey.isNotEmpty && _appId.isNotEmpty && _senderId.isNotEmpty && _projectId.isNotEmpty;

  static FirebaseOptions get firebaseOptions => FirebaseOptions(
        apiKey: _apiKey,
        appId: _appId,
        messagingSenderId: _senderId,
        projectId: _projectId,
        authDomain: _authDomain.isEmpty ? null : _authDomain,
        storageBucket: _storageBucket.isEmpty ? null : _storageBucket,
      );
}
