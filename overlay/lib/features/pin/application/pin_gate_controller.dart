import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/settings/settings_controller.dart';
import '../../../core/sound/sound_service.dart';
import '../../auth/application/auth_controller.dart';
import '../../budgets/budget_data.dart';
import '../../finance/application/finance_providers.dart';
import '../../notifications/notification_data.dart';
import '../../savings/savings_data.dart';
import '../data/pin_backend.dart';
import '../domain/pin_models.dart';

final pinModeProvider = Provider<PinMode>((ref) => parsePinMode(Env.pinMode));

/// Auto-lock choices in seconds. 0 means "as soon as the app is left".
const autoLockChoices = [0, 60, 300, 900, 1800];
const _autoLockKey = 'settings.autoLockSeconds';
const _defaultAutoLock = 300;

class AutoLockController extends Notifier<int> {
  @override
  int build() {
    final stored = ref.watch(sharedPreferencesProvider).getInt(_autoLockKey);
    return autoLockChoices.contains(stored) ? stored! : _defaultAutoLock;
  }

  Future<void> set(int seconds) async {
    if (!autoLockChoices.contains(seconds)) return;
    state = seconds;
    await ref.read(sharedPreferencesProvider).setInt(_autoLockKey, seconds);
  }
}

final autoLockProvider = NotifierProvider<AutoLockController, int>(AutoLockController.new);

class PinGateState {
  const PinGateState(this.gate, {this.problem = PinProblem.none, this.retryAfterSec = 0, this.pinDisabled = false});
  final PinGate gate;
  final PinProblem problem;
  final int retryAfterSec;
  final bool pinDisabled;
}

final pinGateProvider = NotifierProvider<PinGateController, PinGateState>(PinGateController.new);

/// Decides whether the app is locked. The real enforcement is server-side (a signed
/// `unlockExp` claim that Firestore rules check); this controller drives the screens,
/// keeps that claim alive while the user is active, and drops it when they leave.
class PinGateController extends Notifier<PinGateState> with WidgetsBindingObserver {
  int _generation = 0;
  Timer? _idleTimer;
  Timer? _expiryTimer;
  DateTime? _unlockedUntil;
  DateTime? _hiddenAt;
  DateTime _lastActivity = DateTime.now();
  DateTime _lastExtend = DateTime.now();
  bool _skipped = false;
  bool _observing = false;

  PinBackend get _backend => ref.read(pinBackendProvider);
  int get _autoLock => ref.read(autoLockProvider);

  /// Server-side unlock window. Never shorter than the user's auto-lock, so access
  /// does not end while they are still active.
  int get _windowSec => _autoLock < 300 ? 300 : _autoLock;

  @override
  PinGateState build() {
    _generation++;
    _cancelTimers();
    if (_observing) {
      WidgetsBinding.instance.removeObserver(this);
      _observing = false;
    }
    ref.onDispose(() {
      _cancelTimers();
      if (_observing) WidgetsBinding.instance.removeObserver(this);
      _observing = false;
    });

    // Changing the auto-lock time while unlocked applies straight away, not after the old timer runs out.
    ref.listen<int>(autoLockProvider, (previous, next) {
      if (previous != next && state.gate == PinGate.unlocked) _armTimers();
    });

    final mode = ref.watch(pinModeProvider);
    final uid = ref.watch(authControllerProvider.select((s) => (s.user?.emailVerified ?? false) ? s.user?.uid : null));
    if (mode == PinMode.off || uid == null) return const PinGateState(PinGate.unlocked);

    WidgetsBinding.instance.addObserver(this);
    _observing = true;
    final gen = _generation;
    Future.microtask(() => _load(gen));
    return const PinGateState(PinGate.loading);
  }

  bool _stale(int gen) => gen != _generation;

  void _cancelTimers() {
    _idleTimer?.cancel();
    _expiryTimer?.cancel();
    _idleTimer = null;
    _expiryTimer = null;
  }

  Future<void> _load(int gen) async {
    try {
      var status = await _backend.status();
      if (_stale(gen)) return;
      var freshSession = false;
      if (!status.sessionExists) {
        try {
          await _backend.ensureSession();
        } on PinException catch (e) {
          if (_stale(gen)) return;
          if (e.failure == PinFailure.recentSignInRequired) {
            // A PIN is set and this sign-in is old: a new device must sign in again with the password.
            state = const PinGateState(PinGate.problem, problem: PinProblem.reauthRequired);
            return;
          }
          rethrow;
        }
        freshSession = true;
        status = await _backend.status();
        if (_stale(gen)) return;
      }
      if (status.sessionRevoked) {
        state = const PinGateState(PinGate.problem, problem: PinProblem.reauthRequired);
        return;
      }
      if (!status.hasPin) {
        final mode = ref.read(pinModeProvider);
        state = (mode == PinMode.optional && _skipped) ? const PinGateState(PinGate.unlocked) : const PinGateState(PinGate.needsSetup);
        return;
      }
      if (status.unlocked && freshSession) {
        // Just signed in with the password on this device: no need to ask for the PIN as well.
        _onUnlocked();
        return;
      }
      if (status.unlocked) {
        // A page reload always asks for the PIN. Close the unlock left over from before the reload.
        try {
          await _backend.lockNow();
        } on PinException {
          // Best effort: the unlock expires on its own.
        }
        if (_stale(gen)) return;
      }
      state = PinGateState(PinGate.locked, retryAfterSec: status.retryAfterSec, pinDisabled: status.pinDisabled);
    } on PinException {
      if (_stale(gen)) return;
      state = const PinGateState(PinGate.problem, problem: PinProblem.network);
    } catch (_) {
      if (_stale(gen)) return;
      state = const PinGateState(PinGate.problem, problem: PinProblem.network);
    }
  }

  /// Tries again after a network problem.
  void retry() {
    final gen = ++_generation;
    state = const PinGateState(PinGate.loading);
    _load(gen);
  }

  void skipSetup() {
    if (ref.read(pinModeProvider) != PinMode.optional) return;
    _skipped = true;
    state = const PinGateState(PinGate.unlocked);
  }

  // ---------- setting up and unlocking ----------

  /// Returns null on success, otherwise the reason.
  Future<PinFailure?> setup(String pin) async {
    try {
      await _backend.setupPin(pin, _windowSec);
      _onUnlocked();
      ref.read(appSoundsProvider).coin();
      return null;
    } on PinException catch (e) {
      return e.failure;
    }
  }

  Future<PinVerifyResult> unlock(String pin) async {
    try {
      final result = await _backend.verifyPin(pin, _windowSec);
      if (result.ok) {
        _onUnlocked();
        ref.read(appSoundsProvider).coin();
      } else if (result.failure == PinFailure.disabled) {
        state = const PinGateState(PinGate.locked, pinDisabled: true);
      }
      return result;
    } on PinException catch (e) {
      return PinVerifyResult.failed(e.failure);
    }
  }

  /// Step 1 of resetting the PIN: the user proves it is them again with the password.
  Future<PinFailure?> confirmPassword(String password) async {
    try {
      await _backend.confirmPassword(password);
      return null;
    } on PinException catch (e) {
      return e.failure;
    }
  }

  /// Step 2: choose the new PIN. Needs the password to have been confirmed in the last 5 minutes.
  Future<PinFailure?> resetPin(String pin) async {
    try {
      await _backend.resetPin(pin, _windowSec);
      ref.read(appSoundsProvider).coin();
      return null;
    } on PinException catch (e) {
      return e.failure;
    }
  }

  /// Leaves the reset screens and enters the app (the password and new PIN already unlocked it).
  void completeRecovery() => _onUnlocked();

  void _onUnlocked() {
    _unlockedUntil = DateTime.now().add(Duration(seconds: _windowSec));
    _lastActivity = DateTime.now();
    _lastExtend = DateTime.now();
    state = const PinGateState(PinGate.unlocked);
    // Financial streams that failed while locked must start again with the new token.
    _invalidateFinancialData();
    _armTimers();
  }

  // ---------- locking ----------

  Future<void> lock() async {
    if (ref.read(pinModeProvider) == PinMode.off) return;
    if (state.gate != PinGate.unlocked) return;
    _cancelTimers();
    _unlockedUntil = null;
    state = const PinGateState(PinGate.locked);
    try {
      await _backend.lockNow();
    } on PinException {
      // The signed claim still expires by itself.
    }
    // Drop cached financial data once the screens have gone.
    Future<void>.delayed(const Duration(milliseconds: 400), () {
      if (state.gate == PinGate.locked) {
        _invalidateFinancialData();
      }
    });
  }

  /// Every provider that streams data the rules protect behind the PIN.
  void _invalidateFinancialData() {
    ref.invalidate(accountsProvider);
    ref.invalidate(transactionsProvider);
    ref.invalidate(budgetsProvider);
    ref.invalidate(goalsProvider);
    ref.invalidate(goalContributionsProvider);
    ref.invalidate(notificationsProvider);
  }

  void _armTimers() {
    _cancelTimers();
    if (state.gate != PinGate.unlocked || ref.read(pinModeProvider) == PinMode.off) return;
    final auto = _autoLock;
    if (auto > 0) _idleTimer = Timer(Duration(seconds: auto), lock);
    final until = _unlockedUntil;
    if (until != null) {
      final remaining = until.difference(DateTime.now());
      _expiryTimer = Timer(remaining.isNegative ? Duration.zero : remaining, lock);
    }
  }

  /// Call on any user interaction. Cheap: re-arms the idle timer at most once a second.
  void noteActivity() {
    if (state.gate != PinGate.unlocked || ref.read(pinModeProvider) == PinMode.off || _unlockedUntil == null) return;
    final now = DateTime.now();
    if (now.difference(_lastActivity) < const Duration(seconds: 1)) return;
    _lastActivity = now;
    final auto = _autoLock;
    if (auto > 0) {
      _idleTimer?.cancel();
      _idleTimer = Timer(Duration(seconds: auto), lock);
    }
    // Slide the server-side window while the user is active.
    final remaining = _unlockedUntil!.difference(now);
    if (remaining < Duration(seconds: _windowSec ~/ 2) && now.difference(_lastExtend) > const Duration(seconds: 30)) {
      _lastExtend = now;
      _extend();
    }
  }

  Future<void> _extend() async {
    try {
      final ok = await _backend.extendUnlock(_windowSec);
      if (!ok) {
        await lock();
        return;
      }
      _unlockedUntil = DateTime.now().add(Duration(seconds: _windowSec));
      _expiryTimer?.cancel();
      _expiryTimer = Timer(Duration(seconds: _windowSec), lock);
    } on PinException {
      // Transient network problem: keep going; the claim expiry still protects the data.
    }
  }

  @override
  // The notifier's own `state` field would be shadowed by the framework's parameter name.
  // ignore: avoid_renaming_method_parameters
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (state.gate != PinGate.unlocked) return;
    switch (lifecycle) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        _hiddenAt ??= DateTime.now();
        if (_autoLock == 0) lock();
      case AppLifecycleState.resumed:
        final hidden = _hiddenAt;
        _hiddenAt = null;
        if (hidden != null && _autoLock > 0 && DateTime.now().difference(hidden) >= Duration(seconds: _autoLock)) {
          lock();
        }
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }
}
