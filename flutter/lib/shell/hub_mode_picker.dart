import 'package:flutter/material.dart';

import 'aurora_glass.dart';
import 'aurora_scope.dart';
import 'chrome_art.dart';
import 'design_template.dart';
import 'game_pet.dart';
import 'game_shell.dart' show GameExit, GameHeaderBug;
import 'l10n.dart';
import 'native_tabs.dart';
import 'tab_chrome.dart';

typedef HubModeChoice = ({
  String route,
  bool tab,
  Map<String, String> params,
  String? resumeMode,
});
typedef HubModeHomeChoice = ({String? tab, Map<String, String> params});

typedef HubModeOption = ({
  String route,
  String name,
  String description,
  String? art,
  IconData icon,
  int? level,
  String? levelKey,
});

/// Shared pre-start rows. Selection and opening settings never start a round.
class GameModeList extends StatelessWidget {
  const GameModeList({
    super.key,
    required this.options,
    required this.selectedRoute,
    required this.onSelect,
    this.settingsFor,
    this.enabledFor,
    this.details = const {},
  });

  final List<HubModeOption> options;
  final String selectedRoute;
  final ValueChanged<HubModeOption> onSelect;
  final VoidCallback? Function(HubModeOption)? settingsFor;
  final bool Function(HubModeOption)? enabledFor;

  /// 1–2 строки «чем вариант отличается» внутри семьи (наборы досок, размер,
  /// лесенка, управление — SDK-03). Без записи плитка выглядит как прежде.
  final Map<String, String> details;

  @override
  Widget build(BuildContext context) {
    final theme = AuroraFrame.of(context) ?? Theme.of(context);
    final scheme = theme.colorScheme;
    final aurora =
        theme.extension<UiTemplateTheme>()?.template == UiTemplate.aurora;
    final dark = theme.brightness == Brightness.dark;
    final accent = aurora ? AuroraGlass.gold(dark) : scheme.primary;
    return Theme(
      data: theme,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(L.t('mode'), style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          for (final mode in options) ...[
            Material(
              color: mode.route == selectedRoute
                  ? (aurora
                        ? Color.alphaBlend(
                            accent.withValues(alpha: .17),
                            scheme.surfaceContainerLow,
                          )
                        : scheme.primaryContainer)
                  : scheme.surfaceContainerLow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: mode.route == selectedRoute
                      ? accent
                      : scheme.outlineVariant,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Semantics(
                selected: mode.route == selectedRoute,
                child: ListTile(
                  key: ValueKey('hub-mode-${mode.route}'),
                  enabled: enabledFor?.call(mode) ?? true,
                  selected: mode.route == selectedRoute,
                  selectedColor: aurora
                      ? scheme.onSurface
                      : scheme.onPrimaryContainer,
                  leading: SizedBox.square(
                    dimension: 42,
                    child: mode.art == null
                        ? Icon(mode.icon)
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.asset(
                              mode.art!,
                              fit: BoxFit.cover,
                              excludeFromSemantics: true,
                              frameBuilder: (_, child, frame, sync) =>
                                  sync || frame != null
                                  ? child
                                  : Icon(mode.icon),
                              errorBuilder: (_, _, _) => Icon(mode.icon),
                            ),
                          ),
                  ),
                  title: Text(mode.name),
                  subtitle: switch ((mode.level, details[mode.route])) {
                    (null, null || '') => null,
                    (final level, final detail) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (level != null)
                            Text('${L.t('unitLevelShort')} $level'),
                          if (detail case final text?
                              when text.isNotEmpty)
                            Text(
                              text,
                              key: ValueKey('hub-mode-detail-${mode.route}'),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                  },
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        mode.route == selectedRoute
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        size: 20,
                      ),
                      if (settingsFor?.call(mode) case final open?)
                        IconButton(
                          key: ValueKey('hub-mode-settings-${mode.route}'),
                          tooltip: '${L.t('settings')} · ${mode.name}',
                          onPressed: open,
                          icon: const Icon(Icons.settings_outlined),
                        ),
                    ],
                  ),
                  onTap: () => onSelect(mode),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

/// One selection page for grouped hub entries. Pressing Play returns the
/// existing route to the hub; merely looking at a mode never starts a round.
class HubModePicker extends StatefulWidget {
  const HubModePicker({
    super.key,
    required this.title,
    required this.options,
    required this.initialRoute,
    required this.tabAccent,
    this.openSetup,
    this.nativeSetupRoutes = const {},
    this.quickParams,
    this.details = const {},
    this.examples = const {},
  });

  final String title;
  final List<HubModeOption> options;
  final String initialRoute;
  final Color tabAccent;
  final Future<HubModeHomeChoice?> Function(BuildContext, HubModeOption)?
  openSetup;

  /// These mode routes render their own setup; other modes can use [openSetup].
  final Set<String> nativeSetupRoutes;
  final Map<String, String> Function(HubModeOption)? quickParams;

  /// Строки «чем вариант отличается» в плитках списка (SDK-03).
  final Map<String, String> details;

  /// Наглядный пример правила под списком у выбранного варианта (SDK-03).
  final Map<String, Widget> examples;

  @override
  State<HubModePicker> createState() => _HubModePickerState();
}

class _HubModePickerState extends State<HubModePicker> {
  late var _selected = widget.options.firstWhere(
    (mode) => mode.route == widget.initialRoute,
    orElse: () => widget.options.first,
  );

  void _start(
    HubModeOption mode,
    Map<String, String> params, {
    String? checkedRoute,
  }) {
    Navigator.of(context).pop<HubModeChoice>((
      route: mode.route,
      tab: false,
      params: params,
      resumeMode:
          widget.nativeSetupRoutes.contains(mode.route) || params['auto'] == '1'
          ? checkedRoute ?? mode.route
          : null,
    ));
  }

  Future<void> _settings(HubModeOption mode) async {
    if (widget.nativeSetupRoutes.contains(mode.route)) {
      // Hand the unchanged route to the host without an auto-start preset.
      // The gear opens this mode, but doesn't move the checkmark in the picker.
      _start(mode, const {}, checkedRoute: _selected.route);
      return;
    }
    final choice = await widget.openSetup!(context, mode);
    if (!mounted || choice == null) return;
    if (choice.tab case final tab?) {
      _openTab(tab);
    } else {
      _start(mode, choice.params, checkedRoute: _selected.route);
    }
  }

  void _openTab(String route) => Navigator.of(context).pop<HubModeChoice>((
    route: route,
    tab: true,
    params: const {},
    resumeMode: null,
  ));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final aurora = ChromeArt.aurora(context);
    final dark = theme.brightness == Brightness.dark;
    final showTabs = NativeTabs.tabs.isNotEmpty;
    final report = GameExit.feedback;
    final bug = report == null ? null : GameHeaderBug(onPressed: report);
    final back = IconButton(
      key: const Key('hub-mode-back'),
      tooltip: L.t('back'),
      icon: const Icon(Icons.arrow_back),
      onPressed: () => Navigator.of(context).pop(),
    );
    final content = Column(
      children: [
        if (aurora)
          AuroraTabHeader(
            route: '/games',
            title: widget.title,
            leading: back,
            maxTitleLines: 1,
            petKey: const Key('hub-mode-synapse'),
            trailingAction: bug ?? const SizedBox(width: 48),
            onOpen: _openTab,
          ),
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                children: [
                  GameModeList(
                    options: widget.options,
                    selectedRoute: _selected.route,
                    onSelect: (mode) => setState(() => _selected = mode),
                    settingsFor: (mode) =>
                        widget.nativeSetupRoutes.contains(mode.route) ||
                            widget.openSetup != null
                        ? () => _settings(mode)
                        : null,
                    details: widget.details,
                  ),
                  if (_selected.description.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(L.t('btn_rules'), style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      _selected.description,
                      key: const Key('hub-mode-description'),
                    ),
                  ],
                  if (widget.examples[_selected.route]
                      case final example?) ...[
                    const SizedBox(height: 12),
                    example,
                  ],
                ],
              ),
            ),
          ),
        ),
        SafeArea(
          top: false,
          bottom: !showTabs,
          minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SizedBox(
              width: double.infinity,
              child: DecoratedBox(
                decoration: aurora
                    ? AuroraGlass.primary(dark)
                    : const BoxDecoration(),
                child: FilledButton.icon(
                  key: const Key('hub-mode-play'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    backgroundColor: aurora ? Colors.transparent : null,
                    foregroundColor: aurora
                        ? AuroraGlass.palette(dark).onPrimary
                        : null,
                  ),
                  icon: const Icon(Icons.play_arrow),
                  label: Text(L.t('start')),
                  onPressed: () => _start(
                    _selected,
                    widget.quickParams?.call(_selected) ?? const {},
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
    return Scaffold(
      appBar: aurora
          ? null
          : AppBar(
              leading: back,
              title: Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              actions: [
                IconButton(
                  key: const Key('hub-mode-synapse'),
                  tooltip: L.t('tabPet'),
                  onPressed: () => _openTab('/pet'),
                  icon: PetHost.ready
                      ? GamePet(
                          state: PetHost.state!,
                          origin: PetHost.origin!,
                          size: GamePet.headerSize,
                          focusFace: true,
                          framelessFace: true,
                        )
                      : const Icon(Icons.pets_outlined),
                ),
                ?bug,
              ],
            ),
      bottomNavigationBar: showTabs
          ? NativeTabBar(
              active: '/games',
              allowReselect: true,
              accent: widget.tabAccent,
              onTap: _openTab,
            )
          : null,
      body: aurora
          ? DecoratedBox(
              decoration: AuroraGlass.backdrop(
                theme.brightness == Brightness.dark,
              ),
              child: SafeArea(bottom: false, child: content),
            )
          : content,
    );
  }
}
