import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/navigator/spatial_workshop/model.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('every authored board starts open and accepts its solution', () {
    for (final boards in workshopBoards.values) {
      for (final board in boards) {
        expect(board.play([]).won, isFalse);
        final result = board.play(board.solution);
        expect(result.legal, isTrue);
        expect(result.won, isTrue);
      }
    }
  });

  test('each map determines a unique cell, excluding land', () {
    for (final board
        in workshopBoards[WorkshopMode.beacons]!.cast<BeaconField>()) {
      expect(board.solution, hasLength(1));
      expect(board.play([board.islands.first]).legal, isFalse);
    }
  });

  test(
    'rotation precedes gravity, and later paints overwrite intersections',
    () {
      final board = TurningFloor(3, [0, 1]);
      expect(board.play([0]).cells, [0, 0, 0, 0, 0, 0, 0, 0, 1]);
      expect(board.play([0, 1]).cells, [0, 0, 0, 0, 0, 0, 2, 0, 1]);
      final paint = Overpaint(3, 3, [0, 3]);
      expect(paint.play([0, 3]).cells.first, 2);
      expect(paint.play([3, 0]).cells.first, 1);
    },
  );

  test('the hidden target cannot be certified before every possible state is covered', () {
    for (final (i, board)
        in workshopBoards[WorkshopMode.seeker]!.cast<MovingTarget>().indexed) {
      final answer = board.solution;
      expect(answer, hasLength(6 + i * 2));
      expect(board.play(answer.take(answer.length - 1).toList()).won, isFalse);
      expect(board.play(List.filled(answer.length, 0)).failed, isTrue);
      expect(
        board.play(answer.map((box) => board.width - box - 1).toList()).won,
        isTrue,
      );
    }
  });

  test(
    'rotation and reflection produce different results when flips are disabled',
    () {
      final boards = workshopBoards[WorkshopMode.pairs]!;
      expect(boards.map((board) => board.solution.single), [0, 1, 0, 1]);
      expect(boards[1].play([0]).failed, isTrue);
      expect(boards[2].play([0]).won, isTrue);
    },
  );

  for (final size in [const Size(312, 680), const Size(402, 874)]) {
    for (final brightness in Brightness.values) {
      for (final mode in WorkshopMode.values) {
        testWidgets(
          '${mode.slug} ${size.width} ${brightness.name} registers and saves a solved board',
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
            final board = workshopBoards[mode]!.first;
            Finder action(int index) =>
                find.byKey(ValueKey('workshop-action-$index'));
            final field = find.byKey(const Key('spatial-workshop-board'));
            final footer = find.byKey(const Key('game-bar-aurora'));
            final start = (tester.getRect(field), tester.getRect(footer));
            final store = SharedLevelStore(state);
            if (board is BeaconField || board is ShapePair) {
              final wrong = board is BeaconField ? 15 : 1;
              await tester.tap(action(wrong).hitTestable());
              await tester.pumpAndSettle();
              expect((tester.getRect(field), tester.getRect(footer)), start);
              expect(await store.readStars(mode.gameId), isEmpty);
            }
            for (final (i, tap) in board.solution.indexed) {
              await tester.tap(action(tap).hitTestable());
              await tester.pumpAndSettle();
              if (i == 0 && board.solution.length > 1) {
                expect((tester.getRect(field), tester.getRect(footer)), start);
                expect(await store.readStars(mode.gameId), isEmpty);
              }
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
