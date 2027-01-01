import 'dart:convert';

import '../../shell/trail/default_settings.dart';
import '../../shell/trail/generator.dart';
import '../../shell/trail/profile_schedule.dart';
import '../../shell/trail/profile_schedule_store.dart';

/// Positions 1–90 are the fixed tutorial and progression. Later positions can
/// be reordered without changing the source board or guest level identifiers.
class SudokuTrailPlan {
  SudokuTrailPlan._(
    Map<String, int> accountedThrough,
    List<SudokuTrailStep> steps,
  ) : accountedThrough = Map.unmodifiable(accountedThrough),
      steps = List.unmodifiable(steps);

  static const sudoku = '/games/sudoku';
  static const standaloneClassic = '/games/sudoku-classic';
  static const asset = 'assets/levels/sudoku-trail.json';
  static const fixedThrough = 90;

  /// Last authored level already considered for each source, including those
  /// intentionally left in a standalone game when the trail was first created.
  final Map<String, int> accountedThrough;
  final List<SudokuTrailStep> steps;

  /// Keep the profile's completed and current positions from the last map it
  /// played (or the legacy map for the first upgrade). Only future steps may
  /// move. Reaching the slot after the prior finale means that map is complete.
  ///
  /// [completed] — позиции, которые человек действительно взял. Личная очередь после
  /// «Пропустить» уводит далеко вперёд (жалоба 26.12.2026: победа на 542-й ступени), и всё до
  /// неё считалось пройденным: игра, выключенная шестерёнкой, оставалась в тропе навсегда.
  /// Поэтому не взятые ступени выключенных ИГРОКОМ игр уступают место включённым; взятые
  /// остаются на своих номерах — по номеру хранятся звёзды.
  List<SudokuTrailStep> orderForProfile({
    required List<SudokuTrailStep> previousOrder,
    required int reached,
    Set<int>? completed,
    TrailProfileScheduleState? settings,
    TrailDefaultSettings initial = const TrailDefaultSettings(),
    String Function(String route)? groupOf,
  }) {
    if (previousOrder.length < fixedThrough ||
        reached < 1 ||
        reached > previousOrder.length + 1) {
      throw const FormatException('Invalid previous Sudoku trail progress');
    }
    for (var i = 0; i < fixedThrough; i++) {
      if (previousOrder[i].identity != steps[i].identity) {
        throw const FormatException(
          'Previous Sudoku trail prefix does not match',
        );
      }
    }
    final preserve = reached.clamp(fixedThrough, previousOrder.length);
    final pinned = previousOrder.take(preserve).toList();
    final used = pinned.map((step) => step.identity).toSet();
    if (used.length != pinned.length) {
      throw const FormatException('Duplicate previous Sudoku trail identity');
    }
    final catalog = [
      ...pinned,
      for (final step in steps)
        if (used.add(step.identity)) step,
    ];
    String gameOf(SudokuTrailStep step) {
      final route = step.route == sudoku ? standaloneClassic : step.route;
      return groupOf?.call(route) ?? route;
    }
    final off = settings?.offModes ?? const <String>{};
    bool isOff(SudokuTrailStep step) =>
        off.contains(step.route == sudoku ? standaloneClassic : step.route);
    final games = catalog.map(gameOf).toSet();
    final defaults = initial.enabledGames ?? games;
    final order = TrailProfileSchedule.build(
      catalog: catalog,
      idOf: (step) => step.taskId,
      gameOf: gameOf,
      eligibleGames: games,
      defaultGames: defaults,
      selectedGames: settings?.selectedGames,
      isOff: isOff,
      protectedPrefix: pinned.map((step) => step.taskId).toList(),
      levelsPerGame: settings?.levelsPerGame,
      defaultLevelsPerGame: null,
    );
    // Сам игрок ничего не выбирал — прежнее правило: текущая ступень доигрывается.
    final own = settings?.selectedGames?.intersection(games) ?? const <String>{};
    bool drop(int index, SudokuTrailStep step) =>
        completed != null &&
        own.isNotEmpty &&
        index >= fixedThrough &&
        index < preserve &&
        !completed.contains(index + 1) &&
        step.route != sudoku &&
        (!own.contains(gameOf(step)) || isOff(step));
    final dropped = {
      for (final (index, step) in order.indexed)
        if (drop(index, step)) index,
    };
    final placed = [...order];
    if (dropped.isNotEmpty) {
      // Включённые идут подряд в прежнем порядке: освободившиеся места, затем хвост.
      final free = [
        for (final (index, step) in order.indexed)
          if (index >= fixedThrough && !(completed!.contains(index + 1)) && !dropped.contains(index)) step,
      ];
      final slots = [
        for (var index = fixedThrough; index < order.length; index++)
          if (!completed!.contains(index + 1)) index,
      ];
      for (final (i, index) in slots.indexed) {
        if (i < free.length) placed[index] = free[i];
      }
      // Включённых меньше, чем мест до самой дальней взятой ступени: дыр в номерах быть не
      // может, поэтому в самом конце остаются прежние ступени — личная очередь их не предложит.
      final spare = [for (final index in dropped) order[index]];
      final empty = slots.skip(free.length).toList();
      final farthest = completed!.isEmpty ? 0 : completed.reduce((a, b) => a > b ? a : b);
      for (final (i, index) in empty.indexed) {
        placed[index] = spare[i];
      }
      placed.length = [
        farthest,
        if (free.isNotEmpty) slots[free.length - 1] + 1,
        fixedThrough,
      ].reduce((a, b) => a > b ? a : b);
    }
    // Босс-приглашение в выключенную игру — та же игра в тропе с чёрного хода.
    // Ступень остаётся боссом, но бой идёт на своём поле.
    final chosen = settings?.selectedGames?.intersection(games) ?? const {};
    final enabled = chosen.isEmpty ? defaults : chosen;
    return List.unmodifiable([
      for (final (index, step) in placed.indexed)
        index < preserve ? step : step._withBossFrom(initial, enabled, off),
    ]);
  }

  /// Add missing sibling routes at the end without shifting a shipped step.
  /// The native adapters own their board and attempt; composition owns order.
  SudokuTrailPlan withAdditionalSources(Map<String, int> routes) {
    final sources = [
      for (final entry in routes.entries)
        [
          for (var n = (accountedThrough[entry.key] ?? 0) + 1; n <= entry.value; n++)
            SudokuTrailStep(entry.key, n),
        ],
    ];
    for (final entry in routes.entries) {
      if (entry.key == sudoku || !entry.key.startsWith('/games/') ||
          entry.value < 1 || entry.value < (accountedThrough[entry.key] ?? 0)) {
        throw FormatException('Invalid complementary Sudoku source: ${entry.key}');
      }
    }
    if (sources.every((source) => source.isEmpty)) return this;
    final added = TrailGenerator<SudokuTrailStep>(
      idOf: (step) => step.taskId,
      identityOf: (step) => step.toJson(),
      blockSize: 1,
      allocation: TrailAllocation.roundRobin,
    ).generate(sources.where((source) => source.isNotEmpty).toList());
    return SudokuTrailPlan._({...accountedThrough, ...routes}, [...steps, ...added]);
  }

  /// Шаги, которых в тропе не хватает по плейлисту хаба, — в конец, по кругу между играми.
  SudokuTrailPlan withPlaylist(List<SudokuTrailStep> missing) {
    if (missing.isEmpty) return this;
    final byGame = <String, List<SudokuTrailStep>>{};
    final through = {...accountedThrough};
    for (final step in missing) {
      (byGame[step.route] ??= []).add(step);
      if (step.level > (through[step.route] ?? 0)) {
        through[step.route] = step.level;
      }
    }
    final added = TrailGenerator<SudokuTrailStep>(
      idOf: (step) => step.taskId,
      identityOf: (step) => step.toJson(),
      blockSize: 1,
      allocation: TrailAllocation.roundRobin,
    ).generate(byGame.values.toList());
    return SudokuTrailPlan._(through, [...steps, ...added]);
  }

  factory SudokuTrailPlan.decode(String contents) {
    final json = jsonDecode(contents) as Map<String, dynamic>;
    if (json['version'] != 1) {
      throw const FormatException('Unknown Sudoku trail version');
    }
    final accounted = (json['accountsThrough'] as Map).cast<String, int>();
    final steps = [
      for (final row in json['steps'] as List)
        SudokuTrailStep.fromJson((row as Map).cast<String, Object?>()),
    ];
    final keys = <(String, SudokuTrailTrack, int)>{};
    if (steps.length < fixedThrough) {
      throw const FormatException('The first 90 Sudoku positions are required');
    }
    var ownBoards = 0;
    for (final (index, step) in steps.indexed) {
      final end = accounted[step.route];
      if (end == null ||
          step.level < 1 ||
          (step.track == SudokuTrailTrack.regular && step.level > end) ||
          !keys.add(step.identity)) {
        throw FormatException(
          'Invalid or duplicate trail step: ${step.toJson()}',
        );
      }
      if (index < fixedThrough &&
          (step.route != sudoku || step.level != index + 1)) {
        throw const FormatException(
          'Positions 1–90 must keep their original Sudoku boards',
        );
      }
      if (step.route == sudoku) ownBoards++;
    }
    if (ownBoards != accounted[sudoku] || accounted.values.any((n) => n < 1)) {
      throw const FormatException('Invalid Sudoku trail inventory');
    }
    return SudokuTrailPlan._(accounted, steps);
  }

  /// The order of sources defines a round. An exhausted source is skipped.
  /// Updating twice with the same inventory does not add any more positions.
  SudokuTrailPlan extend(Map<String, int> available) {
    final missing = [
      for (final entry in accountedThrough.entries)
        if ((available[entry.key] ?? 0) < entry.value)
          '${entry.key}: ${available[entry.key] ?? 0}/${entry.value}',
    ];
    if (missing.isNotEmpty) {
      throw StateError(
        'Sudoku trail would lose source levels: ${missing.join(', ')}',
      );
    }

    final next = {
      for (final route in accountedThrough.keys) route: available[route]!,
    };
    final newLevelsBySource = [
      for (final entry in accountedThrough.entries)
        [
          for (var level = entry.value + 1; level <= next[entry.key]!; level++)
            SudokuTrailStep(entry.key, level),
        ],
    ];
    final generator = TrailGenerator<SudokuTrailStep>(
      idOf: (step) => jsonEncode([step.route, step.track.name, step.level]),
      identityOf: (step) => step.toJson(),
      blockSize: 1,
      allocation: TrailAllocation.roundRobin,
    );
    final added = generator.generate(newLevelsBySource);
    return added.isEmpty
        ? this
        : SudokuTrailPlan._(next, _weaveIntoTail(added));
  }

  List<SudokuTrailStep> _weaveIntoTail(List<SudokuTrailStep> added) {
    const blockSize = 4;
    final route = steps.last.route;
    var start = steps.length;
    while (start > fixedThrough &&
        steps[start - 1].route == route &&
        steps[start - 1].track == SudokuTrailTrack.regular) {
      start--;
    }
    final others = added.where((step) => step.route != route).toList();
    if (steps.length - start <= blockSize || others.isEmpty) {
      return [...steps, ...added];
    }
    final tail = [
      ...steps.skip(start),
      ...added.where((step) => step.route == route),
    ];
    return [
      ...steps.take(start),
      ...TrailGenerator.interleave([tail, others], [blockSize, 1]),
    ];
  }

  String encode() {
    final header = const JsonEncoder.withIndent('  ')
        .convert({'version': 1, 'accountsThrough': accountedThrough});
    // One line per position keeps adjacent additions easy to review.
    final rows = steps
        .map((step) => '    ${jsonEncode(step.toJson())}')
        .join(',\n');
    return '${header.substring(0, header.length - 2)},\n  "steps": [\n$rows\n  ]\n}\n';
  }
}

enum SudokuTrailTrack { regular, intro, counting }

class SudokuTrailStep {
  const SudokuTrailStep(
    this.route,
    this.level, [
    this.track = SudokuTrailTrack.regular,
    this.boss = const {},
  ]);

  final String route;
  final int level;
  final SudokuTrailTrack track;
  final Map<String, Object> boss;

  SudokuTrailStep _withBossFrom(
    TrailDefaultSettings initial,
    Set<String> enabled,
    Set<String> off,
  ) {
    final game = boss['bossGame'];
    if (game is! String ||
        (initial.allows(game, enabled) && !off.contains(game))) {
      return this;
    }
    return SudokuTrailStep(route, level, track, {
      if (boss['boss'] case final Object value) 'boss': value,
    });
  }

  (String, SudokuTrailTrack, int) get identity => (route, track, level);
  String get taskId => jsonEncode([route, track.name, level]);

  factory SudokuTrailStep.fromJson(Map<String, Object?> row) {
    final boss = Map<String, Object>.unmodifiable({
      for (final key in const [
        'boss',
        'bossGame',
        'bossLevel',
        'bossBlocks',
        'bossWhy',
      ])
        if (row[key] case final Object value) key: value,
    });
    switch (row) {
      case {'kind': 'board', 'sourceLevel': final int level}:
        return SudokuTrailStep(
          SudokuTrailPlan.sudoku,
          level,
          SudokuTrailTrack.regular,
          boss,
        );
      case {
            'kind': 'game',
            'game': final String route,
            'gameLevel': final int level,
          }
          when route.startsWith('/games/') && route != SudokuTrailPlan.sudoku:
        final track = SudokuTrailTrack.values.byName(
          row['track'] as String? ?? 'regular',
        );
        return SudokuTrailStep(route, level, track, boss);
      default:
        throw FormatException('Unknown Sudoku trail step: $row');
    }
  }

  Map<String, Object> toJson() => route == SudokuTrailPlan.sudoku
      ? {'kind': 'board', 'sourceLevel': level, ...boss}
      : {
          'kind': 'game',
          'game': route,
          'gameLevel': level,
          if (track != SudokuTrailTrack.regular) 'track': track.name,
          ...boss,
        };
}
