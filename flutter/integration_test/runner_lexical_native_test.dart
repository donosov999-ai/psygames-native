import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/runner/lexical_runner.dart';
import 'package:psygames_flutter/shell/l10n.dart';

import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'English lexical runner waits for native crossing on all 14 words',
    (tester) async {
      final trials = await LexicalRunner.loadTrials('174');
      await openPilot(tester, 'lexical');
      Finder prompt(String word) => find.byWidgetPredicate(
        (w) =>
            w is Text &&
            w.key == const Key('runner-pilot-prompt') &&
            w.data == word,
        description: 'lexical prompt $word',
      );
      for (final (i, trial) in trials.indexed) {
        await until(tester, prompt(trial.text));
        expect(
          tester.widget<OutlinedButton>(key('runner-pilot-lane-1')).onPressed,
          isNull,
        );
        if (i != 1) {
          final right = trial.isWord ? 0 : 2;
          await tester.tap(
            key('runner-pilot-lane-${i == 0 ? 2 - right : right}'),
          );
        }
      }
      await until(tester, find.text(L.t('runnerPilotPassed')));
      expect(tester.widget<Text>(key('runner-pilot-score')).data, '12/14');
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
