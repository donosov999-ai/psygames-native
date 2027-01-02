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
  final archive = workshopBoards.entries.where(
    (entry) => entry.value.first is ArchivePuzzle,
  );

  test('all 48 authored archive boards have playable solutions', () {
    final boards = archive.expand((entry) => entry.value).toList();
    expect(boards, hasLength(48));
    for (final board in boards.cast<ArchivePuzzle>()) {
      expect(board.play([]).won, isFalse);
      expect(
        board.solution.every((tap) => tap >= 0 && tap < board.buttons.length),
        isTrue,
      );
      final solved = board.play(board.solution);
      expect(solved.legal, isTrue, reason: '${board.runtimeType}');
      expect(solved.won, isTrue, reason: '${board.runtimeType}');
      expect(board.diagram(solved).every((row) => row.isNotEmpty), isTrue);
    }
  });

  test('unbalanced queries cannot win through a lucky guess', () {
    final board = ZoneSearch(8, 0);
    expect(board.play([0, 8]).legal, isFalse);
    expect(board.play([0, 1, 2, 3, 8]).legal, isTrue);
    expect(board.play(board.solution).won, isTrue);
  });

  test(
    'ambiguous caches must stay unmarked and key cycles cannot reach the goal',
    () {
      final ring = workshopBoards[WorkshopMode.supplies]![1] as RingSupplies;
      expect(ring.validMasks, hasLength(2));
      expect(ring.play([1, 7, 8]).won, isTrue);
      expect(ring.play([1, 2, 7, 8]).won, isFalse);
      final key = workshopBoards[WorkshopMode.keys]!.first as KeyPaths;
      expect(key.reaches(3), isFalse);
      expect(key.reaches(0), isTrue);
    },
  );

  test(
    'a transition needs all inputs, while valid overlapping orders may differ',
    () {
      final net = workshopBoards[WorkshopMode.tokens]![1] as TokenTransitions;
      expect(net.play([2]).legal, isFalse);
      expect(net.play([1, 0, 2]).won, isTrue);
      final traces = workshopBoards[WorkshopMode.layers]!.last as TraceLayers;
      expect(traces.play([1, 0, 2, 3]).won, isTrue);
      expect(traces.play([2, 0, 1, 3]).failed, isTrue);
    },
  );

  test('line ambiguity and lamp XOR distinguish counterexamples', () {
    final separator =
        workshopBoards[WorkshopMode.separator]!.last as SeparatingLine;
    expect(separator.play([0]).won, isFalse);
    expect(separator.play([2]).won, isTrue);
    final lamps = LogicLamps([true, true], [(0, 1, true), (0, 1, false)], [
      2,
      3,
    ]);
    expect(lamps.signal(), [true, true, false, true]);
    expect(lamps.play([0, 2]).won, isFalse);
    expect(lamps.play([1, 2]).won, isTrue);
  });

  for (final entry in archive) {
    testWidgets('${entry.key.slug} through native play on 312×680', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(312, 680)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      L.useForTest('en', {});
      final state = await SharedState.open();
      final game = HybridApp.native[entry.key.route]!;
      await tester.pumpWidget(
        MaterialApp(
          theme: appShellTheme(state, templateOverride: UiTemplate.aurora),
          home: AuroraGameScope(route: entry.key.route, child: game(state)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('game-start')).hitTestable());
      await tester.pumpAndSettle();

      final board = entry.value.first as ArchivePuzzle;
      Finder action(int index) =>
          find.byKey(ValueKey('workshop-action-$index'));
      final field = find.byKey(const Key('spatial-workshop-board'));
      final footer = find.byKey(const Key('game-bar-aurora'));
      final start = (tester.getRect(field), tester.getRect(footer));
      final store = SharedLevelStore(state);
      if (board.singleAnswer) {
        final wrong = (board.solution.single + 1) % board.choices;
        await tester.tap(action(wrong).hitTestable());
        await tester.pumpAndSettle();
        expect((tester.getRect(field), tester.getRect(footer)), start);
        expect(await store.readStars(entry.key.gameId), isEmpty);
      }
      for (final (i, tap) in board.solution.indexed) {
        final button = action(tap).hitTestable();
        expect(button, findsOneWidget);
        await tester.tap(button);
        await tester.pumpAndSettle();
        if (i == 0 && board.solution.length > 1) {
          expect((tester.getRect(field), tester.getRect(footer)), start);
          expect(await store.readStars(entry.key.gameId), isEmpty);
        }
      }
      expect(await store.readStars(entry.key.gameId), {1: 3});
      expect(await store.readInt('${entry.key.gameId}.level'), 2);
      expect(tester.takeException(), isNull);
    });
  }
}
