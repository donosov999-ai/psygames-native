import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/runner/native_board_runner.dart';
import 'package:psygames_flutter/games/runner/native_board_runner_hud.dart';
import 'package:psygames_flutter/shell/l10n.dart';

import '../test/fixtures/runner_native_board_paths.dart';
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  for (final kind in NativeBoardKind.values) {
    testWidgets('${kind.mode} completes its authored board through 3D gates', (
      tester,
    ) async {
      await openPilot(tester, kind.slug);
      expect(L.t(kind.titleKey), isNot(kind.titleKey));
      expect(L.t(kind.descriptionKey), isNot(kind.descriptionKey));
      await until(tester, key('runner-native-board'));
      final run = tester
          .widget<NativeBoardRunnerHud>(find.byType(NativeBoardRunnerHud))
          .run;
      expect(run.cells, hasLength(kind.rows * kind.cols));
      final initial = run.cells.toList();
      final buttons = switch (kind) {
        NativeBoardKind.flood => 3,
        NativeBoardKind.fifteen => 4,
        _ => kind.cols,
      };
      expect(key('runner-pilot-lane-${buttons - 1}'), findsOneWidget);
      expect(key('runner-pilot-lane-$buttons'), findsNothing);
      expect(run.moves, 0);
      await tester.pump(const Duration(seconds: 1));
      expect(run.moves, 0);
      expect(run.road.nextRow, 0);
      await tester.tap(find.byTooltip(L.t('runnerPilotPause')));
      await until(tester, find.text(L.t('runnerPilotResume')));
      await tester.pump(const Duration(seconds: 1));
      expect(run.moves, 0);
      expect(run.cells, initial);
      await tester.tap(key('runner-pilot-start'));
      await until(tester, key('runner-native-board'));
      if (kind.usesRows) {
        expect(
          tester.widget<OutlinedButton>(key('runner-pilot-lane-0')).onPressed,
          isNull,
        );
      }

      Future<void> cross(int action, {bool won = false}) async {
        var lane = action;
        if (kind.usesRows) {
          await tester.tap(key('runner-native-row-${action ~/ kind.cols}'));
          await tester.pump();
          lane = action % kind.cols;
        } else if (kind == NativeBoardKind.fifteen) {
          lane = run.question!.choices.indexOf('$action');
          expect(lane, greaterThanOrEqualTo(0));
        }
        final previous = run.road.nextRow;
        await tester.tap(key('runner-pilot-lane-$lane'));
        for (
          var frame = 0;
          frame < 35 && previous == run.road.nextRow;
          frame++
        ) {
          await tester.pump(const Duration(milliseconds: 75));
        }
        expect(run.road.nextRow, previous + 1);
        if (won) await until(tester, find.text(L.t('runnerPilotPassed')));
      }

      final path = switch (kind) {
        NativeBoardKind.flood => runnerFloodPath,
        NativeBoardKind.sameGame => runnerSameGamePath,
        NativeBoardKind.fifteen => runnerFifteenPath,
        NativeBoardKind.flip => runnerFlipPath,
      };
      if (kind == NativeBoardKind.sameGame || kind == NativeBoardKind.flood) {
        await cross(kind == NativeBoardKind.sameGame ? 0 : run.cells.first - 2);
        expect(run.moves, 0);
        expect(run.cells, initial);
      }
      await cross(kind == NativeBoardKind.fifteen ? 4 : path.first);
      expect(run.cells, isNot(initial));
      expect(run.moves, 1);
      await tester.tap(key('runner-native-undo'));
      await tester.pump();
      expect(run.cells, initial);
      expect(run.moves, 0);
      for (final (i, action) in path.indexed) {
        await cross(action, won: i == path.length - 1);
        expect(run.moves, i + 1);
      }
      expect(run.score, run.possible);
      expect(tester.takeException(), isNull);
    });
  }
}
