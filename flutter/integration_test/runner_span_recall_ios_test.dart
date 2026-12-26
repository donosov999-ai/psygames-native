import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/span_recall_road.dart';
import 'package:psygames_flutter/games/runner/span_recall_road_hud.dart';

import 'runner_followup_ios_test.dart' show drive, result, seek;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

Future<T> open<T extends SpanRecallRoad>(
  WidgetTester tester,
  String slug,
) async {
  await openPilot(tester, slug, waitForSteering: false);
  final hud = find.byType(SpanRecallRoadHud);
  await until(tester, hud);
  return tester.widget<SpanRecallRoadHud>(hud).run as T;
}

Future<void> tap(WidgetTester tester, String target) async {
  final action = key(target).hitTestable();
  expect(action, findsOneWidget);
  await tester.tap(action);
  await tester.pump();
}

Future<void> crossToken(
  WidgetTester tester,
  SpanRecallRoad run,
  String token,
) async {
  for (var i = 0; i < run.pageCount && !run.pageChoices.contains(token); i++) {
    await tap(tester, 'runner-span-next');
  }
  expect(run.pageChoices, contains(token));
  await drive(tester, run, run.pageChoices.indexOf(token));
  expect(run.draft.last, token);
  expect(run.recallErrors, isNull);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Reading Span reads three authentic sentences then drives a whole answer row',
    (tester) async {
      final run = await open<ReadingSpanRoad>(tester, 'reading-span');
      final remembered = <String>[];
      for (var i = 0; i < run.possible; i++) {
        final visible = tester.widget<Text>(key('runner-span-stimulus')).data!;
        final sentence = run.pool.firstWhere(
          (sentence) => sentence.text('ru') == visible,
        );
        remembered.add(sentence.last('ru').toLowerCase().trim());
        await drive(
          tester,
          run,
          sentence.ok == (i != 0) ? 0 : 2,
          realtime: i == 0,
        );
      }
      expect(key('runner-span-stimulus'), findsNothing);
      expect(find.text('Вспомните последние слова по порядку'), findsOneWidget);
      for (final word in remembered) {
        await crossToken(tester, run, word);
      }
      await tap(tester, 'runner-span-undo');
      expect(run.draft, remembered.take(2));
      await crossToken(tester, run, remembered.last);
      await tap(tester, 'runner-span-send');
      expect(run.phase, RunnerPhase.running);
      await drive(tester, run, 1);
      expect(run.phase, RunnerPhase.passed);
      await result(tester);
      expect(find.textContaining('Смысл: 2/3 · Слова: 3/3'), findsOneWidget);
    },
  );

  testWidgets(
    'OSpan letter reveal locks steering and full alphabet crosses independently of arithmetic',
    (tester) async {
      final run = await open<OspanRoad>(tester, 'ospan');
      final remembered = <String>[];
      for (var i = 0; i < run.possible; i++) {
        expect(key('runner-span-revealed'), findsNothing);
        final equation = tester.widget<Text>(key('runner-span-stimulus')).data!;
        expect(equation, contains(' = '));
        await drive(tester, run, run.correctJudgment ? 2 : 0, realtime: i == 0);
        final token = tester.widget<Text>(key('runner-span-revealed')).data!;
        remembered.add(token);
        expect(key('runner-pilot-lane-0'), findsNothing);
        await seek(tester, run, () => run.visibleToken == null);
        expect(key('runner-span-revealed'), findsNothing);
      }
      expect(run.bank.length, 20);
      expect(run.pageCount, 5);
      for (final token in remembered) {
        await crossToken(tester, run, token);
      }
      await tap(tester, 'runner-span-send');
      await drive(tester, run, 1);
      await result(tester);
      expect(find.textContaining('Счёт: 0/3 · Буквы: 3/3'), findsOneWidget);
    },
  );
}
