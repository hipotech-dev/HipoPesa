import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../application/auth_controller.dart';
import '../data/auth_repository.dart';
import '../domain/auth_models.dart';
import 'auth_messages.dart';
import 'auth_scaffold.dart';

class VerifyEmailPage extends ConsumerStatefulWidget {
  const VerifyEmailPage({super.key});

  @override
  ConsumerState<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends ConsumerState<VerifyEmailPage> {
  bool _busy = false;
  String? _message;
  bool _messageIsError = false;

  Future<void> _checkVerified() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).reload();
      final verified = ref.read(authControllerProvider).user?.emailVerified ?? false;
      if (!verified && mounted) {
        setState(() {
          _message = l10n.notVerifiedYet;
          _messageIsError = true;
        });
      }
      // When verified, the router moves the user to the app automatically.
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _message = authErrorMessage(l10n, e.failure);
          _messageIsError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await ref.read(authRepositoryProvider).sendEmailVerification();
      if (mounted) {
        setState(() {
          _message = l10n.verificationSent;
          _messageIsError = false;
        });
      }
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _message = authErrorMessage(l10n, e.failure);
          _messageIsError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final email = ref.watch(authControllerProvider).user?.email ?? '';
    return AuthScaffold(
      title: l10n.verifyTitle,
      subtitle: l10n.verifyBody(email),
      icon: Icons.mark_email_unread_outlined,
      children: [
        if (_message != null) InlineMessage(text: _message!, isError: _messageIsError),
        FilledButton(
          onPressed: _busy ? null : _checkVerified,
          child: BusyLabel(busy: _busy, label: l10n.verifiedContinue),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _busy ? null : _resend,
          icon: const Icon(Icons.send_outlined, size: 20),
          label: Text(l10n.resendEmail),
        ),
        const SizedBox(height: 16),
        Text(l10n.verifyHint, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 16),
        const Divider(),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => ref.read(authRepositoryProvider).signOut(),
          child: Text(l10n.signOut),
        ),
      ],
    );
  }
}
