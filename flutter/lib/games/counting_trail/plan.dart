import 'dart:convert';

import '../../shell/trail/generator.dart';
import '../counter/model.dart' as counter;
import '../math_slider/model.dart' as slider;
import '../pattern/model.dart' as pattern;

final sources = <String, List<Step>>{
  '/games/counter': [
    for (final (i, key) in counter.counterStepKeys.indexed)
      Step('counter/$key', '/games/counter', i + 1, key),
  ],
  '/games/pattern': [
    for (var level = 1; level < pattern.mixFrom; level++)
      if (level == 1 ||
          pattern.levelLabelKey(level) != pattern.levelLabelKey(level - 1))
        Step(
          'pattern/${pattern.patternStepKey(level)}',
          '/games/pattern',
          level,
          pattern.levelLabelKey(level),
        ),
  ],
  '/games/math-slider': [
    for (final (i, key) in slider.sliderStepKeys.indexed)
      Step('math-slider/$key', '/games/math-slider', i + 1, key),
  ],
};

const opening = [
  Step('counter/intro-two', '/games/counter', 1, 'pair-in-grid', rounds: 2),
  Step('counter/intro-four', '/games/counter', 1, 'pair-in-grid', rounds: 4),
  Step(
    'pattern/intro-two',
    '/games/pattern',
    1,
    'constant-difference',
    rounds: 2,
  ),
  Step(
    'pattern/intro-four',
    '/games/pattern',
    1,
    'constant-difference',
    rounds: 4,
  ),
  Step(
    'math-slider/intro-one',
    '/games/math-slider',
    1,
    'place-estimate',
    rounds: 1,
  ),
  Step(
    'math-slider/intro-three',
    '/games/math-slider',
    1,
    'place-estimate',
    rounds: 3,
  ),
];

const trailAsset = 'assets/levels/counting-trail.json';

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
  void validate(Step step) {
    if (!sources.containsKey(step.route) ||
        step.gameLevel < 1 ||
        step.gameLevel > 999 ||
        step.rules.isEmpty ||
        step.taskId.isEmpty ||
        (step.rounds != null && !opening.contains(step))) {
      throw FormatException('Unsupported task: ${step.taskId}');
    }
  }

  opening.forEach(validate);
  for (final entry in catalog.entries) {
    if (!sources.containsKey(entry.key) ||
        entry.value.any((s) => s.route != entry.key)) {
      throw FormatException('Unsupported source: ${entry.key}');
    }
    entry.value.forEach(validate);
  }
  if (published.isNotEmpty && published.length < opening.length) {
    throw StateError('The opening is fixed');
  }
  final ordered = generateRoundRobinTrailRows(
    sources: [
      for (final list in catalog.values)
        [for (final step in list) step.toJson()],
    ],
    published: published,
    opening: [for (final step in opening) step.toJson()],
    idField: 'taskId',
  );
  return '${const JsonEncoder.withIndent('  ').convert({'version': 1, 'steps': ordered})}\n';
}
