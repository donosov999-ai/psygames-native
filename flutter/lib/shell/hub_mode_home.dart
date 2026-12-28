import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../games/goods_sort/challenges.dart';
import '../games/goods_sort/model.dart' show GoodsLevelSet;
import '../games/goods_sort/sets.dart';
import '../games/goods_sort/setup_preview.dart';
import '../games/kids_sort/input_preference.dart';
import '../games/math_sprint/model.dart' show sprintSeconds;
import '../games/math_sprint/preferences.dart';
import '../games/puzzles/engine.dart';
import '../games/puzzles/ladder.dart';
import '../games/puzzles/one_map.dart';
import '../games/puzzles/setup_preview.dart';
import '../games/puzzles/shikaku.dart';
import '../games/puzzles/shikaku_board.dart';
import '../games/puzzles/size_ladder.dart';
import '../games/puzzles/step_title.dart';
import '../games/traffic_jam/screen.dart' show loadTrafficJamBank;
import 'aurora_glass.dart';
import 'chrome_art.dart';
import 'direction_pad.dart';
import 'favorites.dart';
import 'game_pet.dart';
import 'game_shell.dart'
    show GameExit, GameHeaderBug, GameShell, GameStartAction;
import 'hub_mode_picker.dart';
import 'hub_setup_fields.dart';
import 'l10n.dart';
import 'level_ladder.dart' show LevelStore;
import 'level_map.dart';
import 'level_rules.dart';
import 'setup_scroll.dart';
import 'shared_level_store.dart';
import 'shared_state.dart';
import 'standalone_game_homes.dart';
import 'tab_chrome.dart';

/// A read-only entry screen. It never creates the underlying game widget,
/// changes ladders, or starts a timer until the user presses Start.
class HubModeHome extends StatefulWidget {
  const HubModeHome({
    super.key,
    required this.mode,
    required this.state,
    this.levelLimit,
    this.fieldExample,
  });

  final HubModeOption mode;
  final SharedState state;
  final int? levelLimit;
  final Widget? fieldExample;

  static Map<String, String> quickParams(
    HubModeOption mode,
    SharedState state,
  ) => {
    'auto': '1',
    if (mode.route == '/games/math-sprint')
      'duration': '${savedSprintDuration(state, fallback: sprintSeconds)}',
  };

  @override
  State<HubModeHome> createState() => _HubModeHomeState();
}

class _HubModeHomeState extends State<HubModeHome> {
  HubModeOption get _mode => widget.mode;
  late final SharedLevelStore _store = SharedLevelStore(widget.state);
  late final _progress = _load();
  int? _selectedLevel;
  bool _starting = false;
  bool _spatialFree = false;
  bool? _kidsDrag;
  bool? _puzzleDirections;
  String? _goodsSet;
  late final _route = Uri.parse(_mode.route);
  Future<HubSetupField?> _loadPreview() async =>
      await loadHubSetupField(_mode.route, state: widget.state) ??
      (_route.hasQuery ? await loadHubSetupField(_route.path) : null);
  bool get _hasSpatialFree => _route.path == '/games/spatial-lab';
  bool get _hasKidsInput => _route.path == '/games/kids-sort';
  bool get _hasGoodsSet => _route.path == goodsClassicRoute;
  bool get _isGoodsDaily => _route.path == goodsDailyRoute;
  bool get _isGoodsWorkshop => _route.path == goodsWorkshopRoute;
  late final _goodsProgress = GoodsChallengeProgress(widget.state);
  late final _workshop = goodsWorkshop();
  GoodsChallenge? _todayOrder;
  GoodsChallenge? _yesterdayOrder;
  bool _orderLoading = true;

  @override
  void initState() {
    super.initState();
    if (_isGoodsDaily) _loadTodayOrder();
  }

  Future<void> _loadTodayOrder() async {
    try {
      final bank = await GoodsDailyBank.load();
      if (!mounted) return;
      final now = DateTime.now();
      final previous = bank.onPreviousDay(now);
      setState(() {
        _todayOrder = bank.on(now);
        if (previous != null && _goodsProgress.draft(previous).peek() != null) {
          _yesterdayOrder = previous;
        }
      });
    } catch (_) {
      // Leave Start disabled if the bundled schedule cannot be read.
    } finally {
      if (mounted) setState(() => _orderLoading = false);
    }
  }

  bool get _canStart => !_starting && (!_isGoodsDaily || _todayOrder != null);

  String get _startLabel =>
      _todayOrder != null && _goodsProgress.draft(_todayOrder!).peek() != null
      ? L.t('goodsResumeOrder')
      : L.t('start');
  late final _goods = _loadGoods();
  final _goodsBanks = <({String file, double width}), Future<GoodsLevelSet>>{};
  late final _sharedRules = LevelRules.load();

  Future<({GoodsSets sets, int reached, String current})?> _loadGoods() async {
    try {
      final sets = await GoodsSets.load();
      final reached = (await _progress)?.best ?? 1;
      final current = sets.selectedFor(widget.state, reached);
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
      HubSetupField? preview,
    })?
  >
  _load() async {
    final levelKey = _mode.levelKey;
    if (levelKey == null) {
      if (!StandaloneGameHomes.unranked.contains(_mode.route)) return null;
      final preview = await _loadPreview();
      if (preview == null) return null;
      return (current: 1, best: 1, last: 1, stars: <int, int>{},
        steps: <PuzzleStep>[], directions: null, preview: preview);
    }
    final puzzle = StandaloneGameHomes.puzzleMode(_mode.route);
    final map = await loadPuzzleOneMap(puzzle);
    final one = map.isEmpty
        ? null
        : PuzzleMapStore(widget.state, PuzzleModes.all[puzzle]!, map);
    final LevelStore store = one ?? _store;
    var current = await store.readInt('$levelKey.level') ?? 1;
    var best = math.max(
      1,
      math.max(current, await store.readInt('$levelKey.best') ?? 1),
    );
    var steps = const <PuzzleStep>[];
    DirectionControlsPreference? directions;
    HubSetupField? preview;
    var last = math.min(999, best + 4);
    if (_isGoodsWorkshop) {
      last = _workshop.length;
    } else if (_hasSpatialFree) {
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
        final mode = PuzzleModes.all[puzzle];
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
          if (mode.legacyLevelKey case final legacy? when one == null) {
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
          if (one != null) {
            steps = [for (final entry in map) entry.step];
          } else if (mode.steps.isNotEmpty) {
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
    } else {
      try {
        preview = await _loadPreview();
        last = preview?.lastLevel ?? widget.levelLimit ?? last;
      } catch (_) {
        // A missing bundled field must not remove the game's entrance.
        last = widget.levelLimit ?? last;
      }
    }
    return (
      current: current.clamp(1, last),
      best: best.clamp(1, last),
      last: last,
      stars: one == null
          ? await _store.readStars(levelKey)
          : await one.readStars(levelKey),
      steps: steps,
      directions: directions,
      preview: preview,
    );
  }

  Future<void> _start([GoodsChallenge? order]) async {
    if (!_canStart) return;
    final orderDay = (order ?? _todayOrder)?.day;
    setState(() => _starting = true);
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
        if (orderDay != null) 'goodsDay': orderDay.toIso8601String().split('T').first,
        if (_spatialFree) 'spatialFree': '1',
        if (!_spatialFree && _selectedLevel != null)
          'menuReplayLevel': '$_selectedLevel',
      },
    ));
  }

  Widget _goodsChallengePreview(GoodsChallenge challenge) => GameSetupPreview(
    key: ValueKey('hub-field-${_route.path}-${challenge.level.level}'),
    art: null,
    fallback: IgnorePointer(
      child: GoodsSetupField(
        level: challenge.level,
        profile: widget.state.activeProfile,
      ),
    ),
  );

  Widget _dailyOrderPreview() {
    final order = _todayOrder;
    if (order == null) {
      return _orderLoading
          ? const Center(child: CircularProgressIndicator())
          : Text(L.t('goodsModesUnavailable'));
    }
    final yesterday = _yesterdayOrder;
    return Column(
      children: [
        Text('${L.t('today')} · ${order.title}'),
        const SizedBox(height: 8),
        _goodsChallengePreview(order),
        if (yesterday != null)
          OutlinedButton.icon(
            key: const Key('goods-resume-yesterday'),
            onPressed: _starting ? null : () => _start(yesterday),
            icon: const Icon(Icons.history),
            label: Text('${L.t('goodsResumeOrder')} · ${yesterday.title}'),
          ),
      ],
    );
  }

  Widget _preview(BuildContext context) {
    if (_isGoodsDaily) return _dailyOrderPreview();
    final art = _mode.art;
    final fallback = Icon(_mode.icon, size: 56);
    final example = widget.fieldExample;
    final cover = GameSetupPreview(
      key: const Key('hub-mode-home-preview'),
      art: example == null ? art : null,
      fallback: example == null ? fallback : IgnorePointer(child: example),
    );
    final puzzle = StandaloneGameHomes.puzzleMode(_mode.route);
    return FutureBuilder(
      future: _progress,
      builder: (context, snapshot) {
        final progress = snapshot.data;
        if (progress == null) return cover;
        final level = (_selectedLevel ?? progress.current).clamp(1, progress.last);
        if (_hasGoodsSet) return _goodsPreview(level, cover);
        if (_isGoodsWorkshop) return _goodsChallengePreview(_workshop[level - 1]);
        if (progress.preview case final preview?) {
          return GameSetupPreview(
            key: ValueKey('hub-field-${_route.path}-$level'),
            art: null,
            fallback: IgnorePointer(child: preview.board(level)),
          );
        }
        if (puzzle == null || progress.steps.isEmpty) return cover;
        final mode = PuzzleModes.all[puzzle];
        if (mode == null) return cover;
        final step = progress.steps[level - 1];
        if (step is ShikakuStep) {
          return GameSetupPreview(
            key: ValueKey('hub-field-${step.puzzle.id}'),
            art: null,
            fallback: ShikakuBoardView(
              round: ShikakuRound(step.puzzle),
              showCaption: false,
            ),
          );
        }
        return PuzzleSetupPreview(
          key: ValueKey(puzzle),
          mode: puzzle,
          engineName: mode.engineName,
          params: step.previewKey,
          art: art,
          fallback: fallback,
        );
      },
    );
  }

  Widget _goodsPreview(int level, Widget unavailable) => FutureBuilder(
    future: _goods,
    builder: (context, snapshot) {
      final options = snapshot.data;
      if (options == null) return unavailable;
      final selected = _goodsSet ?? options.current;
      final set = options.sets.byKey(selected);
      final width = MediaQuery.sizeOf(context).width;
      final bank = _goodsBanks.putIfAbsent(
        (file: set.file, width: width),
        () async => GoodsLevelSet.fromJsonString(
          await loadGoodsLevelData(set),
          width: width,
        ),
      );
      return FutureBuilder(
        future: bank,
        builder: (_, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const GameSetupPreview(
              art: null,
              fallback: SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            );
          }
          final source = snapshot.data;
          if (source == null || source.levels.isEmpty) return unavailable;
          return GameSetupPreview(
            key: ValueKey('hub-field-${_route.path}-$level'),
            art: null,
            fallback: IgnorePointer(
              child: GoodsSetupField(
                key: ValueKey('goods-preview-$selected-$level'),
                level: source.byLevel(level),
                profile: widget.state.activeProfile,
              ),
            ),
          );
        },
      );
    },
  );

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
      if (_isGoodsWorkshop) {
        final exercise = _workshop[level - 1];
        return ListTile(
          title: Text(goodsSkillName(exercise.skill!)),
          subtitle: Text(goodsSkillTip(exercise.skill!)),
        );
      }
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
                if (puzzleStep != null &&
                    puzzleUsesJigsaw(StandaloneGameHomes.puzzleMode(_mode.route) ?? '', puzzleStep.params))
                  Text(L.t('sudokuGrowthIrregularRegions'), key: const Key('hub-mode-size-geometry')),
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

  Widget _favorite() {
    final params = HubModeHome.quickParams(_mode, widget.state);
    final store = FavoritesStore(widget.state);
    final saved = store.contains(_mode.route, params);
    return ListTile(
      key: const Key('hub-mode-favorite'),
      leading: Icon(saved ? Icons.star_rounded : Icons.star_outline_rounded),
      title: Text(saved ? L.t('favoriteRemove') : L.t('favoriteAdd')),
      onTap: () async {
        await store.toggle(_mode.route, params);
        if (mounted) setState(() {});
      },
    );
  }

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
    final fields = <Widget>[
        _preview(context),
        _favorite(),
        if (_mode.levelKey != null && !_spatialFree) _levelTrail(),
        if (_mode.description.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(_mode.description),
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
    ];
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
                children: fields,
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
                  onPressed: _canStart ? _start : null,
                  icon: const Icon(Icons.play_arrow),
                  label: Text(_startLabel),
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
    if (aurora) {
      // «Аврора»: тот же каркас, что у дома N-back и CountingModeSetup —
      // шапка игры и нижняя панель с круглой «Начать». Своей рамки не рисуем.
      return KeyedSubtree(
        key: const Key('hub-mode-home'),
        child: GameShell(
          title: _mode.name,
          allowPause: false,
          allowFavorite: false,
          onBack: () => Navigator.of(context).pop(),
          onRules: rules?.onPressed,
          startAction: GameStartAction(
            key: const Key('hub-mode-home-start'),
            onTap: _canStart ? _start : null,
            label: _startLabel,
          ),
          // Переключатели (ListTile) рисуют отклик на ближайшем Material:
          // без прозрачной подложки поле оболочки его закрывает.
          field: (context, height) => Material(
            type: MaterialType.transparency,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  children: fields,
                ),
              ),
            ),
          ),
        ),
      );
    }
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
