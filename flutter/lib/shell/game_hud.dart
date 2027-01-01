import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'aurora_glass.dart';
import 'game_clock.dart';
import 'game_colors.dart';
import 'game_panel_dialog.dart';
import 'l10n.dart';

enum HudPriority { essential, normal, secondary }

/// Смысл показателя HUD, когда его подпись зависит от вида запуска.
enum HudMeaning { unspecified, level, trailStep }

class HudItem {
  const HudItem({
    this.key,
    required this.label,
    required this.value,
    this.icon,
    this.priority,
    this.widthSample,
    this.displayValue,
    this.meaning = HudMeaning.unspecified,
  });

  final Key? key;
  final String label;
  final String value;
  final IconData? icon;
  final HudPriority? priority;

  /// Optional compact visual value. The full value stays in semantics,
  /// details, tooltips and bugFX context.
  final String? displayValue;

  /// Stable widest value for this round, not the current counter value.
  final String? widthSample;

  /// Meaning of the indicator. A trail-step launch relabels [HudMeaning.level]
  /// (or an unspecified item whose label is the shared "level" string) without
  /// touching the game that produced it.
  final HudMeaning meaning;
}

/// HUD of a trail-step launch: the game's own level indicator becomes the
/// trail step. With [trailPosition] <= 0 the items are returned unchanged.
List<HudItem> hudItemsForLaunch(
  List<HudItem> items, {
  required int trailPosition,
}) {
  if (trailPosition <= 0) return items;
  return [
    for (final item in items)
      if (item.meaning == HudMeaning.level ||
          (item.meaning == HudMeaning.unspecified &&
              item.label == L.t('level')))
        HudItem(
          key: item.key,
          label: L.t('trailStep'),
          value: '$trailPosition',
          icon: item.icon,
          priority: item.priority,
          widthSample: item.widthSample,
          meaning: HudMeaning.trailStep,
        )
      else
        item,
  ];
}

/// One row: standard spacing → compact spacing → compact + overflow.
/// The constraints, labels and width samples determine the layout, never
/// the live counters. A timer acquiring another digit cannot move the field.
class GameHud extends StatefulWidget {
  const GameHud({
    super.key,
    required this.items,
    this.trailing,
    this.aurora = false,
    this.stableHeight = false,
  });

  final List<HudItem> items;
  final Widget? trailing;
  final bool aurora;
  final bool stableHeight;

  @override
  State<GameHud> createState() => _GameHudState();
}

class _GameHudState extends State<GameHud> {
  List<HudItem> get items => widget.items;
  Widget? get trailing => widget.trailing;
  bool get aurora => widget.aurora;
  final _widths = <String, double>{};
  (TextStyle, TextScaler, TextDirection)? _textMetrics;

  /// [brief] — ряд не помещается: приписка уступает место соседним показателям.
  String _sample(HudItem item, {required bool brief}) {
    if (item.widthSample case final sample?) return sample;
    if (item.displayValue case final compact?) return compact;
    // «Раунд · уровень» одним значком: место и под приписку, она за раунд не меняется.
    if (_noted.firstMatch(item.value) case final match? when !brief) {
      return '88/88${match[1]!.replaceAll(RegExp(r'\d+'), '88')}';
    }
    if (item.label == L.t('round') ||
        item.label == L.t('level') ||
        item.meaning == HudMeaning.trailStep) {
      return '88/88';
    }
    if (item.label == L.t('time') || item.label == L.t('timeLeftLabel')) {
      return '88:88';
    }
    if (item.label == L.t('mode') || item.label == L.t('puzzleHudBoard')) {
      return 'MMMMMMMM';
    }
    // «Сделано/всего»: место под «0/12» считается по «всего», оно за раунд не
    // меняется. Раньше счёт получал три цифры, и игрок видел «0…».
    if (_ratio.firstMatch(item.value) case final match?) {
      final side = '8' * match[2]!.length;
      if (side.length > 1 || match[1]!.length > 1) {
        return '$side${match[1]}$side';
      }
    }
    return '888';
  }

  static final _noted = RegExp(r'^\d+/\d+( · .{1,10})$');
  static final _ratio = RegExp(r'^\d+(\s*/\s*)(\d+)$');

  /// Число без букв. Слово можно сократить многоточием, число нельзя: «12…»
  /// вместо 1250 — это другое число. Не влезло — рисуется мельче.
  static final _number = RegExp(r'^[\d\s/.,:%+−×-]+$');

  HudPriority _priority(HudItem item) {
    if (item.priority case final priority?) return priority;
    if (item.label == L.t('personalBest') || item.label == L.t('reaction')) {
      return HudPriority.secondary;
    }
    if ([
      L.t('time'),
      L.t('timeLeftLabel'),
      L.t('round'),
      L.t('hud_correct'),
      L.t('hud_errors'),
      L.t('errors'),
    ].contains(item.label)) {
      return HudPriority.essential;
    }
    return HudPriority.normal;
  }

  void _showStats(BuildContext context, List<HudItem> hidden) {
    showDialog<void>(
      context: context,
      builder: (context) => GameHoldScope(
        child: GamePanelDialog(
          key: const Key('game-hud-details'),
          aurora: aurora,
          title: L.t('hudPanelTitle'),
          icon: Icons.bar_chart_rounded,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final item in hidden)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text('${item.label}: ${item.value}'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final scheme = theme.colorScheme;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final ink = aurora ? ChromePalette.of(dark).text : scheme.onSurface;
    final style = (theme.textTheme.bodyMedium ?? const TextStyle()).copyWith(
      fontWeight: aurora ? FontWeight.w800 : FontWeight.w700,
      fontSize: aurora ? 17 : 14,
      height: 1.12,
      color: ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final metrics = (style, scaler, direction);
    if (_textMetrics != metrics) {
      _textMetrics = metrics;
      _widths.clear();
    }
    double textWidth(HudItem item, {bool brief = false}) {
      final sample = _sample(item, brief: brief);
      return _widths.putIfAbsent(
        sample,
        () => _measure(sample, style, scaler, direction),
      );
    }

    final height = math.max(
      34.0,
      (scaler.scale(style.fontSize!) * 1.12).ceilToDouble() + 10,
    );
    final decoration = aurora
        ? AuroraGlass.panel(dark, radius: 16, glow: false)
        : BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(14),
          );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: LayoutBuilder(
        builder: (context, bounds) {
          final available = bounds.maxWidth;
          if (available <= 0) return const SizedBox.shrink();
          final iconSize = aurora ? 17.0 : 14.0;
          final trailingWidth = trailing == null
              ? 0.0
              : math.min(34.0, available / 4);
          const compactGap = 5.0;
          const compactPadding = 6.0;
          final standardGap = aurora ? 12.0 : 8.0;
          final standardPadding = aurora ? 16.0 : 10.0;

          var textWidths = [for (final item in items) textWidth(item)];
          double chipWidth(int i, double padding, double innerGap) =>
              textWidths[i] +
              2 * padding +
              (items[i].icon == null ? 0 : iconSize + innerGap);
          double rowWidth(double padding, double gap, double innerGap) =>
              [
                for (var i = 0; i < items.length; i++)
                  chipWidth(i, padding, innerGap),
                if (trailing != null) trailingWidth,
              ].fold(0.0, (sum, width) => sum + width) +
              gap * math.max(0, items.length + (trailing == null ? 0 : 1) - 1);

          if (rowWidth(compactPadding, compactGap, 4) > available) {
            textWidths = [for (final item in items) textWidth(item, brief: true)];
          }
          final compact = rowWidth(standardPadding, standardGap, 8) > available;
          final overflow = rowWidth(compactPadding, compactGap, 4) > available;
          final gap = compact ? compactGap : standardGap;
          // Once More takes its own slot, trim chip padding before dropping
          // another visible statistic. Chip/icon heights do not change.
          final padding = overflow
              ? 4.0
              : compact
              ? compactPadding
              : standardPadding;
          final innerGap = compact ? 4.0 : 8.0;
          final shown = <int, double>{};
          const moreTarget = 48.0;
          final moreWidth = math.min(moreTarget, available);
          final trailingSlot = overflow
              ? math.min(
                  trailingWidth,
                  math.max(0.0, available - moreWidth - gap),
                )
              : trailingWidth;
          if (!overflow) {
            for (var i = 0; i < items.length; i++) {
              shown[i] = chipWidth(i, padding, innerGap);
            }
          } else {
            final byPriority = List.generate(items.length, (i) => i)
              ..sort((a, b) {
                final p = _priority(items[a]).index
                    .compareTo(_priority(items[b]).index);
                return p == 0 ? a.compareTo(b) : p;
              });
            var remaining =
                available -
                moreWidth -
                (trailingSlot > 0 ? trailingSlot + gap : 0);
            for (final i in byPriority) {
              final width = chipWidth(i, padding, innerGap);
              if (width + gap > remaining) continue;
              shown[i] = width;
              remaining -= width + gap;
            }
            if (shown.isEmpty &&
                byPriority.isNotEmpty &&
                remaining > gap + 30) {
              shown[byPriority.first] = remaining - gap;
            }
          }

          final hidden = [
            for (var i = 0; i < items.length; i++)
              if (!shown.containsKey(i)) items[i],
          ];
          final children = [
            for (var i = 0; i < items.length; i++)
              if (shown.containsKey(i))
                SizedBox(
                  key: items[i].key,
                  width: shown[i],
                  height: height,
                  child: Semantics(
                    label: '${items[i].label}: ${items[i].value}',
                    excludeSemantics: true,
                    child: Tooltip(
                      message: '${items[i].label}: ${items[i].value}',
                      child: DecoratedBox(
                        decoration: decoration,
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: padding),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (items[i].icon != null &&
                                  shown[i]! >
                                      2 * padding +
                                          iconSize +
                                          innerGap +
                                          12) ...[
                                Icon(items[i].icon, size: iconSize, color: ink),
                                SizedBox(width: innerGap),
                              ],
                              Flexible(
                                child: _value(
                                  items[i].displayValue ?? items[i].value,
                                  style,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            if (trailing != null && trailingSlot > 0)
              SizedBox(
                width: trailingSlot,
                height: height,
                child: Center(child: trailing),
              ),
            if (hidden.isNotEmpty)
              SizedBox(
                width: moreWidth,
                height: moreTarget,
                child: IconButton(
                  key: const Key('game-hud-more'),
                  tooltip: L.f('andMore', {'n': '${hidden.length}'}),
                  padding: EdgeInsets.zero,
                  onPressed: () => _showStats(context, hidden),
                  icon: const Icon(Icons.more_horiz, size: 22),
                ),
              ),
          ];
          return SizedBox(
            key: Key(
              overflow
                  ? 'game-hud-overflow'
                  : compact
                  ? 'game-hud-compact'
                  : 'game-hud-standard',
            ),
            height: hidden.isEmpty && !widget.stableHeight
                ? height
                : math.max(height, moreTarget),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) SizedBox(width: gap),
                  children[i],
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  static Widget _value(String value, TextStyle style) {
    final number = _number.hasMatch(value);
    final text = Text(
      value,
      style: style,
      maxLines: 1,
      softWrap: false,
      overflow: number ? TextOverflow.visible : TextOverflow.ellipsis,
      textAlign: TextAlign.center,
    );
    return number ? FittedBox(fit: BoxFit.scaleDown, child: text) : text;
  }

  static double _measure(
    String sample,
    TextStyle style,
    TextScaler scaler,
    TextDirection direction,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: sample, style: style),
      textDirection: direction,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return width;
  }
}
