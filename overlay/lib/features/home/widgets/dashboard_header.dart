import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';

/// Time-based greeting, the user's name, an avatar and a search field that
/// opens the real transaction search.
class DashboardHeader extends StatelessWidget {
  const DashboardHeader({super.key, required this.name, this.now});

  /// Display name, possibly empty.
  final String name;

  /// Injectable clock for the greeting; defaults to the current time.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final hour = (now ?? DateTime.now()).hour;
    final greeting = hour < 12
        ? l10n.greetingMorning
        : hour < 17
            ? l10n.greetingAfternoon
            : l10n.greetingEvening;
    final first = name.trim().split(' ').first;
    final width = MediaQuery.sizeOf(context).width;
    // On desktop the top bar already carries the avatar and account menu.
    final showAvatar = !Breakpoints.isDesktop(context);
    final inline = width >= 640;

    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          first.isEmpty ? greeting : '$greeting,',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        Text(
          first.isEmpty ? l10n.greetingPlain : first,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleLarge?.copyWith(fontSize: 21),
        ),
      ],
    );

    final top = Row(
      children: [
        if (showAvatar) ...[_Avatar(name: first), const SizedBox(width: Space.md)],
        Expanded(child: title),
        if (inline) ...[const SizedBox(width: Space.lg), const SizedBox(width: 360, child: DashboardSearchField())],
      ],
    );

    if (inline) return top;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [top, const SizedBox(height: Space.lg), const DashboardSearchField()],
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final initial = name.isEmpty ? null : name.substring(0, 1).toUpperCase();
    return Tooltip(
      message: l10n.navProfile,
      child: Semantics(
        button: true,
        label: l10n.navProfile,
        child: InkResponse(
          onTap: () => context.go(AppRoutes.profile),
          child: Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.violet, AppColors.violetDeep],
              ),
            ),
            child: initial == null
                ? const Icon(Icons.person_outline, size: Sizes.icon, color: AppColors.white)
                : Text(
                    initial,
                    style: const TextStyle(color: AppColors.white, fontWeight: FontWeight.w700, fontSize: 17),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Submitting opens the Transactions page with the query applied.
class DashboardSearchField extends StatefulWidget {
  const DashboardSearchField({super.key});

  @override
  State<DashboardSearchField> createState() => _DashboardSearchFieldState();
}

class _DashboardSearchFieldState extends State<DashboardSearchField> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit([String? _]) {
    final query = _controller.text.trim();
    final location = query.isEmpty
        ? AppRoutes.transactions
        : Uri(path: AppRoutes.transactions, queryParameters: {'q': query}).toString();
    context.go(location);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return TextField(
      controller: _controller,
      textInputAction: TextInputAction.search,
      onSubmitted: _submit,
      decoration: InputDecoration(
        hintText: l10n.searchHint,
        isDense: true,
        prefixIcon: Icon(Icons.search, size: Sizes.icon + 2, color: scheme.onSurfaceVariant),
        suffixIcon: IconButton(
          tooltip: l10n.searchHint,
          icon: Icon(Icons.arrow_forward, size: Sizes.icon, color: scheme.onSurfaceVariant),
          onPressed: _submit,
        ),
        filled: true,
        fillColor: scheme.surface,
        contentPadding: const EdgeInsets.symmetric(vertical: Space.md),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.md),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.md),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
      ),
    );
  }
}
