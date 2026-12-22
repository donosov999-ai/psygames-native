import 'dart:convert';

import '../../shell/trail/generator.dart';
import '../../shell/trail/playlists.dart';
import '../visual_search/model.dart' as visual;
import '../find_differences/model.dart' as diff;
import '../hidden_character/model.dart' as hidden;
import '../kids_find/model.dart' as kids;
import '../mahjong/model.dart' as mahjong;
import '../monster_traits/model.dart' as monsters;
import '../object_tracker/model.dart' as tracker;
import '../proofreading/level_rules.dart' as proof;
import '../schulte/trail_table.dart';
import '../sdmt/model.dart' as sdmt;
import '../set_game/model.dart' as set_game;
import '../submarines/model.dart' as sea;
import 'tatham_tasks.dart';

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
  SchulteTrailTable.route: [
    for (final table in SchulteTrailTable.all)
      Step(table.id, SchulteTrailTable.route, table.level, table.rules),
  ],
  '/games/submarines': distinct(
    '/games/submarines',
    19, // the standard model's budget floor
    (level) => 'sea-v1|${sea.subLevelFor(level).signature}',
  ),
  '/games/monster-traits': distinct(
    '/games/monster-traits',
    37, // include both forms at the timing floor
    (level) => 'traits-v1|${monsters.traitLevelFor(level).signature}',
  ),
  '/games/monster-traits?mode=missing': distinct(
    '/games/monster-traits?mode=missing',
    19, // the last new rule (two missing monsters)
    (level) => 'missing-v1|${monsters.missingLevelFor(level).signature}',
  ),
  '/games/hidden-character': distinct(
    '/games/hidden-character',
    hidden.hiddenStepCount,
    (level) {
      final row = hidden.hiddenStep(level);
      return [
        'hidden-v1',
        row.suspects,
        row.features,
        row.minTraps,
        row.maxTraps,
        row.or,
      ].join('|');
    },
  ),
  '/games/kids-find': distinct(
    '/games/kids-find',
    35, // cover the complete six-step axis cycle at the timing floor
    (level) => 'odd-one-v1|${kids.findLevelFor(level).signature}',
  ),
  '/games/sdmt': distinct(
    '/games/sdmt',
    15, // the ordinary five-to-nine symbol ladder, before open rate practice
    (level) {
      final p = sdmt.levelParams(level);
      return 'sdmt-v1|${p.durationSec}|${p.symbolCount}|${p.targetHits}';
    },
  ),
  for (final entry in searchTathamByRoute.entries)
    entry.key: [
      for (final table in entry.value)
        Step(table.id, entry.key, table.level, searchTathamRules(table)),
    ],
  '/games/mahjong': distinct(
    '/games/mahjong',
    mahjong.mahjongLevels,
    (level) => 'mahjong-v1|${mahjong.mahjongLevel(level).signature}',
  ),
  '/games/proofreading': distinct('/games/proofreading', proof.proofMaxLevel, (
    level,
  ) {
    final p = proof.ProofLevel.of(level);
    return 'proof-latin-v1|${p.rows}|${p.cols}|${p.timeLimitSec}|${p.minFoundPct}';
  }),
  '/games/object-tracker': distinct(
    '/games/object-tracker',
    tracker.trackerLevels,
    (level) {
      final round = tracker.generateObjectTrackerRound('search-rules', level);
      return [
        'tracker-v${tracker.trackerGeneratorVersion}',
        round.objectCount,
        round.targetCount,
        round.speed,
        round.durationMs,
        round.closeApproachTier,
      ].join('|');
    },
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
  if (rows.length < opening.length) {
    throw const FormatException('Missing Search opening');
  }
  final ids = <String>{};
  final steps = <Step>[];
  for (final (index, row) in rows.indexed) {
    final id = row['taskId'];
    final route = row['route'];
    final level = row['gameLevel'];
    final rules = row['rules'];
    if (id is! String ||
        id.isEmpty ||
        !ids.add(id) ||
        row['seed'] != id ||
        route is! String ||
        !route.startsWith('/games/') ||
        level is! int ||
        level < 1 ||
        level > 999 ||
        rules is! String ||
        rules.isEmpty) {
      throw const FormatException('Invalid Search task');
    }
    if (index < opening.length) {
      final expected = opening[index].toJson();
      if (row.length != expected.length ||
          !expected.entries.every((field) => row[field.key] == field.value)) {
        throw const FormatException('The Search opening is fixed');
      }
    } else if (row.containsKey('rounds')) {
      throw const FormatException('Unexpected Search intro task');
    }
    steps.add(Step.fromJson(row));
  }
  // The build check compares against the game sources. The runtime reads the
  // bundled map as-is and never invokes the playlist collector or assembler.
  return List.unmodifiable(steps);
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

/// First stage: validate and collect the per-game Search playlists.
TrailPlaylists collectSearchPlaylists({Map<String, List<Step>>? inventory}) {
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
  return TrailPlaylists(
    idField: 'taskId',
    sources: {
      for (final entry in catalog.entries)
        entry.key: [for (final step in entry.value) step.toJson()],
    },
    opening: [for (final step in opening) step.toJson()],
  );
}

/// Second stage: assemble the published map from a ready playlist artifact.
/// This does not read the individual game sources.
String assembleSearchTrail(
  TrailPlaylists playlists, {
  List<Map<String, Object?>> published = const [],
}) {
  if (playlists.idField != 'taskId' || playlists.opening.isEmpty) {
    throw const FormatException('Not a Search playlist bundle');
  }
  if (published.isNotEmpty && published.length < playlists.opening.length) {
    throw StateError('The opening is fixed');
  }
  final ordered = generateRoundRobinTrailRows(
    sources: playlists.sources.values.toList(),
    published: published,
    opening: playlists.opening,
    idField: playlists.idField,
  );
  return '${const JsonEncoder.withIndent('  ').convert({'version': 1, 'steps': ordered})}\n';
}

/// Compatibility entry point for callers that still run both local stages.
String generateTrail({
  Map<String, List<Step>>? inventory,
  List<Map<String, Object?>> published = const [],
}) => assembleSearchTrail(
  collectSearchPlaylists(inventory: inventory),
  published: published,
);
