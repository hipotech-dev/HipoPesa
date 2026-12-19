import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/ui.dart';
import '../../shared/widgets/user_avatar.dart';
import '../auth/application/auth_controller.dart';
import '../profile/profile_photo.dart';

/// Upload, change or remove the profile photo shown on the dashboard.
class ProfilePhotoSection extends ConsumerStatefulWidget {
  const ProfilePhotoSection({super.key});

  @override
  ConsumerState<ProfilePhotoSection> createState() => _ProfilePhotoSectionState();
}

class _ProfilePhotoSectionState extends ConsumerState<ProfilePhotoSection> {
  bool _busy = false;

  Future<void> _run(Future<String?> Function() action) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final message = await action();
      if (message != null) messenger.showSnackBar(SnackBar(content: Text(message)));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.photoError)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final photo = ref.watch(profilePhotoProvider);
    final user = ref.watch(authControllerProvider).user;
    final name = (user?.displayName?.trim().isNotEmpty ?? false) ? user!.displayName! : (user?.email ?? '');
    final controller = ref.read(profilePhotoProvider.notifier);

    return SurfaceCard(
      child: Row(
        children: [
          UserAvatar(name: name, photo: photo, size: 72),
          const SizedBox(width: Space.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.profilePhoto, style: theme.textTheme.titleMedium),
                const SizedBox(height: Space.xs),
                Text(l10n.profilePhotoHint, style: theme.textTheme.bodySmall),
                const SizedBox(height: Space.md),
                Wrap(
                  spacing: Space.sm,
                  runSpacing: Space.sm,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _run(() async {
                                if (!await controller.pick()) return null;
                                return controller.lastSyncOk ? l10n.photoUpdated : l10n.photoNotSynced;
                              }),
                      icon: _busy
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.photo_camera_outlined, size: Sizes.icon),
                      label: Text(photo == null ? l10n.uploadPhoto : l10n.changePhoto),
                    ),
                    if (photo != null)
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => _run(() async {
                                  await controller.remove();
                                  return controller.lastSyncOk ? l10n.photoRemoved : l10n.photoNotSynced;
                                }),
                        child: Text(l10n.removePhoto),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
