import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/app_page.dart';
import '../../shared/widgets/ui.dart';
import '../../shared/widgets/user_avatar.dart';
import 'profile_photo.dart';
import '../auth/application/auth_controller.dart';
import '../auth/data/auth_repository.dart';
import '../auth/domain/auth_models.dart';
import '../auth/presentation/auth_messages.dart';
import '../auth/presentation/auth_validators.dart';

class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: ref.read(authControllerProvider).user?.displayName ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).updateDisplayName(_name.text);
      messenger.showSnackBar(SnackBar(content: Text(l10n.profileUpdated)));
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = authErrorMessage(l10n, e.failure));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final user = ref.watch(authControllerProvider).user;

    return AppPage(
      title: l10n.navProfile,
      maxWidth: 720,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  UserAvatar(
                    name: user?.displayName?.trim().isNotEmpty ?? false ? user!.displayName! : (user?.email ?? ''),
                    photo: ref.watch(profilePhotoProvider),
                    size: 56,
                  ),
                  const SizedBox(height: Space.md),
                  Text(user?.email ?? '', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  if (user?.emailVerified ?? false) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.verified_outlined, size: 18, color: theme.colorScheme.primary),
                        const SizedBox(width: 6),
                        Text(l10n.emailVerifiedBadge, style: theme.textTheme.bodyMedium),
                      ],
                    ),
                  ],
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(labelText: l10n.displayName),
                    validator: (v) => validateRequired(l10n, v),
                  ),
                  const SizedBox(height: 16),
                  if (_error != null) StatusBanner(text: _error!),
                  FilledButton(
                    onPressed: _busy ? null : _save,
                    child: _busy
                        ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                        : Text(l10n.save),
                  ),
                ],
              ),
            ),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.account_balance_wallet_outlined),
            title: Text(l10n.accounts),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.accounts),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.settings_outlined),
            title: Text(l10n.settings),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.settings),
          ),
        ),
        OutlinedButton.icon(
          onPressed: () => ref.read(authRepositoryProvider).signOut(),
          icon: const Icon(Icons.logout),
          label: Text(l10n.signOut),
        ),
      ],
    );
  }
}
