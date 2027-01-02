import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/navigator/route_programs/model.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('arrow layouts require authored turns and terminate on loops', () {
    for (final board in programBoards[ProgramMode.arrows]!.cast<ArrowBoard>()) {
      expect(board.trace({}).last, isNot(board.grid.goal));
      expect(board.trace(board.findSolution()!).last, board.grid.goal);
    }
    final loop = ArrowBoard(['S?v', '.^<', 'G##']);
    expect(loop.trace({1: 1}), [0, 1, 2, 5, 4, 1]);
  });

  test('one shortest program controls all starts on each grid', () {
    for (final board
        in programBoards[ProgramMode.team]!.cast<SharedProgram>()) {
      final plan = board.findSolution()!;
      expect(plan, hasLength(board.limit));
      expect(
        board.finished(board.run(plan.take(plan.length - 1).toList())),
        isFalse,
      );
      expect(board.finished(board.run(plan)), isTrue);
    }
  });

  test('gate timing and command count are both required', () {
    final boards = programBoards[ProgramMode.gates]!.cast<TimedCorridor>();
    expect(boards.map((board) => board.target), [
      (time: 4, commands: 2),
      (time: 7, commands: 3),
      (time: 9, commands: 3),
    ]);
    for (final board in boards) {
      expect(board.won(board.solution), isTrue);
    }
    final board = boards.first;
    expect(
      board.run(List.filled(4, TimedCorridor.commands[3]))!.cell,
      board.goal,
    );
    expect(board.won(List.filled(4, TimedCorridor.commands[3])), isFalse);
    expect(
      board.apply(TimedCorridor.start, TimedCorridor.commands[5]),
      isNotNull,
    );
    expect(
      boards[1].apply(TimedCorridor.start, TimedCorridor.commands[3]),
      isNull,
    );
  });

  test('the visible exits determine a unique next exit', () {
    expect(
      programBoards[ProgramMode.forks]!.cast<SwitchingForks>().map(
        (board) => board.possibleExits(),
      ),
      [
        {4},
        {2},
        {6},
      ],
    );
    expect(const SwitchingForks(2, []).possibleExits(), {1, 2, 3, 4});
  });

  for (final mode in ProgramMode.values) {
    testWidgets('${mode.slug} accepts a real solution and saves one level', (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(312, 680);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      L.useForTest('en', {});
      final state = await SharedState.open();
      final game = HybridApp.native[mode.route]!;
      await tester.pumpWidget(
        MaterialApp(
          theme: appShellTheme(state, templateOverride: UiTemplate.aurora),
          home: AuroraGameScope(route: mode.route, child: game(state)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('game-start')).hitTestable());
      await tester.pumpAndSettle();

      final board = find.byKey(const Key('route-program-board'));
      final footer = find.byKey(const Key('game-bar-aurora'));
      final before = (tester.getRect(board), tester.getRect(footer));
      final taps = switch (mode) {
        ProgramMode.arrows => [
          'slot-1',
          'slot-1',
          'slot-1',
          'slot-9',
          'slot-9',
        ],
        ProgramMode.team => ['action-0', 'action-1', 'action-0'],
        ProgramMode.gates => ['action-3', 'action-5'],
        ProgramMode.forks => ['action-1', 'action-4'],
      };
      final store = SharedLevelStore(state);
      for (final (index, tap) in taps.indexed) {
        await tester.tap(find.byKey(ValueKey('program-$tap')).hitTestable());
        await tester.pumpAndSettle();
        if (index == 0) {
          expect((tester.getRect(board), tester.getRect(footer)), before);
          expect(await store.readStars(mode.gameId), isEmpty);
        }
      }
      expect(await store.readStars(mode.gameId), {1: 3});
      expect(await store.readInt('${mode.gameId}.level'), 2);
      expect(tester.takeException(), isNull);
    });
  }
}
