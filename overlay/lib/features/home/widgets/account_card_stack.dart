import 'dart:math' as math;

import 'package:flutter/gestures.dart' show GestureBinding, PointerScrollEvent;
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_router.dart';
import '../../../core/sound/sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../finance/application/finance_providers.dart';
import '../../finance/domain/finance_models.dart';
import '../../finance/domain/money.dart';
import '../../finance/presentation/format_helpers.dart';
import '../balance_visibility.dart';
import 'dashboard_section_header.dart';

/// Which account card is in front. Pure presentation state: it lives in memory
/// only (so it survives leaving and returning to the dashboard) and is never
/// read by any financial calculation, nor written to Firestore.
class SelectedAccountCard extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String accountId) => state = accountId;
}

final selectedAccountCardProvider =
    NotifierProvider<SelectedAccountCard, String?>(SelectedAccountCard.new);

/// The user's real accounts as an interactive, layered wallet.
///
/// Every card comes from [FinanceData.accounts] and the foreground card shows
/// `data.balances[account.id]`, the balance the rest of the app already uses.
/// Selecting a card never touches the aggregate balance (that is [BalanceCard]'s
/// job, computed from the same [FinanceData]).
///
/// Interactions:
///  * tap a card behind  -> it moves to the front (selection);
///  * swipe, or the arrow buttons -> previous / next account (selection);
///  * tap the front card or its "Details" pill -> the account's detail page.
class AccountCardStack extends ConsumerWidget {
  const AccountCardStack({super.key, required this.data});
  final FinanceData data;

  /// Cards are never stretched beyond this: phones/tablets (compact) ...
  static const double maxCardWidth = 440;

  /// ... and wide desktop columns.
  static const double maxWideCardWidth = 660;

  /// Column width from which the roomier desktop composition is used.
  static const double wideFrom = 560;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = data.accounts;
    if (accounts.isEmpty) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context);
    final lang = languageCodeOf(context);
    final brightness = Theme.of(context).brightness;
    final hidden = ref.watch(balanceHiddenProvider);
    final selectedId = ref.watch(selectedAccountCardProvider);

    final count = accounts.length;
    var selected = accounts.indexWhere((a) => a.id == selectedId);
    if (selected < 0) selected = 0; // new, renamed-away or deleted selection

    // The card brought to the front plays its own chime.
    void select(int index) {
      ref.read(appSoundsProvider).card(index);
      ref.read(selectedAccountCardProvider.notifier).select(accounts[index].id);
    }

    void step(int delta) => select((selected + delta + count) % count);

    final reduced = Motion.reduced(context);
    final duration = reduced ? Duration.zero : Motion.slow;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DashboardSectionHeader(
          title: l10n.yourAccounts,
          actionLabel: l10n.viewAll,
          onAction: () => context.push(AppRoutes.accounts),
        ),
        const SizedBox(height: Space.xs),
        LayoutBuilder(
          builder: (context, constraints) {
            // Wide columns (desktop) get larger, flatter cards with three layers
            // showing behind; narrow ones keep the compact phone stack.
            final wide = constraints.maxWidth >= wideFrom;
            final width = math.min(constraints.maxWidth, wide ? maxWideCardWidth : maxCardWidth);
            final layers = math.min(count - 1, wide ? 3 : 2);
            final peek = wide ? 36.0 : 24.0;
            final layerInset = wide ? 24.0 : 14.0;
            final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final baseHeight = wide ? (width * 0.33).clamp(190.0, 224.0) : (width * 0.38).clamp(132.0, 164.0);
            final cardHeight = baseHeight.toDouble() * textScale.clamp(1.0, 1.3).toDouble();
            final stackHeight = cardHeight + layers * peek;

            // Back to front, so the foreground card paints last.
            final order = List<int>.generate(count, (i) => i)
              ..sort((a, b) => _depth(b, selected, count).compareTo(_depth(a, selected, count)));

            return Center(
              child: SizedBox(
                width: width,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Horizontal drag, trackpad swipe and arrow keys only, so
                    // vertical scrolling is never intercepted.
                    _SwipeSurface(
                      enabled: count > 1,
                      onStep: step,
                      child: SizedBox(
                        height: stackHeight,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            for (final i in order)
                              _positionedCard(
                                context: context,
                                account: accounts[i],
                                depth: _depth(i, selected, count),
                                layers: layers,
                                peek: peek,
                                layerInset: layerInset,
                                wide: wide,
                                cardHeight: cardHeight,
                                styleIndex: i,
                                brightness: brightness,
                                duration: duration,
                                hidden: hidden,
                                lang: lang,
                                l10n: l10n,
                                onSelect: () => select(i),
                                onNext: () => step(1),
                                onChime: () => ref.read(appSoundsProvider).card(i),
                                count: count,
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (count > 1) ...[
                      const SizedBox(height: 0),
                      _Pager(
                        count: count,
                        selected: selected,
                        onSelect: select,
                        duration: duration,
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  /// 0 is the foreground card; higher numbers sit further back.
  static int _depth(int index, int selected, int count) => (index - selected + count) % count;

  Widget _positionedCard({
    required BuildContext context,
    required Account account,
    required int depth,
    required int layers,
    required double peek,
    required double layerInset,
    required bool wide,
    required double cardHeight,
    required int styleIndex,
    required Brightness brightness,
    required Duration duration,
    required bool hidden,
    required String lang,
    required AppLocalizations l10n,
    required VoidCallback onSelect,
    required VoidCallback onNext,
    required VoidCallback onChime,
    required int count,
  }) {
    final visible = depth <= layers;
    void openDetails() => context.push(AppRoutes.account(account.id));
    final slot = math.min(depth, layers);
    final front = depth == 0;
    final inset = slot * layerInset;

    return AnimatedPositioned(
      key: ValueKey('account-card-${account.id}'),
      duration: duration,
      curve: Motion.curve,
      left: inset,
      right: inset,
      top: (layers - slot) * peek,
      height: cardHeight,
      child: AnimatedOpacity(
        duration: duration,
        curve: Motion.curve,
        opacity: visible ? 1 : 0,
        child: IgnorePointer(
          ignoring: !visible,
          child: _AccountCardFace(
            account: account,
            front: front,
            visible: visible,
            slot: slot,
            wide: wide,
            styleIndex: styleIndex,
            brightness: brightness,
            duration: duration,
            hidden: hidden,
            balanceText: front ? formatMinor(data.balances[account.id] ?? 0, account.currency, locale: lang) : null,
            l10n: l10n,
            lang: lang,
            // Front card: a tap shows the next account (or opens it when it is the
            // only one). Cards behind come forward. "Details" always opens the account.
            onTap: front
                ? (count > 1
                    ? onNext
                    : () {
                        onChime();
                        openDetails();
                      })
                : onSelect,
            onOpenDetails: openDetails,
            canAdvance: count > 1,
          ),
        ),
      ),
    );
  }
}

/// One premium account card. Pure presentation: every value arrives ready-made.
class _AccountCardFace extends StatelessWidget {
  const _AccountCardFace({
    required this.account,
    required this.front,
    required this.visible,
    required this.slot,
    required this.wide,
    required this.styleIndex,
    required this.brightness,
    required this.duration,
    required this.hidden,
    required this.balanceText,
    required this.l10n,
    required this.lang,
    required this.onTap,
    required this.onOpenDetails,
    required this.canAdvance,
  });

  final Account account;
  final bool front;
  final bool visible;
  final int slot;
  final bool wide;
  final int styleIndex;
  final Brightness brightness;
  final Duration duration;
  final bool hidden;
  final String? balanceText;
  final AppLocalizations l10n;
  final String lang;
  final VoidCallback onTap;
  final VoidCallback onOpenDetails;
  final bool canAdvance;

  static const double _radius = 20;

  @override
  Widget build(BuildContext context) {
    final dark = brightness == Brightness.dark;
    final style = _cardStyles[styleIndex % _cardStyles.length];
    final radius = BorderRadius.circular(_radius);
    final typeLabel = accountTypeLabel(l10n, account.type);
    final description = account.description?.trim() ?? '';
    final detail = description.isNotEmpty
        ? description
        : l10n.accountSince(DateFormat.yMMM(lang).format(account.createdAt.toLocal()));

    final semanticsValue = front && !hidden ? balanceText : null;

    final face = AnimatedContainer(
      duration: duration,
      curve: Motion.curve,
      decoration: BoxDecoration(borderRadius: radius, boxShadow: _shadows(front, dark)),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Base: multi-stop gradient from the brand palette.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: style.begin,
                  end: style.end,
                  colors: [for (final c in style.colors) _tone(c, dark)],
                  stops: style.stops,
                ),
              ),
            ),
            // Soft light diffusion, one per corner, kept restrained.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: style.glowAlignment,
                  radius: 0.95,
                  colors: [style.glow.withValues(alpha: dark ? 0.26 : 0.34), style.glow.withValues(alpha: 0)],
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(1.0, -1.15),
                  radius: 0.7,
                  colors: [AppColors.mint.withValues(alpha: dark ? 0.12 : 0.2), AppColors.mint.withValues(alpha: 0)],
                ),
              ),
            ),
            // A faint glass sheen across the upper half.
            FractionallySizedBox(
              heightFactor: 0.55,
              alignment: Alignment.topCenter,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.white.withValues(alpha: 0.10), Colors.white.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
            // Quiet decorative identity: two concentric rings, no card numbers or network marks.
            Positioned(
              right: -46,
              bottom: -58,
              child: IgnorePointer(child: _Rings(color: Colors.white.withValues(alpha: 0.07))),
            ),
            // Ripple and keyboard focus live above the artwork, below the text.
            Positioned.fill(
              child: ExcludeSemantics(
                child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: visible ? onTap : null,
                  borderRadius: radius,
                  splashColor: Colors.white.withValues(alpha: 0.12),
                  highlightColor: Colors.white.withValues(alpha: 0.05),
                ),
              ),
              ),
            ),
            ExcludeSemantics(
              child: IgnorePointer(
              child: MediaQuery.withClampedTextScaling(
                minScaleFactor: 1,
                maxScaleFactor: 1.3,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(wide ? 26 : 18, wide ? 10 : 9, wide ? 26 : 18, wide ? 18 : 11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _TopRow(account: account, typeLabel: typeLabel, wide: wide),
                      const Spacer(),
                      _BalanceArea(
                        accountId: account.id,
                        front: front,
                        hidden: hidden,
                        text: balanceText,
                        duration: duration,
                        wide: wide,
                      ),
                      const SizedBox(height: Space.xs),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              detail,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _soft(12),
                            ),
                          ),
                          // Reserves the pill's space; the tappable pill is the overlay below.
                          Visibility(
                            visible: false,
                            maintainSize: true,
                            maintainAnimation: true,
                            maintainState: true,
                            child: _DetailsPill(label: l10n.accountCardDetails),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            ),
            // The "Details" button: its own tap target, above the card's tap area.
            if (front)
              Positioned(
                right: wide ? 26 : 18,
                bottom: wide ? 18 : 11,
                child: MediaQuery.withClampedTextScaling(
                  minScaleFactor: 1,
                  maxScaleFactor: 1.3,
                  child: Semantics(
                    button: true,
                    label: l10n.accountCardOpen,
                    excludeSemantics: true,
                    onTap: onOpenDetails,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          onTap: onOpenDetails,
                          borderRadius: BorderRadius.circular(Radii.pill),
                          child: _DetailsPill(key: const ValueKey('details'), label: l10n.accountCardDetails),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            // Cards behind recede under a soft navy veil.
            IgnorePointer(
              child: AnimatedOpacity(
                duration: duration,
                curve: Motion.curve,
                opacity: front ? 0 : (slot == 1 ? 0.18 : 0.32),
                child: const ColoredBox(color: AppColors.navy),
              ),
            ),
            // Fine translucent border.
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(color: Colors.white.withValues(alpha: dark ? 0.2 : 0.16)),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final labelParts = [account.name, typeLabel, account.currency];
    return ExcludeSemantics(
      excluding: !visible,
      child: Semantics(
        container: true,
        button: true,
        selected: front,
        label: labelParts.join(', '),
        value: semanticsValue,
        hint: front ? (canAdvance ? l10n.accountCardNext : l10n.accountCardOpen) : l10n.accountCardShow,
        onTap: visible ? onTap : null,
        child: MouseRegion(
          cursor: visible ? SystemMouseCursors.click : MouseCursor.defer,
          child: face,
        ),
      ),
    );
  }

  static List<BoxShadow> _shadows(bool front, bool dark) {
    if (dark) {
      return front
          ? [
              const BoxShadow(color: Color(0x73000000), blurRadius: 20, offset: Offset(0, 9)),
              BoxShadow(color: AppColors.emerald.withValues(alpha: 0.14), blurRadius: 30, spreadRadius: -6),
            ]
          : const [BoxShadow(color: Color(0x40000000), blurRadius: 12, offset: Offset(0, 6))];
    }
    return front
        ? [
            BoxShadow(color: AppColors.navy.withValues(alpha: 0.24), blurRadius: 20, offset: const Offset(0, 9)),
            BoxShadow(color: AppColors.emeraldDeep.withValues(alpha: 0.18), blurRadius: 10, offset: const Offset(0, 4)),
          ]
        : [BoxShadow(color: AppColors.navy.withValues(alpha: 0.12), blurRadius: 12, offset: const Offset(0, 6))];
  }

  /// Dark mode pulls the same brand colours a little deeper toward navy.
  static Color _tone(Color c, bool dark) => dark ? Color.lerp(c, AppColors.navy, 0.2)! : c;

  static TextStyle _soft(double size) =>
      TextStyle(color: Colors.white.withValues(alpha: 0.78), fontSize: size, fontWeight: FontWeight.w500);
}

class _TopRow extends StatelessWidget {
  const _TopRow({required this.account, required this.typeLabel, required this.wide});
  final Account account;
  final String typeLabel;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.18)),
          child: Icon(accountTypeIcon(account.type), size: 14, color: Colors.white),
        ),
        const SizedBox(width: Space.sm),
        Expanded(
          child: Text(
            account.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: Colors.white, fontSize: wide ? 17 : 15.5, fontWeight: FontWeight.w700, letterSpacing: -0.1),
          ),
        ),
        const SizedBox(width: Space.sm),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 150),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.24),
              borderRadius: BorderRadius.circular(Radii.pill),
            ),
            child: Text(
              '$typeLabel \u00B7 ${account.currency}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
    );
  }
}

/// The foreground card's own balance; cards behind show none.
class _BalanceArea extends StatelessWidget {
  const _BalanceArea({
    required this.accountId,
    required this.front,
    required this.hidden,
    required this.text,
    required this.duration,
    required this.wide,
  });
  final bool wide;
  final String accountId;
  final bool front;
  final bool hidden;
  final String? text;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: wide ? 48 : 36,
      child: AnimatedSwitcher(
        duration: duration,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.centerLeft,
          children: [...previous, ?current],
        ),
        child: front && text != null
            ? FittedBox(
                key: ValueKey('balance-$accountId-$hidden'),
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  hidden ? maskedAmount : text!,
                  semanticsLabel: hidden ? '' : null,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: wide ? 38 : 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              )
            : SizedBox(key: ValueKey('no-balance-$accountId')),
      ),
    );
  }
}

class _DetailsPill extends StatelessWidget {
  const _DetailsPill({super.key, required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 4, 6, 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(Radii.pill),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
          const Icon(Icons.chevron_right, size: 16, color: Colors.white),
        ],
      ),
    );
  }
}

class _Rings extends StatelessWidget {
  const _Rings({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    Widget ring(double size, double width) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: color, width: width)),
        );
    return SizedBox(
      width: 190,
      height: 190,
      child: Stack(alignment: Alignment.center, children: [ring(190, 18), ring(110, 12)]),
    );
  }
}

/// Dot indicator: shows which account is in front and jumps to any account.
/// (Tapping the front card steps forward; swiping or the keyboard steps back.)
class _Pager extends StatelessWidget {
  const _Pager({
    required this.count,
    required this.selected,
    required this.onSelect,
    required this.duration,
  });
  final int count;
  final int selected;
  final void Function(int index) onSelect;
  final Duration duration;

  static const int _maxDots = 7;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final active = dark ? AppColors.income : AppColors.emeraldDeep;
    final idle = theme.colorScheme.onSurface.withValues(alpha: 0.22);
    final counter = l10n.accountCardCounter(selected + 1, count);

    final Widget indicator = count <= _maxDots
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < count; i++)
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelect(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
                      child: AnimatedContainer(
                        duration: duration,
                        curve: Motion.curve,
                        width: i == selected ? 18 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: i == selected ? active : idle,
                          borderRadius: BorderRadius.circular(Radii.pill),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          )
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              '${selected + 1} / $count',
              style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          );

    return Center(
      child: Semantics(label: counter, liveRegion: true, child: ExcludeSemantics(child: indicator)),
    );
  }
}

/// A gradient recipe built only from HipoPesa's brand colours. Account number
/// `i` uses recipe `i % 4`, so neighbouring cards always differ. Light parts
/// stay at the corners; the areas under text stay deep enough for white text.
class _CardStyle {
  const _CardStyle({
    required this.colors,
    required this.stops,
    required this.begin,
    required this.end,
    required this.glow,
    required this.glowAlignment,
  });
  final List<Color> colors;
  final List<double> stops;
  final Alignment begin;
  final Alignment end;
  final Color glow;
  final Alignment glowAlignment;
}

const _cardStyles = <_CardStyle>[
  // Deep emerald blending into vibrant emerald, mint highlight.
  _CardStyle(
    colors: [Color(0xFF139A70), AppColors.emeraldDeep, Color(0xFF075A42)],
    stops: [0, 0.5, 1],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    glow: AppColors.mint,
    glowAlignment: Alignment(0.9, -1.0),
  ),
  // Navy into deep emerald with a soft green glow.
  _CardStyle(
    colors: [AppColors.navy, Color(0xFF0C3A3F), AppColors.emeraldDeep],
    stops: [0, 0.55, 1],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    glow: AppColors.emerald,
    glowAlignment: Alignment(1.0, 1.1),
  ),
  // Emerald into darker teal with translucent mint reflections.
  _CardStyle(
    colors: [Color(0xFF0C8566), Color(0xFF0A6B66), Color(0xFF0A4B5C)],
    stops: [0, 0.5, 1],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    glow: AppColors.mint,
    glowAlignment: Alignment(-0.2, -1.1),
  ),
  // Deep navy with subtle emerald light diffusion.
  _CardStyle(
    colors: [AppColors.navy, Color(0xFF0E2A36), AppColors.navy],
    stops: [0, 0.5, 1],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    glow: AppColors.emerald,
    glowAlignment: Alignment(-1.0, 1.1),
  ),
];

/// Drag, trackpad (horizontal scroll) and arrow-key navigation for the stack.
/// Only horizontal input is claimed, so the page still scrolls vertically.
class _SwipeSurface extends StatefulWidget {
  const _SwipeSurface({required this.enabled, required this.onStep, required this.child});
  final bool enabled;
  final void Function(int delta) onStep;
  final Widget child;

  @override
  State<_SwipeSurface> createState() => _SwipeSurfaceState();
}

class _SwipeSurfaceState extends State<_SwipeSurface> {
  DateTime _lastStep = DateTime.fromMillisecondsSinceEpoch(0);

  /// One trackpad swipe fires a stream of scroll events; take only the first.
  void _step(int delta) {
    final now = DateTime.now();
    if (now.difference(_lastStep).inMilliseconds < 450) return;
    _lastStep = now;
    widget.onStep(delta);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Focus(
      canRequestFocus: false,
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
          widget.onStep(1);
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
          widget.onStep(-1);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Listener(
        onPointerSignal: (event) {
          if (event is! PointerScrollEvent) return;
          final dx = event.scrollDelta.dx;
          if (dx.abs() < 8 || dx.abs() <= event.scrollDelta.dy.abs()) return;
          GestureBinding.instance.pointerSignalResolver.register(event, (_) => _step(dx > 0 ? 1 : -1));
        },
        child: GestureDetector(
          onHorizontalDragEnd: (details) {
            final v = details.primaryVelocity ?? 0;
            if (v <= -250) _step(1);
            if (v >= 250) _step(-1);
          },
          child: widget.child,
        ),
      ),
    );
  }
}
