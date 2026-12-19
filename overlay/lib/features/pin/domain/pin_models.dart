/// How far PIN protection is rolled out in this build. See Env.pinMode.
enum PinMode { off, optional, required }

PinMode parsePinMode(String value) => switch (value) {
      'required' => PinMode.required,
      'optional' => PinMode.optional,
      _ => PinMode.off,
    };

enum PinGate { loading, needsSetup, locked, unlocked, problem }

enum PinProblem { none, network, reauthRequired }

enum PinFailure {
  invalidPin,
  weakPin,
  incorrect,
  cooldown,
  disabled,
  network,
  recentSignInRequired,
  wrongPassword,
  unknown,
}

class PinException implements Exception {
  const PinException(this.failure, {this.retryAfterSec = 0});
  final PinFailure failure;
  final int retryAfterSec;

  @override
  String toString() => 'PinException(${failure.name})';
}

/// Number of wrong guesses after which the PIN is switched off until the user
/// confirms their password. Must match firestore.rules.
const pinMaxFailures = 10;

/// Seconds to wait before the next guess, after [failed] wrong guesses.
/// Must match cooldownSec() in firestore.rules, which is what really enforces it.
int cooldownSeconds(int failed) {
  if (failed >= 7) return 1800;
  if (failed >= 5) return 300;
  if (failed >= 3) return 30;
  return 0;
}

/// Mirrors the weak-PIN rule so the user gets instant feedback.
bool isWeakPin(String pin) {
  if (pin.length != 4) return true;
  final d = pin.codeUnits.map((c) => c - 48).toList();
  if (d.every((x) => x == d.first)) return true;
  final steps = [for (var i = 1; i < d.length; i++) d[i] - d[i - 1]];
  return steps.every((s) => s == 1) || steps.every((s) => s == -1);
}

class PinStatus {
  const PinStatus({
    required this.hasPin,
    required this.pinDisabled,
    required this.sessionExists,
    required this.sessionRevoked,
    required this.unlocked,
    this.retryAfterSec = 0,
  });
  final bool hasPin;
  final bool pinDisabled;
  final bool sessionExists;
  final bool sessionRevoked;
  final bool unlocked;
  final int retryAfterSec;
}

class PinVerifyResult {
  const PinVerifyResult.success()
      : ok = true,
        failure = null,
        retryAfterSec = 0;
  const PinVerifyResult.failed(this.failure, {this.retryAfterSec = 0}) : ok = false;
  final bool ok;
  final PinFailure? failure;
  final int retryAfterSec;
}

/// One sign-in of this account (a browser or device).
class SessionInfo {
  const SessionInfo({required this.id, required this.name, required this.platform, required this.createdAt});
  final String id;
  final String name;
  final String platform;
  final DateTime? createdAt;
}

class SecurityEvent {
  const SecurityEvent({required this.type, required this.at});
  final String type;
  final DateTime at;
}
