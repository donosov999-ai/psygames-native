import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../hub_families.dart';
import '../../shell/hub_trail_setup.dart';
import '../../shell/l10n.dart';
import '../../shell/level_access.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_transition.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail/adaptive_trail_controller.dart';
import '../../shell/trail/hub_playlist.dart';
import '../../shell/trail/hub_roster.dart';
import '../../shell/trail/profile_schedule_controller.dart';
import '../../shell/trail/profile_schedule_store.dart';
import '../../shell/trail/settings_sheet.dart';
import '../../shell/trail_step_preview.dart';
import '../mental_rotation/fixed_task.dart';
import '../mental_rotation/screen.dart';
import '../mental_rotation/task.dart';
import '../mental_rotation/words.dart';
import '../puzzles/fixed_task.dart';
import '../puzzles/ladder.dart';
import '../puzzles/screen.dart';
import 'groups.dart';
import 'screen.dart' show spatialDiogenGames;
import 'trail_checkpoint.dart';
import 'trail_progress.dart';

class _SpatialTask {
  const _SpatialTask.rotation(this.rotation)
    : puzzle = null,
      guest = null,
      route = '/games/mental-rotation';
  const _SpatialTask.puzzle(this.puzzle, this.route)
    : rotation = null,
      guest = null;
  const _SpatialTask.guest(this.guest, this.route)
    : rotation = null,
      puzzle = null;

  final FixedRotationTask? rotation;
  final FixedPuzzleTask? puzzle;
  final ({String id, int level, String track, String titleKey})? guest;
  final String route;
  String get id => rotation?.id ?? puzzle?.id ?? guest!.id;
  int get level => rotation?.level ?? puzzle?.level ?? guest!.level;
  int? get cubeCount => rotation?.cubeCount;
  String get group =>
      rotation?.kind.name ?? guest?.track ?? 'puzzle:${puzzle!.mode}';
  String get title {
    if (rotation case final task?) return kindWord(task.kind);
    if (guest case final task?) return L.t(task.titleKey);
    return PuzzleModes.all[puzzle!.mode]!.title;
  }

  Widget build(SharedState state) => rotation != null
      ? MentalRotationScreen(state: state, fixedTask: rotation)
      : PuzzlesScreen(state: state, mode: puzzle!.mode, fixedTask: puzzle);
}

Future<List<_SpatialTask>> _loadSpatialTrail({
  required bool includeTatham,
}) async {
  final catalog = await FixedRotationTask.load();
  await loadMentalRotationWords();
  if (includeTatham) await PuzzleModes.load();
  final rows = await rootBundle
      .loadStructuredBinaryData<List<Map<String, dynamic>>>(
        'assets/levels/spatial-trail.json',
        (bytes) async {
          final rows = jsonDecode(
            utf8.decode(
              bytes.buffer.asUint8List(
                bytes.offsetInBytes,
                bytes.lengthInBytes,
              ),
            ),
          ) as List;
          return rows.cast<Map<String, dynamic>>();
        },
      );
  return [
    for (final row in rows)
      if (row['route'] == '/games/mental-rotation')
        _SpatialTask.rotation(
          catalog[row['id']] ??
              (throw FormatException('Unknown spatial task ${row['id']}')),
        )
      else if (includeTatham)
        Uri.parse(row['route'] as String).path == '/games/puzzles'
            ? _parsePuzzleTask(row)
            : _parseGuestTask(row),
  ];
}

_SpatialTask _parseGuestTask(Map<String, dynamic> row) {
  final uri = Uri.parse(row['route'] as String);
  if (!const {
    '/games/dots-connect',
    '/games/one-line',
    '/games/traffic-jam',
    '/games/spatial-lab',
    '/games/navigator',
    '/games/trail-making',
  }.contains(uri.path)) {
    throw FormatException('Unknown spatial guest: ${row['id']}');
  }
  final id = row['id'] as String;
  final level = row['level'] as int;
  final address = uri.replace(
    queryParameters: {
      ...uri.queryParameters,
      'level': '$level',
      if (row['seed'] case final seed?) 'seed': '$seed',
    },
  );
  return _SpatialTask.guest((
    id: id,
    level: level,
    track: row['track'] as String,
    titleKey: row['titleKey'] as String,
  ), address.toString());
}

/// Лаборатория берёт уровень и раскладку из адреса, как и у подобранных заданий.
String _playlistAddress(PlaylistStep step) {
  final uri = Uri.parse(step.route);
  if (uri.path != '/games/spatial-lab') return step.route;
  return uri
      .replace(
        queryParameters: {
          ...uri.queryParameters,
          'level': '${step.level}',
          'seed': '${_stableSeed(step.id)}',
        },
      )
      .toString();
}

/// Одно и то же задание всегда даёт одну раскладку: `hashCode` этого не обещает.
int _stableSeed(String id) =>
    id.codeUnits.fold<int>(7, (hash, unit) => (hash * 31 + unit) & 0x7fffffff);

_SpatialTask _parsePuzzleTask(Map<String, dynamic> row) {
  final route = row['route'] as String;
  final uri = Uri.parse(route);
  final mode = uri.queryParameters['mode'];
  final seed = row['seed'];
  final params = row['params'];
  final level = row['level'];
  final id = row['id'];
  if (uri.path != '/games/puzzles' ||
      mode == null ||
      !PuzzleModes.all.containsKey(mode) ||
      seed is! int ||
      seed <= 0 ||
      params is! String ||
      params.isEmpty ||
      level is! int ||
      level <= 0 ||
      id !=
          'tatham/${Uri.encodeComponent(mode)}/${Uri.encodeComponent(params)}#$seed') {
    throw FormatException('Invalid fixed Tatham task: $id');
  }
  return _SpatialTask.puzzle(
    FixedPuzzleTask(
      id: id as String,
      mode: mode,
      params: params,
      seed: seed,
      level: level,
    ),
    route,
  );
}

Future<List<FixedRotationTask>> loadSpatialRotationTrail() async => [
  for (final entry in await _loadSpatialTrail(includeTatham: false))
    entry.rotation!,
];

/// The native rotation entries share the same task catalogue as the map.
class SpatialRotationTrail extends StatefulWidget {
  const SpatialRotationTrail({
    super.key,
    required this.state,
    this.initialKind,
    this.includeTatham = false,
    this.configureHubTrail = false,
  });

  final SharedState state;
  final TaskKind? initialKind;
  final bool includeTatham;
  final bool configureHubTrail;

  @override
  State<SpatialRotationTrail> createState() => _SpatialRotationTrailState();
}

class _SpatialRotationTrailState extends State<SpatialRotationTrail> {
  static const _host = spatialTrailSettingsHost;
  late final _profile = widget.state.activeProfile;
  late final _entries = _loadEntries();
  TrailProfileScheduleController<_SpatialTask>? _schedule;
  AdaptiveTrailController? _adaptive;
  bool _settingsCoverageComplete = false;
  late String? _group = widget.initialKind?.name;
  bool _opening = false;
  bool _editing = false;

  bool get _ownsRoute =>
      mounted &&
      widget.state.activeProfile == _profile &&
      ModalRoute.of(context)?.isCurrent != false;

  static String _game(_SpatialTask task) {
    final uri = Uri.parse(task.route);
    final mode = uri.queryParameters['mode'];
    return mode != null &&
            const {'/games/puzzles', '/games/spatial-lab'}.contains(uri.path)
        ? '${uri.path}?mode=${Uri.encodeComponent(mode)}'
        : uri.path;
  }

  int _lastReached(List<_SpatialTask> tasks, String profile) {
    final saved = SpatialTrailProgress.read(widget.state, profile);
    return tasks.lastIndexWhere(
      (task) => task.id == saved.current || saved.stars.containsKey(task.id),
    );
  }

  Future<List<_SpatialTask>> _loadEntries() async {
    final profile = _profile;
    var tasks = await _loadSpatialTrail(includeTatham: widget.includeTatham);
    if (!widget.includeTatham || !widget.configureHubTrail) return tasks;
    final roster = await HubTrailRoster.forHub(
      state: widget.state,
      hubRoute: '/games/spatial-hub',
      trailRoute: '/games/spatial-trail',
      additional: spatialDiogenGames,
      modeGroups: spatialModeGroups,
    );
    final added = await HubPlaylist.stepsFor(roster, [
      for (final task in tasks)
        (game: _game(task), route: _game(task), level: task.level),
    ]);
    final addedRoutes = {for (final step in added) step.id: step.game};
    tasks = [
      ...tasks,
      for (final step in added)
        _SpatialTask.guest((
          id: step.id,
          level: step.level,
          track: step.route,
          titleKey: step.label,
        ), _playlistAddress(step)),
    ];
    String rosterRoute(_SpatialTask task) =>
        addedRoutes[task.id] ?? _game(task);
    final playable = roster.forPlayable(
      tasks,
      idOf: (task) => task.id,
      routeOf: rosterRoute,
      labelOf: (task) => task.title,
    );
    _settingsCoverageComplete = playable.complete;
    if (tasks.isNotEmpty) {
      _schedule = TrailProfileScheduleController(
        store: TrailProfileScheduleStore(widget.state, hub: _host),
        profile: profile,
        catalog: tasks,
        idOf: (task) => task.id,
        gameOf: playable.gameOf,
        games: playable.games,
        modes: playable.modes,
        modeOf: playable.modeOf,
        defaultGames: playable.defaultGames,
        preferredFirst: '/games/mental-rotation',
        keepDisabledTask: (task, _) {
          final saved = SpatialTrailProgress.read(widget.state, profile);
          return saved.stars.containsKey(task.id) ||
              SpatialTrailCheckpoint.has(widget.state, profile, task.id) ||
              (_adaptive?.hasOpenedTask(task.id) ?? false);
        },
        legacyReached: () => tasks
            .take(_lastReached(tasks, profile) + 1)
            .map((task) => task.id)
            .toList(),
      );
      final route = _schedule!.route;
      _adaptive = AdaptiveTrailController(
        state: widget.state,
        profile: profile,
        hub: _host,
        taskIds: route.map((task) => task.id).toList(),
        gameOf: playable.gameOfId,
        earnedSteps: AdaptiveTrailController.starsOnly,
        enabledGames: () => _schedule!.enabledGames,
        enabledTask: (id) => _schedule!.isEnabledTask(id),
      );
      await _adaptive!.load();
      await _schedule!.reconcileReached();
      _adaptive!.useTaskIds(_schedule!.route.map((task) => task.id).toList());
    }
    return tasks;
  }

  Future<void> _editSchedule() async {
    final schedule = _schedule;
    if (schedule == null || _opening || _editing || !_ownsRoute) return;
    setState(() => _editing = true);
    try {
      final order = schedule.route;
      final reached = _lastReached(order, _profile);
      if (reached >= 0 && !await schedule.reach(order, reached)) return;
      if (!mounted || !_ownsRoute) return;
      final draft = await showTrailSettings(
        context,
        games: schedule.games,
        defaultGames: schedule.defaultGames,
        modes: schedule.modes,
        families: familiesOf('/games/spatial-hub'),
        current: schedule.saved,
        defaultLevelsPerGame: schedule.defaultLevelsPerGame,
      );
      if (draft != null && _ownsRoute) {
        await schedule.apply(draft);
        _adaptive?.useTaskIds(schedule.route.map((task) => task.id).toList());
        await _adaptive?.resetRound();
      }
    } on StateError {
      if (mounted && _ownsRoute) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text(L.t('retry'))));
      }
    } finally {
      if (mounted) setState(() => _editing = false);
    }
  }

  Future<void> _skipCurrent(List<_SpatialTask> tasks, int current) async {
    final adaptive = _adaptive;
    if (adaptive == null || _opening || _editing || !_ownsRoute) return;
    setState(() => _opening = true);
    try {
      await adaptive.recordSkipped(tasks[current].id);
      if (!_ownsRoute) return;
      final stars = SpatialTrailProgress.read(widget.state, _profile).stars;
      final pick = adaptive.pickNext(stars: stars, nextIndex: current);
      _opening = false;
      await _open(tasks[pick.index], tasks, allowQueued: true);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _open(
    _SpatialTask entry,
    List<_SpatialTask> tasks, {
    bool allowQueued = false,
  }) async {
    if (_opening || _editing) return;
    final profile = widget.state.activeProfile;
    final saved = SpatialTrailProgress.read(widget.state, profile);
    final scored = widget.includeTatham;
    final ids = [for (final task in tasks) task.id];
    final isEnabled = _schedule?.isEnabledTask;
    bool hasAttempt(String id) => SpatialTrailCheckpoint.has(widget.state, profile, id);
    if (!(isEnabled?.call(entry.id) ?? true) &&
        !hasAttempt(entry.id) && !saved.stars.containsKey(entry.id)) {
      return;
    }
    final next = TrailStepAccess.nextIndex(
      ids,
      saved.stars,
      wonHere: saved.stars,
      activeId: saved.current,
      isEnabled: isEnabled,
      hasUnfinishedAttempt: hasAttempt,
    );
    if (scored &&
        !allowQueued &&
        !TrailStepAccess.canOpen(
          entry.id,
          nextId: next < 0 ? null : ids[next],
          stars: saved.stars,
        )) {
      return;
    }
    setState(() => _opening = true);
    final replay = saved.stars.containsKey(entry.id);
    try {
      var index = tasks.indexOf(entry);
      while (index >= 0 && index < tasks.length) {
        final task = tasks[index];
        final store = SpatialTrailProgress(
          state: widget.state,
          profile: profile,
          taskIds: ids,
          playedLevel: index + 1,
          replay: scored && replay,
          scored: scored,
          isEnabled: isEnabled,
          hasUnfinishedAttempt: hasAttempt,
        );
        final host = LevelLadder(
          gameId: _host,
          store: store,
          maxLevel: tasks.length + 1,
          lastLevel: tasks.length,
        );
        if (_schedule case final schedule? when profile == _profile) {
          if (!await schedule.reach(tasks, index) || !_ownsRoute) return;
        }
        if (!allowQueued) await store.markCurrent();
        await host.load();
        if (!mounted ||
            widget.state.activeProfile != profile ||
            ModalRoute.of(context)?.isCurrent == false) {
          return;
        }
        final route = Uri.parse(task.route);
        final taskRoute = route
            .replace(
              queryParameters: {
                ...route.queryParameters,
                'spatialTask': task.id,
              },
            )
            .toString();
        await _adaptive?.recordShown(task.id);
        if (!mounted) return;
        final outcome = await LevelTransition.play(
          context,
          state: widget.state,
          host: host,
          step: LadderTransit(
            game: taskRoute,
            gameLevel: task.level,
            taskId: scored ? task.id : null,
          ),
          buildGuest: task.guest == null ? task.build : null,
          skipAction: _adaptive == null ? null : () {},
        );
        if (outcome == TransitOutcome.skipped && _adaptive != null) {
          await _adaptive!.recordSkipped(task.id, hasAttempt: true);
          if (!_ownsRoute) return;
          final stars = SpatialTrailProgress.read(widget.state, profile).stars;
          final pick = _adaptive!.pickNext(stars: stars, nextIndex: index);
          _opening = false;
          await _open(tasks[pick.index], tasks, allowQueued: true);
          return;
        }
        if (outcome == TransitOutcome.passed ||
            outcome == TransitOutcome.passedAndPaused) {
          await store.clearIfAlreadyCompleted();
          await _adaptive?.recordOutcome(task.id, passed: true, self: true);
        }
        final fresh = SpatialTrailProgress.read(widget.state, profile);
        if (allowQueued &&
            outcome == TransitOutcome.passed &&
            _adaptive != null) {
          final adaptive = _adaptive!;
          final next = TrailStepAccess.nextIndex(
            ids,
            fresh.stars,
            wonHere: fresh.stars,
            activeId: fresh.current,
            isEnabled: isEnabled,
            hasUnfinishedAttempt: hasAttempt,
          );
          if (next >= 0) {
            final pick = adaptive.pickNext(stars: fresh.stars, nextIndex: next);
            _opening = false;
            await _open(tasks[pick.index], tasks, allowQueued: true);
          }
          return;
        }
        if (!mounted ||
            widget.state.activeProfile != profile ||
            !scored ||
            replay ||
            allowQueued ||
            outcome != TransitOutcome.passed ||
            !fresh.stars.containsKey(task.id)) {
          break;
        }
        index = TrailStepAccess.nextIndex(
          ids,
          fresh.stars,
          wonHere: fresh.stars,
          activeId: fresh.current,
          isEnabled: isEnabled,
          hasUnfinishedAttempt: hasAttempt,
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      widget.includeTatham ? _hubSetup() : _personalMap();

  Widget _hubSetup() => FutureBuilder(
    future: _entries,
    builder: (context, snapshot) {
      final catalog = snapshot.data;
      if (snapshot.hasError || catalog == null) {
        return Scaffold(
          appBar: AppBar(title: Text(L.t('spatialGroup'))),
          body: Center(
            child: snapshot.hasError
                ? Text(L.t('puzzleErrUnknownMode'))
                : const CircularProgressIndicator(),
          ),
        );
      }
      final schedule = widget.state.activeProfile == _profile
          ? _schedule
          : null;
      final tasks = schedule?.route ?? catalog;
      final saved = SpatialTrailProgress.read(
        widget.state,
        widget.state.activeProfile,
      );
      final next = TrailStepAccess.nextIndex(
        [for (final task in tasks) task.id],
        saved.stars,
        wonHere: saved.stars,
        activeId: saved.current,
        isEnabled: schedule?.isEnabledTask,
        hasUnfinishedAttempt: (id) =>
            SpatialTrailCheckpoint.has(widget.state, widget.state.activeProfile, id),
      );
      return HubTrailSetup(
        title: L.t('spatialGroup'),
        startKey: const Key('rotation-trail-resume'),
        last: tasks.length,
        current: next < 0 ? null : next + 1,
        stars: {
          for (final (index, task) in tasks.indexed)
            index + 1: ?saved.stars[task.id],
        },
        busy: _opening || _editing,
        onTrailSettings: schedule == null || !_settingsCoverageComplete
            ? null
            : _editSchedule,
        skipAction: _adaptive == null || next < 0
            ? null
            : () => _skipCurrent(tasks, next),
        onStart: (number) => _open(tasks[number - 1], tasks),
        previewAt: (number) {
          final step = tasks[number - 1];
          final rotation = step.rotation;
          return TrailStepPreview(
            taskId: step.id,
            route: step.route,
            example: rotation == null || rotation.kind == TaskKind.memory
                ? null
                : RotationSetupPreview(task: rotation.build()),
          );
        },
      );
    },
  );

  Widget _personalMap() => Scaffold(
    appBar: AppBar(title: Text(L.t('mentalRotation'))),
    body: FutureBuilder(
      future: _entries,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text(L.t('puzzleErrUnknownMode')));
        }
        final tasks = snapshot.data;
        if (tasks == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final saved = SpatialTrailProgress.read(
          widget.state,
          widget.state.activeProfile,
        );
        final done = saved.stars;
        final current = saved.current;
        final visible = tasks
            .where((task) => _group == null || task.group == _group)
            .toList();
        final positions = <String, int>{};
        final perKind = <String, int>{};
        final titles = <String, String>{};
        for (final task in tasks) {
          titles[task.group] = task.title;
          positions[task.id] = perKind.update(
            task.group,
            (n) => n + 1,
            ifAbsent: () => 1,
          );
        }
        int displayPosition(_SpatialTask task) => positions[task.id]!;
        final playOrder = visible;
        final next = TrailStepAccess.nextIndex(
          [for (final task in playOrder) task.id],
          done,
          activeId: current,
        );
        final marker = next < 0 ? null : playOrder[next];
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: DropdownButton<String>(
                key: const Key('rotation-trail-mode'),
                isExpanded: true,
                value: _group,
                items: [
                  DropdownMenuItem(child: Text(L.t('levelMap'))),
                  for (final kind in perKind.keys)
                    DropdownMenuItem(
                      value: kind,
                      child: Text('${titles[kind]} · ${perKind[kind]}'),
                    ),
                ],
                onChanged: (group) => setState(() => _group = group),
              ),
            ),
            if (marker != null)
              ListTile(
                key: const Key('rotation-trail-resume'),
                leading: const Icon(Icons.play_arrow),
                title: Text(
                  '${marker.title} · ${L.t('level')} ${displayPosition(marker)}',
                ),
                onTap: () => _open(marker, playOrder),
              ),
            Expanded(
              child: ListView.builder(
                key: ValueKey(_group),
                itemCount: visible.length,
                itemBuilder: (context, index) {
                  final task = visible[index];
                  final cubes = task.cubeCount;
                  return ListTile(
                    key: ValueKey(task.id),
                    title: Text(
                      '${task.title} · ${L.t('level')} ${displayPosition(task)}',
                    ),
                    subtitle: cubes == null
                        ? null
                        : Text(mrFill('levelCubes', {'n': cubes})),
                    selected: current == task.id,
                    trailing: switch (done[task.id]) {
                      final count? => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(
                          count,
                          (_) => const Icon(Icons.star),
                        ),
                      ),
                      null => const Icon(Icons.play_arrow),
                    },
                    onTap: () => _open(task, playOrder),
                  );
                },
              ),
            ),
          ],
        );
      },
    ),
  );
}
