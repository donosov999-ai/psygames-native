import 'dart:convert';

import '../counter/model.dart' as counter;
import '../find_differences/model.dart' as differences;
import '../math_slider/model.dart' as slider;
import '../pattern/model.dart' as pattern;
import '../set_game/model.dart' as sets;
import '../visual_search/model.dart' as visual;

/// Identity of a normal ruleset, independent of the position on either map.
typedef StockIdentity = ({
  String gameId,
  String modeId,
  String sourceLevelId,
  String difficultyVersion,
  String variantKey,
});

enum CreditReason { shared, shorterIntroduction, distinctBoardGeometry }

class HubCreditSource {
  const HubCreditSource({
    required this.trailTaskId,
    required this.route,
    required this.gameLevel,
    required this.source,
    required this.seed,
    required this.reason,
    required this.rules,
  });

  final String trailTaskId, route, seed;
  final int gameLevel;
  final StockIdentity source;
  final CreditReason reason;
  final Map<String, Object?> rules;

  StockIdentity? get sharedIdentity =>
      reason == CreditReason.shared ? source : null;

  Map<String, Object?> toJson() => {
    'trailTaskId': trailTaskId,
    'route': route,
    'gameLevel': gameLevel,
    'gameId': source.gameId,
    'modeId': source.modeId,
    'sourceLevelId': reason == CreditReason.shorterIntroduction
        ? null
        : source.sourceLevelId,
    'difficultyVersion': source.difficultyVersion,
    'variantKey': source.variantKey,
    'seed': seed,
    'credit': sharedIdentity == null ? 'trailOnly' : 'shared',
    'reason': reason.name,
    'rules': rules,
  };
}

typedef _Stock = ({
  String key,
  String label,
  String version,
  String gameId,
  Map<String, Object?> rules,
});

_Stock? _stock(String route, int level) {
  if (level < 1) return null;
  switch (route) {
    case '/games/counter':
      if (level > counter.counterMaxLevel) return null;
      final p = counter.counterLevelParams(level);
      final key = counter.counterStepKey(level);
      return (
        key: key,
        label: key,
        version: 'counter-native-ranked-v1',
        gameId: 'counter',
        rules: {
          'side': p.gridSize,
          'roundMs': p.roundLimitMs,
          'rounds': p.rounds,
          'cellMax': p.cellMax,
          'tripleShare': p.tripleShare,
          'passNeed': p.passNeed,
        },
      );
    case '/games/pattern':
      if (level >= pattern.mixFrom) return null;
      final label = pattern.levelLabelKey(level);
      return (
        key: pattern.patternStepKey(level),
        label: label,
        version: 'pattern-native-ranked-v1',
        gameId: 'pattern',
        rules: {
          'class': label,
          'rounds': pattern.trialsPerRound,
          'passRate': pattern.passHitRate,
        },
      );
    case '/games/math-slider':
      if (level > slider.sliderMaxLevel) return null;
      final key = slider.sliderStepKey(level);
      return (
        key: key,
        label: key,
        version: 'math-slider-native-ranked-v1',
        gameId: 'math_slider',
        rules: {
          'band': key,
          'rounds': slider.trialsPerRound,
          'passAccuracy': slider.passAccuracy,
          'bank': slider.generatorVersion,
          'seed': 'math-slider-$level',
          'trainingRounds': 1,
        },
      );
    case '/games/visual-search':
      if (level > visual.vsMaxLevel) return null;
      final first = visual.vsLevelParams(level, 1);
      const rounds = 8; // Default of VisualSearchScreen, audited against #583.
      return (
        key: 'level/$level',
        label: [
          first.count,
          first.targetCount,
          first.conjunction,
          first.decoys,
        ].join('|'),
        version: 'visual-search-native-ranked-v1',
        gameId: 'visual_search',
        rules: {
          'rounds': rounds,
          'errorsAllowed': visual.vsErrorsAllowed,
          'timeLimit': null,
          'counts': [
            for (var i = 1; i <= rounds; i++)
              visual.vsLevelParams(level, i).count,
          ],
          'targets': [
            for (var i = 1; i <= rounds; i++)
              visual.vsLevelParams(level, i).targetCount,
          ],
          'conjunction': first.conjunction,
          'decoys': first.decoys,
        },
      );
    case '/games/find-differences':
      if (level > differences.findDifferencesLevels) return null;
      final p = differences.levelParams(level);
      return (
        key: 'level/$level',
        label: [
          p.diffCount,
          p.objectCount,
          p.roundTimeSec,
          p.rounds,
          p.spriteAlphabet,
          p.subtlety,
        ].join('|'),
        version: 'find-differences-native-ranked-v1',
        gameId: 'find_differences',
        rules: {
          'rounds': p.rounds,
          'roundMs': p.roundTimeSec * 1000,
          'targets': p.diffCount,
          'objects': p.objectCount,
          'alphabet': p.spriteAlphabet,
          'subtlety': p.subtlety,
        },
      );
    case '/games/set-game':
      if (level > sets.setTimeFloorUntil) return null;
      final p = sets.levelParams(level);
      final ms = (p.timeLimit * 1000).round();
      return (
        key: 'deals/${p.trials}/ms/$ms',
        label: [p.trials, p.timeLimit].join('|'),
        version: 'set-native-ranked-v1',
        gameId: 'set_game',
        rules: {
          'rounds': p.trials,
          'roundMs': ms,
          'cards': sets.setBoardSize,
          'errorsAllowed': sets.setErrorsAllowed,
        },
      );
  }
  return null;
}

StockIdentity _identity(_Stock stock) => (
  gameId: stock.gameId,
  modeId: 'ranked',
  sourceLevelId: stock.key,
  difficultyVersion: stock.version,
  variantKey: jsonEncode(stock.rules),
);

const _intro = <String, (String, String, int)>{
  'counter/intro-two': ('/games/counter', 'pair-in-grid', 2),
  'counter/intro-four': ('/games/counter', 'pair-in-grid', 4),
  'pattern/intro-two': ('/games/pattern', 'constant-difference', 2),
  'pattern/intro-four': ('/games/pattern', 'constant-difference', 4),
  'math-slider/intro-one': ('/games/math-slider', 'place-estimate', 1),
  'math-slider/intro-three': ('/games/math-slider', 'place-estimate', 3),
  'visual-search/intro-one': ('/games/visual-search', 'find-one-shape', 1),
  'visual-search/intro-three': ('/games/visual-search', 'find-one-shape', 3),
  'find-differences/intro-one': (
    '/games/find-differences',
    'compare-pictures',
    1,
  ),
  'find-differences/intro-two': (
    '/games/find-differences',
    'compare-pictures',
    2,
  ),
  'set-game/intro-one': ('/games/set-game', 'find-a-set', 1),
  'set-game/intro-two': ('/games/set-game', 'find-a-set', 2),
};

/// Validate one published row against its model and actual #583 launch.
/// This adapter does not generate, reorder, or filter the map.
HubCreditSource resolveHubCredit(Map<String, Object?> row) {
  final id = row['taskId'], route = row['route'], level = row['gameLevel'];
  if (id is! String ||
      route is! String ||
      level is! int ||
      row['seed'] != id ||
      row.keys.any(
        (key) => !const {
          'taskId',
          'route',
          'gameLevel',
          'seed',
          'rules',
          'rounds',
        }.contains(key),
      )) {
    throw FormatException('Unrecognized trail row: $id');
  }
  final stock = _stock(route, level);
  if (stock == null) throw FormatException('No stock source: $id');
  final intro = _intro[id];
  final rules = {...stock.rules};
  if (intro != null) {
    if (level != 1 || intro != (route, row['rules'], row['rounds'])) {
      throw FormatException('Changed introduction: $id');
    }
    final rounds = intro.$3;
    rules['rounds'] = rounds;
    if (route == '/games/counter') {
      rules['passNeed'] = (rounds * counter.counterPassAccuracy).ceil();
    } else if (route == '/games/visual-search') {
      rules['counts'] = (rules['counts'] as List<int>).take(rounds).toList();
      rules['targets'] = (rules['targets'] as List<int>).take(rounds).toList();
    }
  } else {
    final expectedId = switch (route) {
      '/games/counter' => 'counter/${stock.key}',
      '/games/pattern' => 'pattern/${stock.key}',
      '/games/math-slider' => 'math-slider/${stock.key}',
      _ => '$route/level/$level',
    };
    if (id != expectedId ||
        row['rules'] != stock.label ||
        row.containsKey('rounds')) {
      throw FormatException('Changed stock task: $id');
    }
  }
  final geometry = switch (route) {
    '/games/visual-search' => 'logical-square-320',
    '/games/find-differences' => 'logical-scene-320x240',
    _ => null,
  };
  if (geometry != null) rules['authoredGeometry'] = geometry;
  final reason = intro != null
      ? CreditReason.shorterIntroduction
      : geometry != null
      ? CreditReason.distinctBoardGeometry
      : CreditReason.shared;
  return HubCreditSource(
    trailTaskId: id,
    route: route,
    gameLevel: level,
    source: _identity(stock),
    // The authored row's seed is metadata for MathSlider; its real bank is the stock seed.
    seed: (rules['seed'] as String?) ?? id,
    reason: reason,
    rules: Map.unmodifiable(rules),
  );
}

/// Describe a normal launch for a typed, verified victory. Unknown query
/// parameters are rejected: e.g. slider/visual trials=1 and untimed differences
/// can otherwise award the same old stars key for a different ruleset.
StockIdentity? stockIdentityForNormalLaunch(
  String route,
  int playedLevel,
  Map<String, String> launch,
) {
  const neutral = {'hubLevelSetup', 'hubModePicked', 'menuReplayLevel'};
  if (launch.keys.any((key) => !neutral.contains(key))) return null;
  return switch (_stock(route, playedLevel)) {
    final stock? => _identity(stock),
    _ => null,
  };
}

/// The shared core supplies stars from a confirmed win, its profile, and the
/// observed identity. Return only this exact source; no progress is written.
StockIdentity? exactCreditTarget(HubCreditSource row, StockIdentity observed) =>
    row.sharedIdentity == observed ? observed : null;

/// One storage mutation for the shell's serialized ApplySourceCredit callback.
/// Incoming stars are from the authoritative guest win, not the host default.
/// The core persists this whole star map and handles movement past future gaps.
Map<int, int> mergeExactSourceStars({
  required HubCreditSource row,
  required StockIdentity observed,
  required int earned,
  required Map<int, int> existing,
}) {
  if (exactCreditTarget(row, observed) == null || earned < 1 || earned > 3) {
    throw ArgumentError('Unconfirmed source credit');
  }
  if (earned <= (existing[row.gameLevel] ?? 0)) return existing;
  return {...existing, row.gameLevel: earned};
}
