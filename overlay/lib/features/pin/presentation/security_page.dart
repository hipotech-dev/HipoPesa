import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/app_shell.dart';
import '../../../shared/widgets/ui.dart';
import '../application/pin_gate_controller.dart';
import '../data/pin_backend.dart';
import '../domain/pin_models.dart';
import 'password_dialog.dart';

final _devicesProvider = StreamProvider.autoDispose<List<SessionInfo>>((ref) => ref.watch(pinBackendProvider).watchSessions());
final _eventsProvider = StreamProvider.autoDispose<List<SecurityEvent>>((ref) => ref.watch(pinBackendProvider).watchEvents());
final _currentDeviceProvider = FutureProvider.autoDispose<String?>((ref) => ref.watch(pinBackendProvider).currentSessionId());

String _ago(DateTime? t) {
  if (t == null) return '-';
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return '<1 min';
  if (d.inHours < 1) return '${d.inMinutes} min';
  if (d.inDays < 1) return '${d.inHours} h';
  return '${d.inDays} d';
}

String _eventLabel(AppLocalizations l10n, String type) => switch (type) {
      'pin_created' => l10n.securityEventPinCreated,
      'pin_changed' => l10n.securityEventPinChanged,
      'session_added' => l10n.securityEventDeviceAdded,
      'session_revoked' => l10n.securityEventDeviceRevoked,
      _ => type,
    };

class SecurityPage extends ConsumerWidget {
  const SecurityPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final mode = ref.watch(pinModeProvider);
    final titleStyle = Theme.of(context).textTheme.titleMedium;

    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false, leading: const HomeBackButton(), title: Text(l10n.securityTitle)),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(Space.xl),
              children: [
                if (mode == PinMode.off)
                  SurfaceCard(child: Text(l10n.securityNotEnabled))
                else ...[
                  const _AutoLockCard(),
                  const SizedBox(height: Space.lg),
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.pin_outlined),
                          title: Text(l10n.securityChangePin),
                          subtitle: Text(l10n.securityChangePinHint),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.push(AppRoutes.pinRecover),
                        ),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.lock_outline),
                          title: Text(l10n.securityLockNow),
                          onTap: () => ref.read(pinGateProvider.notifier).lock(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.lg),
                  _DevicesCard(titleStyle: titleStyle),
                  const SizedBox(height: Space.lg),
                  _EventsCard(titleStyle: titleStyle),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AutoLockCard extends ConsumerWidget {
  const _AutoLockCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final current = ref.watch(autoLockProvider);
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.securityAutoLock, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: Space.md),
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.sm,
            children: [
              for (final s in autoLockChoices)
                ChoiceChip(
                  label: Text(s == 0 ? l10n.securityAutoLockNow : l10n.securityAfterMinutes(s ~/ 60)),
                  selected: current == s,
                  onSelected: (_) => ref.read(autoLockProvider.notifier).set(s),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DevicesCard extends ConsumerWidget {
  const _DevicesCard({required this.titleStyle});
  final TextStyle? titleStyle;

  Future<void> _revoke(BuildContext context, WidgetRef ref, SessionInfo d) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final gate = ref.read(pinGateProvider.notifier);
    final backend = ref.read(pinBackendProvider);
    final confirmed = await askPassword(
      context,
      title: l10n.securityRevokeTitle,
      confirm: gate.confirmPassword,
    );
    if (!confirmed) return;
    try {
      await backend.revokeSession(d.id);
    } on PinException {
      messenger.showSnackBar(SnackBar(content: Text(l10n.pinServiceUnavailable)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final devices = ref.watch(_devicesProvider);
    final current = ref.watch(_currentDeviceProvider).value;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.securityDevices, style: titleStyle),
          const SizedBox(height: Space.sm),
          devices.when(
            loading: () => const Padding(padding: EdgeInsets.all(Space.lg), child: Center(child: CircularProgressIndicator())),
            error: (error, stackTrace) => Text(l10n.pinServiceUnavailable),
            data: (list) {
              if (list.isEmpty) return Text(l10n.securityDevicesEmpty);
              return Column(
                children: [
                  for (final d in list)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(d.platform == 'web' ? Icons.language : Icons.smartphone),
                      title: Text(d.id == current ? '${d.name} · ${l10n.securityThisDevice}' : d.name),
                      subtitle: Text(l10n.securitySignedInAgo(_ago(d.createdAt))),
                      trailing: d.id != current
                          ? TextButton(onPressed: () => _revoke(context, ref, d), child: Text(l10n.securityRevoke))
                          : null,
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _EventsCard extends ConsumerWidget {
  const _EventsCard({required this.titleStyle});
  final TextStyle? titleStyle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final events = ref.watch(_eventsProvider);
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.securityRecentActivity, style: titleStyle),
          const SizedBox(height: Space.sm),
          events.when(
            loading: () => const Padding(padding: EdgeInsets.all(Space.lg), child: Center(child: CircularProgressIndicator())),
            error: (error, stackTrace) => Text(l10n.pinServiceUnavailable),
            data: (list) => list.isEmpty
                ? Text(l10n.securityDevicesEmpty)
                : Column(
                    children: [
                      for (final e in list)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(_eventLabel(l10n, e.type)),
                          trailing: Text(_ago(e.at)),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
