import 'dart:convert';

import 'package:flutter/services.dart';

import 'geometry.dart';
import 'net.dart';
import 'prism_net.dart';
import 'rng.dart';
import 'rotation.dart';
import 'levels.dart';
import 'session.dart';
import 'task.dart';

class FixedRotationTask {
  const FixedRotationTask({
    required this.id,
    required this.kind,
    required this.level,
    required this.seed,
    this.rules,
  });

  final String id;
  final TaskKind kind;
  final int level;
  final String seed;

  final String? rules;

  MentalRotationTask build() {
    final rng = createRng(seed);
    return switch (rules) {
      'three-cube-start' => _threeCubeStart(rng),
      'cube-swap' => buildNetTask(4, rng, swapsOnly: true),
      final value? when value.startsWith('prism-') => buildPrismNetTask(
        int.parse(value.split('-')[1]),
        int.parse(value.split('-')[2]),
        rng,
      ),
      null => buildTask(kind, level, rng),
      _ => throw FormatException('Unknown rotation rules for $id'),
    };
  }

  int? get cubeCount => kind == TaskKind.rotation
      ? (rules == 'three-cube-start' ? 3 : rotationLevelSpec(level).cubes)
      : null;

  // A three-cube shape has only one non-equivalent alternative. A two-choice
  // question keeps both drawings distinct and all three cubes visible.
  RotationTask _threeCubeStart(Rng rng) {
    final base = <Cube>[
      [0, 0, 0],
      [1, 0, 0],
      [0, 1, 0],
    ];
    const axis = Axis.z;
    final options = shuffle(rng, [
      RotationOption(
        shape: normalizeShape(rotateShape(base, axis)),
        isMatch: true,
        flaw: Flaw.none,
      ),
      const RotationOption(
        shape: [
          [0, 0, 0],
          [1, 0, 0],
          [2, 0, 0],
        ],
        isMatch: false,
        flaw: Flaw.other,
      ),
    ]);
    return RotationTask(
      base: base,
      options: options,
      correctIdx: options.indexWhere((option) => option.isMatch),
      steps: const [RotationStep(axis)],
      angleSum: 90,
    );
  }

  static Future<Map<String, FixedRotationTask>> load() async {
    final rows = jsonDecode(
      await rootBundle.loadString('assets/levels/spatial-rotation-tasks.json'),
    ) as List;
    final tasks = <String, FixedRotationTask>{};
    for (final row in rows.cast<Map<String, dynamic>>()) {
      final id = 'mental-rotation/${row['id']}';
      if (tasks.containsKey(id)) throw FormatException('Duplicate task $id');
      final kind = TaskKind.values.byName(row['kind'] as String);
      final level = row['level'] as int;
      if (practiceLevel(kind, level) != level) {
        throw FormatException('Invalid rotation level for $id');
      }
      tasks[id] = FixedRotationTask(
        id: id,
        kind: kind,
        level: level,
        seed: row['seed'] as String,
        rules: row['rules'] as String?,
      );
    }
    return tasks;
  }
}
