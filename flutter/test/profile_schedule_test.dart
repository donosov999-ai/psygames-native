import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/trail/adaptive_trail_controller.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule.dart';

class _Task {
  const _Task(this.id, this.game);
  final String id;
  final String game;
}

void main() {
  group('TrailProfileSchedule adaptive ordering', () {
    const catalog = [
      _Task('A1', 'A'),
      _Task('A2', 'A'),
      _Task('A3', 'A'),
      _Task('A4', 'A'),
      _Task('B1', 'B'),
      _Task('B2', 'B'),
      _Task('B3', 'B'),
      _Task('C1', 'C'),
      _Task('C2', 'C'),
    ];

    List<_Task> build({
      List<String> prefix = const [],
      int levelsPerGame = 1,
      GameMastery Function(String)? mastery,
      String? locomotive,
      int introLevelsPerGame = 1,
      int locomotiveBatch = 1,
    }) =>
        TrailProfileSchedule.build(
          catalog: catalog,
          idOf: (t) => t.id,
          gameOf: (t) => t.game,
          eligibleGames: const {'A', 'B', 'C'},
          defaultGames: const {'A', 'B', 'C'},
          protectedPrefix: prefix,
          levelsPerGame: levelsPerGame,
          mastery: mastery,
          locomotive: locomotive,
          introLevelsPerGame: introLevelsPerGame,
          locomotiveBatch: locomotiveBatch,
        );

    test('without mastery uses round-robin interleave', () {
      final route = build().map((t) => t.id).toList();
      expect(route, ['A1', 'B1', 'C1', 'A2', 'B2', 'C2', 'A3', 'B3', 'A4']);
    });

    test('locomotive leads and gets larger rest batches', () {
      final route = build(
        mastery: (g) => g == 'C' ? GameMastery.mastered : GameMastery.learning,
        locomotive: 'C',
        levelsPerGame: 1,
        locomotiveBatch: 2,
        introLevelsPerGame: 1,
      ).map((t) => t.id).toList();
      // Intro round: C first, then A/B interleaved one-by-one.
      expect(route.sublist(0, 3), ['C1', 'A1', 'B1']);
      // Rest: locomotive batch 2 (only C2 left), then A/B in batches of 1.
      expect(route.sublist(3), ['C2', 'A2', 'B2', 'A3', 'B3', 'A4']);
    });

    test('soft intro is interleaved before rest blocks', () {
      final route = build(
        mastery: (_) => GameMastery.learning,
        levelsPerGame: 2,
        introLevelsPerGame: 1,
      ).map((t) => t.id).toList();
      // First one of each game, then rest in batches of 2.
      expect(route.sublist(0, 3), ['A1', 'B1', 'C1']);
      expect(route.sublist(3), ['A2', 'A3', 'B2', 'B3', 'C2', 'A4']);
    });

    test('mastery sorts strongest games first', () {
      final route = build(
        mastery: (g) => switch (g) {
          'A' => GameMastery.mastered,
          'B' => GameMastery.confident,
          _ => GameMastery.newGame,
        },
      ).map((t) => t.id).toList();
      // Order of first round follows A, B, C.
      expect(route.sublist(0, 3), ['A1', 'B1', 'C1']);
    });

    test('prefix fill uses regular batch before adaptive tail', () {
      final route = build(
        mastery: (_) => GameMastery.learning,
        prefix: ['A1'],
        levelsPerGame: 2,
        introLevelsPerGame: 1,
      ).map((t) => t.id).toList();
      // A1 reached, fill A to batch size 2.
      expect(route[0], 'A1');
      expect(route[1], 'A2');
      // Tail intros start after reached prefix.
      expect(route.sublist(2, 4), ['B1', 'C1']);
    });
  });
}
