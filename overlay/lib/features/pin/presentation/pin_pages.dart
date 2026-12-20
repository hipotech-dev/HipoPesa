import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/presentation/auth_scaffold.dart';
import '../application/pin_gate_controller.dart';
import '../domain/pin_models.dart';
import 'pin_pad.dart';

String formatCountdown(int seconds) {
  final m = seconds ~/ 60;
  final s = seconds % 60;
  return m > 0 ? '$m:${s.toString().padLeft(2, '0')}' : '${s}s';
}

String _setupError(AppLocalizations l10n, PinFailure f) => switch (f) {
      PinFailure.weakPin => l10n.pinTooSimple,
      PinFailure.invalidPin => l10n.pinTooSimple,
      PinFailure.recentSignInRequired => l10n.pinReauthBody,
      _ => l10n.pinSetupFailed,
    };

/// "Forgot PIN?" and similar: the brand purple, medium weight.
ButtonStyle pinPrimaryActionStyle(BuildContext context) => TextButton.styleFrom(
      foregroundColor: Theme.of(context).colorScheme.primary,
      minimumSize: const Size(64, 44),
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    );

/// "Sign out": present but quiet.
ButtonStyle pinQuietActionStyle(BuildContext context) => TextButton.styleFrom(
      foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
      minimumSize: const Size(64, 44),
      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
    );

/// Create + confirm a PIN. Used for first-time setup and for the new PIN in recovery.
class PinCreateFlow extends StatefulWidget {
  const PinCreateFlow({
    super.key,
    required this.createTitle,
    required this.createIntro,
    required this.confirmTitle,
    required this.onSubmit,
    this.footer,
  });

  final String createTitle;
  final String createIntro;
  final String confirmTitle;

  /// Returns null on success or the failure to show.
  final Future<PinFailure?> Function(String pin) onSubmit;
  final Widget? footer;

  @override
  State<PinCreateFlow> createState() => _PinCreateFlowState();
}

class _PinCreateFlowState extends State<PinCreateFlow> {
  String? _first;
  String? _error;
  bool _busy = false;
  int _reset = 0;

  Future<void> _entered(String pin) async {
    final l10n = AppLocalizations.of(context);
    if (_first == null) {
      if (isWeakPin(pin)) {
        setState(() {
          _error = l10n.pinTooSimple;
          _reset++;
        });
        return;
      }
      setState(() {
        _first = pin;
        _error = null;
        _reset++;
      });
      return;
    }
    if (pin != _first) {
      setState(() {
        _first = null;
        _error = l10n.pinMismatch;
        _reset++;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final failure = await widget.onSubmit(pin);
    if (!mounted) return;
    if (failure != null) {
      setState(() {
        _busy = false;
        _first = null;
        _error = _setupError(l10n, failure);
        _reset++;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final confirming = _first != null;
    return AuthScaffold(
      title: confirming ? widget.confirmTitle : widget.createTitle,
      subtitle: confirming ? l10n.pinConfirmIntro : widget.createIntro,
      icon: Icons.pin_outlined,
      centered: true,
      children: [
        Center(child: PinPadLoading(busy: _busy, error: _error, reset: _reset, onCompleted: _entered)),
        if (widget.footer != null) ...[const SizedBox(height: Space.lg), widget.footer!],
      ],
    );
  }
}

/// PinPad that shows a spinner while a request is in flight.
class PinPadLoading extends StatelessWidget {
  const PinPadLoading({super.key, required this.busy, required this.error, required this.reset, required this.onCompleted});
  final bool busy;
  final String? error;
  final int reset;
  final ValueChanged<String> onCompleted;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Stack(
      alignment: Alignment.center,
      children: [
        Opacity(opacity: busy ? 0.35 : 1, child: PinPad(enabled: !busy, errorText: error, resetToken: reset, onCompleted: onCompleted)),
        if (busy) Semantics(label: l10n.pinChecking, child: const CircularProgressIndicator()),
      ],
    );
  }
}

class PinSetupPage extends ConsumerWidget {
  const PinSetupPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final optional = ref.watch(pinModeProvider) == PinMode.optional;
    return PinCreateFlow(
      createTitle: l10n.pinSetupTitle,
      createIntro: l10n.pinSetupIntro,
      confirmTitle: l10n.pinConfirmTitle,
      onSubmit: (pin) => ref.read(pinGateProvider.notifier).setup(pin),
      footer: Column(
        children: [
          if (optional)
            TextButton(
              onPressed: () => ref.read(pinGateProvider.notifier).skipSetup(),
              style: pinPrimaryActionStyle(context),
              child: Text(l10n.pinSkipForNow),
            ),
          TextButton(
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
            style: pinQuietActionStyle(context),
            child: Text(l10n.signOut),
          ),
        ],
      ),
    );
  }
}

class PinUnlockPage extends ConsumerStatefulWidget {
  const PinUnlockPage({super.key});

  @override
  ConsumerState<PinUnlockPage> createState() => _PinUnlockPageState();
}

class _PinUnlockPageState extends ConsumerState<PinUnlockPage> {
  bool _busy = false;
  int _reset = 0;
  int _cooldown = 0;
  bool _incorrect = false;
  bool _disabled = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final s = ref.read(pinGateProvider);
    _disabled = s.pinDisabled;
    _startCooldown(s.retryAfterSec);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCooldown(int seconds) {
    _timer?.cancel();
    _cooldown = seconds;
    if (seconds <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _cooldown = _cooldown - 1);
      if (_cooldown <= 0) t.cancel();
    });
  }

  Future<void> _entered(String pin) async {
    setState(() {
      _busy = true;
      _incorrect = false;
    });
    final result = await ref.read(pinGateProvider.notifier).unlock(pin);
    if (!mounted || result.ok) return;
    setState(() {
      _busy = false;
      _reset++;
      _incorrect = result.failure == PinFailure.incorrect;
      _disabled = _disabled || result.failure == PinFailure.disabled;
    });
    if (result.failure == PinFailure.cooldown) setState(() => _startCooldown(result.retryAfterSec));
    if (result.failure == PinFailure.network || result.failure == PinFailure.unknown) {
      setState(() => _incorrect = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final user = ref.watch(authControllerProvider).user;
    final first = (user?.displayName ?? '').trim().split(' ').first;
    String? error;
    if (_disabled) {
      error = null;
    } else if (_cooldown > 0) {
      error = l10n.pinCooldown(formatCountdown(_cooldown));
    } else if (_incorrect) {
      error = l10n.pinIncorrect;
    }
    return AuthScaffold(
      title: first.isEmpty ? l10n.pinGreetingNoName : l10n.pinGreeting(first),
      subtitle: _disabled ? l10n.pinDisabledMessage : l10n.pinEnterTitle,
      icon: Icons.lock_outline,
      centered: true,
      children: [
        if (!_disabled)
          Center(
            child: PinPadLoading(busy: _busy, error: error, reset: _reset, onCompleted: _entered),
          ),
        const SizedBox(height: Space.xl),
        if (_disabled)
          FilledButton(onPressed: () => context.go(AppRoutes.pinRecover), child: Text(l10n.recoverTitle))
        else
          TextButton(
            onPressed: () => context.go(AppRoutes.pinRecover),
            style: pinPrimaryActionStyle(context),
            child: Text(l10n.pinForgot),
          ),
        const SizedBox(height: Space.xs),
        TextButton(
          onPressed: () => ref.read(authRepositoryProvider).signOut(),
          style: pinQuietActionStyle(context),
          child: Text(l10n.signOut),
        ),
      ],
    );
  }
}

/// Shown while the PIN state loads, and when it cannot be loaded.
class PinProblemPage extends ConsumerWidget {
  const PinProblemPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final s = ref.watch(pinGateProvider);
    final reauth = s.problem == PinProblem.reauthRequired;
    return AuthScaffold(
      title: reauth ? l10n.pinReauthTitle : l10n.pinServiceUnavailable,
      subtitle: reauth ? l10n.pinReauthBody : null,
      icon: reauth ? Icons.verified_user_outlined : Icons.cloud_off_outlined,
      children: [
        if (!reauth)
          FilledButton(onPressed: () => ref.read(pinGateProvider.notifier).retry(), child: Text(l10n.pinRetry)),
        if (reauth)
          FilledButton(onPressed: () => ref.read(authRepositoryProvider).signOut(), child: Text(l10n.signOut))
        else
          TextButton(onPressed: () => ref.read(authRepositoryProvider).signOut(), child: Text(l10n.signOut)),
      ],
    );
  }
}
