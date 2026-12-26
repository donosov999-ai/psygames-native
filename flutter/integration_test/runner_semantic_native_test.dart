import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/runner/semantic_runner.dart';
import 'package:psygames_flutter/games/semantic_sort/screen.dart'
    show semanticCategoryName;
import 'package:psygames_flutter/shell/l10n.dart';

import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'word sorting ships ten words to real categories and waits between them',
    (tester) async {
      final rounds = await SemanticRunner.loadRounds('174');
      await openPilot(tester, 'semantic');
      Finder word(String s) => find.byWidgetPredicate(
        (w) =>
            w is Text &&
            w.key == const Key('runner-pilot-prompt') &&
            w.data == s,
        description: 'word $s',
      );
      for (final (i, row) in rounds.indexed) {
        await until(tester, word(row.word));
        expect(
          tester.widget<OutlinedButton>(key('runner-pilot-lane-1')).onPressed,
          isNull,
        );
        if (i == 1) {
          final hold = Stopwatch()..start();
          while (hold.elapsed < const Duration(seconds: 2)) {
            await tester.pump(const Duration(milliseconds: 75));
          }
          expect(word(row.word), findsOneWidget);
        }
        final correct = row.cats.indexOf(row.correctCat);
        final chosen = i < 2 ? 1 - correct : correct;
        final gate = key('runner-pilot-lane-${chosen * 2}');
        expect(
          find.descendant(
            of: gate,
            matching: find.text(semanticCategoryName(row.cats[chosen])),
          ),
          findsOneWidget,
        );
        await tester.tap(gate);
      }
      await until(tester, find.text(L.t('runnerPilotPassed')));
      expect(tester.widget<Text>(key('runner-pilot-score')).data, '8/10');
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
