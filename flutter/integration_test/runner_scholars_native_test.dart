import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/runner/scholars_runner.dart';
import 'package:psygames_flutter/games/scholars_mate/deck.dart';
import 'package:psygames_flutter/games/scholars_mate/screen.dart'
    show scholarsSquareIndex;
import 'package:psygames_flutter/shell/l10n.dart';

import '../test/runner_scholars_test.dart'
    show runnerMate, runnerWrongChessMove;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

Finder _position(int index) => find.byWidgetPredicate(
  (w) =>
      w is Text &&
      w.key == const Key('runner-scholars-clock') &&
      (w.data?.startsWith('${index + 1} / 8') ?? false),
  description: 'chess position ${index + 1}',
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'real chess board: timeout, legal wrong move, six native matings',
    (tester) async {
      final run = ScholarsRunner(await ScholarsCorpus.load(), 174);
      await openPilot(tester, 'scholars');
      await until(tester, _position(0));
      expect(
        tester.widget<OutlinedButton>(key('runner-pilot-lane-0')).onPressed,
        isNull,
      );
      await tester.tap(find.byTooltip(L.t('runnerPilotPause')));
      await until(tester, key('runner-pilot-start').hitTestable());
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(key('runner-pilot-start').hitTestable());
      await until(tester, find.text(L.t('runnerScholarsTimeout')), seconds: 30);
      for (var i = 1; i < run.deck.length; i++) {
        await until(tester, _position(i));
        final puzzle = run.deck[i];
        final mate = runnerMate(puzzle);
        final move = i == 1
            ? runnerWrongChessMove(puzzle, mate.substring(0, 2))
            : mate;
        final source = scholarsSquareIndex(
          move.substring(0, 2),
          whiteBottom: run.whiteBottom,
        );
        await tester.tap(key('runner-scholar-cell-$source'));
        await tester.pump();
        final to = move.substring(2, 4);
        final lane = find.ancestor(
          of: find.text(to),
          matching: find.byWidgetPredicate(
            (w) =>
                w is OutlinedButton &&
                w.key.toString().contains('runner-pilot-lane-'),
          ),
        );
        for (var n = 0; n < 12 && lane.evaluate().isEmpty; n++) {
          expect(key('runner-scholars-page'), findsOneWidget);
          await tester.tap(key('runner-scholars-page'));
          await tester.pump();
        }
        expect(lane, findsOneWidget);
        await tester.tap(lane);
        await until(tester, key('runner-scholars-verdict'));
        final label = tester.widget<Text>(key('runner-scholars-verdict')).data!;
        expect(label, startsWith(i == 1 ? '×' : '✓'));
      }
      await until(tester, find.text(L.t('runnerPilotPassed')));
      expect(tester.widget<Text>(key('runner-pilot-score')).data, '6/8');
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
