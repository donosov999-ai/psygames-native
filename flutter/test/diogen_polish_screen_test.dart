import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/diogen/bank.dart';
import 'package:psygames_flutter/games/diogen/game.dart';
import 'package:psygames_flutter/games/diogen/logic_game.dart';
import 'package:psygames_flutter/games/diogen/logic_model.dart';
import 'package:psygames_flutter/games/diogen/logic_pieces.dart';
import 'package:psygames_flutter/games/diogen/logic_shapes.dart';
import 'package:psygames_flutter/games/diogen/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef Attempt = ({
  List<int> draft,
  int marksCount,
  List<int> mates,
  Future<void> Function(WidgetTester) finish,
});

void main() {
  _check(
    DiogenGame.tentPairs.gameId,
    tentCourse.length,
    (state) => DiogenScreen(state: state, game: DiogenGame.tentPairs),
    (level) {
      final n = tentCourse[level - 1].n;
      final cells = _tentWitnesses[level - 1];
      final draft = List.generate(
        n * n,
        (i) => cells.skip(1).contains(i) ? 1 : 0,
      );
      return (
        draft: draft,
        marksCount: 0,
        mates: const [],
        finish: (tester) async {
          await _tap(tester, 'diogen-cell-${cells.first}');
        },
      );
    },
  );
  _check(
    DiogenGame.stripMagnets.gameId,
    magnetCourse.length,
    (state) => DiogenScreen(state: state, game: DiogenGame.stripMagnets),
    (level) {
      final board = magnetCourse[level - 1];
      final (answer, mates) = _magnetWitnesses[level - 1];
      final cell = answer.indexWhere((v) => v != 0);
      assert(cell != board.givenNeutral);
      return (
        draft: [...answer]..[cell] = -1,
        marksCount: 0,
        mates: mates,
        finish: (tester) async {
          await _tap(tester, 'diogen-pair');
          await _tap(tester, 'diogen-mark-${answer[cell]}');
          await _tap(tester, 'diogen-cell-$cell');
        },
      );
    },
  );
  for (final game in diogenLogicGames) {
    _check(
      game.gameId,
      game.levelCount,
      (state) => DiogenScreen.logic(state: state, game: game),
      (level) => _logicAttempt(game.puzzleAt(level)),
    );
  }
  for (final game in [
    DiogenGame.circles,
    DiogenGame.towerProduct,
    DiogenGame.minimax,
    DiogenGame.creasing,
    DiogenGame.stripe,
    DiogenGame.flame,
    DiogenGame.pinocchio,
    DiogenGame.clone,
    DiogenGame.antiClone,
  ]) {
    _check(
      game.gameId,
      diogenNumbersLevelCount(game),
      (state) => DiogenScreen(state: state, game: game),
      (level) {
        final board = diogenNumbersAt(game, level);
        final answer = board.solution.expand((row) => row).toList();
        final cell = board.givens.indexOf(0);
        return (
          draft: [...answer]..[cell] = 0,
          marksCount: answer.length,
          mates: const [],
          finish: (tester) async {
            await _tap(tester, 'cell_${cell ~/ board.n}_${cell % board.n}');
            await _tap(tester, 'digit${answer[cell]}');
          },
        );
      },
    );
  }
}

Attempt _logicAttempt(LogicPuzzle puzzle) {
  final cell = puzzle.givens.indexOf(unentered);
  final answer = puzzle.solution[cell];
  final draft = [...puzzle.solution];
  if (puzzle is RibbonPuzzle) {
    for (final i in puzzle.strips[answer]) {
      draft[i] = unentered;
    }
  } else {
    draft[cell] = unentered;
  }
  return (
    draft: draft,
    marksCount: switch (puzzle.symbols) {
      LogicSymbols.digits ||
      LogicSymbols.gaps ||
      LogicSymbols.letters => draft.length,
      _ => 0,
    },
    mates: const [],
    finish: (tester) async {
      final active = puzzle is MagicPiecesPuzzle
          ? puzzle.slots[cell].first
          : cell;
      await _tap(tester, 'diogen-logic-cell-$active');
      if (puzzle is RibbonPuzzle) {
        await _tap(tester, 'diogen-logic-cell-${puzzle.strips[answer].last}');
      } else {
        final keys = puzzle.usesDecimalEntry
            ? '$answer'.split('')
            : ['$answer'];
        for (final digit in keys) {
          await _tap(tester, 'diogen-logic-value-$digit');
        }
        if (puzzle.usesDecimalEntry &&
            puzzle.hasLongerNumberStartingWith(answer)) {
          await _tap(tester, 'diogen-logic-cell-$active');
        }
      }
    },
  );
}

void _check(
  String id,
  int count,
  DiogenScreen Function(SharedState) create,
  Attempt Function(int) attemptAt,
) {
  testWidgets('$id: first, middle, last — resume, one win, trail isolation', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({'psygames_active_profile': 'free'});
    final state = await SharedState.open();
    final store = SharedLevelStore(state);
    final resume = ResumeStore(state, id, 1);
    final effects = LevelResult.effects;
    LevelResult.effects = false;
    t.view.physicalSize = const Size(320, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(() {
      LevelResult.effects = effects;
      GamePreset.clear();
      LevelLadder.newScreen();
      t.view.reset();
    });

    for (final level in {1, (count + 1) ~/ 2, count}) {
      final attempt = attemptAt(level);
      await store.writeInt('$id.level', level);
      await store.writeInt('$id.best', level);
      final previousStars = level == 1 ? <int, int>{} : {1: 2};
      await store.writeStars(id, previousStars);
      await resume.save({
        'level': level,
        'values': attempt.draft,
        'marks': List.filled(attempt.marksCount, 0),
        'mates': attempt.mates,
        'frame': 0,
        'checked': false,
      });
      final oldDraft = resume.peek();
      LevelLadder.newScreen();
      GamePreset.set({'auto': '1'});
      await t.pumpWidget(MaterialApp(key: UniqueKey(), home: create(state)));
      await _settle(t);
      expect(find.byKey(const Key('diogen-check')), findsNothing);
      expect(find.byKey(const Key('diogen-logic-palette')), findsNothing);
      final controlKey = RegExp(
        r'^digit\d+$|^erase$|^diogen-(logic-(value-\d+|erase)|mark-\d+|pair)$',
      );
      final controls = find
          .byWidgetPredicate(
            (widget) =>
                widget.key is ValueKey<String> &&
                controlKey.hasMatch((widget.key! as ValueKey<String>).value),
          )
          .hitTestable();
      final rows = <int>{
        for (final control in controls.evaluate())
          t.getCenter(find.byKey(control.widget.key!)).dy.round(),
      };
      expect(rows, isNotEmpty);
      expect(rows.length, lessThanOrEqualTo(2), reason: '$id $level');
      expect(LevelLadder.current?.level, level);
      expect(resume.peek(), oldDraft);
      expect(await store.readStars(id), previousStars);
      await attempt.finish(t);
      for (
        var tick = 0;
        tick < 15 && find.byType(LevelResult).evaluate().isEmpty;
        tick++
      ) {
        await t.pump(const Duration(milliseconds: 60));
      }
      expect(find.byType(LevelResult), findsOneWidget);
      final stars = {...previousStars, level: 3};
      expect(await store.readStars(id), stars);
      final next = level < count ? level + 1 : count;
      expect(await store.readInt('$id.level'), next);
      if (level == 1) {
        final action = find.byKey(const Key('diogen-next')).hitTestable();
        if (action.evaluate().isNotEmpty) {
          await t.tap(action);
          await _settle(t);
          expect(resume.peek()?['level'], next);
        }
      }
      await t.pumpWidget(const SizedBox());
      final personalDraft = resume.peek();
      LevelLadder.newScreen();
      GamePreset.set({
        'auto': '1',
        'lvl': '$level',
        'ladderGame': 'sudoku_hub_trail',
        'ladderRun': '$id-$level',
      });
      await t.pumpWidget(MaterialApp(key: UniqueKey(), home: create(state)));
      await _settle(t);
      expect(LevelLadder.current?.level, level);
      expect(find.byType(LevelResult), findsNothing);
      expect(resume.peek(), personalDraft);
      expect(await store.readStars(id), stars);
      expect(await store.readInt('$id.level'), next);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    }
  });
}

Future<void> _tap(WidgetTester t, String key) async {
  final button = find.byKey(Key(key)).hitTestable();
  expect(button, findsOneWidget);
  await t.tap(button);
  await t.pump(const Duration(milliseconds: 60));
}

Future<void> _settle(WidgetTester t) async {
  for (var tick = 0; tick < 6; tick++) {
    await t.pump(const Duration(milliseconds: 70));
  }
}

const _tentWitnesses = [
  [1, 8, 10, 17, 19, 20],
  [2, 4, 14, 24],
  [10, 20, 22, 24],
  [1, 3, 12, 14, 21, 23],
  [1, 3, 14, 15, 17, 24],
  [6, 8, 18, 20, 31, 33],
  [3, 5, 15, 17, 19, 28, 30, 32],
  [3, 5, 13, 15, 23, 24, 26, 34],
  [9, 18, 23, 27, 32, 36, 41, 45],
  [3, 8, 17, 21, 30, 32, 34, 35, 45, 47],
];

const _magnetWitnesses = [
  (
    [0, 0, 2, 1, 0, 2, 1, 2, 0, 0, 0, 1, 1, 2, 1, 2],
    [1, 0, 3, 2, 8, 6, 5, 11, 4, 10, 9, 7, 13, 12, 15, 14],
  ),
  (
    [0, 0, 0, 0, 0, 2, 0, 1, 0, 1, 0, 2, 1, 2, 0, 0],
    [1, 0, 3, 2, 8, 9, 10, 11, 4, 5, 6, 7, 13, 12, 15, 14],
  ),
  (
    [2, 1, 2, 1, 1, 2, 0, 0, 2, 1, 0, 0, 1, 2, 0, 0],
    [1, 0, 3, 2, 8, 9, 10, 11, 4, 5, 6, 7, 13, 12, 15, 14],
  ),
  (
    [0, 0, 1, 2, 2, 0, 0, 1, 1, 2, 1, 2, 2, 1, 2, 1],
    [1, 0, 3, 2, 8, 6, 5, 11, 4, 10, 9, 7, 13, 12, 15, 14],
  ),
  (
    [0, 0, 0, 2, 0, 2, 0, 1, 2, 1, 0, 2, 1, 0, 0, 1],
    [4, 2, 1, 7, 0, 9, 10, 3, 12, 5, 6, 15, 8, 14, 13, 11],
  ),
  (
    [
      2,
      1,
      2,
      1,
      2,
      1,
      0,
      0,
      1,
      2,
      1,
      2,
      0,
      0,
      0,
      0,
      2,
      1,
      2,
      1,
      2,
      1,
      0,
      2,
      1,
      2,
      0,
      0,
      0,
      1,
      2,
      1,
      0,
      0,
      1,
      2,
    ],
    [
      1,
      0,
      3,
      2,
      5,
      4,
      12,
      13,
      9,
      8,
      16,
      17,
      6,
      7,
      15,
      14,
      10,
      11,
      24,
      25,
      21,
      20,
      28,
      29,
      18,
      19,
      27,
      26,
      22,
      23,
      31,
      30,
      33,
      32,
      35,
      34,
    ],
  ),
  (
    [
      1,
      2,
      0,
      0,
      2,
      1,
      2,
      0,
      1,
      2,
      1,
      2,
      1,
      0,
      2,
      1,
      2,
      1,
      2,
      1,
      0,
      0,
      0,
      2,
      1,
      2,
      1,
      2,
      0,
      1,
      2,
      1,
      0,
      0,
      1,
      2,
    ],
    [
      1,
      0,
      3,
      2,
      5,
      4,
      12,
      13,
      9,
      8,
      16,
      17,
      6,
      7,
      15,
      14,
      10,
      11,
      24,
      25,
      21,
      20,
      28,
      29,
      18,
      19,
      27,
      26,
      22,
      23,
      31,
      30,
      33,
      32,
      35,
      34,
    ],
  ),
  (
    [
      2,
      0,
      0,
      2,
      1,
      2,
      1,
      0,
      0,
      1,
      2,
      1,
      2,
      1,
      2,
      0,
      1,
      2,
      1,
      2,
      1,
      0,
      2,
      1,
      2,
      1,
      2,
      0,
      0,
      0,
      1,
      0,
      0,
      2,
      1,
      0,
    ],
    [
      6,
      2,
      1,
      4,
      3,
      11,
      0,
      8,
      7,
      10,
      9,
      5,
      18,
      19,
      20,
      21,
      22,
      23,
      12,
      13,
      14,
      15,
      16,
      17,
      30,
      26,
      25,
      28,
      27,
      35,
      24,
      32,
      31,
      34,
      33,
      29,
    ],
  ),
  (
    [
      2,
      1,
      0,
      0,
      1,
      2,
      1,
      0,
      0,
      1,
      2,
      1,
      2,
      1,
      0,
      0,
      0,
      2,
      1,
      2,
      1,
      2,
      0,
      0,
      2,
      1,
      2,
      0,
      0,
      0,
      1,
      2,
      0,
      0,
      2,
      1,
    ],
    [
      1,
      0,
      3,
      2,
      5,
      4,
      12,
      8,
      7,
      10,
      9,
      17,
      6,
      19,
      15,
      14,
      22,
      11,
      24,
      13,
      21,
      20,
      16,
      29,
      18,
      26,
      25,
      28,
      27,
      23,
      31,
      30,
      33,
      32,
      35,
      34,
    ],
  ),
  (
    [
      1,
      2,
      0,
      0,
      2,
      1,
      2,
      0,
      1,
      2,
      1,
      2,
      1,
      0,
      2,
      1,
      2,
      1,
      0,
      1,
      0,
      0,
      0,
      0,
      0,
      2,
      1,
      2,
      0,
      0,
      2,
      1,
      2,
      1,
      2,
      1,
    ],
    [
      1,
      0,
      3,
      2,
      5,
      4,
      12,
      13,
      9,
      8,
      16,
      17,
      6,
      7,
      15,
      14,
      10,
      11,
      24,
      25,
      21,
      20,
      28,
      29,
      18,
      19,
      27,
      26,
      22,
      23,
      31,
      30,
      33,
      32,
      35,
      34,
    ],
  ),
];
