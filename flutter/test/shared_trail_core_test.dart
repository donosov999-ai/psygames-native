import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/generator.dart';
import 'package:psygames_flutter/shell/trail/progress.dart';

void main() {
  test(
    'published map survives an append and rejects replacement or deletion',
    () {
      final generator = TrailGenerator<(String, int)>(
        idOf: (task) => task.$1,
        identityOf: (task) => task.$2,
        blockSize: 1,
      );
      final original = generator.generate([
        [('a', 1), ('b', 2)],
        [('c', 3)],
      ]);
      final expanded = [
        [('a', 1), ('b', 2)],
        [('c', 3), ('d', 4)],
      ];
      expect(generator.generate(expanded, published: original), [
        ...original,
        ('d', 4),
      ]);
      expect(
        generator.generate(expanded, published: original),
        generator.generate(expanded, published: original),
      );
      for (final invalid in [
        [
          [('a', 9), ('b', 2)],
          [('c', 3)],
        ],
        [
          [('a', 1)],
          [('c', 3)],
        ],
        [
          [('a', 1), ('b', 2)],
          [('b', 2), ('c', 3)],
        ],
      ]) {
        expect(
          () => generator.generate(invalid, published: original),
          throwsStateError,
        );
      }
    },
  );

  const source = (
    gameId: 'sudoku',
    modeId: 'junior',
    sourceLevelId: 'board-12',
    difficultyVersion: 'bank-v1',
    variantKey: '4x4',
  );
  const task = (id: 'sudoku-12', source: source);

  test(
    'projection preserves unfinished task and skips credited tasks in order',
    () {
      final tasks = <TrailTask>[(id: 'first', source: null), task];
      const stars = {'sudoku-12': 3};
      expect(TrailProjection(tasks: tasks, stars: stars).nextIndex, 0);
      expect(
        TrailProjection(
          tasks: tasks,
          stars: stars,
          activeTaskId: task.id,
        ).nextTask,
        task,
      );
      expect(
        TrailProjection(tasks: tasks, stars: {...stars, 'first': 1}).nextTask,
        isNull,
      );
    },
  );

  test(
    'ordinary win requires the exact source and does not write back',
    () async {
      final values = <String, String>{};
      final ledger = TrailCreditLedger(
        read: (key) => values[key],
        write: (key, value) async {
          values[key] = value;
        },
        applySourceCredit: (_, _, _) async => fail('Ordinary win was echoed'),
      );
      Future<void> record(TrailSourceKey key) => ledger.record(
        hub: 'sudoku',
        task: task,
        victory: ConfirmedTrailVictory(
          profile: 'kids',
          origin: TrailVictoryOrigin.ordinaryGame,
          stars: 3,
          source: key,
        ),
      );
      await record((
        gameId: source.gameId,
        modeId: source.modeId,
        sourceLevelId: source.sourceLevelId,
        difficultyVersion: 'bank-v2',
        variantKey: source.variantKey,
      ));
      expect(ledger.stars('kids', 'sudoku'), isEmpty);
      await record(source);
      expect(ledger.stars('kids', 'sudoku'), {task.id: 3});
      expect(ledger.stars('free', 'sudoku'), {task.id: 3});
    },
  );

  test(
    'recovery retries a partial write and completed credits do not repeat',
    () async {
      final values = <String, String>{};
      var best = 2;
      var calls = 0;
      var interrupt = true;
      TrailCreditLedger open() => TrailCreditLedger(
        read: (key) => values[key],
        write: (key, value) async {
          values[key] = value;
        },
        applySourceCredit: (profile, target, stars) async {
          expect(profile, SharedState.sharedProgressProfile);
          expect(target, source);
          calls++;
          if (stars > best) best = stars;
          if (interrupt) throw StateError('Interrupted after source write');
        },
      );
      Future<void> win(TrailCreditLedger ledger, int stars) => ledger.record(
        hub: 'sudoku',
        task: task,
        victory: ConfirmedTrailVictory(
          profile: 'kids',
          origin: TrailVictoryOrigin.trail,
          stars: stars,
          taskId: task.id,
          source: source,
        ),
      );
      await expectLater(win(open(), 3), throwsStateError);
      final restarted = open();
      interrupt = false;
      await restarted.recover('free', 'sudoku');
      expect(calls, 2);
      await restarted.recover('kids', 'sudoku');
      await win(restarted, 2);
      await win(restarted, 3);
      expect(calls, 2);
      expect(best, 3);
      expect(restarted.stars('kids', 'sudoku'), {task.id: 3});
    },
  );
  test(
    'кредит и продолжение остаются в общем прогрессе после смены профиля',
    () async {
      const saved = '{"v":1,"savedAt":100,"state":{"board":"board and undo state"}}';
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'kids',
        'psygames_resume_sudoku_kids': saved,
      });
      final state = await SharedState.open();
      final ledger = TrailCreditLedger(
        read: state.get,
        write: state.set,
        applySourceCredit: (profile, target, stars) => state.set(
          'psygames_test_credit_${target.sourceLevelId}_$profile',
          '$stars',
        ),
      );
      final victory = ConfirmedTrailVictory(
        profile: state.activeProfile,
        origin: TrailVictoryOrigin.trail,
        stars: 2,
        taskId: task.id,
        source: source,
      );
      await state.set('psygames_active_profile', 'free');
      await ledger.record(hub: 'sudoku', task: task, victory: victory);
      expect(ledger.stars('kids', 'sudoku'), {task.id: 2});
      expect(ledger.stars('free', 'sudoku'), {task.id: 2});
      expect(state.get('psygames_test_credit_board-12___shared__'), '2');
      expect(state.get('psygames_test_credit_board-12_free'), isNull);
      expect(state.get('psygames_resume_sudoku___shared__'), saved);
    },
  );
}
