import 'dart:convert';

import '../visual_search/model.dart' as visual;
import '../find_differences/model.dart' as diff;
import '../set_game/model.dart' as set_game;

String visualRules(int level) {
  final p = visual.vsLevelParams(level, 1);
  return [p.count, p.targetCount, p.conjunction, p.decoys].join('|');
}

String differenceRules(int level) {
  final p = diff.levelParams(level);
  return [
    p.diffCount,
    p.objectCount,
    p.roundTimeSec,
    p.rounds,
    p.spriteAlphabet,
    p.subtlety,
  ].join('|');
}

String setRules(int level) {
  final p = set_game.levelParams(level);
  return [p.trials, p.timeLimit].join('|');
}

List<Step> distinct(String route, int last, String Function(int) rules) => [
  for (var level = 1; level <= last; level++)
    if (level == 1 || rules(level) != rules(level - 1))
      Step('$route/level/$level', route, level, rules(level)),
];

final sources = <String, List<Step>>{
  '/games/visual-search': distinct(
    '/games/visual-search',
    visual.vsMaxLevel,
    visualRules,
  ),
  '/games/find-differences': distinct(
    '/games/find-differences',
    diff.findDifferencesLevels,
    differenceRules,
  ),
  '/games/set-game': distinct(
    '/games/set-game',
    set_game.setTimeFloorUntil,
    setRules,
  ),
};

const opening = [
  Step(
    'visual-search/intro-one',
    '/games/visual-search',
    1,
    'find-one-shape',
    rounds: 1,
  ),
  Step(
    'visual-search/intro-three',
    '/games/visual-search',
    1,
    'find-one-shape',
    rounds: 3,
  ),
  Step(
    'find-differences/intro-one',
    '/games/find-differences',
    1,
    'compare-pictures',
    rounds: 1,
  ),
  Step(
    'find-differences/intro-two',
    '/games/find-differences',
    1,
    'compare-pictures',
    rounds: 2,
  ),
  Step('set-game/intro-one', '/games/set-game', 1, 'find-a-set', rounds: 1),
  Step('set-game/intro-two', '/games/set-game', 1, 'find-a-set', rounds: 2),
];

const trailAsset = 'assets/levels/search-trail.json';

List<Map<String, Object?>> decodeTrailRows(String raw) {
  final data = jsonDecode(raw);
  if (data is! Map || data['version'] != 1 || data['steps'] is! List) {
    throw const FormatException('Unknown trail manifest version');
  }
  return (data['steps'] as List).cast<Map<String, Object?>>();
}

List<Step> readTrail(String raw) {
  final rows = decodeTrailRows(raw);
  final canonical = generateTrail(published: rows);
  if (canonical != raw) throw const FormatException('Trail manifest is stale');
  return List.unmodifiable(rows.map(Step.fromJson));
}

class Step {
  const Step(
    this.taskId,
    this.route,
    this.gameLevel,
    this.rules, {
    this.rounds,
  });

  final String taskId, route, rules;
  final int gameLevel;
  final int? rounds;

  factory Step.fromJson(Map<String, Object?> row) => Step(
    row['taskId'] as String,
    row['route'] as String,
    row['gameLevel'] as int,
    row['rules'] as String,
    rounds: row['rounds'] as int?,
  );

  // The task id is the seed; it survives rearrangement and restarts.
  Map<String, Object> toJson() => {
    'taskId': taskId,
    'route': route,
    'gameLevel': gameLevel,
    'rules': rules,
    'seed': taskId,
    'rounds': ?rounds,
  };
}

/// Preserve the published sequence. New stock tasks enter at the end, in
/// alternating routes. A changed route, level or rules needs a new decision.
String generateTrail({
  Map<String, List<Step>>? inventory,
  List<Map<String, Object?>> published = const [],
}) {
  final catalog = inventory ?? sources;
  final byId = <String, Step>{};
  void add(Step step) {
    if (!sources.containsKey(step.route) ||
        step.gameLevel < 1 ||
        step.gameLevel > 999 ||
        step.rules.isEmpty ||
        step.taskId.isEmpty ||
        (step.rounds != null && !opening.contains(step))) {
      throw FormatException('Unsupported task: ${step.taskId}');
    }
    if (byId.containsKey(step.taskId)) {
      throw FormatException('Duplicate task: ${step.taskId}');
    }
    byId[step.taskId] = step;
  }

  opening.forEach(add);
  for (final entry in catalog.entries) {
    if (!sources.containsKey(entry.key) ||
        entry.value.any((s) => s.route != entry.key)) {
      throw FormatException('Unsupported source: ${entry.key}');
    }
    entry.value.forEach(add);
  }
  final used = <String>{};
  final ordered = <Step>[];
  for (final row in published) {
    final id = row['taskId'];
    final step = byId[id];
    if (step == null ||
        jsonEncode(row) != jsonEncode(step.toJson()) ||
        !used.add(step.taskId)) {
      throw StateError('Published task missing, changed, or repeated: $id');
    }
    ordered.add(step);
  }
  if (published.isNotEmpty &&
      (ordered.length < opening.length ||
          !Iterable<int>.generate(opening.length)
              .every((i) => ordered[i] == opening[i]))) {
    throw StateError('The opening is fixed');
  }
  if (ordered.isEmpty) {
    ordered.addAll(opening);
    used.addAll(opening.map((step) => step.taskId));
  }

  final queues = [
    for (final source in catalog.values)
      source.where((s) => !used.contains(s.taskId)).toList(),
  ];
  for (var i = 0; queues.any((queue) => i < queue.length); i++) {
    for (final queue in queues) {
      if (i < queue.length) ordered.add(queue[i]);
    }
  }
  return '${const JsonEncoder.withIndent('  ').convert({
    'version': 1,
    'steps': [for (final step in ordered) step.toJson()],
  })}\n';
}
