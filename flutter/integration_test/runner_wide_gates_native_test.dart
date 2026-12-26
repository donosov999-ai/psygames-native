import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/runner/schulte_runner.dart';
import 'package:psygames_flutter/games/runner/stroop_runner.dart';
import 'package:psygames_flutter/games/stroop/screen.dart' show stroopWord;
import 'package:psygames_flutter/shell/l10n.dart';

import '../test/runner_counting_new_test.dart' show tickCounting;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

const _timeout = Timeout(Duration(minutes: 3));

Finder _readout(String id, String text) => find.byWidgetPredicate(
  (w) => w is Text && w.key == ValueKey(id) && w.data == text,
  description: '$id = $text',
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Schulte: all 25 real cells, wrong row retry, five native columns',
    (tester) async {
      final model = SchulteRunner(174);
      await openPilot(tester, 'schulte');
      expect(key('runner-schulte-table'), findsOneWidget);
      for (var i = 0; i < 5; i++) {
        expect(
          tester.widget<OutlinedButton>(key('runner-pilot-lane-$i')).onPressed,
          isNull,
        );
      }
      Future<void> cross(int row, int column) async {
        await tester.tap(key('runner-schulte-row-$row'));
        await tester.pump();
        final button = key('runner-pilot-lane-$column');
        expect(tester.widget<OutlinedButton>(button).onPressed, isNotNull);
        await tester.tap(button);
        await tester.pump();
      }

      Finder target(int n, int errors) => _readout(
        'runner-schulte-target',
        '${L.t('runnerSchulteFind')}: $n · ${L.t('errors')}: $errors',
      );
      await until(tester, target(1, 0));
      final firstRow = model.cells.indexOf(1) ~/ 5;
      await cross((firstRow + 1) % 5, 4);
      await until(tester, target(1, 1));
      for (var n = 1; n <= 25; n++) {
        await until(tester, target(n, 1));
        final index = model.cells.indexOf(n);
        await cross(index ~/ 5, index % 5);
      }
      await until(tester, find.text(L.t('runnerPilotPassed')));
      expect(tester.widget<Text>(key('runner-pilot-score')).data, '25/25');
      expect(tester.takeException(), isNull);
    },
    timeout: _timeout,
  );

  testWidgets('Stroop: all four real ink colours, no carry-over, 17 of 20', (
    tester,
  ) async {
    await L.load('ru');
    final model = StroopRunner(174, label: stroopWord)..resume();
    await openPilot(tester, 'stroop');
    for (var i = 0; i < 20; i++) {
      final stimulus = model.stimulus!;
      await until(
        tester,
        _readout('runner-stroop-stimulus', stroopWord(stimulus.word)),
      );
      final text = tester.widget<Text>(key('runner-stroop-stimulus'));
      expect(
        text.style!.color!.toARGB32(),
        0xff000000 | int.parse(stimulus.ink.hex.substring(1), radix: 16),
      );
      for (var column = 0; column < 4; column++) {
        expect(key('runner-pilot-lane-$column'), findsOneWidget);
      }
      final correct = model.question!.correctLane;
      if (i != 1) {
        final lane = i < 3 ? (correct + 1) % 4 : correct;
        await tester.tap(key('runner-pilot-lane-$lane'));
        model.choose(lane);
      }
      tickCounting(model, 3.5);
      // Match the exact HUD progress and word, even when consecutive stimuli
      // happen to spell the same colour.
      if (i > 2) {
        await until(
          tester,
          _readout('runner-pilot-score', '${model.score}/20'),
        );
      } else {
        await until(tester, key('runner-cue-gateWrong'));
        final gone = Stopwatch()..start();
        while (key('runner-cue-gateWrong').evaluate().isNotEmpty &&
            gone.elapsed < const Duration(seconds: 2)) {
          await tester.pump(const Duration(milliseconds: 75));
        }
      }
    }
    await until(tester, find.text(L.t('runnerPilotPassed')));
    expect(tester.widget<Text>(key('runner-pilot-score')).data, '17/20');
    expect(tester.takeException(), isNull);
  }, timeout: _timeout);
}
