import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule.dart';

void main() {
  const catalog = ['A1', 'A2', 'B1', 'B2', 'A3', 'B3', 'C1', 'C2', 'R1'];
  List<String> schedule({
    List<String>? games,
    List<String> prefix = const [],
    int? batch,
    int? defaultBatch = 1,
    List<String> tasks = catalog,
  }) => TrailProfileSchedule.build(
    catalog: tasks,
    idOf: (id) => id,
    gameOf: (id) => id[0],
    eligibleGames: const ['A', 'B', 'C'],
    defaultGames: const ['A', 'B', 'C'],
    selectedGames: games,
    protectedPrefix: prefix,
    levelsPerGame: batch,
    defaultLevelsPerGame: defaultBatch,
  );

  test('default rotates every step and never admits a runner', () {
    expect(schedule(), ['A1', 'B1', 'C1', 'A2', 'B2', 'C2', 'A3', 'B3']);
    expect(schedule(games: ['R']), schedule());
    expect(schedule(games: ['R', 'B']), ['B1', 'B2', 'B3']);
  });

  test('custom cadence starts at the reached task and fills its group', () {
    expect(schedule(batch: 2, prefix: ['A1']), [
      'A1',
      'A2',
      'B1',
      'B2',
      'C1',
      'C2',
      'A3',
      'B3',
    ]);
    expect(schedule(prefix: ['A1', 'A2']), [
      'A1',
      'A2',
      'B1',
      'C1',
      'A3',
      'B2',
      'C2',
      'B3',
    ]);
  });

  test('disabling a game only removes its unreached tasks', () {
    const reached = ['A1', 'B1', 'C1'];
    expect(schedule(games: ['A', 'B'], prefix: reached), [
      'A1',
      'B1',
      'C1',
      'A2',
      'B2',
      'A3',
      'B3',
    ]);
    expect(schedule(prefix: reached), [
      'A1',
      'B1',
      'C1',
      'A2',
      'B2',
      'C2',
      'A3',
      'B3',
    ]);
  });

  test('Sudoku can retain authored ordering as the default', () {
    expect(schedule(defaultBatch: null), catalog.take(8).toList());
    expect(
      schedule(defaultBatch: null, batch: 1, prefix: catalog.take(4).toList()),
      ['A1', 'A2', 'B1', 'B2', 'C1', 'A3', 'B3', 'C2'],
    );
  });

  test('a new task never duplicates or moves a reached task', () {
    final result = schedule(
      prefix: ['A1', 'B1', 'C1'],
      tasks: [...catalog, 'C3'],
    );
    expect(result.take(3), ['A1', 'B1', 'C1']);
    expect(result, unorderedEquals([...catalog.take(8), 'C3']));
    expect(
      result,
      schedule(prefix: result.take(3).toList(), tasks: [...catalog, 'C3']),
    );
  });

  test(
    'a missing reached ID, duplicate catalog ID or invalid batch is rejected',
    () {
      expect(() => schedule(prefix: ['A0']), throwsStateError);
      expect(() => schedule(prefix: ['A1', 'A1']), throwsStateError);
      expect(() => schedule(tasks: [...catalog, 'A1']), throwsStateError);
      expect(() => schedule(batch: 0), throwsArgumentError);
    },
  );
}
