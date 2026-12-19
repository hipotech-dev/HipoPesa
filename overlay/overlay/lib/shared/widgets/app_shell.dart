import 'dart:ui' show ImageFilter;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/app_router.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../features/notifications/alert_settings.dart';
import '../../features/notifications/notification_bell.dart';
import '../../features/profile/profile_photo.dart';
import '../../l10n/generated/app_localizations.dart';
import 'brand_logo.dart';
import 'language_toggle.dart';
import 'user_avatar.dart';

/// The user's choice for the sidebar; null means "follow the window width".
class SidebarController extends Notifier<bool?> {
  static const _key = 'settings.sidebarExpanded';

  @override
  bool? build() => ref.watch(sharedPreferencesProvider).getBool(_key);

  Future<void> set(bool expanded) async {
    state = expanded;
    await ref.read(sharedPreferencesProvider).setBool(_key, expanded);
  }
}

final sidebarProvider = NotifierProvider<SidebarController, bool?>(SidebarController.new);

typedef _Destination = ({String path, IconData icon, IconData selected, String label});

_Destination _destination(AppLocalizations l10n, String path) => switch (path) {
      AppRoutes.home => (path: path, icon: Icons.home_outlined, selected: Icons.home_rounded, label: l10n.navHome),
      AppRoutes.transactions => (
          path: path,
          icon: Icons.swap_horiz_outlined,
          selected: Icons.swap_horiz_rounded,
          label: l10n.navTransactions
        ),
      AppRoutes.accounts => (
          path: path,
          icon: Icons.account_balance_wallet_outlined,
          selected: Icons.account_balance_wallet_rounded,
          label: l10n.accounts
        ),
      AppRoutes.budgets => (
          path: path,
          icon: Icons.pie_chart_outline,
          selected: Icons.pie_chart_rounded,
          label: l10n.navBudgets
        ),
      AppRoutes.reports => (
          path: path,
          icon: Icons.insert_chart_outlined,
          selected: Icons.insert_chart_rounded,
          label: l10n.navReports
        ),
      AppRoutes.settings => (
          path: path,
          icon: Icons.settings_outlined,
          selected: Icons.settings_rounded,
          label: l10n.settings
        ),
      _ => (path: path, icon: Icons.person_outline, selected: Icons.person_rounded, label: l10n.navProfile),
    };

List<({String title, List<String> paths})> _groups(AppLocalizations l10n) => [
      (title: l10n.overviewGroup, paths: const [AppRoutes.home]),
      (title: l10n.moneyGroup, paths: const [AppRoutes.transactions, AppRoutes.accounts, AppRoutes.budgets]),
      (title: l10n.insightsGroup, paths: const [AppRoutes.reports]),
      (title: l10n.personalGroup, paths: const [AppRoutes.profile, AppRoutes.settings]),
    ];

/// Bottom bar on phones and tablets; collapsible sidebar and top bar on desktop.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.location, required this.child, this.bottomBar = true});
  final String location;
  final Widget child;

  /// False for pages pushed on top of the tabs (forms, accounts, settings).
  final bool bottomBar;

  static const _tabs = [
    AppRoutes.home,
    AppRoutes.transactions,
    AppRoutes.budgets,
    AppRoutes.reports,
    AppRoutes.profile,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final active = '/${Uri.parse(location).pathSegments.firstOrNull ?? 'home'}';
    // Saves new budget and goal alerts while the app is open.
    ref.watch(alertSyncProvider);

    if (width >= Breakpoints.desktop) {
      final expanded = ref.watch(sidebarProvider) ?? width >= Breakpoints.wide;
      return Scaffold(
        body: Row(
          children: [
            _Sidebar(active: active, expanded: expanded),
            Expanded(
              child: Column(
                children: [
                  _TopBar(active: active),
                  Expanded(child: child),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (!bottomBar) return child;

    final items = [for (final p in _tabs) _destination(l10n, p)];
    final index = _tabs.indexOf(active);
    return Scaffold(
      // The floating bar overlaps the page; the Scaffold adds its height to the
      // body's bottom padding, so scrolling content is never hidden behind it.
      extendBody: true,
      body: child,
      bottomNavigationBar: _GlassTabBar(
        selectedIndex: index < 0 ? 0 : index,
        onSelected: (i) => context.go(_tabs[i]),
        destinations: [
          for (final d in items)
            NavigationDestination(icon: Icon(d.icon), selectedIcon: Icon(d.selected), label: d.label),
        ],
      ),
    );
  }
}

/// Phone tab bar: a floating, rounded rectangle of frosted glass.
class _GlassTabBar extends StatelessWidget {
  const _GlassTabBar({required this.selectedIndex, required this.onSelected, required this.destinations});
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<Widget> destinations;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(28);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.lg, 0, Space.lg, Space.md),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? 0.45 : 0.14),
                blurRadius: 28,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: dark
                        ? [Colors.white.withValues(alpha: 0.12), Colors.white.withValues(alpha: 0.05)]
                        : [Colors.white.withValues(alpha: 0.82), Colors.white.withValues(alpha: 0.55)],
                  ),
                  border: Border.all(color: Colors.white.withValues(alpha: dark ? 0.16 : 0.7), width: 1),
                ),
                child: NavigationBar(
                  backgroundColor: Colors.transparent,
                  surfaceTintColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  selectedIndex: selectedIndex,
                  onDestinationSelected: onSelected,
                  destinations: destinations,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Sidebar extends ConsumerWidget {
  const _Sidebar({required this.active, required this.expanded});
  final String active;
  final bool expanded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return AnimatedContainer(
      duration: Motion.reduced(context) ? Duration.zero : Motion.medium,
      curve: Motion.curve,
      width: expanded ? Sizes.sidebar : Sizes.sidebarCollapsed,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(right: BorderSide(color: theme.colorScheme.outlineVariant)),
      ),
      // Labels appear only once there is room for them, so nothing overflows mid-animation.
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth > Sizes.sidebar - 40;
          return SafeArea(
            child: Column(
              children: [
                SizedBox(
                  height: Sizes.topBar,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.xl - 4),
                    child: Align(
                      alignment: wide ? Alignment.centerLeft : Alignment.center,
                      child: wide ? const BrandLogo(size: 34) : const BrandMark(size: 34),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: Space.md, vertical: Space.sm),
                    children: [
                      for (final group in _groups(l10n)) ...[
                        if (wide)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(Space.md, Space.lg, Space.md, Space.sm),
                            child: Text(
                              group.title.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                                letterSpacing: 1.1,
                              ),
                            ),
                          )
                        else
                          const Padding(padding: EdgeInsets.symmetric(vertical: Space.sm), child: Divider()),
                        for (final path in group.paths)
                          _NavItem(destination: _destination(l10n, path), selected: path == active, wide: wide),
                      ],
                    ],
                  ),
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.all(Space.sm),
                  child: Align(
                    alignment: wide ? Alignment.centerRight : Alignment.center,
                    child: IconButton(
                      tooltip: expanded ? l10n.collapseSidebar : l10n.expandSidebar,
                      icon: Icon(expanded ? Icons.chevron_left : Icons.chevron_right),
                      onPressed: () => ref.read(sidebarProvider.notifier).set(!expanded),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.destination, required this.selected, required this.wide});
  final _Destination destination;
  final bool selected;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = AppColors.accent(theme.brightness);
    final color = selected ? accent : scheme.onSurfaceVariant;
    final radius = BorderRadius.circular(Radii.md);
    final duration = Motion.reduced(context) ? Duration.zero : Motion.fast;

    final item = Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Semantics(
        selected: selected,
        button: true,
        child: AnimatedContainer(
          duration: duration,
          curve: Motion.curve,
          decoration: BoxDecoration(
            color: selected ? AppColors.accentSoft(theme.brightness) : Colors.transparent,
            borderRadius: radius,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: radius,
              onTap: () => context.go(destination.path),
              child: SizedBox(
                height: Sizes.touch,
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    // Selected indicator: a short accent bar that grows in.
                    AnimatedContainer(
                      duration: duration,
                      curve: Motion.curve,
                      margin: const EdgeInsets.only(left: 2),
                      width: 3,
                      height: selected ? 20 : 0,
                      decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(Radii.pill)),
                    ),
                    Row(
                      mainAxisAlignment: wide ? MainAxisAlignment.start : MainAxisAlignment.center,
                      children: [
                        if (wide) const SizedBox(width: Space.md),
                        Icon(selected ? destination.selected : destination.icon, size: Sizes.icon + 2, color: color),
                        if (wide) ...[
                          const SizedBox(width: Space.md),
                          Expanded(
                            child: Text(
                              destination.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: color, fontWeight: selected ? FontWeight.w700 : FontWeight.w500),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return wide ? item : Tooltip(message: destination.label, child: item);
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar({required this.active});
  final String active;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final themeMode = ref.watch(settingsControllerProvider.select((s) => s.themeMode));
    final user = ref.watch(authControllerProvider).user;
    final name = user?.displayName?.trim() ?? '';
    final group = _groups(l10n).where((g) => g.paths.contains(active)).firstOrNull;

    return Container(
      height: Sizes.topBar,
      padding: const EdgeInsets.symmetric(horizontal: Space.xxl),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: theme.colorScheme.outlineVariant)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              group == null ? '' : '${group.title}  /  ${_destination(l10n, active).label}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
          const NotificationBell(),
          const LanguageToggle(),
          PopupMenuButton<ThemeMode>(
            tooltip: l10n.appearance,
            icon: Icon(theme.brightness == Brightness.dark ? Icons.dark_mode_outlined : Icons.light_mode_outlined),
            initialValue: themeMode,
            onSelected: (m) => ref.read(settingsControllerProvider.notifier).setThemeMode(m),
            itemBuilder: (context) => [
              PopupMenuItem(value: ThemeMode.system, child: Text(l10n.themeSystem)),
              PopupMenuItem(value: ThemeMode.light, child: Text(l10n.themeLight)),
              PopupMenuItem(value: ThemeMode.dark, child: Text(l10n.themeDark)),
            ],
          ),
          const SizedBox(width: Space.sm),
          PopupMenuButton<String>(
            tooltip: l10n.accountMenu,
            onSelected: (value) {
              if (value == 'signOut') {
                ref.read(authRepositoryProvider).signOut();
              } else {
                context.go(value);
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(value: AppRoutes.profile, child: Text(l10n.navProfile)),
              PopupMenuItem(value: AppRoutes.settings, child: Text(l10n.settings)),
              PopupMenuItem(value: 'signOut', child: Text(l10n.signOut)),
            ],
            child: UserAvatar(name: name, photo: ref.watch(profilePhotoProvider), size: 36),
          ),
        ],
      ),
    );
  }
}

/// Back button for pages that can be opened directly from a link or the sidebar.
class HomeBackButton extends StatelessWidget {
  const HomeBackButton({super.key});

  @override
  Widget build(BuildContext context) {
    if (context.canPop()) return const BackButton();
    if (Breakpoints.isDesktop(context)) return const SizedBox.shrink();
    return BackButton(onPressed: () => context.go(AppRoutes.home));
  }
}
