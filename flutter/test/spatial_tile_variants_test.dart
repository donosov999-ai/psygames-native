import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/spatial_lab/hex_arrows.dart';
import 'package:psygames_flutter/games/spatial_lab/tile_variants.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<(int, int)>? tileSolution(TileVariant variant, TileBoard board) {
  final open = [(board.initial, <(int, int)>[])];
  final seen = {board.initial.join(',')};
  for (var i = 0; i < open.length; i++) {
    final (tiles, path) = open[i];
    if (tileVariantSolved(variant, board, tiles)) return path;
    for (var a = 0; a < tiles.length; a++) {
      for (var b = a + 1; b < tiles.length; b++) {
        if (!tileSwapAllowed(variant, board, tiles, a, b)) continue;
        final next = tileSwap(tiles, a, b);
        if (seen.add(next.join(','))) open.add((next, [...path, (a, b)]));
      }
    }
  }
  return null;
}

Iterable<String> arrowOptions(HexArrowBoard board, String start) sync* {
  for (var cell = 0; cell < start.length; cell++) {
    if (arrowRing(board, cell) == null) continue;
    for (var turn = 1; turn <= 5; turn++) {
      yield rotateHexArrows(board, start, cell, turn)!;
    }
  }
}

int? arrowDistance(HexArrowBoard board) {
  final distance = <String, int>{
    for (var d = 0; d < 6; d++) '$d' * board.start.length: 0,
  };
  Set<String> layer = distance.keys.toSet();
  for (var depth = 1; depth <= 2; depth++) {
    final next = {for (final from in layer) ...arrowOptions(board, from)}
      ..removeAll(distance.keys);
    for (final candidate in next) {
      distance[candidate] = depth;
    }
    layer = next;
  }
  layer = {board.start};
  final seen = {board.start};
  int? best;
  for (var depth = 0; depth <= 3; depth++) {
    for (final candidate in layer) {
      final remaining = distance[candidate];
      if (remaining != null && (best == null || depth + remaining < best)) {
        best = depth + remaining;
      }
    }
    layer = {for (final from in layer) ...arrowOptions(board, from)}
      ..removeAll(seen);
    seen.addAll(layer);
  }
  return best;
}

void main() {
  for (final variant in TileVariant.values) {
    final boards = variant == TileVariant.pipe ? slidePipeBoards : keypadBoards;
    final route = variant == TileVariant.pipe ? slidePipeRoute : keypadRoute;
    final lane = variant == TileVariant.pipe
        ? slidePipeLevelKey
        : keypadLevelKey;
    test('${variant.name} has 10 boards with exact shortest solutions', () {
      expect(boards, hasLength(10));
      for (final board in boards) {
        expect(tileSolution(variant, board), hasLength(board.minimum));
      }
    });
    testWidgets('${variant.name} saves a win at 312 px', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(312, 680);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      L.useForTest('en', {});
      final state = await SharedState.open();
      await tester.pumpWidget(
        MaterialApp(home: HybridApp.native[route]!(state)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pumpAndSettle();
      final board = boards.first;
      if (variant == TileVariant.keypad) {
        final field = find.byKey(const ValueKey('keypad-field'));
        final hint = find.byKey(const ValueKey('keypad-inline-rule'));
        final first = find.byKey(const ValueKey('tile-variant-0'));
        final invalid = find.byKey(const ValueKey('tile-variant-1'));
        expect(tester.getSize(field).width, 246);
        expect(tester.getCenter(field).dx, closeTo(156, 1));
        expect(
          tester.getRect(hint).top,
          greaterThanOrEqualTo(tester.getRect(field).bottom),
        );
        await tester.tap(first);
        await tester.pump();
        await tester.tap(invalid);
        await tester.pumpAndSettle();
        expect(tester.widget<TileVariantField>(field).tiles, board.initial);
        expect(tester.widget<TileVariantField>(field).selected, 0);
        expect(tester.widget<TileVariantField>(field).rejected, 1);
        expect(state.get('psygames_${lane}_level___shared__'), isNot('2'));
        await tester.tap(first);
        await tester.pumpAndSettle();
        expect(tester.widget<TileVariantField>(field).rejected, isNull);
      }
      var tiles = board.initial;
      for (final (a, b) in tileSolution(variant, board)!) {
        final taps = variant == TileVariant.pipe
            ? [tiles[a] < 0 ? b : a]
            : [a, b];
        for (final cell in taps) {
          await tester.tap(find.byKey(ValueKey('tile-variant-$cell')));
          await tester.pumpAndSettle();
        }
        tiles = tileSwap(tiles, a, b);
      }
      expect(state.get('psygames_${lane}_level___shared__'), '2');
    });
  }

  test('076 rotates the seven arrows and all 10 minima are exact', () {
    expect(hexArrowBoards, hasLength(10));
    for (final board in hexArrowBoards) {
      expect(arrowDistance(board), board.minimum, reason: board.start);
      expect(arrowRing(board, 0), isNull);
    }
  });

  testWidgets('076 rotates a selected group and records a victory at 312 px', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(312, 680);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    L.useForTest('ru', {});
    final state = await SharedState.open();
    final board = hexArrowBoards.first;
    await tester.pumpWidget(
      MaterialApp(home: HybridApp.native[hexArrowsRoute]!(state)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('hex-arrows-4')));
    await tester.pumpAndSettle();
    final turn = [1, 2, 3, 4, 5].firstWhere(
      (n) => hexArrowsAligned(rotateHexArrows(board, board.start, 4, n)!),
    );
    await tester.tap(find.byKey(ValueKey('hex-arrows-turn-$turn')));
    await tester.pumpAndSettle();
    expect(state.get('psygames_${hexArrowsLevelKey}_level___shared__'), '2');
  });
}
