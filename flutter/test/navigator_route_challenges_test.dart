import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/navigator/route_challenges/model.dart';
import 'package:psygames_flutter/games/navigator/route_challenges/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<RoutePosition> play(RouteChallengeBoard board, Iterable<int> cells) {
  final path = [board.start];
  for (final cell in cells) {
    path.add(board.move(path.last, cell)!);
  }
  return path;
}

void main() {
  test('original boards have paths with the audited lengths', () {
    const expected = {
      RouteChallenge.leftOnly: [6, 6, 9, 9, 12, 18],
      RouteChallenge.safeTunnels: [5, 6, 10, 12, 12],
    };
    for (final mode in RouteChallenge.values) {
      final boards = routeChallengeBoards[mode]!;
      expect(boards.map((board) => board.minimum), expected[mode]);
      for (final board in boards) {
        expect(board.won(board.solution), isTrue);
        expect(board.won(board.solution.take(board.minimum).toList()), isFalse);
        expect(
          play(board, board.solution.skip(1).map((step) => step.cell)),
          board.solution,
        );
      }
    }
  });

  test('robot refuses right turns and overlong arrivals', () {
    final board = RouteChallengeBoard(RouteChallenge.leftOnly, [
      '....',
      '>..G',
      '....',
      '....',
    ]);
    expect(board.move(board.start, 8), isNull);
    final direct = play(board, [5, 6, 7]);
    final detour = play(board, [5, 1, 0, 4, 5, 6, 7]);
    expect(board.won(direct), isTrue);
    expect(detour.last.cell, board.goal);
    expect(board.won(detour), isFalse);
  });

  test('tunnels accept either safe route and refuse a busy chamber', () {
    final loop = RouteChallengeBoard(RouteChallenge.safeTunnels, [
      'S..',
      '.#.',
      '..G',
    ]);
    for (final route in [
      [1, 2, 5, 8],
      [3, 6, 7, 8],
    ]) {
      expect(loop.won(play(loop, route)), isTrue);
    }
    final blocked = RouteChallengeBoard(RouteChallenge.safeTunnels, [
      'S..',
      '.G.',
      '...',
    ]);
    expect(blocked.exits[1], 3);
    expect(blocked.move(blocked.start, 1), isNull);
    expect(blocked.unsafe(blocked.goal), isFalse);
  });

  for (final mode in RouteChallenge.values) {
    testWidgets(
      '${mode.slug} keeps the field steady and credits a real route',
      (tester) async {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = const Size(312, 680);
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({});
        L.useForTest('en', {});
        final state = await SharedState.open();
        final build = HybridApp.native[mode.route];
        expect(build, isNotNull);
        await tester.pumpWidget(
          MaterialApp(
            theme: appShellTheme(state, templateOverride: UiTemplate.aurora),
            home: AuroraGameScope(route: mode.route, child: build!(state)),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('game-start')).hitTestable());
        await tester.pumpAndSettle();
        final board = routeChallengeBoards[mode]!.first;
        final field = find.byKey(const Key('route-challenge-board'));
        final footer = find.byKey(const Key('game-bar-aurora'));
        Finder cell(int index) =>
            find.byKey(ValueKey('route-challenge-cell-$index'));
        final first = board.solution[1].cell;
        final illegal = Iterable<int>.generate(board.count).firstWhere(
          (cell) =>
              cell != board.start.cell && board.move(board.start, cell) == null,
        );
        final before = (
          tester.getRect(field),
          tester.getRect(footer),
          tester.getRect(cell(first)),
        );
        await tester.tap(cell(illegal).hitTestable());
        await tester.pumpAndSettle();
        expect(tester.widget<RouteChallengeField>(field).path, [board.start]);
        expect(tester.widget<RouteChallengeField>(field).rejected, illegal);
        await tester.tap(cell(first).hitTestable());
        await tester.pumpAndSettle();
        expect((
          tester.getRect(field),
          tester.getRect(footer),
          tester.getRect(cell(first)),
        ), before);
        final store = SharedLevelStore(state);
        expect(await store.readStars(mode.gameId), isEmpty);
        for (final move in board.solution.skip(2)) {
          await tester.tap(cell(move.cell).hitTestable());
          await tester.pumpAndSettle();
        }
        expect(await store.readStars(mode.gameId), {1: 3});
        expect(await store.readInt('${mode.gameId}.level'), 2);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
