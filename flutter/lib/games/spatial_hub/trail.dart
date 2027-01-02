import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shell/authored_hub_trail.dart';
import '../../shell/l10n.dart';
import '../../shell/level_access.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_transition.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail/hub_playlist.dart';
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
class SpatialRotationTrail extends StatelessWidget {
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

  /// «Тропа пространства» объявляет только свои задания. Порядок, следующий шаг, «Пропустить»,
  /// настройки и сохранение — у общей тропы [AuthoredHubTrail].
  @override
  Widget build(BuildContext context) => !includeTatham
      ? _RotationMap(state: state, initialKind: initialKind)
      : AuthoredHubTrail(
          state: state,
          host: spatialTrailSettingsHost,
          title: L.t('spatialGroup'),
          startKey: const Key('rotation-trail-resume'),
          adaptive: configureHubTrail,
          load: () async {
            final tasks = await _loadSpatialTrail(includeTatham: true);
            await SpatialTrailProgress.adopt(state, [for (final task in tasks) task.id]);
            return tasks.map(_step).toList();
          },
          hasResume: (id) => SpatialTrailCheckpoint.has(state, state.activeProfile, id),
          composition: !configureHubTrail ? null : AuthoredTrailComposition(
            hubRoute: '/games/spatial-hub',
            trailRoute: '/games/spatial-trail',
            additionalCards: spatialDiogenGames,
            modeGroups: spatialModeGroups,
            preferredFirst: '/games/mental-rotation',
            orderByMastery: false,
            playlistStep: (step) => _step(
              _SpatialTask.guest((
                id: step.id,
                level: step.level,
                track: step.route,
                titleKey: step.label,
              ), _playlistAddress(step)),
              game: step.game,
            ),
          ),
        );
}

/// Карточка раздела, которой принадлежит задание.
String _game(_SpatialTask task) {
  final uri = Uri.parse(task.route);
  final mode = uri.queryParameters['mode'];
  return mode != null &&
          const {'/games/puzzles', '/games/spatial-lab'}.contains(uri.path)
      ? '${uri.path}?mode=${Uri.encodeComponent(mode)}'
      : uri.path;
}

AuthoredTrailStep _step(_SpatialTask task, {String? game}) => AuthoredTrailStep(
  task.id, task.title,
  (context, state, host, {skipAction}) => LevelTransition.play(
    context,
    state: state,
    host: host,
    step: LadderTransit(game: _taskAddress(task), gameLevel: task.level, taskId: task.id),
    buildGuest: task.guest == null ? task.build : null,
    skipAction: skipAction,
  ),
  rosterRoute: game ?? _game(task),
  level: task.level,
  preview: TrailStepPreview(
    taskId: task.id,
    route: task.route,
    example: switch (task.rotation) {
      null => null,
      final rotation when rotation.kind == TaskKind.memory => null,
      final rotation => RotationSetupPreview(task: rotation.build()),
    },
  ),
);

String _taskAddress(_SpatialTask task) {
  final route = Uri.parse(task.route);
  return route
      .replace(queryParameters: {...route.queryParameters, 'spatialTask': task.id})
      .toString();
}

/// Карта уровней «Ментальной ротации»: те же задания, но без порядка тропы — открыто любое.
class _RotationMap extends StatefulWidget {
  const _RotationMap({required this.state, this.initialKind});

  final SharedState state;
  final TaskKind? initialKind;

  @override
  State<_RotationMap> createState() => _RotationMapState();
}

class _RotationMapState extends State<_RotationMap> {
  late final _entries = _loadSpatialTrail(includeTatham: false);
  late String? _group = widget.initialKind?.name;
  bool _opening = false;

  Future<void> _open(_SpatialTask task, List<_SpatialTask> tasks) async {
    if (_opening) return;
    final profile = widget.state.activeProfile;
    setState(() => _opening = true);
    try {
      final store = SpatialTrailProgress(
        state: widget.state,
        profile: profile,
        taskIds: [for (final task in tasks) task.id],
        playedLevel: tasks.indexOf(task) + 1,
      );
      final host = LevelLadder(
        gameId: spatialTrailSettingsHost,
        store: store,
        maxLevel: tasks.length + 1,
        lastLevel: tasks.length,
      );
      await store.markCurrent();
      await host.load();
      if (!mounted ||
          widget.state.activeProfile != profile ||
          ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      final outcome = await LevelTransition.play(
        context,
        state: widget.state,
        host: host,
        step: LadderTransit(game: _taskAddress(task), gameLevel: task.level),
        buildGuest: task.build,
      );
      if (outcome == TransitOutcome.passed || outcome == TransitOutcome.passedAndPaused) {
        await store.clearIfAlreadyCompleted();
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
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
