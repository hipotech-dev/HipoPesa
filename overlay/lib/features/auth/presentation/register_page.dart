import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_router.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/auth_repository.dart';
import '../domain/auth_models.dart';
import 'auth_messages.dart';
import 'auth_scaffold.dart';
import 'auth_validators.dart';

class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).register(
            email: _email.text.trim(),
            password: _password.text,
            displayName: _name.text,
          );
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = authErrorMessage(l10n, e.failure));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AuthScaffold(
      title: l10n.registerTitle,
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.name],
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: l10n.fullName,
                  prefixIcon: const Icon(Icons.person_outline, size: 20),
                ),
                validator: (v) => validateRequired(l10n, v),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: l10n.email,
                  prefixIcon: const Icon(Icons.mail_outline, size: 20),
                ),
                validator: (v) => validateEmail(l10n, v),
              ),
              const SizedBox(height: 16),
              PasswordField(
                controller: _password,
                label: l10n.password,
                autofillHint: AutofillHints.newPassword,
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() {}),
                validator: (v) => validateNewPassword(l10n, v),
              ),
              RequirementRow(met: _password.text.length >= 8, label: l10n.passwordRuleLength),
              const SizedBox(height: 16),
              PasswordField(
                controller: _confirm,
                label: l10n.confirmPassword,
                autofillHint: AutofillHints.newPassword,
                onSubmitted: _submit,
                onChanged: (_) => setState(() {}),
                validator: (v) => (v ?? '') != _password.text ? l10n.passwordsDoNotMatch : null,
              ),
              RequirementRow(
                met: _confirm.text.isNotEmpty && _confirm.text == _password.text,
                label: l10n.passwordRuleMatch,
              ),
              const SizedBox(height: 24),
              if (_error != null) InlineMessage(text: _error!, isError: true),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: BusyLabel(busy: _busy, label: l10n.signUp),
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(l10n.haveAccount),
                  TextButton(onPressed: () => context.go(AppRoutes.login), child: Text(l10n.signIn)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
