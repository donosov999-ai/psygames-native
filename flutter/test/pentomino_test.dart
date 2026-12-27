import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pentomino/model.dart';
import 'package:psygames_flutter/games/pentomino/letter_tiles.dart';
import 'package:psygames_flutter/games/pentomino/screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(PentominoLetterTiles.load);
  test(
    'maximal packing searches unplaced rotations and rejects collisions',
    () {
      final board = PlacementBoard(placementLessons[PlacementGoal.maximal]!);
      final first = board.place(0, const Cell(0, 1))!;
      expect(first.anyFits, isFalse);
      expect(first.solved, isTrue);
      expect(first.place(1, const Cell(0, 0)), isNull);
      expect(board.place(0, const Cell(4, 0)), isNull);
      expect(board.place(0, const Cell(0, 1)), isNotNull);
      final loose = board.place(2, const Cell(0, 1), turns: 1)!;
      expect(loose.solved, isFalse);
      expect(loose.place(0, const Cell(0, 0)), isNotNull);
    },
  );

  test('original lessons meet their distinct goals', () {
    final sieve = PlacementBoard(placementLessons[PlacementGoal.sieve]!)
        .place(0, const Cell(0, 0))!;
    expect(sieve.score, 4);
    expect(sieve.solved, isTrue);

    final start = PlacementBoard(placementLessons[PlacementGoal.snake]!)
        .place(0, const Cell(0, 0))!;
    expect(start.place(1, const Cell(4, 1))!.solved, isTrue);
    expect(start.place(1, const Cell(0, 1), turns: 1)!.solved, isFalse);

    final letters = PlacementBoard(placementLessons[PlacementGoal.letters]!);
    expect(letters.place(0, const Cell(0, 0))!.solved, isFalse);
    expect(letters.place(0, const Cell(1, 0))!.solved, isTrue);

    final pack = PlacementBoard(placementLessons[PlacementGoal.packing]!)
        .place(0, const Cell(0, 0), turns: 1)!;
    expect(pack.place(1, const Cell(1, 0), turns: 3)!.solved, isTrue);
    expect(pack.place(1, const Cell(2, 0), turns: 3)!.solved, isFalse);
  });

  test('line clues distinguish occupied cells, weights and no-touch rules', () {
    final sums = PlacementBoard(placementLessons[PlacementGoal.sums]!);
    expect(sums.place(0, const Cell(1, 0))!.solved, isTrue);
    expect(sums.place(0, const Cell(0, 0))!.solved, isFalse);
    final diogen = PlacementBoard(placementLessons[PlacementGoal.diogen]!)
        .place(0, const Cell(0, 0), turns: 1)!;
    expect(diogen.place(1, const Cell(1, 0)), isNull);
    expect(diogen.place(1, const Cell(3, 0))!.solved, isTrue);
  });

  test('rhombi satisfy all three axial sets of clues', () {
    final first = PlacementBoard(placementLessons[PlacementGoal.rhombi]!)
        .place(0, const Cell(0, 0))!;
    expect(first.place(1, const Cell(2, 0))!.solved, isFalse);
    expect(first.place(1, const Cell(2, 1))!.solved, isTrue);
    expect(first.place(1, const Cell(1, 0), turns: 1), isNull);
  });

  test('Pentis drops Y then X, and a lower score does not win', () {
    final start = PlacementBoard(placementLessons[PlacementGoal.drop]!);
    expect(start.place(1, const Cell(0, 0)), isNull);
    final first = start.place(0, const Cell(0, 3))!;
    expect(first.occupied, contains(const Cell(1, 3)));
    expect(first.solved, isFalse);
    final target = start.place(0, const Cell(0, 0), turns: 1)!;
    expect(target.score, 1);
    expect(target.solved, isTrue);
  });

  test(
    'halves combine distances to corresponding edges across distinct fields',
    () {
      final start = PlacementBoard(placementLessons[PlacementGoal.halves]!);
      expect(start.place(0, const Cell(2, 0)), isNull);
      final first = start.place(0, const Cell(0, 0))!;
      expect(first.place(1, const Cell(4, 0))!.solved, isTrue);
      expect(first.place(1, const Cell(4, 0), turns: 2)!.solved, isFalse);
    },
  );

  setUpAll(() async => L.load('ru'));

  testWidgets('native entry starts and switches the goal', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    expect(HybridApp.routeOf('/games/pentomino'), '/games/pentomino');
    await tester.pumpWidget(const MaterialApp(home: PentominoScreen()));
    await tester.pumpAndSettle();
    final play = find.byKey(const Key('sorting-ranked-start'));
    await tester.tap(play);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pento-cell-0-1')), findsOneWidget);
    await tester.tap(find.byType(DropdownButton<PlacementGoal>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(L.t('pentoSieve')).last);
    await tester.pumpAndSettle();
    await tester.tap(play);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pento-cell-0-0')));
    await tester.pumpAndSettle();
    final store = SharedLevelStore(await SharedState.open());
    expect(await store.readStars('pentomino_sieve'), {1: 3});
  });
}
