import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/navigator/route_networks/model.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('all network boards can be solved, with audited scores', () {
    const targets = {
      NetworkMode.flow: [3, 2, 4],
      NetworkMode.borders: [6, 8, 10],
      NetworkMode.layers: [4, 5, 6],
      NetworkMode.bridges: [5, 6, 6],
      NetworkMode.pipes: [10, 10, 12],
      NetworkMode.reverse: [4, 5, 5],
      NetworkMode.checkpoint: [2, 2, 2],
      NetworkMode.numbered: [11, 12, 14],
      NetworkMode.complement: [5, 7, 9],
    };
    for (final mode in NetworkMode.values) {
      final boards = networkBoards[mode]!;
      expect(boards.map((board) => board.play([]).target), targets[mode]);
      for (final board in boards) {
        expect(board.play([]).won, isFalse);
        final result = board.play(board.solution);
        expect(result.legal, isTrue);
        expect(result.won, isTrue);
        expect(
          board
              .play(board.solution.take(board.solution.length - 1).toList())
              .won,
          isFalse,
        );
      }
    }
  });

  test(
    'flow can reroute the committed first train through residual tracks',
    () {
      final board = networkBoards[NetworkMode.flow]![1];
      expect(board.play([1, 3, 5, 2, 3, 5]).legal, isFalse);
      final reroute = board.play([1, 3, 5, 2, 3, 1, 4, 5]);
      expect(reroute.won, isTrue);
      expect(reroute.flow, [1, 1, 0, 1, 1, 1, 1]);
    },
  );

  test('map corner contact alone must not create a link', () {
    final board = RegionBorders(['AB', 'CC'], 3);
    expect(board.play([0, 1, 2]).won, isTrue);
    final diagonal = RegionBorders(['AB', 'CD'], 4);
    expect(diagonal.solution, isNot(contains(2)));
    expect(diagonal.play([0, 1, 2, 5]).won, isFalse);
  });

  test('layer jumps and reused bridges are refused', () {
    expect(networkBoards[NetworkMode.layers]!.first.play([10]).legal, isFalse);
    final bridges = networkBoards[NetworkMode.bridges]!.first;
    expect(bridges.play([1, 0]).legal, isFalse);
    expect(bridges.play([2, 4]).failed, isTrue);
  });

  test('pipe solution needs connectivity and honors maximum degree', () {
    final board = networkBoards[NetworkMode.pipes]!.last;
    expect(board.play([0, 2, 3]).failed, isTrue);
    expect(board.play([0, 1, 3, 5, 7]).won, isFalse);
  });

  for (final size in [const Size(312, 680), const Size(402, 874)]) {
    for (final brightness in Brightness.values) {
      for (final mode in NetworkMode.values) {
        testWidgets(
          '${mode.slug} ${size.width} ${brightness.name} keeps its field stable',
          (tester) async {
            tester.view
              ..physicalSize = size
              ..devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            SharedPreferences.setMockInitialValues({});
            L.useForTest('en', {});
            final state = await SharedState.open();
            final game = HybridApp.native[mode.route]!;
            await tester.pumpWidget(
              MaterialApp(
                theme: appShellTheme(
                  state,
                  templateOverride: UiTemplate.aurora,
                  brightness: brightness,
                ),
                home: AuroraGameScope(route: mode.route, child: game(state)),
              ),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(const Key('game-start')).hitTestable());
            await tester.pumpAndSettle();
            if (mode == NetworkMode.reverse) {
              await tester.tap(
                find.byKey(const Key('network-start-recall')).hitTestable(),
              );
              await tester.pumpAndSettle();
            }
            final board = networkBoards[mode]!.first;
            Finder action(int index) => find.byKey(
              ValueKey('network-${board.selectLinks ? 'link' : 'node'}-$index'),
            );
            final area = find.byKey(const Key('route-network-board'));
            final footer = find.byKey(const Key('game-bar-aurora'));
            final first = action(board.solution.first);
            final before = (
              tester.getRect(area),
              tester.getRect(footer),
              tester.getRect(first),
            );
            await tester.tap(first.hitTestable());
            await tester.pumpAndSettle();
            expect((
              tester.getRect(area),
              tester.getRect(footer),
              tester.getRect(first),
            ), before);
            final store = SharedLevelStore(state);
            expect(await store.readStars(mode.gameId), isEmpty);
            for (final index in board.solution.skip(1)) {
              await tester.tap(action(index).hitTestable());
              await tester.pumpAndSettle();
            }
            expect(await store.readStars(mode.gameId), {1: 3});
            expect(await store.readInt('${mode.gameId}.level'), 2);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }
}
