import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/spatial_cuts/hex_reassembly.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<Offset> horizontalCutEndpoints(CutPolygon shape, double y) {
  final at = shape.where((p) => (p.dy - y).abs() < 1e-7).toList()
    ..sort((a, b) => a.dx.compareTo(b.dx));
  return [at[1], at[2]];
}

List<CutPolygon> horizontalCut(CutPolygon shape, double y) =>
    cutPolygon(shape, horizontalCutEndpoints(shape, y))!;

/// Two real cuts through the prepared first board; return the playable pieces
/// in the same order as the screen.
Future<List<CutPolygon>> cutFirstHexBoard(WidgetTester t) async {
  final finder = find.byKey(const ValueKey('hex-reassembly-board'));
  final rect = t.getRect(finder);
  final scale = rect.width / 8;
  final board = hexReassemblyBoards.first;
  final source = hexCutSource(board);
  final first = horizontalCut(source, board.top);
  final lowerIndex = first.indexWhere(
    (part) => part.any((p) => p.dy > board.bottom),
  );
  final lower = first[lowerIndex];
  for (final p in [
    ...horizontalCutEndpoints(source, board.top),
    ...horizontalCutEndpoints(lower, board.bottom),
  ]) {
    await t.tapAt(rect.center + p * scale);
    await t.pumpAndSettle();
  }
  return [...first]..replaceRange(
    lowerIndex,
    lowerIndex + 1,
    horizontalCut(lower, board.bottom),
  );
}

void main() {
  test(
    '130 all ten off-grid cut boards reassemble without overlaps or gaps',
    () {
      for (final (index, board) in hexReassemblyBoards.indexed) {
        final first = horizontalCut(hexCutSource(board), board.top);
        final upper = first.singleWhere(
          (p) => p.any((q) => q.dy < board.top - 1e-7),
        );
        final rest = first.singleWhere((p) => p != upper);
        final second = horizontalCut(rest, board.bottom);
        final middle = second.singleWhere(
          (p) => p.any((q) => q.dy < board.bottom - 1e-7),
        );
        final lower = second.singleWhere((p) => p != middle);
        final fits = [
          upper,
          placeHexPiece(middle, 0, false, Offset(-board.middleShift, 0)),
          placeHexPiece(lower, 0, false, Offset(-board.lowerShift, 0)),
        ];
        expect(fillsRegularHexagon(fits), isTrue, reason: 'board $index');
        // A point already lying on a horizontal edge is not enough: the
        // final piece also needs its along-edge displacement corrected.
        const near = Offset(.074, 0);
        final almost = [
          fits[0],
          fits[1],
          [for (final p in fits[2]) p + near],
        ];
        final delta = hexSnapShift(almost, 2);
        expect((delta + near).distance, lessThan(1e-7));
        expect(fillsRegularHexagon([upper, middle, lower]), isFalse);
        expect(
          fillsRegularHexagon([
            fits[0],
            fits[1],
            placeHexPiece(fits[2], math.pi / 7, false, Offset.zero),
          ]),
          isFalse,
        );
        expect(
          fillsRegularHexagon([
            fits[0],
            fits[1],
            ...horizontalCut(rest, board.bottom),
          ]),
          isFalse,
        );
      }
    },
  );

  testWidgets(
    '130 credits the fitted hexagon only after releasing the last piece',
    (t) async {
      t.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(402, 874);
      addTearDown(t.view.reset);
      addTearDown(GamePreset.clear);
      GamePreset.set({'auto': '1'});
      L.useForTest('en', {'check': 'Check'});
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      await t.pumpWidget(MaterialApp(home: HexReassemblyScreen(state: state)));
      await t.pumpAndSettle();
      final parts = await cutFirstHexBoard(t);
      expect(find.text('Check'), findsNothing);
      const progress = 'psygames_${hexReassemblyKey}_level___shared__';
      final board = hexReassemblyBoards.first;
      final field = find.byKey(const ValueKey('hex-reassembly-board'));
      final middle = parts.indexWhere(
        (part) => part.every(
          (p) => p.dy <= board.bottom + 1e-7 && p.dy >= board.top - 1e-7,
        ),
      );
      final lower = parts.indexWhere(
        (part) => part.any((p) => p.dy > board.bottom + 1e-7),
      );
      Future<TestGesture> move(int piece, double delta) async {
        await t.tap(find.byKey(ValueKey('hex-reassembly-piece-$piece')));
        await t.pumpAndSettle();
        expect(state.get(progress), isNull);
        final rect = t.getRect(field);
        final drag = await t.startGesture(rect.center);
        await drag.moveBy(Offset(delta * rect.width / 8, 0));
        await t.pump();
        return drag;
      }

      await (await move(middle, -board.middleShift)).up();
      await t.pumpAndSettle();
      expect(state.get(progress), isNull);
      await (await move(lower, -board.lowerShift)).cancel();
      await t.pumpAndSettle();
      expect(state.get(progress), isNull);
      final drag = await move(lower, -board.lowerShift);
      expect(
        state.get(progress),
        isNull,
        reason: 'A piece in a live gesture does not finish the level',
      );
      await drag.up();
      await t.pumpAndSettle();
      expect(state.get(progress), '2');
    },
  );

  test('130 accepts a bent cut with an interior vertex and rejects a segment leaving the source', () {
    const source = [Offset(0, 0), Offset(4, 0), Offset(4, 4), Offset(0, 4)];
    final split = cutPolygon(source, const [
      Offset(1, 0),
      Offset(1.4, 2),
      Offset(3, 4),
    ])!;
    expect(
      split.fold(0.0, (sum, p) => sum + polygonArea(p)),
      closeTo(16, 1e-7),
    );
    expect(split.map((p) => p.length), [5, 5]);
    expect(
      cutPolygon(source, const [Offset(1, 0), Offset(-1, 2), Offset(3, 4)]),
      isNull,
    );
  });
}
