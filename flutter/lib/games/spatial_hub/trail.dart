import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_transition.dart';
import '../../shell/shared_state.dart';
import '../mental_rotation/fixed_task.dart';
import '../mental_rotation/screen.dart';
import '../mental_rotation/task.dart';
import '../mental_rotation/words.dart';
import 'trail_progress.dart';

Future<List<FixedRotationTask>> loadSpatialRotationTrail() async {
  final catalog = await FixedRotationTask.load();
  await loadMentalRotationWords();
  final ids = await rootBundle.loadStructuredBinaryData<List<String>>(
    'assets/levels/spatial-trail.json',
    (bytes) async {
      final rows = jsonDecode(
        utf8.decode(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        ),
      ) as List;
      return [
        for (final row in rows.cast<Map<String, dynamic>>())
          if (row['route'] == '/games/mental-rotation') row['id'] as String,
      ];
    },
  );
  return [
    for (final id in ids)
      catalog[id] ?? (throw FormatException('Unknown spatial task $id')),
  ];
}

/// The native rotation entries share the same task catalogue as the map.
class SpatialRotationTrail extends StatefulWidget {
  const SpatialRotationTrail({
    super.key,
    required this.state,
    this.initialKind,
  });

  final SharedState state;
  final TaskKind? initialKind;

  @override
  State<SpatialRotationTrail> createState() => _SpatialRotationTrailState();
}

class _SpatialRotationTrailState extends State<SpatialRotationTrail> {
  late final _entries = loadSpatialRotationTrail();
  late TaskKind? _kind = widget.initialKind;
  bool _opening = false;

  Future<void> _open(
    FixedRotationTask entry,
    List<FixedRotationTask> visible,
  ) async {
    if (_opening) return;
    _opening = true;
    final profile = widget.state.activeProfile;
    try {
      final store = SpatialTrailProgress(
        state: widget.state,
        profile: profile,
        taskIds: [for (final task in visible) task.id],
        playedLevel: visible.indexOf(entry) + 1,
      );
      final host = LevelLadder(
        gameId: 'spatial_rotation_trail',
        store: store,
        maxLevel: visible.length + 1,
        lastLevel: visible.length,
      );
      await store.markCurrent();
      await host.load();
      if (!mounted || widget.state.activeProfile != profile) return;
      final outcome = await LevelTransition.play(
        context,
        state: widget.state,
        host: host,
        step: LadderTransit(
          game: '/games/mental-rotation',
          gameLevel: entry.level,
        ),
        buildGuest: (state) =>
            MentalRotationScreen(state: state, fixedTask: entry),
      );
      if (outcome == TransitOutcome.passed ||
          outcome == TransitOutcome.passedAndPaused) {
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
            .where((task) => _kind == null || task.kind == _kind)
            .toList();
        final positions = <String, int>{};
        final perKind = <TaskKind, int>{};
        for (final task in tasks) {
          positions[task.id] = perKind.update(
            task.kind,
            (n) => n + 1,
            ifAbsent: () => 1,
          );
        }
        final marker =
            visible.where((task) => task.id == current).firstOrNull ??
            visible.where((task) => !done.containsKey(task.id)).firstOrNull;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: DropdownButton<TaskKind>(
                key: const Key('rotation-trail-mode'),
                isExpanded: true,
                value: _kind,
                items: [
                  DropdownMenuItem(child: Text(L.t('levelMap'))),
                  for (final kind in perKind.keys)
                    DropdownMenuItem(
                      value: kind,
                      child: Text('${kindWord(kind)} · ${perKind[kind]}'),
                    ),
                ],
                onChanged: (kind) => setState(() => _kind = kind),
              ),
            ),
            if (marker != null)
              ListTile(
                key: const Key('rotation-trail-resume'),
                leading: const Icon(Icons.play_arrow),
                title: Text(
                  '${kindWord(marker.kind)} · ${L.t('level')} ${positions[marker.id]}',
                ),
                onTap: () => _open(marker, visible),
              ),
            Expanded(
              child: ListView.builder(
                key: ValueKey(_kind),
                itemCount: visible.length,
                itemBuilder: (context, index) {
                  final task = visible[index];
                  final cubes = task.cubeCount;
                  return ListTile(
                    key: ValueKey(task.id),
                    title: Text(
                      '${kindWord(task.kind)} · ${L.t('level')} ${positions[task.id]}',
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
                    onTap: () => _open(task, visible),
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
