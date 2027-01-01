import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'design_template.dart';
import 'arcade_announcer.dart';
import 'section_header_surface.dart';
import 'tab_chrome.dart';
import 'chrome_art.dart';
import 'compact_workout_art.dart';
import 'crystal_palette.dart';
import 'game_colors.dart';
import 'game_rules.dart';
import 'l10n.dart';
import 'main_tab_backdrop.dart';
import 'ui_kit/aurora_button.dart';
import 'workout_trail_editor.dart';

/// 🔴 ВЫБОР ЗАРЯДКИ И ИТОГ — НАТИВНЫЕ ЭКРАНЫ (задача 748c3f5f).
///
/// Решение Дениса 01.10.2026: «всё, что не на Flutter, — переводить», «зачем вебом
/// скреплять переходы — это лишний глюк». После PR #98 серия из нативных игр шла без
/// веба, но начиналась и кончалась веб-экранами — `/warmup-picker` и
/// `/warmup-complete`, — а перед непереехавшей игрой и при «время вышло» показывала
/// веб-мост `/warmup-bridge`.
///
/// Считает за этими экранами по-прежнему веб: составы (`services/warmup.ts`),
/// профиль, история, серия дней, разбор по навыкам, токены и напоминания —
/// общие с остальным приложением, и вторая копия на Dart разошлась бы с первой
/// молча. Веб-экран под нами невидим и присылает готовую модель
/// (`frontend/src/services/warmupUi.ts`: тексты уже на языке человека, числа
/// посчитаны); здесь она рисуется, а нажатия уходят обратно в его же действия
/// (`window.__psyWarmupUi.<экран>.<действие>`).
class WarmupUi {
  /// Последняя модель экрана выбора.
  static final picker = ValueNotifier<Map<String, Object?>?>(null);

  /// Последняя модель итога.
  static final complete = ValueNotifier<Map<String, Object?>?>(null);

  /// Последняя модель веб-моста (перед веб-игрой и когда вышло время).
  static final bridge = ValueNotifier<Map<String, Object?>?>(null);

  /// Как звать страницу; ставит оболочка (`hybrid_app.dart`), пробы — свою.
  static Future<void> Function(String js)? run;

  /// Сообщение страницы `{op:'warmupUi', screen, model}`. true — наше.
  static bool accept(Object? m) {
    if (m is! Map || m['op'] != 'warmupUi') return false;
    final model = m['model'];
    if (model is! Map) return true;
    final value = Map<String, Object?>.from(model);
    switch (m['screen']) {
      case 'picker':
        picker.value = value;
      case 'complete':
        complete.value = value;
      case 'bridge':
        bridge.value = value;
    }
    return true;
  }

  /// Действие экрана страницы. Нет страницы или действия — молча ничего.
  static Future<void> act(
    String screen,
    String action, [
    List<Object?> args = const [],
  ]) async {
    final call = run;
    if (call == null) return;
    final a = args.map(jsonEncode).join(',');
    await call(
      'window.__psyWarmupUi && window.__psyWarmupUi.$screen && '
      'window.__psyWarmupUi.$screen.$action && window.__psyWarmupUi.$screen.$action($a);',
    );
  }
}

Color _hex(Object? v, [Color fallback = const Color(0xFFF59E0B)]) {
  if (v is! String || !v.startsWith('#')) return fallback;
  final s = v.substring(1);
  final n = int.tryParse(s.length == 6 ? 'FF$s' : s, radix: 16);
  return n == null ? fallback : Color(n);
}

String _s(Object? v) => v is String ? v : '';

List<Map<String, Object?>> _list(Object? v) => v is List
    ? [
        for (final e in v)
          if (e is Map) Map<String, Object?>.from(e),
      ]
    : const [];

/// Значки веба (Ionicons) — их ближайшие соседи в Material.
const _icons = <String, IconData>{
  'sunny-outline': Icons.wb_sunny_outlined,
  'partly-sunny-outline': Icons.wb_cloudy_outlined,
  'moon-outline': Icons.nightlight_outlined,
  'bed-outline': Icons.bed_outlined,
  'analytics-outline': Icons.analytics_outlined,
  'trending-up-outline': Icons.trending_up,
  'grid-outline': Icons.grid_view,
  'text-outline': Icons.text_fields,
  'apps-outline': Icons.apps,
  'flash-outline': Icons.flash_on_outlined,
};

IconData _icon(Object? name) => _icons[name] ?? Icons.bolt;

/// Модели ещё нет: страница не успела прислать — просим повторить и ждём.
class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: MainTabBackdrop.surfaceOf(
      context,
      fallback: Theme.of(context).scaffoldBackgroundColor,
    ),
    body: const Center(
      child: CircularProgressIndicator(key: Key('warmup-ui-waiting')),
    ),
  );
}

/// Выбор зарядки (`/warmup-picker`) — рисунок по модели страницы.
class WarmupPickerScreen extends StatefulWidget {
  const WarmupPickerScreen({super.key, this.floatingFeedback});

  static const route = '/warmup-picker';

  /// Parent-owned feedback action, positioned in the list area, not on Start.
  final Widget? floatingFeedback;

  @override
  State<WarmupPickerScreen> createState() => _WarmupPickerScreenState();
}

/// Both catalogue states keep this bar outside their scrolling content.
class WorkoutPickerActions extends StatelessWidget {
  const WorkoutPickerActions({
    super.key,
    required this.maxWidth,
    required this.helpLabel,
    required this.playLabel,
    required this.onHelp,
    required this.onPlay,
  });

  final double maxWidth;
  final String helpLabel, playLabel;
  final VoidCallback? onHelp, onPlay;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final labelStyle = Theme.of(context).textTheme.labelLarge;
    const padding = EdgeInsets.symmetric(horizontal: 10, vertical: 10);
    const shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
    );
    Widget label(IconData icon, String title) => Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: 6),
        Flexible(
          child: Text(title, textAlign: TextAlign.center, softWrap: true),
        ),
      ],
    );
    return SafeArea(
      top: false,
      child: Container(
        key: const Key('workout-picker-actions'),
        constraints: BoxConstraints(maxWidth: maxWidth),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border(top: BorderSide(color: scheme.outlineVariant)),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 5,
                child: OutlinedButton(
                  key: const Key('warmup-picker-help-btn'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    padding: padding,
                    shape: shape,
                    foregroundColor: scheme.onSurface,
                    textStyle: labelStyle?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: onHelp,
                  child: label(Icons.help_outline, helpLabel),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 6,
                child: FilledButton(
                  key: const Key('warmup-picker-start'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    padding: padding,
                    shape: shape,
                    backgroundColor: ChromeArt.actionFill(context),
                    foregroundColor: ChromePilot.onGoldAction,
                    textStyle: labelStyle?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  onPressed: onPlay,
                  child: label(Icons.play_arrow, playLabel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WarmupPickerScreenState extends State<WarmupPickerScreen> {
  late final Future<Map<String, dynamic>> _stepAssets = _loadStepAssets();

  Future<Map<String, dynamic>> _loadStepAssets() async {
    final icons = _GameIcons.load();
    await GameRules.load();
    return icons;
  }

  @override
  void initState() {
    super.initState();
    // Страница могла прислать модель раньше, чем открылся экран, — просим ещё раз.
    unawaited(WarmupUi.act('picker', 'post'));
  }

  Future<void> _help(Map<String, Object?> help) => showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      key: const Key('warmup-picker-help'),
      title: Text(_s(help['title']), textAlign: TextAlign.center),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final r in _list(help['rows']))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(_icon(r['icon']), size: 18, color: _hex(r['tint'])),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _s(r['name']),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            _s(r['desc']),
                            style: Theme.of(c).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            Text(
              _s(help['hint']),
              style: Theme.of(c).textTheme.bodySmall
                  ?.copyWith(fontStyle: FontStyle.italic),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(c).pop(),
          child: Text(_s(help['gotIt'])),
        ),
      ],
    ),
  );

  Widget _chips(
    Map<String, Object?> card,
    String field,
    String action, {
    bool compact = false,

    /// Цвет надписи на тёмной шапке: цвет темы на ней не читается.
    Color? ink,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final d in _list(card[field]))
            Semantics(
              selected: d['selected'] == true,
              button: true,
              child: InkWell(
                key: Key('warmup-$field-${card['key']}-${d['value']}'),
                borderRadius: BorderRadius.circular(22),
                onTap: () =>
                    WarmupUi.act('picker', action, [card['key'], d['value']]),
                // По ширине надписи: `alignment` растянул бы чип на всю строку (кадр 01.10).
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 10 : 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: d['selected'] == true
                        ? ChromeArt.actionFill(context)
                        : Colors.transparent,
                    border: Border.all(
                      color: d['selected'] == true
                          ? ChromeArt.selection(context)
                          : ink?.withValues(alpha: .6) ?? scheme.outlineVariant,
                      width: 1.5,
                    ),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Text(
                    _s(d['label']),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: d['selected'] == true
                          ? ChromePilot.onGoldAction
                          : ink ?? scheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _card(Map<String, Object?> c) {
    if (ChromeArt.aurora(context)) return _auroraRoutine(c);
    final scheme = Theme.of(context).colorScheme;
    final tints = c['tint'] is List ? (c['tint'] as List) : const [];
    final tint = _hex(tints.isNotEmpty ? tints[0] : null);
    final noteTint = _hex(tints.length > 1 ? tints[1] : null, tint);
    final on = c['on'] == true;
    final off = c['off'] == true;
    final steps = c['steps'] is List
        ? [for (final s in c['steps'] as List) '$s']
        : const <String>[];
    return Opacity(
      opacity: off ? 0.45 : 1,
      child: Semantics(
        selected: on,
        button: true,
        child: InkWell(
          key: Key('warmup-card-${c['key']}'),
          borderRadius: BorderRadius.circular(16),
          onTap: off ? null : () => WarmupUi.act('picker', 'pick', [c['key']]),
          child: Container(
            padding: EdgeInsets.all(ChromeArt.aurora(context) ? 22 : 13),
            decoration: ChromeArt.aurora(context)
                ? ChromeArt.panel(context, selected: on)
                : BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    border: Border.all(
                      color: on ? tint : scheme.outlineVariant,
                      width: on ? 2 : 1,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: tint.withValues(alpha: .13),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(_icon(c['icon']), color: tint),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _s(c['title']),
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (c['durs'] is List) _chips(c, 'durs', 'dur'),
                      Text(
                        _s(c['desc']),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Text(
                          _s(c['meta']),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      if (c['note'] is String)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            _s(c['note']),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: noteTint,
                            ),
                          ),
                        ),
                      if (c['ownLens'] is List) _chips(c, 'ownLens', 'ownLen'),
                      if (steps.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 7),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _includedHeading(scheme),
                              for (final line in steps)
                                Text(
                                  line,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                if (on)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Icon(Icons.check_circle, color: tint),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _head(Object? h) {
    if (h is! Map) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _s(h['title']),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          Text(
            _s(h['note']),
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _auroraRoutine(Map<String, Object?> c) {
    final scheme = Theme.of(context).colorScheme;
    final selected = c['on'] == true;
    final off = c['off'] == true;
    final steps = [for (final s in (c['steps'] as List? ?? const [])) '$s'];
    return Opacity(
      opacity: off ? .45 : 1,
      child: Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          key: Key('warmup-card-${c['key']}'),
          onTap: off ? null : () => WarmupUi.act('picker', 'pick', [c['key']]),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: ChromeArt.panel(context, selected: selected),
            child: Row(
              children: [
                Icon(_icon(c['icon']), size: 28, color: scheme.onSurface),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _s(c['title']),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (c['durs'] is List) _chips(c, 'durs', 'dur'),
                      Text(
                        _s(c['desc']),
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        _s(c['meta']),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      if (selected && c['note'] is String)
                        Text(
                          _s(c['note']),
                          style: const TextStyle(fontSize: 12),
                        ),
                      if (c['ownLens'] is List) _chips(c, 'ownLens', 'ownLen'),
                      // 🔴 Шаги серии и своего потока (задача 1748565f): в Classic видны всегда,
                      // в «Авроре» их не было — человек выбирал серию, не зная, что в ней.
                      if (steps.isNotEmpty)
                        Padding(
                          key: Key('warmup-steps-${c['key']}'),
                          padding: const EdgeInsets.only(top: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _includedHeading(scheme),
                              for (final line in steps)
                                Text(
                                  line,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(
                  selected ? Icons.check_circle : Icons.chevron_right,
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _includedHeading(ColorScheme scheme) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      L.t('warmupIncluded'),
      style: TextStyle(
        color: scheme.onSurface,
        fontSize: 14,
        fontWeight: FontWeight.w800,
      ),
    ),
  );

  Widget _slotPreview(Map<String, Object?> card) {
    final id = _s(card['key']);
    final title = switch (id) {
      'morning' => L.t('workoutHeroMorning'),
      'day' => L.t('workoutHeroDay'),
      'evening' => L.t('workoutHeroEvening'),
      'night' => L.t('workoutHeroNight'),
      _ => _s(card['title']),
    };
    final art = const ['morning', 'day', 'evening', 'night'].contains(id);
    final theme = Theme.of(context);
    final ink =
        CrystalPalette.of(context)?.foreground ?? theme.colorScheme.onSurface;
    final steps = card['stepTiles'] is List
        ? _list(card['stepTiles'])
        : [
            for (final line in (card['steps'] as List? ?? const []))
              {
                'title': '$line'
                    .replaceFirst(RegExp(r'^\d+\.\s*'), '')
                    .split(RegExp(r' · [≈~]'))
                    .first,
              },
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          key: Key('warmup-details-$id'),
          decoration: BoxDecoration(
            image: ChromeArt.header(
              theme.brightness == Brightness.dark,
              context: context,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: LayoutBuilder(
              builder: (context, box) {
                final wide =
                    box.maxWidth >= 310 &&
                    MediaQuery.textScalerOf(context).scale(1) < 1.35;
                final durations = _chips(
                  card,
                  'durs',
                  'dur',
                  compact: true,
                  ink: ink,
                );
                final heading = Text(
                  title,
                  style: TextStyle(
                    color: ink,
                    fontSize: 22,
                    height: 1.12,
                    fontWeight: FontWeight.w800,
                  ),
                );
                final illustration = art
                    ? Image.asset(
                        'assets/workout_gems/$id-hero.webp',
                        key: ValueKey('workout-hero-art-$id'),
                        width: wide ? 106 : 82,
                        height: wide ? 106 : 82,
                        fit: BoxFit.contain,
                        excludeFromSemantics: true,
                      )
                    : null;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [heading, if (wide) durations],
                          ),
                        ),
                        ?illustration,
                      ],
                    ),
                    if (!wide) durations,
                  ],
                );
              },
            ),
          ),
        ),
        if (steps.isNotEmpty) ...[
          const SizedBox(height: 12),
          _includedHeading(theme.colorScheme),
          _stepGrid(steps),
        ],
      ],
    );
  }

  Widget _stepGrid(List<Map<String, Object?>> steps) =>
      FutureBuilder<Map<String, dynamic>>(
        future: _stepAssets,
        builder: (context, assets) => LayoutBuilder(
          builder: (context, box) {
            final cols =
                box.maxWidth >= 270 &&
                    MediaQuery.textScalerOf(context).scale(1) < 1.55
                ? 2
                : 1;
            const gap = 8.0;
            final width = (box.maxWidth - (cols - 1) * gap) / cols;
            return Wrap(
              key: const ValueKey('workout-step-grid'),
              spacing: gap,
              runSpacing: gap,
              children: [
                for (var i = 0; i < steps.length; i++)
                  SizedBox(
                    width: width,
                    child: _stepTile(steps[i], i, assets.data ?? const {}),
                  ),
              ],
            );
          },
        ),
      );

  Widget _stepTile(
    Map<String, Object?> step,
    int index,
    Map<String, dynamic> assets,
  ) {
    final route = _s(step['route']);
    final mode = _s(step['mode']);
    final path = mode.isEmpty || route.isEmpty
        ? route
        : Uri(path: route, queryParameters: {'mode': mode}).toString();
    final ruleKey = path.isEmpty ? null : GameRules.fullKeyFor(path);
    final file = _GameIcons.file(assets, step['nameKey'], route);
    final theme = Theme.of(context);
    final title = _s(step['title']);
    final icon = file == null
        ? const SizedBox.square(
            dimension: 32,
            child: Icon(Icons.sports_esports_outlined, size: 22),
          )
        : Image.asset(
            'assets/game_icons/$file',
            width: 32,
            height: 32,
            excludeFromSemantics: true,
          );
    return OutlinedButton(
      key: ValueKey('workout-step-$index'),
      style: OutlinedButton.styleFrom(
        backgroundColor: theme.colorScheme.surfaceContainerLow,
        foregroundColor: theme.colorScheme.onSurface,
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      ),
      onPressed: ruleKey == null
          ? null
          : () => showGameRules(context, title: title, ruleKey: ruleKey),
      child: Row(
        children: [
          icon,
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _slotChoices(List<Map<String, Object?>> slots) {
    final selected = slots.indexWhere((c) => c['on'] == true);
    String label(Map<String, Object?> c) => switch (c['key']) {
      'morning' => L.t('workoutSlotMorning'),
      'day' => L.t('workoutSlotDay'),
      'evening' => L.t('workoutSlotEvening'),
      'night' => L.t('workoutSlotNight'),
      _ => _s(c['title']),
    };
    final tabs = [
      for (final c in slots)
        WorkoutTimeGem(
          key: Key('warmup-card-${c['key']}'),
          id: _s(c['key']),
          label: label(c),
          selected: c['on'] == true,
          enabled: c['off'] != true,
          onTap: () => WarmupUi.act('picker', 'pick', [c['key']]),
        ),
    ];
    return WorkoutTimeStrip(
      tabs: tabs,
      labels: [for (final c in slots) label(c)],
      activeIndex: selected,
      program: selected < 0
          ? null
          : ConfirmedProgramReveal(
              id: _s(slots[selected]['key']),
              child: _slotPreview(slots[selected]),
            ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<Map<String, Object?>?>(
        valueListenable: WarmupUi.picker,
        builder: (context, m, _) {
          if (m == null) return const _Waiting();
          final scheme = Theme.of(context).colorScheme;
          final start = m['start'] is Map
              ? Map<String, Object?>.from(m['start'] as Map)
              : const <String, Object?>{};
          final help = m['help'] is Map
              ? Map<String, Object?>.from(m['help'] as Map)
              : const <String, Object?>{};
          final hasSelection = ['slots', 'series', 'own'].any(
            (section) =>
                _list(m[section])
                    .any((c) => c['on'] == true && c['off'] != true),
          );
          final disabled = !hasSelection || start['disabled'] != false;
          final aurora = ChromeArt.aurora(context);
          return PopScope(
            canPop: false,
            // «Назад» — как у страницы (`goBackOrHome`): страница уйдёт, экран снимет оболочка.
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) unawaited(WarmupUi.act('picker', 'back'));
            },
            child: Scaffold(
              key: const Key('warmup-picker'),
              backgroundColor: MainTabBackdrop.surfaceOf(
                context,
                fallback: Theme.of(context).scaffoldBackgroundColor,
              ),
              appBar: aurora
                  ? PreferredSize(
                      preferredSize: Size.fromHeight(
                        AuroraTabHeader.height(
                          context,
                          MediaQuery.sizeOf(context).width,
                          compact: true,
                          hasSubtitle: _s(m['hint']).isNotEmpty,
                        ),
                      ),
                      child: SafeArea(
                        bottom: false,
                        child: AuroraTabHeader(
                          route: '/warmup-picker',
                          title: L.t('warmupPickerTitle'),
                          subtitle: _s(m['hint']),
                        ),
                      ),
                    )
                  : AppBar(
                      toolbarHeight:
                          Theme.of(context)
                                  .extension<UiTemplateTheme>()
                                  ?.template ==
                              UiTemplate.aurora
                          ? auroraSectionHeaderMinHeight *
                                MediaQuery.textScalerOf(context)
                                    .scale(1)
                                    .clamp(1.0, 2.0)
                          : null,
                      backgroundColor:
                          Theme.of(context)
                                  .extension<UiTemplateTheme>()
                                  ?.template ==
                              UiTemplate.aurora
                          ? Colors.transparent
                          : null,
                      flexibleSpace: const SectionHeaderSurface(
                        child: SizedBox.expand(),
                      ),
                      leading: IconButton(
                        tooltip: _s(m['back']),
                        icon: const Icon(Icons.arrow_back),
                        onPressed: () => WarmupUi.act('picker', 'back'),
                      ),
                      title: Text(
                        _s(m['title']),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      centerTitle: true,
                    ),
              body: Column(
                children: [
                  if (!aurora)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
                      child: Text(
                        _s(m['hint']),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: aurora ? 520 : double.infinity,
                            ),
                            child: ListView(
                              padding: const EdgeInsets.fromLTRB(
                                14, 0, 14, 16,
                              ),
                              children: [
                                if (aurora) ...[
                                  _slotChoices(_list(m['slots'])),
                                ] else
                                  for (final c in _list(m['slots']))
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 10),
                                      child: _card(c),
                                    ),
                                // Под составом зарядки: сначала начать, потом настраивать.
                                if (m['editor'] case final Map editor)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 12),
                                    child: WorkoutTrailEditorButton(
                                      model: Map<String, Object?>.from(editor),
                                      onSave: (slot, ids) => WarmupUi.act(
                                        'picker', 'saveTrail', [slot, ids],
                                      ),
                                    ),
                                  ),
                                _head(m['seriesHead']),
                                for (final c in _list(m['series']))
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: _card(c),
                                  ),
                                _head(m['ownHead']),
                                for (final c in _list(m['own']))
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: _card(c),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        ?widget.floatingFeedback,
                      ],
                    ),
                  ),
                  WorkoutPickerActions(
                    maxWidth: aurora ? 520 : double.infinity,
                    helpLabel: _s(help['label']).isEmpty
                        ? L.t('btn_help')
                        : _s(help['label']),
                    playLabel: _s(start['label']).isEmpty
                        ? L.t('warmupPlayAction')
                        : _s(start['label']),
                    onHelp: help.isEmpty ? null : () => _help(help),
                    onPlay: disabled
                        ? null
                        : () => WarmupUi.act('picker', 'launch'),
                  ),
                ],
              ),
            ),
          );
        },
      );
}

/// Итог зарядки (`/warmup-complete`) — рисунок по модели страницы.
/// 🔴 ЦВЕТА ИТОГА И МОСТА ЗАРЯДКИ (задача ef2fcde7). В «Авроре» — роли [GameColors.aurora] и
/// плашки/кнопки «Авроры»; в Classic — прежние янтарь, зелёный и красный, как были.
/// До этого оба экрана красили 0xFFFBBF24 напрямую и в «Авроре» выпадали из темы
/// ровно на наградном моменте.
class _Tone {
  const _Tone({
    required this.aurora,
    required this.amber,
    required this.onAmber,
    required this.green,
    required this.red,
    required this.surface,
    required this.text,
  });

  final bool aurora;
  final Color amber, onAmber, green, red, surface, text;

  static _Tone of(BuildContext context) {
    final theme = Theme.of(context);
    if (ChromeArt.aurora(context)) {
      final roles = GameColors.aurora(theme.brightness);
      final dark = theme.brightness == Brightness.dark;
      return _Tone(
        aurora: true,
        amber: roles.reward,
        onAmber: roles.onStrong,
        green: roles.correct,
        red: roles.wrong,
        surface: auroraToken('surface', dark: dark)!,
        text: auroraToken('text', dark: dark)!,
      );
    }
    return _Tone(
      aurora: false,
      amber: const Color(0xFFFBBF24),
      onAmber: Colors.black,
      green: const Color(0xFF22C55E),
      red: const Color(0xFFF43F5E),
      surface: theme.colorScheme.surfaceContainerLow,
      text: theme.colorScheme.onSurface,
    );
  }

  /// Главная кнопка: в «Авроре» — общая оранжевая [AuroraButton], в Classic — янтарная.
  Widget primary({
    required Key key,
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    bool wrapLabel = false,
  }) => aurora
      ? AuroraButton(
          key: key,
          label: label,
          icon: icon,
          onTap: onTap,
          primary: true,
          wrapLabel: wrapLabel,
        )
      : FilledButton.icon(
          key: key,
          style: FilledButton.styleFrom(
            minimumSize: const Size(double.infinity, 52),
            backgroundColor: amber,
            foregroundColor: onAmber,
          ),
          onPressed: onTap,
          icon: Icon(icon),
          label: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
        );
}

class WarmupCompleteScreen extends StatefulWidget {
  const WarmupCompleteScreen({super.key});

  @override
  State<WarmupCompleteScreen> createState() => _WarmupCompleteScreenState();
}

class _WarmupCompleteScreenState extends State<WarmupCompleteScreen> {
  bool _breakdownOpen = false;

  void _announceResult(Map<String, Object?> model) {
    final cue = model['announcer'];
    if (model['completed'] != true || cue is! Map || cue['run'] is! int) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ModalRoute.of(context)?.isCurrent == false ||
          !identical(WarmupUi.complete.value, model)) {
        return;
      }
      ArcadeAnnouncerHost.of(context)?.workoutResult(
        cue['run'] as int,
        record: cue['record'] == true,
      );
    });
  }

  @override
  void initState() {
    super.initState();
    unawaited(WarmupUi.act('complete', 'post'));
  }

  Widget _box(Widget child, {Color? border}) {
    final tone = _Tone.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tone.surface,
        borderRadius: BorderRadius.circular(14),
        border: border == null
            ? null
            : Border(left: BorderSide(color: border, width: 4)),
      ),
      child: child,
    );
  }

  List<Widget> _body(Map<String, Object?> m) {
    final scheme = Theme.of(context).colorScheme;
    final tone = _Tone.of(context);
    final roles = GameColors.aurora(Theme.of(context).brightness);
    final hero = m['hero'] is Map
        ? Map<String, Object?>.from(m['hero'] as Map)
        : const <String, Object?>{};
    final done = m['completed'] == true;
    final total = m['total'];
    final heroColors = done
        ? const [Color(0xFFFBBF24), Color(0xFFF59E0B)]
        : const [Color(0xFF94A3B8), Color(0xFF64748B)];
    final onHero = tone.aurora ? tone.text : (done ? Colors.black : Colors.white);
    final out = <Widget>[
      Container(
        key: const Key('warmup-complete-hero'),
        padding: const EdgeInsets.all(22),
        decoration: tone.aurora
            ? ChromeArt.panel(context, selected: done)
            : BoxDecoration(
                gradient: LinearGradient(
                  colors: heroColors,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
        child: Column(
          children: [
            // Значок, а не эмодзи страницы: символы во Flutter бывают пустыми квадратами.
            Icon(
              done ? Icons.celebration : Icons.pause_circle_outline,
              size: 44,
              color: tone.aurora ? (done ? roles.reward : roles.muted) : onHero,
            ),
            Text(
              _s(hero['title']),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: 2,
                color: onHero,
              ),
            ),
            Text(
              _s(hero['sub']),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: onHero.withValues(alpha: .8),
              ),
            ),
            if (hero['personalBest'] is String)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.emoji_events,
                      size: 16,
                      color: tone.aurora ? roles.reward : onHero,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        _s(hero['personalBest']),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: onHero,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      if (total is Map) _scoreCard(total, scheme, tone),
      Padding(
        padding: const EdgeInsets.only(left: 4, top: 6),
        child: Text(
          _s(m['resultsTitle']),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      for (final r in _list(m['rows']))
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: tone.surface,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 36,
                decoration: BoxDecoration(
                  color: _hex(r['color']),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _s(r['name']),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Wrap(
                      spacing: 12,
                      children: [
                        if (r['score'] is String)
                          Text(
                            _s(r['score']),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: r['negative'] == true
                                  ? tone.red
                                  : tone.green,
                            ),
                          ),
                        Text(
                          _s(r['time']),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        // Ошибки — значком и числом: знак «✗» во Flutter рисуется пустым квадратом (кадр 01.10).
                        if (r['errors'] is num && (r['errors'] as num) > 0)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.close, size: 14, color: tone.red),
                              Text(
                                '${r['errors']}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: tone.red,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (r['goalMet'] == true)
                Tooltip(
                  message: L.t('outcomeGoalMet'),
                  child: Icon(Icons.check_circle, color: tone.green),
                )
              else
                Tooltip(
                  message: r['goalMet'] == false
                      ? L.t('outcomeGoalMissed') : L.t('outcomeStepCompleted'),
                  child: Icon(Icons.radio_button_unchecked, color: scheme.onSurfaceVariant),
                ),
            ],
          ),
        ),
      if (m['skipped'] is String)
        Text(
          _s(m['skipped']),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
        ),
    ];
    final b = m['breakdown'];
    if (b is Map) {
      out.add(
        _box(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                key: const Key('warmup-complete-breakdown'),
                onTap: () => setState(() => _breakdownOpen = !_breakdownOpen),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _s(b['title']),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Icon(
                        _breakdownOpen ? Icons.expand_less : Icons.expand_more,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
              Text(
                _s(b['lead']),
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              if (_breakdownOpen) ...[
                const SizedBox(height: 10),
                for (final r in _list(b['rows']))
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _s(r['skill']),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        _s(r['delta']),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: r['up'] == true ? tone.green : tone.red,
                        ),
                      ),
                    ],
                  ),
                for (final h
                    in (b['hints'] is List ? b['hints'] as List : const []))
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '$h',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      );
    }
    final s = m['streak'];
    if (s is Map) {
      out.add(
        Container(
          key: const Key('warmup-complete-streak'),
          padding: const EdgeInsets.all(14),
          decoration: tone.aurora
              ? ChromeArt.panel(context)
              : BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF22C55E), Color(0xFF0D9488)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
          child: Row(
            children: [
              Icon(
                Icons.local_fire_department,
                size: 36,
                color: tone.aurora ? roles.reward : Colors.white,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _s(s['value']),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: tone.aurora ? tone.text : Colors.white,
                      ),
                    ),
                    Text(
                      done ? L.t('outcomeWorkoutCredited') : _s(s['label']),
                      style: TextStyle(
                        fontSize: 12,
                        color: tone.aurora
                            ? scheme.onSurfaceVariant
                            : Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    final v = m['verdict'];
    if (v is Map) {
      final mark = v['tone'] == 'up'
          ? tone.green
          : v['tone'] == 'down'
          ? tone.red
          : tone.amber;
      out.add(
        _box(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _s(v['title']),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              Text(
                _s(v['msg']),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          border: mark,
        ),
      );
    }
    final rem = m['reminder'];
    if (rem is Map) {
      out.add(
        _box(
          Column(
            children: [
              if (rem['kind'] == 'ask')
                const Icon(
                  Icons.notifications_active,
                  size: 32,
                  color: Color(0xFF8B5CF6),
                ),
              Text(
                _s(rem['title']),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: rem['kind'] == 'done' ? tone.green : null,
                ),
              ),
              if (rem['kind'] == 'ask') ...[
                Text(
                  _s(rem['body']),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  key: const Key('warmup-complete-remind'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    backgroundColor: const Color(0xFF8B5CF6),
                  ),
                  onPressed: () => WarmupUi.act('complete', 'remindEnable'),
                  icon: const Icon(Icons.notifications),
                  label: Text(_s(rem['enable'])),
                ),
                TextButton(
                  onPressed: () => WarmupUi.act('complete', 'remindLater'),
                  child: Text(_s(rem['later'])),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return out;
  }

  Widget _scoreCard(Map<dynamic, dynamic> t, ColorScheme scheme, _Tone tone) =>
      _box(
        Column(
          children: [
            Text(
              _s(t['label']),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
            Text(
              _s(t['value']),
              key: const Key('warmup-complete-total'),
              style: TextStyle(
                fontSize: 42,
                fontWeight: FontWeight.w900,
                color: tone.amber,
              ),
            ),
            if (t['walletCredit'] case final int credit when credit > 0)
              Text(
                "${L.t('outcomeWallet')}: +$credit",
                key: const Key('warmup-complete-wallet'),
                style: TextStyle(color: tone.amber, fontWeight: FontWeight.w700),
              ),
            if (t['compare'] is String)
              Text(
                _s(t['compare']),
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
            if (t['combo'] is String)
              Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: tone.amber,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _s(t['combo']),
                  style: TextStyle(
                    color: tone.onAmber,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
          ],
        ),
      );

  Widget _resultActions(BuildContext context, Map<String, Object?> m) {
    final tone = _Tone.of(context);
    final again = switch (m['again']) {
      String label => label,
      _ => null,
    };
    final home = _s(m['home']);
    final againButton = again == null
        ? null
        : tone.primary(
            key: const Key('warmup-complete-again'),
            label: again,
            icon: Icons.refresh,
            onTap: () => WarmupUi.act('complete', 'again'),
            wrapLabel: true,
          );
    final homeButton = tone.aurora
        ? AuroraButton(
            key: const Key('warmup-complete-home'),
            label: home,
            icon: Icons.home_outlined,
            onTap: () => WarmupUi.act('complete', 'home'),
            wrapLabel: true,
          )
        : OutlinedButton(
            key: const Key('warmup-complete-home'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: () => WarmupUi.act('complete', 'home'),
            child: Text(
              home,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          );
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 10.0;
        const sideContent =
            24.0 + 22 + 10; // horizontal padding, icon, and its gap
        final slotWidth = (constraints.maxWidth - gap) / 2;
        bool fits(String label) {
          final painter = TextPainter(
            text: TextSpan(
              text: label,
              style: DefaultTextStyle.of(context).style
                  .merge(AuroraButton.regularLabelStyle),
            ),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            maxLines: 1,
          )..layout();
          final fits =
              !painter.didExceedMaxLines &&
              painter.width + sideContent <= slotWidth;
          painter.dispose();
          return fits;
        }

        if (againButton != null && fits(again!) && fits(home)) {
          return Row(
            children: [
              Expanded(child: againButton),
              const SizedBox(width: gap),
              Expanded(child: homeButton),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (againButton != null) ...[
              againButton,
              const SizedBox(height: gap),
            ],
            homeButton,
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<Map<String, Object?>?>(
        valueListenable: WarmupUi.complete,
        builder: (context, m, _) {
          if (m == null) return const _Waiting();
          _announceResult(m);
          final scheme = Theme.of(context).colorScheme;
          return PopScope(
            canPop: false,
            // Системное «назад» с итога — на главную, как кнопка: назад в сыгранную игру не ведёт.
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) unawaited(WarmupUi.act('complete', 'home'));
            },
            child: Scaffold(
              key: const Key('warmup-complete'),
              body: SafeArea(
                child: Column(
                  children: [
                    Expanded(
                      child: m['empty'] == true
                          ? Center(child: Text(_s(m['emptyText'])))
                          : ListView(
                              padding: const EdgeInsets.all(20),
                              children: [
                                for (final w in _body(m))
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: w,
                                  ),
                              ],
                            ),
                    ),
                    // «Ещё раз» и «На главную» — закреплены внизу (отчёты 1e47d75d, fef9d101).
                    Container(
                      key: const Key('warmup-complete-actions'),
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(color: scheme.outlineVariant),
                        ),
                      ),
                      child: _resultActions(context, m),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
}

/// Значки игр — та же карта, что у развилок (`assets/game_icons/index.json`, #90).
class _GameIcons {
  static Map<String, dynamic>? _index;

  static Future<Map<String, dynamic>> load() async {
    final have = _index;
    if (have != null) return have;
    try {
      // Байтами, как развилки: `loadString` от 50 КБ уходит в compute и вешает пробы.
      final b = await rootBundle.load('assets/game_icons/index.json');
      return _index = jsonDecode(
        utf8.decode(b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes)),
      ) as Map<String, dynamic>;
    } catch (_) {
      return _index = const {};
    }
  }

  static String? file(
    Map<String, dynamic> index,
    Object? nameKey,
    Object? route,
  ) =>
      ((index['byNameKey'] as Map?)?[nameKey] ??
              (index['byRoute'] as Map?)?[route])
          as String?;
}

/// Веб-мост зарядки (`/warmup-bridge`) — рисунок по модели страницы.
///
/// Между двумя нативными шагами мост свой (`warmup_step_bridge.dart`, #98); этот —
/// там, где ведёт страница: перед непереехавшей игрой и когда время зарядки вышло
/// («доиграть / закончить»). Отсчёт, «взвод» кнопок через 800 мс и сам переход к
/// игре — у страницы; здесь только рисунок и нажатия.
class WarmupBridgeScreen extends StatefulWidget {
  const WarmupBridgeScreen({super.key});

  @override
  State<WarmupBridgeScreen> createState() => _WarmupBridgeScreenState();
}

class _WarmupBridgeScreenState extends State<WarmupBridgeScreen> {
  Map<String, dynamic> _icons = const {};

  @override
  void initState() {
    super.initState();
    unawaited(WarmupUi.act('bridge', 'post'));
    unawaited(
      _GameIcons.load().then((i) {
        if (mounted) setState(() => _icons = i);
      }),
    );
  }

  Widget _done(Map<String, Object?> d) {
    final scheme = Theme.of(context).colorScheme;
    final tone = _Tone.of(context);
    final skipped = d['skipped'] == true;
    return Container(
      key: const Key('warmup-bridge-web-done'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tone.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            _s(d['label']).toUpperCase(),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          Icon(
            skipped ? Icons.skip_next : Icons.check_circle,
            size: 48,
            color: skipped ? scheme.onSurfaceVariant : tone.green,
          ),
          Text(
            _s(d['title']),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          Wrap(
            spacing: 12,
            children: [
              if (d['score'] is String)
                Text(
                  _s(d['score']),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: d['negative'] == true ? tone.red : tone.green,
                  ),
                ),
              if (d['time'] is String)
                Text(
                  _s(d['time']),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              if (d['errors'] is num)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.close, size: 14, color: tone.red),
                    Text(
                      '${d['errors']}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: tone.red,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _next(Map<String, Object?> n) {
    final g = n['gradient'] is List
        ? [for (final c in n['gradient'] as List) _hex(c)]
        : const <Color>[];
    final colors = g.length >= 2
        ? g.sublist(0, 2)
        : const [Color(0xFF6366F1), Color(0xFF8B5CF6)];
    final file = _GameIcons.file(_icons, n['nameKey'], n['route']);
    return Container(
      key: const Key('warmup-bridge-web-next'),
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(
            _s(n['label']),
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 8),
          if (file != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(
                'assets/game_icons/$file',
                width: 64,
                height: 64,
                fit: BoxFit.cover,
              ),
            )
          else
            const Icon(Icons.sports_esports, size: 56, color: Colors.white),
          const SizedBox(height: 8),
          Text(
            _s(n['title']),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            _s(n['skill']),
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(
    BuildContext context,
  ) => ValueListenableBuilder<Map<String, Object?>?>(
    valueListenable: WarmupUi.bridge,
    builder: (context, m, _) {
      if (m == null) return const _Waiting();
      final scheme = Theme.of(context).colorScheme;
      final evening = m['evening'] == true;
      final tone = _Tone.of(context);
      final accent = evening ? const Color(0xFF818CF8) : tone.amber;
      final progress = m['progress'] is num
          ? (m['progress'] as num).toDouble().clamp(0.0, 1.0)
          : 0.0;
      final ask = m['ask'];
      return PopScope(
        canPop: false,
        // Системное «назад» не уводит молча: тот же вопрос, что у «Остановить».
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) unawaited(WarmupUi.act('bridge', 'stopAsk'));
        },
        child: Scaffold(
          key: const Key('warmup-bridge-web'),
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            evening ? Icons.nightlight_round : Icons.bolt,
                            size: 16,
                            color: accent,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _s(m['hud']),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 4,
                          color: accent,
                          backgroundColor: scheme.surfaceContainerHighest,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: Column(
                          children: [
                            if (m['done'] is Map)
                              _done(
                                Map<String, Object?>.from(m['done'] as Map),
                              ),
                            const SizedBox(height: 18),
                            if (m['next'] is Map)
                              _next(
                                Map<String, Object?>.from(m['next'] as Map),
                              ),
                            const SizedBox(height: 18),
                            Text(
                              ask is Map ? _s(ask['text']) : _s(m['countdown']),
                              key: const Key('warmup-bridge-web-countdown'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: ask is Map ? scheme.onSurface : accent,
                              ),
                            ),
                            const SizedBox(height: 12),
                            if (ask is Map) ...[
                              // Безопасный ответ первым и залитым — как в вопросе о выходе из игры.
                              tone.primary(
                                key: const Key('warmup-bridge-web-keep'),
                                label: _s(ask['keep']),
                                icon: Icons.play_arrow_rounded,
                                onTap: () => WarmupUi.act('bridge', 'keep'),
                              ),
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                key: const Key('warmup-bridge-web-stop-yes'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: tone.red,
                                  side: BorderSide(color: tone.red),
                                  minimumSize: const Size(0, 48),
                                ),
                                onPressed: () =>
                                    WarmupUi.act('bridge', 'stopConfirm'),
                                icon: const Icon(Icons.stop),
                                label: Text(_s(ask['stop'])),
                              ),
                            ] else ...[
                              tone.primary(
                                key: const Key('warmup-bridge-web-start'),
                                label: _s(m['primary']),
                                icon: Icons.play_arrow_rounded,
                                onTap: () => WarmupUi.act('bridge', 'start'),
                              ),
                              const SizedBox(height: 12),
                              // Ряд не шире экрана: «Пропустить: <имя>» сжимается, «Остановить» — нет.
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      key: const Key('warmup-bridge-web-skip'),
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size(0, 48),
                                      ),
                                      onPressed: () =>
                                          WarmupUi.act('bridge', 'skip'),
                                      icon: const Icon(
                                        Icons.skip_next,
                                        size: 18,
                                      ),
                                      label: Text(
                                        _s(m['skip']),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  OutlinedButton.icon(
                                    key: const Key('warmup-bridge-web-stop'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: tone.red,
                                      side: BorderSide(color: tone.red),
                                      minimumSize: const Size(0, 48),
                                    ),
                                    onPressed: () =>
                                        WarmupUi.act('bridge', 'stopAsk'),
                                    icon: const Icon(Icons.stop, size: 18),
                                    label: Text(_s(m['stop'])),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
