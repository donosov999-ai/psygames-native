import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/chess_diogen/board.dart';
import 'package:psygames_flutter/games/chess_diogen/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/diogen_648_solutions.dart';

int longestKnightPath(DiogenBoard board, List<int> path) {
  var best = path.length;
  for (var cell = 0; cell < board.cellCount; cell++) {
    if (!board.canExtendKnight(path, cell)) continue;
    final length = longestKnightPath(board, [...path, cell]);
    if (length > best) best = length;
  }
  return best;
}

int countQueenSolutions(DiogenBoard board) {
  final free = {
    for (var cell = 0; cell < board.cellCount; cell++)
      if (!board.clues.containsKey(cell)) cell,
  };
  final rays = {
    for (final clue in board.clues.keys)
      clue: [
        for (final dir in directions)
          board.ray(clue, dir).where(free.contains).toSet(),
      ],
  };
  var found = 0;
  final remaining = free.toList();
  void search(int index, Set<int> occupied, Set<int> possible) {
    for (final clue in board.clues.entries) {
      final lines = rays[clue.key]!;
      final lower = lines.where((ray) => ray.any(occupied.contains)).length;
      final upper = lines.where((ray) => ray.any(possible.contains)).length;
      if (clue.value < lower || clue.value > upper) return;
    }
    if (index == remaining.length) {
      found++;
      return;
    }
    final cell = remaining[index];
    possible.remove(cell);
    search(index + 1, occupied, possible);
    possible.add(cell);
    if (found > 1) return;
    occupied.add(cell);
    search(index + 1, occupied, possible);
    occupied.remove(cell);
  }

  search(0, {}, {...free});
  return found;
}

int countArrowSolutions(DiogenBoard board) {
  final variables = [
    for (final cell in board.arrowCells)
      [
        for (var direction = 0; direction < directions.length; direction++)
          if ((board.given[cell] ?? direction) == direction &&
              board.arrowTargets(cell, direction).isNotEmpty)
            board.arrowTargets(cell, direction).toSet(),
      ],
  ];
  final influences = {
    for (final clue in board.clues.keys)
      clue: [
        for (final (index, candidates) in variables.indexed)
          if (candidates.any((ray) => ray.contains(clue))) index,
      ],
  };

  int search(List<List<Set<int>>> domains) {
    var changed = true;
    while (changed) {
      changed = false;
      for (final entry in board.clues.entries) {
        final optional = <int>[];
        var minimum = 0;
        for (final index in influences[entry.key]!) {
          final options = domains[index];
          final hits = options.where((ray) => ray.contains(entry.key)).length;
          if (hits == options.length) {
            minimum++;
          } else if (hits > 0) {
            optional.add(index);
          }
        }
        final maximum = minimum + optional.length;
        if (entry.value < minimum || entry.value > maximum) return 0;
        if (optional.isNotEmpty &&
            (entry.value == minimum || entry.value == maximum)) {
          final requireHit = entry.value == maximum;
          for (final index in optional) {
            domains[index] = domains[index]
                .where((ray) => ray.contains(entry.key) == requireHit)
                .toList();
          }
          changed = true;
        }
      }
    }
    var choice = -1;
    for (final (index, options) in domains.indexed) {
      if (options.length > 1 &&
          (choice == -1 || options.length < domains[choice].length)) {
        choice = index;
      }
    }
    if (choice == -1) return 1;

    var count = 0;
    for (final option in domains[choice]) {
      count += search([...domains]..[choice] = [option]);
      if (count > 1) return 2;
    }
    return count;
  }

  if (variables.any((options) => options.isEmpty)) return 0;
  return search(variables);
}

void main() {
  test('96 stable level IDs, retaining the original four IDs', () {
    final ids = <String>{};
    for (final mode in ChessDiogen.values) {
      expect(mode.levels, hasLength(24));
      expect(mode.levelId(1), 'chess_diogen_${mode.id}_01');
      for (var number = 1; number <= mode.levels.length; number++) {
        expect(ids.add(mode.levelId(number)), isTrue);
      }
    }
    expect(ids, hasLength(96));
  });

  test('018: all 24 routes are valid and optimal for their fixed start', () {
    for (final (index, board) in ChessDiogen.knight.levels.indexed) {
      final route = knightSolutions[index];
      expect(route.first, board.start);
      expect(route, hasLength(board.goal));
      for (var i = 0; i < route.length; i++) {
        expect(board.canExtendKnight(route.take(i).toList(), route[i]), isTrue);
      }
      expect(
        longestKnightPath(board, [board.start]),
        board.goal,
        reason: 'level ${index + 1}',
      );
    }
    final first = ChessDiogen.knight.levels.first;
    expect(first.canExtendKnight([0, 6, 15], 9), isTrue);
    expect(first.canExtendKnight([0, 6, 8], 1), isFalse);
    expect(first.canExtendKnight([0, 6], 0), isFalse);
  });

  test(
    '044: all 24 positions admit a directed cycle and respect the clues',
    () {
      for (final (index, board) in ChessDiogen.chain.levels.indexed) {
        expect(
          board.chainSolved(chainSolutions[index]),
          isTrue,
          reason: 'level ${index + 1}',
        );
      }
      final first = ChessDiogen.chain.levels.first;
      expect(first.chainSolved({0: 0, 1: 1, 11: 2, 9: 3}), isFalse);
      expect(first.chainSolved({0: 0, 1: 1, 11: 2, 5: 2}), isFalse);
      // Rook → knight → bishop ↔ pawn: each piece attacks one piece, but
      // following the rook never closes a cycle containing all four.
      expect(first.chainSolved({2: 1, 7: 3, 9: 0, 11: 2}), isFalse);
    },
  );

  test('071: all 24 queen layouts have exactly one solution', () {
    for (final (index, board) in ChessDiogen.queens.levels.indexed) {
      expect(board.queensSolved(queensSolutions[index].toSet()), isTrue);
      expect(countQueenSolutions(board), 1, reason: 'level ${index + 1}');
    }
    final first = ChessDiogen.queens.levels.first;
    expect(first.visibleQueens(0, {4, 8}), 1);
    expect(
      first.queensSolved({...queensSolutions.first, first.clues.keys.first}),
      isFalse,
    );
  });

  test('111: all 24 nested layouts have a unique valid solution', () {
    for (final (index, board) in ChessDiogen.arrows.levels.indexed) {
      expect(board.arrowsSolved(arrowsSolutions[index]), isTrue);
      expect(countArrowSolutions(board), 1, reason: 'level ${index + 1}');
    }
    final board = ChessDiogen.arrows.levels.firstWhere(
      (board) => board.given.isNotEmpty,
    );
    final index = ChessDiogen.arrows.levels.indexOf(board);
    final fixed = board.given.entries.first;
    final alternative = directions.indexed
        .firstWhere(
          (d) =>
              d.$1 != fixed.value &&
              board.arrowTargets(fixed.key, d.$1).isNotEmpty,
        )
        .$1;
    expect(
      board.arrowsSolved({...arrowsSolutions[index], fixed.key: alternative}),
      isFalse,
    );

    for (final (index, board) in legacyArrowLevels.indexed) {
      expect(board.arrowsSolved(legacyArrowsSolutions[index]), isTrue);
    }
  });

  test('111: the outer edge must point inward and the inner ring cannot be tangent', () {
    const outerTangent = DiogenBoard(4, clues: {1: 1}, arrowCells: {0});
    expect(outerTangent.arrowsSolved({0: 4}), isFalse);
    const outerInward = DiogenBoard(4, clues: {5: 1}, arrowCells: {0});
    expect(outerInward.arrowsSolved({0: 7}), isTrue);

    const inner = DiogenBoard(
      7,
      innerArrowCore: 1,
      clues: {10: 1, 18: 1, 24: 1},
      arrowCells: {17},
    );
    expect(inner.arrowTargets(17, 4), isEmpty);
    expect(inner.arrowTargets(17, 1), [10]);
    expect(inner.arrowTargets(17, 6), [24]);
  });

  test(
    '111: black cells and arrows stop rays, and counters must match exactly',
    () {
      const blackWall = DiogenBoard(
        7,
        clues: {10: 1, 24: 0},
        blocked: {17},
        arrowCells: {3},
      );
      expect(blackWall.arrowTargets(3, 6), [10]);
      expect(blackWall.arrowsSolved({3: 6}), isTrue);

      const arrowWall = DiogenBoard(
        7,
        innerArrowCore: 1,
        clues: {10: 1, 24: 1},
        arrowCells: {3, 17},
      );
      expect(arrowWall.arrowTargets(3, 6), [10]);
      expect(arrowWall.arrowsSolved({3: 6, 17: 6}), isTrue);
      expect(arrowWall.arrowsSolved({3: 6, 17: 1}), isFalse);

      const badCount = DiogenBoard(
        7,
        clues: {10: 2, 24: 0},
        blocked: {17},
        arrowCells: {3},
      );
      expect(badCount.arrowsSolved({3: 6}), isFalse);
    },
  );

  testWidgets(
    '111: pre-correction wins and incomplete boards remain playable',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final profile = SharedState.progressProfile(state.activeProfile);
      final previousRound = ResumeStore(
        state,
        'chess_diogen_111_01',
        1,
        profile: state.activeProfile,
      );
      final oldCells = {
        for (final e in legacyArrowsSolutions.first.entries)
          '${e.key}': e.value,
      };
      await previousRound.save({'moves': <int>[], 'cells': oldCells});
      await state.set('psygames_chess_diogen_111_01_won_$profile', '1');
      final secondRound = ResumeStore(
        state,
        'chess_diogen_111_02',
        1,
        profile: state.activeProfile,
      );
      final savedMove = legacyArrowsSolutions[1].entries.first;
      final draft = {
        'moves': <int>[],
        'cells': {'${savedMove.key}': savedMove.value},
      };
      await secondRound.save(draft);

      await tester.pumpWidget(
        MaterialApp(
          home: ChessDiogenScreen(state: state, mode: ChessDiogen.arrows),
        ),
      );
      await tester.pumpAndSettle();
      final picker = find.byKey(const Key('chess-diogen-legacy-boards'));
      final win = find.byKey(const Key('chess-diogen-win'));
      expect(tester.widget<DropdownButton<int>>(picker).value, isNull);
      expect(LevelLadder.current?.level, 1);
      expect(win, findsNothing);
      expect(find.text('Level 1/24 ✓'), findsNothing);

      tester.widget<DropdownButton<int>>(picker).onChanged!(1);
      await tester.pumpAndSettle();
      expect(find.text("${L.t('diogenUiChessDiogenPreviousBoard')} 1 ✓"), findsOneWidget);
      expect(win, findsOneWidget);

      tester.widget<DropdownButton<int>>(picker).onChanged!(2);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(Key('chess-diogen-cell-${savedMove.key}')),
          matching: find.text(arrowGlyphs[savedMove.value]),
        ),
        findsOneWidget,
      );
      expect(previousRound.peek()!['cells'], oldCells);
      expect(secondRound.peek(), draft);
      expect(
        state.get('psygames_chess_diogen_111_01_rings_won_$profile'),
        isNull,
      );
    },
  );

  for (final mode in ChessDiogen.values) {
    testWidgets(
      '${mode.id}: solve levels 1, 2 and 24 through the player controls',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({
          'psygames_knights_queens_queens_level_nzt48': '8',
        });
        final state = await SharedState.open();
        final profile = state.activeProfile;
        const winKey = Key('chess-diogen-win');
        final chooser = find.byKey(const Key('game-level-map'));
        final store = SharedLevelStore(state);
        final id = 'chess_diogen_${mode.id}';

        Future<void> open() async {
          await tester.pumpWidget(
            MaterialApp(
              home: ChessDiogenScreen(
                key: UniqueKey(),
                state: state,
                mode: mode,
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        Future<void> tap(Finder target) async {
          await tester.ensureVisible(target);
          await tester.tap(target);
          await tester.pumpAndSettle();
        }

        Future<void> cell(int cell) =>
            tap(find.byKey(Key('chess-diogen-cell-$cell')));

        Future<void> solve(int level) async {
          final index = level - 1;
          final board = mode.levels[index];
          switch (mode) {
            case ChessDiogen.knight:
              final path = knightSolutions[index];
              for (final square in path.take(path.length - 1)) {
                await cell(square);
              }
              expect(find.byKey(winKey), findsNothing);
              await cell(path.last);
            case ChessDiogen.chain:
              for (final entry in chainSolutions[index].entries) {
                if (board.given.containsKey(entry.key)) continue;
                await tap(find.byKey(Key('chess-diogen-piece-${entry.value}')));
                await cell(entry.key);
              }
            case ChessDiogen.queens:
              for (final square in queensSolutions[index]) {
                await cell(square);
              }
            case ChessDiogen.arrows:
              for (final entry in arrowsSolutions[index].entries) {
                if (board.given.containsKey(entry.key)) continue;
                for (var d = 0; d <= entry.value; d++) {
                  if (board.arrowTargets(entry.key, d).isNotEmpty) {
                    await cell(entry.key);
                  }
                }
              }
          }
          expect(find.byKey(winKey), findsOneWidget);
          expect(
            state.get(
              "psygames_${mode.levelId(level)}${mode == ChessDiogen.arrows ? '_rings' : ''}_won_${SharedState.progressProfile(profile)}",
            ),
            '1',
          );
        }

        int? selected() => LevelLadder.current?.level;

        Future<void> pick(int level, {double scroll = 300}) async {
          await tap(chooser);
          final map = find.byKey(const Key('level-map'));
          expect(map, findsOneWidget);
          final node = find.byKey(Key('level-node-$level'));
          await tester.scrollUntilVisible(
            node,
            scroll,
            scrollable: find.descendant(
              of: map,
              matching: find.byType(Scrollable),
            ).first,
          );
          await tap(node);
        }

        if (mode == ChessDiogen.knight) {
          // Accept the exact schema and ID that were shipped with the prototype.
          final old = ResumeStore(
            state,
            'chess_diogen_018_01',
            1,
            profile: profile,
          );
          await old.save({
            'moves': [0],
            'cells': <String, int>{},
          });
          await open();
          expect(
            find.descendant(
              of: find.byKey(const Key('chess-diogen-cell-0')),
              matching: find.text('1'),
            ),
            findsOneWidget,
          );
          await tap(find.text(L.t('diogenUiChessDiogenChainChallengeScreenUndoMove')));
        } else {
          await open();
        }
        expect(selected(), 1);
        await solve(1);
        expect(await store.readStars(id), {1: 3});
        final next = find.byKey(const Key('level-result-next'));
        for (var i = 0; i < 10 && next.evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tap(next);
        expect(selected(), 2);
        expect(find.byKey(winKey), findsNothing);
        await solve(2);
        await open();
        expect(selected(), 3);

        // Model a returning player with all levels already unlocked.
        await store.writeInt('$id.best', 24);
        await open();
        await pick(24);
        expect(selected(), 24);
        await solve(24);
        expect(find.textContaining(L.t('nextLabel')), findsNothing);
        expect(await store.readStars(id), {1: 3, 2: 3, 24: 3});

        // The map belongs to the regular board, not the victory overlay.
        await open();
        await pick(1, scroll: -300);
        expect(selected(), 1);
        expect(await store.readInt('$id.best'), 24);
        expect(state.get('psygames_knights_queens_queens_level_nzt48'), '8');
      },
    );
  }
}
