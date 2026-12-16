import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/generated/app_localizations.dart';

/// Responsive navigation: bottom bar on phones/tablets, sidebar on desktop.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  static const double desktopBreakpoint = 900;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final items = <({IconData icon, IconData selected, String label})>[
      (icon: Icons.home_outlined, selected: Icons.home_rounded, label: l10n.navHome),
      (icon: Icons.swap_horiz_outlined, selected: Icons.swap_horiz_rounded, label: l10n.navTransactions),
      (icon: Icons.pie_chart_outline, selected: Icons.pie_chart_rounded, label: l10n.navBudgets),
      (icon: Icons.insert_chart_outlined, selected: Icons.insert_chart_rounded, label: l10n.navReports),
      (icon: Icons.person_outline, selected: Icons.person_rounded, label: l10n.navProfile),
    ];

    void select(int i) => navigationShell.goBranch(i, initialLocation: i == navigationShell.currentIndex);

    if (MediaQuery.sizeOf(context).width >= desktopBreakpoint) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              extended: true,
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: select,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(l10n.appName, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              ),
              destinations: [
                for (final i in items)
                  NavigationRailDestination(icon: Icon(i.icon), selectedIcon: Icon(i.selected), label: Text(i.label)),
              ],
            ),
            Expanded(child: navigationShell),
          ],
        ),
      );
    }

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: select,
        destinations: [
          for (final i in items)
            NavigationDestination(icon: Icon(i.icon), selectedIcon: Icon(i.selected), label: i.label),
        ],
      ),
    );
  }
}
