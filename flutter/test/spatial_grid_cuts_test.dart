import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/spatial_cuts/grid_cuts.dart';
import 'package:psygames_flutter/games/spatial_cuts/screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _layouts = <GridCutMode, List<String>>{
  GridCutMode.fewest: [
    '........1....1...00.',
    '.22.1.2011..00......',
    '...1....1.2221..000.',
    '00....01...01...11..',
    '.....2...22224.3301.4.3.01.4.3.0144.30011.',
    '..001...00211..022311.2233.4..33.44....44.',
    '.2....22...110..1.00',
    '......000..0.1..111.',
    '...3333...3.2.11..02.100002.144442214.....',
    '.334...33044..3.0044...2001..22.11.22.11..',
  ],
  GridCutMode.ten: [
    '....8..9..8..9.44.112377.02366.0.55.',
    '...7..66.799.3344..1.55..10.88..022.',
    '664335..4.25.9982....817...017...0..',
    '...6.....638.55238.442..997110..7..0',
    '99334492234.721155771..5.80.6688006.',
    '333777.0999..022284011184.55584..666',
    '449977409337.0035.21155.22168...6688',
    '.777..99912.000123666123.555.3888444',
    '.1337.119377099455006445.2668822...8',
    '4..785420785420785.20333.111..666999',
  ],
  GridCutMode.corners: [
    '100000000',
    '101111111',
    '2220222121111111',
    '2222011100010000',
    '2211211121112001',
    '3333303023000220002210222',
    '3222233122311113111033110',
    '3311133312333220333203322',
    '1110011000111002210022233',
    '2332222220112001111011110',
  ],
};

Set<CutEdge> cutsFor(GridCutBoard board, String layout) => {
  for (final cell in board.cells)
    for (final adjacent in cutNeighbors(board, cell))
      if (adjacent > cell &&
          board.cells.contains(adjacent) &&
          layout[cell] != layout[adjacent])
        cutEdge(cell, adjacent),
};

void main() {
  for (final (mode, route, gameId, boards) in [
    (GridCutMode.fewest, fewestCutsRoute, fewestCutsLevelKey, fewestCutBoards),
    (GridCutMode.ten, tenCutsRoute, tenCutsLevelKey, tenCutBoards),
    (GridCutMode.corners, cornerCutsRoute, cornerCutsLevelKey, cornerCutBoards),
  ]) {
    test(
      '${mode.name} accepts the authored cut and rejects missing boundaries',
      () {
        expect(boards, hasLength(10));
        for (final (i, board) in boards.indexed) {
          final layout = _layouts[mode]![i];
          final cuts = cutsFor(board, layout);
          expect(gridCutsSolved(mode, board, cuts), isTrue, reason: layout);
          final broken = Set<CutEdge>.of(cuts)..remove(cuts.first);
          expect(gridCutsSolved(mode, board, broken), isFalse, reason: layout);
          expect(gridCutsSolved(mode, board, {...cuts, (-1, 0)}), isFalse);
          if (mode == GridCutMode.fewest) {
            // Congruent equal-area grid pieces must divide the total. No
            // smaller nontrivial count divides these authored silhouettes.
            for (var smaller = 2; smaller < board.target; smaller++) {
              expect(board.cells.length % smaller, isNot(0));
            }
          }
        }
      },
    );

    testWidgets('${mode.name} validates a partition and advances at 312 px', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(312, 680);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      L.useForTest('en', {
        'check': 'Check',
        'spatialCutCheckFailed': 'Try another cut',
      });
      final state = await SharedState.open();
      await tester.pumpWidget(
        MaterialApp(home: HybridApp.native[route]!(state)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pumpAndSettle();
      final check = find.byKey(const ValueKey('spatial-cut-check'));
      expect(check, findsNothing);
      if (mode == GridCutMode.fewest) {
        await tester.tap(find.byKey(const ValueKey('spatial-cut-8')));
        await tester.tap(find.byKey(const ValueKey('spatial-cut-13')));
        await tester.pumpAndSettle();
        expect(find.text('Try another cut'), findsNothing);
        expect(state.get('psygames_${gameId}_level___shared__'), isNull);
        await tester.tap(find.byTooltip(L.t('btn_undo')));
        await tester.pumpAndSettle();
      }
      final cuts = cutsFor(boards.first, _layouts[mode]!.first);
      int? selected;
      for (final (a, b) in cuts) {
        if (selected != a) {
          if (selected != null &&
              cutNeighbors(boards.first, selected).contains(a)) {
            await tester.tap(find.byKey(ValueKey('spatial-cut-$selected')));
            await tester.pumpAndSettle();
          }
          await tester.tap(find.byKey(ValueKey('spatial-cut-$a')));
          await tester.pumpAndSettle();
        }
        expect(state.get('psygames_${gameId}_level___shared__'), isNull);
        await tester.tap(find.byKey(ValueKey('spatial-cut-$b')));
        await tester.pumpAndSettle();
        selected = b;
      }
      expect(state.get('psygames_${gameId}_level___shared__'), '2');
    });
  }
}
