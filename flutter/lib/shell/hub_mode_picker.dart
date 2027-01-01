import 'dart:async' show unawaited;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;

import '../games/puzzles/ladder.dart';
import 'aurora_glass.dart';
import 'aurora_scope.dart';
import 'chrome_art.dart';
import 'design_template.dart';
import 'game_pet.dart';
import 'game_rules.dart';
import 'game_search_aliases.dart';
import 'game_shell.dart'
    show GameExit, GameHeaderBug, GameShell, GameStartAction;
import 'l10n.dart';
import 'level_access.dart';
import 'level_map.dart';
import 'setup_scroll.dart';
import 'native_tabs.dart';
import 'tab_chrome.dart';
import 'web_theme.dart';
import 'shared_level_store.dart';
import 'shared_state.dart';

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

/// Раздел списка режимов: готовая подпись и адреса игр.
typedef HubModeSectionView = ({String title, Set<String> routes});

/// Shared pre-start rows. Selection and opening settings never start a round.
class GameModeList extends StatefulWidget {
  const GameModeList({
    super.key,
    required this.options,
    required this.selectedRoute,
    required this.onSelect,
    this.settingsFor,
    this.enabledFor,
    this.details = const {},
    this.aliases = const {},
    this.sections = const [],
    this.reveal = false,
  });

  /// Со скольких режимов над списком стоит поиск: двенадцать видно и так.
  static const searchFrom = 13;

  /// По сколько строк список достраивается. Двести строк разом замораживали экран
  /// на каждом нажатии (замер в симуляторе 01.01.2027).
  static const page = 24;

  final List<HubModeOption> options;
  final String selectedRoute;
  final ValueChanged<HubModeOption> onSelect;
  final VoidCallback? Function(HubModeOption)? settingsFor;
  final bool Function(HubModeOption)? enabledFor;

  /// 1–2 строки «чем вариант отличается» внутри семьи (наборы досок, размер,
  /// лесенка, управление — SDK-03). Без записи плитка выглядит как прежде.
  final Map<String, String> details;

  /// Другие имена режимов — те же, по которым ищет раздел.
  final Map<String, List<String>> aliases;

  /// Разделы длинного списка; пусто — список сплошной.
  final List<HubModeSectionView> sections;

  /// Показать выбранный режим, если он ниже края экрана: человек вернулся из игры.
  final bool reveal;

  @override
  State<GameModeList> createState() => _GameModeListState();
}

class _GameModeListState extends State<GameModeList> {
  final _startTile = GlobalKey();
  late final _startRoute = widget.selectedRoute;
  String _query = '';
  int? _section;
  ScrollPosition? _scroll;

  /// Сколько строк уже построено; открытый режим виден сразу, остальные растут с прокруткой.
  late int _built =
      GameModeList.page +
      math.max(
        0,
        widget.options.indexWhere((mode) => mode.route == _startRoute),
      );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scroll = Scrollable.maybeOf(context)?.position;
    if (identical(scroll, _scroll)) return;
    _scroll?.removeListener(_grow);
    _scroll = scroll?..addListener(_grow);
  }

  @override
  void dispose() {
    _scroll?.removeListener(_grow);
    super.dispose();
  }

  void _grow() {
    final scroll = _scroll;
    if (!mounted || scroll == null || !scroll.hasContentDimensions) return;
    if (scroll.extentAfter > scroll.viewportDimension) return;
    if (_built >= _found.length) return;
    setState(() => _built += GameModeList.page);
  }

  @override
  void initState() {
    super.initState();
    if (widget.reveal) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
    }
  }

  void _reveal() {
    final tile = _startTile.currentContext;
    final box = tile?.findRenderObject();
    if (tile == null || box == null) return;
    final shown = Scrollable.maybeOf(tile)?.position;
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (shown == null || viewport == null) return;
    if (viewport.getOffsetToReveal(box, 1).offset > shown.pixels) {
      unawaited(Scrollable.ensureVisible(tile, alignment: .4));
    }
  }

  List<HubModeOption> get _found {
    if (_query.trim().isEmpty) {
      return [
        for (final mode in widget.options)
          if (_section == null ||
              widget.sections[_section!].routes.contains(mode.route))
            mode,
      ];
    }
    final ranked =
        [
          for (final (index, mode) in widget.options.indexed)
            if (gameSearchRank(
                  route: mode.route,
                  name: mode.name,
                  query: _query,
                  aliases: widget.aliases[mode.route] ?? const [],
                )
                case final rank?)
              (rank: rank, index: index, mode: mode),
        ]..sort((a, b) {
          final byRank = a.rank.compareTo(b.rank);
          return byRank == 0 ? a.index.compareTo(b.index) : byRank;
        });
    return [for (final row in ranked) row.mode];
  }

  @override
  Widget build(BuildContext context) {
    final selectedRoute = widget.selectedRoute;
    final enabledFor = widget.enabledFor;
    final settingsFor = widget.settingsFor;
    final details = widget.details;
    final found = _found;
    // Без прокрутки достраивать нечем: там список виден целиком.
    final shown = _scroll == null ? found : found.take(_built);
    if (_scroll != null && _built < found.length) {
      // Высокому экрану или короткой выборке первой порции может не хватить.
      WidgetsBinding.instance.addPostFrameCallback((_) => _grow());
    }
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
          if (widget.options.length >= GameModeList.searchFrom) ...[
            Builder(
              // Клавиатура закрывает низ: поле уходит наверх, чтобы найденное было под ним.
              builder: (field) => Focus(
                canRequestFocus: false,
                skipTraversal: true,
                onFocusChange: (typing) {
                  if (!typing) return;
                  unawaited(
                    Scrollable.ensureVisible(
                      field,
                      duration: const Duration(milliseconds: 200),
                    ),
                  );
                },
                child: TextField(
                  key: const ValueKey('hub-mode-search'),
                  style: WebTheme.fieldText(context),
                  textInputAction: TextInputAction.search,
                  decoration: WebTheme.field(
                    context,
                    hint: L.t('catalogSearch'),
                  ),
                  onChanged: (value) => setState(() {
                    _query = value;
                    _built = GameModeList.page;
                  }),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (widget.sections.isNotEmpty && _query.trim().isEmpty) ...[
            Wrap(
              key: const ValueKey('hub-mode-sections'),
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final (index, section) in widget.sections.indexed)
                  ChoiceChip(
                    key: ValueKey('hub-mode-section-$index'),
                    label: Text('${section.title} · ${section.routes.length}'),
                    selected: _section == index,
                    onSelected: (on) => setState(() {
                      _section = on ? index : null;
                      _built = GameModeList.page;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          if (found.isEmpty)
            Padding(
              key: const ValueKey('hub-mode-nothing'),
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(L.t('catalogNothing'), textAlign: TextAlign.center),
            ),
          for (final mode in shown) ...[
            if (_query.trim().isEmpty)
              if (widget.sections
                      .where((section) => section.routes.first == mode.route)
                      .firstOrNull
                  case final section?)
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 8),
                  child: Text(
                    section.title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            Material(
              key: mode.route == _startRoute ? _startTile : null,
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
                              // Двести плиток: держать в памяти обложки целиком нельзя.
                              cacheWidth:
                                  (42 * MediaQuery.devicePixelRatioOf(context))
                                      .round(),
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
                  title: _WholeWords(mode.name),
                  subtitle: switch ((mode.level, details[mode.route])) {
                    (null, null || '') => null,
                    (final level, final detail) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (level != null)
                          Text('${L.t('unitLevelShort')} $level'),
                        if (detail case final text? when text.isNotEmpty)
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
                  onTap: () {
                    FocusManager.instance.primaryFocus?.unfocus();
                    widget.onSelect(mode);
                  },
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

/// Название режима не рвётся посреди слова: если самое длинное слово шире
/// строки, сначала уходит разрядка, потом буквы уменьшаются ровно настолько,
/// чтобы слово вошло целиком.
class _WholeWords extends StatelessWidget {
  const _WholeWords(this.text);
  final String text;

  double _widest(TextStyle style, TextDirection way, TextScaler scaler) {
    var wide = 0.0;
    for (final word in text.split(RegExp(r'\s+'))) {
      final line = TextPainter(
        text: TextSpan(text: word, style: style),
        textDirection: way,
        textScaler: scaler,
      )..layout();
      wide = math.max(wide, line.width);
      line.dispose();
    }
    return wide;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final style = DefaultTextStyle.of(context).style;
      final way = Directionality.of(context);
      final scaler = MediaQuery.textScalerOf(context);
      if (_widest(style, way, scaler) <= box.maxWidth) return Text(text);
      final tight = style.copyWith(letterSpacing: 0);
      final size = style.fontSize ?? 16;
      final wide = _widest(tight, way, scaler);
      return Text(
        text,
        style: tight.copyWith(
          fontSize: wide <= box.maxWidth
              ? size
              : math.max(size * .55, size * box.maxWidth / wide - .2),
        ),
      );
    },
  );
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
    this.aliases = const {},
    this.sections = const [],
    this.resumed = false,
    this.examples = const {},
    this.previewAboveModes = false,
    this.setupOnPlay = false,
    this.setupOnPlayRoutes = const {},
    this.showSetupShortcut = false,
    this.setupState,
    this.setupLevelLimits = const {},
    this.standardSetup = false,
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

  /// Другие имена режимов для поиска.
  final Map<String, List<String>> aliases;
  final List<HubModeSectionView> sections;

  /// Выбор открыт не сверху: человек вернулся из режима или нашёл его поиском раздела.
  final bool resumed;

  /// Наглядное поле или пример правила для выбранного варианта (SDK-03).
  final Map<String, Widget> examples;
  final bool previewAboveModes;
  final bool setupOnPlay;
  final Set<String> setupOnPlayRoutes;
  final bool showSetupShortcut;
  final SharedState? setupState;
  final Map<String, int> setupLevelLimits;

  /// Общий экран настройки у каждой семьи раздела, а не только у семей с разделами и дорожкой.
  final bool standardSetup;

  @override
  State<HubModePicker> createState() => _HubModePickerState();
}

class _HubModePickerState extends State<HubModePicker> {
  late var _selected = widget.options.firstWhere(
    (mode) => mode.route == widget.initialRoute,
    orElse: () => widget.options.first,
  );
  bool _setupOnPlay(HubModeOption mode) =>
      widget.setupOnPlay || widget.setupOnPlayRoutes.contains(mode.route);
  final _setupProgress = <String, Future<_ModeLevelProgress>>{};
  final _selectedLevels = <String, int>{};

  Future<_ModeLevelProgress> _readProgress(
    HubModeOption option,
    int last,
  ) async {
    final store = SharedLevelStore(widget.setupState!);
    final key = option.levelKey;
    if (key == null) {
      return (current: 1, best: 1, last: 1, stars: const <int, int>{});
    }
    var current = await store.readInt('$key.level') ?? option.level ?? 1;
    var best = await store.readInt('$key.best') ?? current;
    final stars = {...await store.readStars(key)};
    final puzzle = Uri.parse(option.route);
    if (puzzle.path == '/games/puzzles') {
      await PuzzleModes.load();
      final mode = PuzzleModes.all[puzzle.queryParameters['mode']];
      if (mode case final entry? when entry.steps.isNotEmpty) {
        last = entry.steps.length;
      }
      if (mode?.legacyLevelKey case final legacy?) {
        current = math.max(current, await store.readInt('$legacy.level') ?? 1);
        best = math.max(best, await store.readInt('$legacy.best') ?? 1);
        for (final MapEntry(key: level, value: earned)
            in (await store.readStars(legacy)).entries) {
          stars.update(
            level,
            (value) => math.max(value, earned),
            ifAbsent: () => earned,
          );
        }
      }
    }
    return (
      current: current.clamp(1, last),
      best: math.max(current, best).clamp(1, last),
      last: last,
      stars: stars,
    );
  }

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
    if (widget.nativeSetupRoutes.contains(mode.route) &&
        (!widget.setupLevelLimits.containsKey(mode.route) ||
            widget.openSetup == null)) {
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

  /// [last] пуст, когда у игры свой вход с дорожкой: уровни показывает он.
  Widget _standardSetup(int? last) {
    final option = _selected;
    final progress = _setupProgress.putIfAbsent(
      option.route,
      () => _readProgress(option, last ?? 999),
    );
    return FutureBuilder<_ModeLevelProgress>(
      future: progress,
      builder: (context, snapshot) {
        // Keep the list's scroll position when switching modes. A FutureBuilder
        // retains its old data while waiting; never show or start the old map.
        final data = snapshot.connectionState == ConnectionState.done
            ? snapshot.data
            : null;
        final selectedLevel = _selectedLevels[option.route];
        final current = selectedLevel ?? data?.current ?? option.level ?? 1;
        final example = widget.examples[option.route];
        return GameShell(
          title: widget.title,
          allowPause: false,
          allowFavorite: false,
          levelMap: false,
          onBack: () => Navigator.of(context).pop(),
          onRules: option.description.isEmpty
              ? null
              : () => showGameRules(
                  context,
                  title: option.name,
                  ruleText: option.description,
                ),
          startAction: GameStartAction(
            key: const Key('hub-mode-play'),
            announceRound: false,
            // Без своей дорожки ждать нечего: уровни покажет вход самой игры.
            onTap: last == null
                ? () => _setupOnPlay(option) && widget.openSetup != null
                      ? _settings(option)
                      : _start(
                          option,
                          widget.quickParams?.call(option) ?? const {},
                        )
                : data == null
                ? null
                : () => _start(option, {
                    ...?widget.quickParams?.call(option),
                    'auto': '1',
                    if (selectedLevel != null)
                      'menuReplayLevel': '$selectedLevel',
                  }),
          ),
          field: (context, height) => Material(
            type: MaterialType.transparency,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: ListView(
                  key: const Key('hub-family-setup-scroll'),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  children: [
                    GameSetupPreview(
                      key: const Key('hub-mode-preview'),
                      art: example == null ? option.art : null,
                      previewHeight: height < 540
                          ? 108
                          : GameSetupPreview.height,
                      fallback: IgnorePointer(
                        child: example ?? Icon(option.icon, size: 44),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      option.name,
                      key: const Key('hub-mode-active-label'),
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    if (last == null)
                      Text(
                        option.description,
                        key: const Key('hub-mode-description'),
                        // Длинное правило прятало список режимов; целиком оно — по кнопке правил.
                        maxLines: 5,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium,
                      )
                    else if (data != null)
                      LevelSetupTrail(
                        key: ValueKey('hub-family-trail-${option.route}'),
                        current: current,
                        best: data.best,
                        last: LevelAccess.window(
                          best: data.best,
                          maxLevel: data.last,
                          compact: true,
                        ).last,
                        stars: data.stars,
                        onPick: (level) => setState(() {
                          _selectedLevels[option.route] = level;
                        }),
                      )
                    else
                      const SizedBox(height: 120),
                    const SizedBox(height: 16),
                    GameModeList(
                      options: widget.options,
                      selectedRoute: option.route,
                      onSelect: (mode) => setState(() => _selected = mode),
                      settingsFor: (mode) =>
                          widget.nativeSetupRoutes.contains(mode.route) ||
                              widget.openSetup != null
                          ? () => _settings(mode)
                          : null,
                      details: widget.details,
                      aliases: widget.aliases,
                      sections: widget.sections,
                      // Короткий список виден под дорожкой уровней и так.
                      reveal:
                          widget.resumed &&
                          widget.options.length >= GameModeList.searchFrom,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.setupState != null) {
      final last = widget.setupLevelLimits[_selected.route];
      if (last != null ||
          widget.sections.isNotEmpty ||
          widget.standardSetup) {
        return _standardSetup(last);
      }
    }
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
    final example = widget.examples[_selected.route];
    final setupOnPlay = _setupOnPlay(_selected);
    final content = Column(
      children: [
        if (aurora)
          AuroraTabHeader(
            route: '/games',
            title: widget.title,
            leading: back,
            maxTitleLines:
                widget.setupOnPlay || widget.setupOnPlayRoutes.isNotEmpty
                ? 2
                : 1,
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
                  if (widget.previewAboveModes && example != null) ...[
                    GameSetupPreview(
                      key: const Key('hub-mode-preview'),
                      art: null,
                      fallback: IgnorePointer(child: example),
                    ),
                    const SizedBox(height: 12),
                  ],
                  GameModeList(
                    options: widget.options,
                    selectedRoute: _selected.route,
                    onSelect: (mode) => setState(() => _selected = mode),
                    settingsFor: (mode) =>
                        (widget.showSetupShortcut || !_setupOnPlay(mode)) &&
                            (widget.nativeSetupRoutes.contains(mode.route) ||
                                widget.openSetup != null)
                        ? () => _settings(mode)
                        : null,
                    details: widget.details,
                    aliases: widget.aliases,
                    sections: widget.sections,
                    reveal: widget.resumed,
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
                  if (!widget.previewAboveModes && example != null) ...[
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
                  icon: Icon(
                    setupOnPlay ? Icons.arrow_forward : Icons.play_arrow,
                  ),
                  label: Text(L.t(setupOnPlay ? 'softEntryContinue' : 'start')),
                  onPressed: setupOnPlay && widget.openSetup != null
                      ? () => _settings(_selected)
                      : () => _start(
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

typedef _ModeLevelProgress = ({
  int current,
  int best,
  int last,
  Map<int, int> stars,
});
