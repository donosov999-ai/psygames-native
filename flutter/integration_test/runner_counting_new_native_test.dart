import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/runner/pattern_runner.dart';
import 'package:psygames_flutter/games/runner/scale_runner.dart';
import 'package:psygames_flutter/shell/l10n.dart';

import '../test/runner_counting_new_test.dart' show tickCounting;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

const _timeout = Timeout(Duration(minutes: 3));

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'patterns keep the runway still until ten explicit gate choices',
    (tester) async {
      final model = PatternRunner('174')..resume();
      await openPilot(tester, 'pattern');
      final list = key('runner-pattern-sequence');
      await until(tester, list);

      Finder row() {
        final terms = model.current!.items.map((n) => '$n').join(' ');
        return find.byWidgetPredicate(
          (w) =>
              w is Row &&
              w.key == const Key('runner-pattern-sequence') &&
              w.children
                      .whereType<Container>()
                      .map((c) => (c.child as Text).data)
                      .join(' ') ==
                  '$terms ?',
          description: 'pattern row $terms',
        );
      }

      for (var i = 0; i < 10; i++) {
        await until(tester, row());
        if (i == 1) {
          final watch = Stopwatch()..start();
          while (watch.elapsed < const Duration(seconds: 3)) {
            await tester.pump(const Duration(milliseconds: 75));
          }
          expect(row(), findsOneWidget, reason: 'no carried-over lane answer');
        }
        final q = model.question!;
        final lane = i < 3 ? (q.correctLane + 1) % 3 : q.correctLane;
        final button = key('runner-pilot-lane-$lane');
        expect(
          find.descendant(of: button, matching: find.text(q.choices[lane])),
          findsOneWidget,
        );
        await tester.tap(button);
        model.choose(lane);
        tickCounting(model, 2.4);
      }
      await until(tester, find.text(L.t('runnerPilotPassed')));
      expect(tester.widget<Text>(key('runner-pilot-score')).data, '7/10');
      expect(tester.takeException(), isNull);
    },
    timeout: _timeout,
  );

  testWidgets('scale takes continuous touch estimates at the native crossing', (
    tester,
  ) async {
    final model = ScaleRunner('math-slider-1');
    await openPilot(tester, 'scale');
    final slider = key('runner-scale-slider');
    final depart = key('runner-scale-depart');
    await until(tester, slider);
    expect(tester.widget<FilledButton>(depart).onPressed, isNull);
    for (final (i, q) in model.questions.indexed) {
      await until(tester, key('runner-scale-question-$i'));
      final fraction = (q.answer - q.scale.min) / q.scale.width;
      final position = i == 0 ? (fraction < .5 ? .96 : .04) : fraction;
      final rect = tester.getRect(slider);
      final offset = position.clamp(.01, .99) * (rect.width - 36);
      await tester.tapAt(Offset(rect.left + 18 + offset, rect.center.dy));
      await tester.pump();
      expect(tester.widget<FilledButton>(depart).onPressed, isNotNull);
      await tester.tap(depart);
      await until(tester, key('runner-scale-feedback'));
      final feedback = tester.widget<Text>(key('runner-scale-feedback')).data!;
      final accuracy = int.parse(
        RegExp(r'(\d+)%$').firstMatch(feedback)!.group(1)!,
      );
      expect(accuracy, i == 0 ? lessThan(80) : greaterThanOrEqualTo(95));
      if (i == 0) {
        expect(tester.widget<Text>(key('runner-pilot-score')).data, '0/100');
      }
    }
    await until(tester, find.text(L.t('runnerPilotPassed')));
    expect(tester.takeException(), isNull);
  }, timeout: _timeout);
}
