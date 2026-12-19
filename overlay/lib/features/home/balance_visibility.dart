import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/settings/settings_controller.dart';
import '../../core/sound/sound_service.dart';
import '../../core/theme/app_tokens.dart';
import '../../l10n/generated/app_localizations.dart';

/// Whether balances on the dashboard are hidden. Only a display preference:
/// stored in SharedPreferences like the other settings, never touches financial data.
class BalanceVisibilityController extends Notifier<bool> {
  static const _key = 'settings.balanceHidden';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(_key) ?? false;

  Future<void> set(bool hidden) async {
    state = hidden;
    await ref.read(sharedPreferencesProvider).setBool(_key, hidden);
  }
}

final balanceHiddenProvider = NotifierProvider<BalanceVisibilityController, bool>(BalanceVisibilityController.new);

/// What is shown in place of a hidden amount.
const maskedAmount = '\u2022\u2022\u2022\u2022\u2022\u2022';

/// Eye button that hides or reveals balances.
class BalanceVisibilityControl extends ConsumerWidget {
  const BalanceVisibilityControl({super.key, required this.color});
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final hidden = ref.watch(balanceHiddenProvider);
    final label = hidden ? l10n.showBalance : l10n.hideBalance;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: InkResponse(
          onTap: () {
            ref.read(appSoundsProvider).balanceToggled(hidden: !hidden);
            ref.read(balanceHiddenProvider.notifier).set(!hidden);
          },
          radius: Sizes.touch / 2,
          child: SizedBox(
            width: Sizes.touch,
            height: Sizes.touch,
            child: AnimatedSwitcher(
              duration: Motion.reduced(context) ? Duration.zero : Motion.fast,
              child: Icon(
                hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                key: ValueKey(hidden),
                size: 20,
                color: color,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
