import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_router.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/auth_scaffold.dart';
import '../application/pin_gate_controller.dart';
import '../domain/pin_models.dart';
import 'pin_pages.dart';

enum _Step { password, newPin, done }

/// Forgot or change PIN. Free-plan design: there is no server to email a code, so the
/// proof of ownership is the account password, re-entered. The security rules accept a PIN
/// reset only after a sign-in within the last 5 minutes.
class PinRecoverPage extends ConsumerStatefulWidget {
  const PinRecoverPage({super.key});

  @override
  ConsumerState<PinRecoverPage> createState() => _PinRecoverPageState();
}

class _PinRecoverPageState extends ConsumerState<PinRecoverPage> {
  final _password = TextEditingController();
  _Step _step = _Step.password;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final l10n = AppLocalizations.of(context);
    if (_password.text.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final failure = await ref.read(pinGateProvider.notifier).confirmPassword(_password.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (failure == null) {
        _password.clear();
        _step = _Step.newPin;
      } else {
        _error = failure == PinFailure.wrongPassword ? l10n.recoverWrongPassword : l10n.pinServiceUnavailable;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    switch (_step) {
      case _Step.newPin:
        return PinCreateFlow(
          createTitle: l10n.recoverNewPinTitle,
          createIntro: l10n.pinSetupIntro,
          confirmTitle: l10n.recoverConfirmTitle,
          onSubmit: (pin) async {
            final failure = await ref.read(pinGateProvider.notifier).resetPin(pin);
            if (!mounted) return failure;
            if (failure == null) {
              setState(() => _step = _Step.done);
            } else if (failure == PinFailure.recentSignInRequired) {
              // More than 5 minutes passed: ask for the password again.
              setState(() {
                _step = _Step.password;
                _error = l10n.recoverSessionExpired;
              });
            }
            return failure;
          },
        );
      case _Step.done:
        return AuthScaffold(
          title: l10n.recoverDoneTitle,
          subtitle: l10n.recoverDoneBody,
          icon: Icons.check_circle_outline,
          children: [
            FilledButton(
              onPressed: () {
                ref.read(pinGateProvider.notifier).completeRecovery();
                context.go(AppRoutes.home);
              },
              child: Text(l10n.recoverContinue),
            ),
          ],
        );
      case _Step.password:
        return AuthScaffold(
          title: l10n.recoverTitle,
          subtitle: l10n.recoverIntro,
          icon: Icons.lock_reset_outlined,
          children: [
            TextField(
              controller: _password,
              autofocus: true,
              obscureText: true,
              enabled: !_busy,
              autofillHints: const [AutofillHints.password],
              decoration: InputDecoration(labelText: l10n.recoverPasswordLabel, errorText: _error),
              onSubmitted: (_) => _confirm(),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _confirm,
              child: _busy
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(l10n.recoverConfirm),
            ),
            TextButton(onPressed: () => context.go(AppRoutes.pinUnlock), child: Text(l10n.recoverBack)),
          ],
        );
    }
  }
}
