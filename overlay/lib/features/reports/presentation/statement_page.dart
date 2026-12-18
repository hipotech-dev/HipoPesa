import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/async_body.dart';
import '../../../shared/widgets/ui.dart';
import '../../finance/presentation/format_helpers.dart';
import '../application/report_providers.dart';
import 'statement_actions.dart';
import 'statement_view.dart';

/// Full preview of the selected statement with all export actions.
class StatementPage extends ConsumerWidget {
  const StatementPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lang = languageCodeOf(context);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: BackButton(onPressed: () => context.canPop() ? context.pop() : context.go(AppRoutes.reports)),
        title: Text(l10n.statementPreview),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: ListView(
              padding: const EdgeInsets.all(Space.xl),
              children: [
                AsyncBody(
                  value: ref.watch(statementProvider),
                  builder: (context, statement) {
                    if (statement == null) {
                      return EmptyState(icon: Icons.date_range_outlined, title: l10n.customRangeNeeded);
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        StatementActionBar(statement: statement),
                        const SizedBox(height: Space.lg),
                        StatementView(statement: statement, lang: lang),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
