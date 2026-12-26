import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/shell/l10n.dart';

import '../test/fixtures/runner_sokoban_path.dart';
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Sokoban uses native board, rejects walls, undoes and wins full board',
    (tester) async {
      await openPilot(tester, 'sokoban');
      final board = key('runner-sokoban-board');
      await until(tester, board);
      SokobanArt art() =>
          (tester.widget<CustomPaint>(board).painter as PuzzlePainter)
              .sokobanArt!;
      Finder moves(int n) => find.byWidgetPredicate(
        (w) =>
            w is Text &&
            w.key == const Key('runner-sokoban-moves') &&
            w.data == '${L.t('runnerSokobanMoves')}: $n',
        description: 'Sokoban moves $n',
      );
      Future<void> choose(int lane) async {
        await tester.tap(key('runner-pilot-lane-$lane'));
        await tester.pump();
      }

      expect(art().tiles, hasLength(20));
      final intro = art();
      await choose(0);
      await until(tester, key('runner-cue-gateWrong'));
      expect(moves(0), findsOneWidget);
      expect(art().tiles.map((c) => c.marks), intro.tiles.map((c) => c.marks));
      await choose(3);
      await until(tester, key('runner-cue-checkpoint'));
      expect(key('runner-sokoban-intro'), findsNothing);
      expect(art().tiles, hasLength(80));
      await choose(runnerSokobanLane[runnerSokobanPath[0]]!);
      await until(tester, moves(1));
      await tester.tap(key('runner-sokoban-undo'));
      await until(tester, moves(0));

      for (final (i, arrow) in runnerSokobanPath.split('').indexed) {
        await choose(runnerSokobanLane[arrow]!);
        if (i + 1 < runnerSokobanPath.length) await until(tester, moves(i + 1));
      }
      await until(tester, find.text(L.t('runnerPilotPassed')));
      final tally = tester
          .widget<Text>(key('runner-pilot-score'))
          .data!
          .split('/');
      expect(tally.first, tally.last);
      expect(int.parse(tally.first), greaterThan(1));
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );
}
