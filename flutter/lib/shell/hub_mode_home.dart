import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../games/goods_sort/sets.dart';
import '../games/kids_sort/input_preference.dart';
import '../games/puzzles/engine.dart';
import '../games/puzzles/ladder.dart';
import '../games/puzzles/step_title.dart';
import '../games/traffic_jam/screen.dart' show loadTrafficJamBank;
import 'aurora_glass.dart';
import 'chrome_art.dart';
import 'direction_pad.dart';
import 'game_pet.dart';
import 'game_shell.dart' show GameExit, GameHeaderBug;
import 'hub_mode_picker.dart';
import 'l10n.dart';
import 'level_map.dart';
import 'level_rules.dart';
import 'setup_scroll.dart';
import 'shared_level_store.dart';
import 'shared_state.dart';
import 'tab_chrome.dart';

/// A read-only entry screen. It never creates the underlying game widget,
/// changes ladders, or starts a timer until the user presses Start.
class HubModeHome extends StatefulWidget {
  const HubModeHome({super.key, required this.mode, required this.state});

  final HubModeOption mode;
  final SharedState state;

  static const _durations = [30, 60, 90];

  static bool _hasDuration(HubModeOption mode) =>
      mode.route == '/games/math-sprint';

  static String _durationKey(SharedState state) =>
      'psygames_math_sprint_duration_${state.activeProfile}';

  static int _duration(SharedState state) {
    final value = int.tryParse(state.get(_durationKey(state)) ?? '');
    return _durations.contains(value) ? value! : 60;
  }

  static Map<String, String> quickParams(
    HubModeOption mode,
    SharedState state,
  ) => {'auto': '1', if (_hasDuration(mode)) 'duration': '${_duration(state)}'};

  @override
  State<HubModeHome> createState() => _HubModeHomeState();
}

class _HubModeHomeState extends State<HubModeHome> {
  HubModeOption get _mode => widget.mode;
  late final SharedLevelStore _store = SharedLevelStore(widget.state);
  late int _duration = HubModeHome._duration(widget.state);
  late final _progress = _load();
  int? _selectedLevel;
  bool _starting = false;
  bool _spatialFree = false;
  bool? _kidsDrag;
  bool? _puzzleDirections;
  String? _goodsSet;
  late final _route = Uri.parse(_mode.route);
  bool get _hasSpatialFree => _route.path == '/games/spatial-lab';
  bool get _hasKidsInput => _route.path == '/games/kids-sort';
  bool get _hasGoodsSet => _route.path == '/games/goods-sort';
  late final _goods = _loadGoods();
  late final _sharedRules = LevelRules.load();

  Future<({GoodsSets sets, int reached, String current})?> _loadGoods() async {
    try {
      final sets = await GoodsSets.load();
      final reached = (await _progress)?.best ?? 1;
      final remembered = widget.state.get(goodsSetKey(widget.state));
      final current =
          remembered != null &&
              sets.sets.any((set) => set.key == remembered) &&
              sets.available(remembered, reached)
          ? remembered
          : sets.defaultFor(widget.state.activeProfile, reached);
      return (sets: sets, reached: reached, current: current);
    } catch (_) {
      // The game will use its own fallback and report asset errors on launch.
      return null;
    }
  }

  Future<
    ({
      int current,
      int best,
      int last,
      Map<int, int> stars,
      List<PuzzleStep> steps,
      DirectionControlsPreference? directions,
    })?
  >
  _load() async {
    final key = _mode.levelKey;
    if (key == null) return null;
    var current = await _store.readInt('$key.level') ?? 1;
    var best = math.max(
      1,
      math.max(current, await _store.readInt('$key.best') ?? 1),
    );
    var steps = const <PuzzleStep>[];
    DirectionControlsPreference? directions;
    var last = math.min(999, best + 4);
    if (_hasSpatialFree) {
      last = 50;
    } else if (_route.path == '/games/traffic-jam') {
      last = best;
      try {
        last = math.max(1, (await loadTrafficJamBank()).length);
      } catch (_) {
        // Don't show locked levels whose boards are unavailable.
      }
    } else if (_route.path == '/games/puzzles') {
      // Use the same finite authored/engine ladder as the actual puzzle.
      // If unavailable, never advertise locked tiers we cannot prove exist.
      last = best;
      try {
        await PuzzleModes.load();
        final mode = PuzzleModes.all[_route.queryParameters['mode']];
        if (mode != null) {
          if (mode.arrows) {
            directions = DirectionControlsPreference(
              widget.state,
              mode.levelKey,
              defaultVisible: mode.directionControlsDefault,
            );
          }
          // Preview the same progress that launch will migrate; do not write
          // anything merely because the player opened and closed this page.
          if (mode.legacyLevelKey case final legacy?) {
            current = math.max(
              current,
              await _store.readInt('$legacy.level') ?? 1,
            );
            best = math.max(
              best,
              math.max(current, await _store.readInt('$legacy.best') ?? 1),
            );
            last = best;
          }
          if (mode.steps.isNotEmpty) {
            steps = mode.steps;
          } else {
            final engine = TathamEngine.openPlatform();
            final index = engine.indexOf(mode.engineName);
            if (index >= 0) steps = resolveSteps(mode, engine, index);
          }
          if (steps.isNotEmpty) last = steps.length;
        }
      } catch (_) {
        // The game itself owns the engine and will report any startup error.
      }
    }
    return (
      current: current.clamp(1, last),
      best: best.clamp(1, last),
      last: last,
      stars: await _store.readStars(key),
      steps: steps,
      directions: directions,
    );
  }

  Future<void> _start() async {
    if (_starting) return;
    setState(() => _starting = true);
    if (HubModeHome._hasDuration(_mode)) {
      try {
        await widget.state.set(
          HubModeHome._durationKey(widget.state),
          '$_duration',
        );
      } catch (_) {
        // A storage failure must not stop the explicitly requested round.
      }
    }
    try {
      if (_puzzleDirections case final visible?) {
        await (await _progress)?.directions?.setVisible(visible);
      }
      if (_kidsDrag case final drag?) {
        await widget.state.set(
          kidsInputKey(widget.state),
          drag ? 'drag' : 'tap',
        );
      }
      if (_goodsSet case final set?) {
        await widget.state.set(goodsSetKey(widget.state), set);
      }
    } catch (_) {
      if (mounted) setState(() => _starting = false);
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop<HubModeHomeChoice>((
      tab: null,
      params: {
        'auto': '1',
        if (HubModeHome._hasDuration(_mode)) 'duration': '$_duration',
        if (_spatialFree) 'spatialFree': '1',
        if (!_spatialFree && _selectedLevel != null)
          'menuReplayLevel': '$_selectedLevel',
      },
    ));
  }

  Widget _preview(BuildContext context) {
    final theme = Theme.of(context);
    final art = _mode.art;
    return GameSetupPreview(
      key: const Key('hub-mode-home-preview'),
      art: art,
      fallback: HubModeHome._hasDuration(_mode)
          ? Text('37 + 23 = ?', style: theme.textTheme.headlineLarge)
          : Icon(_mode.icon, size: 56),
    );
  }

  Widget _goodsOptions() => FutureBuilder(
    future: _goods,
    builder: (context, snapshot) {
      final options = snapshot.data;
      if (options == null) return const SizedBox.shrink();
      final selected = _goodsSet ?? options.current;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            L.t('goodsSetsLabel'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final set in options.sets.sets)
                ChoiceChip(
                  key: ValueKey('hub-goods-set-${set.key}'),
                  label: Text(goodsSetTitle(set.key, options.sets)),
                  selected: set.key == selected,
                  onSelected: options.sets.available(set.key, options.reached)
                      ? (_) => setState(() => _goodsSet = set.key)
                      : null,
                ),
            ],
          ),
        ],
      );
    },
  );

  Widget _levelTrail() => FutureBuilder(
    future: _progress,
    builder: (context, snapshot) {
      final progress = snapshot.data;
      if (progress == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: LevelSetupTrail(
          current: _selectedLevel ?? progress.current,
          best: progress.best,
          last: progress.last,
          stars: progress.stars,
          onPick: (value) => setState(() => _selectedLevel = value),
        ),
      );
    },
  );

  Widget _selectedLevelRules() => FutureBuilder(
    future: _progress,
    builder: (context, progress) {
      final level = _selectedLevel ?? progress.data?.current;
      final key = _mode.levelKey;
      if (level == null || key == null) return const SizedBox.shrink();
      final steps = progress.data?.steps ?? const <PuzzleStep>[];
      final puzzleStep = level >= 1 && level <= steps.length
          ? steps[level - 1]
          : null;
      final directions = progress.data?.directions;
      return FutureBuilder(
        future: _sharedRules,
        builder: (context, _) {
          final rule = LevelRules.activeKey(key, level);
          final hasRule = rule != null && LevelRules.hasText(key, rule);
          if (!hasRule && puzzleStep == null && directions == null) {
            return const SizedBox.shrink();
          }
          return Padding(
            key: const Key('hub-mode-selected-level-rule'),
            padding: const EdgeInsets.only(top: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (puzzleStep != null)
                  Text(
                    '${L.t('puzzleHudBoard')}: ${stepTitle(puzzleStep)}',
                    key: const Key('hub-mode-selected-puzzle-board'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                if (rule != null && hasRule) ...[
                  Text(
                    L.t(LevelRules.textKey(key, rule, 'title')),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(L.t(LevelRules.textKey(key, rule, 'rule'))),
                ],
                if (directions != null)
                  CheckboxListTile(
                    key: const Key('hub-mode-puzzle-directions'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(L.t('directionPadShow')),
                    value: _puzzleDirections ?? directions.visible,
                    onChanged: (value) =>
                        setState(() => _puzzleDirections = value),
                  ),
              ],
            ),
          );
        },
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final aurora = ChromeArt.aurora(context);
    final dark = theme.brightness == Brightness.dark;
    final back = BackButton(onPressed: () => Navigator.of(context).pop());
    final report = GameExit.feedback;
    final bug = report == null ? null : GameHeaderBug(onPressed: report);
    final rules = _mode.description.isEmpty
        ? null
        : IconButton(
            tooltip: L.t('btn_rules'),
            icon: const Icon(Icons.school_outlined),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              builder: (context) => SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Text(_mode.description),
                ),
              ),
            ),
          );
    final content = Column(
      children: [
        if (aurora)
          AuroraTabHeader(
            route: '/games',
            title: _mode.name,
            leading: back,
            maxTitleLines: 1,
            petKey: const Key('hub-mode-home-synapse'),
            trailingAction: Row(
              mainAxisSize: MainAxisSize.min,
              children: [?rules, ?bug],
            ),
            // This is a nested screen; back leads to the same mini-hub.
            onOpen: (tab) =>
                Navigator.of(context)
                    .pop<HubModeHomeChoice>((tab: tab, params: const {})),
          ),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _preview(context),
                  if (_mode.levelKey != null && !_spatialFree) _levelTrail(),
                  if (_mode.description.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(_mode.description),
                  ],
                  if (HubModeHome._hasDuration(_mode)) ...[
                    const SizedBox(height: 18),
                    Text(L.t('duration'), style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final value in HubModeHome._durations)
                          ChoiceChip(
                            key: ValueKey('hub-mode-duration-$value'),
                            label: Text('$value ${L.t('seconds')}'),
                            selected: _duration == value,
                            onSelected: (_) =>
                                setState(() => _duration = value),
                          ),
                      ],
                    ),
                  ],
                  if (_hasGoodsSet) ...[
                    const SizedBox(height: 18),
                    _goodsOptions(),
                  ],
                  if (_hasKidsInput) ...[
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final drag in [true, false])
                          ChoiceChip(
                            key: ValueKey(
                              drag ? 'hub-kids-drag' : 'hub-kids-tap',
                            ),
                            label: Text(
                              drag ? L.t('dropModeDrag') : L.t('dropModeTap'),
                            ),
                            selected:
                                (_kidsDrag ?? kidsDragMode(widget.state)) ==
                                drag,
                            onSelected: (_) => setState(() => _kidsDrag = drag),
                          ),
                      ],
                    ),
                  ],
                  if (_hasSpatialFree) ...[
                    const SizedBox(height: 12),
                    SwitchListTile(
                      key: const Key('hub-mode-spatial-free'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(L.t('spatialFreePlay')),
                      value: _spatialFree,
                      onChanged: (value) =>
                          setState(() => _spatialFree = value),
                    ),
                  ],
                  if (_mode.levelKey != null && !_spatialFree)
                    _selectedLevelRules(),
                ],
              ),
            ),
          ),
        ),
        SafeArea(
          top: false,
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
                  key: const Key('hub-mode-home-start'),
                  onPressed: _starting ? null : _start,
                  icon: const Icon(Icons.play_arrow),
                  label: Text(L.t('start')),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    backgroundColor: aurora ? Colors.transparent : null,
                    foregroundColor: aurora
                        ? AuroraGlass.palette(dark).onPrimary
                        : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
    return Scaffold(
      key: const Key('hub-mode-home'),
      appBar: aurora
          ? null
          : AppBar(
              leading: back,
              title: Text(
                _mode.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              actions: [
                if (PetHost.ready && GamePet.enabled(widget.state))
                  GamePet(
                    key: const Key('hub-mode-home-synapse'),
                    state: widget.state,
                    origin: PetHost.origin!,
                    size: GamePet.headerSize,
                    focusFace: true,
                    framelessFace: true,
                  ),
                ?rules,
                ?bug,
              ],
            ),
      body: aurora
          ? DecoratedBox(
              decoration: AuroraGlass.backdrop(dark),
              child: SafeArea(bottom: false, child: content),
            )
          : content,
    );
  }
}
