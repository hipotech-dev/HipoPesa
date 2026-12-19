import 'package:hipopesa/features/pin/data/pin_backend.dart';
import 'package:hipopesa/features/pin/domain/pin_models.dart';

/// In-memory stand-in for the Firestore-backed implementation. The real security rules
/// are tested separately in rules-test/ against the Firestore emulator.
class FakePinBackend implements PinBackend {
  FakePinBackend({this.hasPin = false, this.pin = '0482', this.sessionExists = true});

  static const password = 'correct-horse';

  bool hasPin;
  String pin;
  bool sessionExists;
  bool sessionRevoked = false;
  bool needsRecentSignIn = false;
  bool statusFails = false;
  bool unlocked = false;
  bool passwordConfirmed = false;
  int failed = 0;
  int cooldown = 0;
  int lockCalls = 0;
  final revoked = <String>[];

  bool get disabled => failed >= pinMaxFailures;

  @override
  Future<PinStatus> status() async {
    if (statusFails) throw const PinException(PinFailure.network);
    return PinStatus(
      hasPin: hasPin,
      pinDisabled: hasPin && disabled,
      sessionExists: sessionExists,
      sessionRevoked: sessionRevoked,
      unlocked: unlocked,
      retryAfterSec: cooldown,
    );
  }

  @override
  Future<bool> ensureSession() async {
    if (hasPin && needsRecentSignIn) throw const PinException(PinFailure.recentSignInRequired);
    sessionExists = true;
    unlocked = true; // a fresh sign-in arrives unlocked
    return true;
  }

  @override
  Future<void> setupPin(String pin, int windowSec) async {
    if (isWeakPin(pin)) throw const PinException(PinFailure.weakPin);
    this.pin = pin;
    hasPin = true;
    unlocked = true;
  }

  @override
  Future<PinVerifyResult> verifyPin(String pin, int windowSec) async {
    if (disabled) return const PinVerifyResult.failed(PinFailure.disabled);
    if (cooldown > 0) return PinVerifyResult.failed(PinFailure.cooldown, retryAfterSec: cooldown);
    if (pin == this.pin) {
      failed = 0;
      unlocked = true;
      return const PinVerifyResult.success();
    }
    failed++;
    if (disabled) return const PinVerifyResult.failed(PinFailure.disabled);
    cooldown = cooldownSeconds(failed);
    return cooldown > 0
        ? PinVerifyResult.failed(PinFailure.cooldown, retryAfterSec: cooldown)
        : const PinVerifyResult.failed(PinFailure.incorrect);
  }

  @override
  Future<bool> extendUnlock(int windowSec) async => unlocked;

  @override
  Future<void> lockNow() async {
    lockCalls++;
    unlocked = false;
  }

  @override
  Future<void> confirmPassword(String entered) async {
    if (entered != password) throw const PinException(PinFailure.wrongPassword);
    passwordConfirmed = true;
  }

  @override
  Future<void> resetPin(String newPin, int windowSec) async {
    if (!passwordConfirmed) throw const PinException(PinFailure.recentSignInRequired);
    if (isWeakPin(newPin)) throw const PinException(PinFailure.weakPin);
    pin = newPin;
    hasPin = true;
    failed = 0;
    cooldown = 0;
    unlocked = true;
    passwordConfirmed = false;
  }

  @override
  Future<void> revokeSession(String sessionId) async {
    if (!passwordConfirmed) throw const PinException(PinFailure.recentSignInRequired);
    revoked.add(sessionId);
  }

  @override
  Future<String?> currentSessionId() async => 'this-session';

  @override
  Stream<List<SessionInfo>> watchSessions() => Stream.value(const [
        SessionInfo(id: 'this-session', name: 'Web browser', platform: 'web', createdAt: null),
        SessionInfo(id: 'other', name: 'Old phone', platform: 'android', createdAt: null),
      ]);

  @override
  Stream<List<SecurityEvent>> watchEvents() => Stream.value([SecurityEvent(type: 'pin_created', at: DateTime.now())]);
}
