import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../shared/widgets/app_shell.dart';
import '../../shared/widgets/ui.dart';
import '../finance/presentation/format_helpers.dart';
import 'alert_rules.dart';
import 'alert_text.dart';
import 'app_notification.dart';
import 'notification_data.dart';

class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(notificationsProvider);
    final all = state.value;
    final items = all == null ? const <AppNotification>[] : visibleNotifications(all);
    final writer = ref.watch(notificationWriterProvider);
    final hasUnread = items.any((n) => !n.read);

    final Widget body;
    if (all == null && state.hasError) {
      body = StatusBanner(text: l10n.loadError);
    } else if (all == null) {
      body = const Center(child: Padding(padding: EdgeInsets.all(Space.xxl), child: CircularProgressIndicator()));
    } else if (items.isEmpty) {
      body = EmptyState(
        icon: Icons.notifications_none_outlined,
        title: l10n.notificationsEmpty,
        body: l10n.notificationsEmptyBody,
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.end,
            spacing: Space.sm,
            children: [
              if (hasUnread)
                TextButton(
                  onPressed: writer == null ? null : () => writer.markAllRead(items),
                  child: Text(l10n.notificationsMarkAllRead),
                ),
              TextButton(
                onPressed: writer == null ? null : () => writer.dismissAll(items),
                child: Text(l10n.notificationsClear),
              ),
            ],
          ),
          for (final n in items) ...[
            _NotificationTile(
              notification: n,
              onOpen: writer == null || n.read ? null : () => writer.markRead(n.id),
              onDismiss: writer == null ? null : () => writer.dismiss(n.id),
            ),
            const SizedBox(height: Space.md),
          ],
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false, leading: const HomeBackButton(), title: Text(l10n.notifications)),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(padding: const EdgeInsets.all(Space.xl), children: [body]),
          ),
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onOpen, required this.onDismiss});
  final AppNotification notification;
  final VoidCallback? onOpen;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final text = alertText(l10n, notification, languageCodeOf(context));
    final (icon, color) = switch (notification.type) {
      AlertType.budgetWarning => (Icons.pie_chart_outline, const Color(0xFFB7791F)),
      AlertType.budgetExceeded => (Icons.warning_amber_rounded, theme.colorScheme.error),
      AlertType.goalReached => (Icons.flag_outlined, theme.colorScheme.primary),
      AlertType.goalDueSoon => (Icons.event_outlined, const Color(0xFFB7791F)),
      AlertType.goalOverdue => (Icons.event_busy_outlined, theme.colorScheme.error),
    };
    final unread = !notification.read;

    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(Radii.md),
      child: SurfaceCard(
        padding: const EdgeInsets.all(Space.lg),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconBadge(icon: icon, color: color, size: 40),
            const SizedBox(width: Space.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    text.title,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: unread ? FontWeight.w800 : FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(text.body, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: Space.xs),
                  Text(
                    formatRelativeDateTime(context, notification.createdAt),
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            if (unread)
              Padding(
                padding: const EdgeInsets.only(top: 6, right: Space.xs),
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: theme.colorScheme.primary, shape: BoxShape.circle),
                ),
              ),
            IconButton(
              tooltip: l10n.notificationDismiss,
              visualDensity: VisualDensity.compact,
              onPressed: onDismiss,
              icon: const Icon(Icons.close, size: Sizes.icon),
            ),
          ],
        ),
      ),
    );
  }
}
