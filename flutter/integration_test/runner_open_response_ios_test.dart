import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/runner/open_response_hud.dart';
import 'package:psygames_flutter/games/runner/open_response_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/story_recall/model.dart';

import 'runner_followup_ios_test.dart' show drive, result, seek;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

Future<T> open<T extends OpenResponseRunner>(
  WidgetTester tester,
  String slug,
) async {
  await openPilot(tester, slug, waitForSteering: false);
  final hud = find.byType(OpenResponseHud);
  await until(tester, hud);
  return tester.widget<OpenResponseHud>(hud).run as T;
}

Future<void> write(WidgetTester tester, String draft) async {
  await tester.tap(key('runner-open-editor').hitTestable());
  await until(tester, key('runner-open-input').hitTestable());
  await tester.enterText(key('runner-open-input'), draft);
  await tester.tap(key('runner-open-keep').hitTestable());
  await until(tester, key('runner-open-draft'));
  await tester.pump(const Duration(milliseconds: 250));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Story: play arithmetic and submit two original free-text recalls',
    (tester) async {
      final run = await open<StoryRecallRoad>(tester, 'story-recall');
      expect(key('runner-story-text'), findsOneWidget);
      await drive(tester, run, 1, realtime: true);
      expect(key('runner-story-text'), findsNothing);
      expect(key('runner-story-math'), findsOneWidget);
      await drive(tester, run, run.choices.indexOf(run.math.answer));
      expect(run.mathHits, 1);
      await drive(tester, run, 3);
      final words = storyKeys(run.story.keywordsFor(run.lang));
      await write(tester, words.first);
      expect(run.immediate, 0);
      await drive(tester, run, 1);
      expect(run.immediate, 1);
      expect(run.draft, isEmpty);
      await seek(
        tester,
        run,
        () => run.stage == StoryRoadStage.recallAgain,
        steps: 12000,
      );
      await write(tester, words.join(' '));
      await drive(tester, run, 1);
      expect(run.delayed, words.length);
      await result(tester);
      expect(key('runner-story-result'), findsOneWidget);
    },
  );

  testWidgets(
    'Fluency: keypad-free road response, reject repeat, close draft on timeout',
    (tester) async {
      final run = await open<PhonemicFluencyRoad>(tester, 'phonemic-fluency');
      final word = '${run.letter.toLowerCase()}ора';
      await write(tester, word);
      expect(run.score, 0);
      await drive(tester, run, 1, realtime: true);
      expect(run.score, 1);
      await write(tester, word);
      await drive(tester, run, 1);
      expect(run.summary.repetitions, 1);
      await tester.tap(key('runner-open-editor').hitTestable());
      await until(tester, key('runner-open-input').hitTestable());
      await tester.enterText(
        key('runner-open-input'),
        '${run.letter.toLowerCase()}оре',
      );
      await seek(tester, run, () => run.elapsed >= 59.7, steps: 8000);
      for (var i = 0; i < 10 && run.phase == RunnerPhase.running; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      expect(run.phase, RunnerPhase.passed);
      await result(tester);
      expect(key('runner-open-input'), findsNothing);
      expect(key('runner-fluency-result'), findsOneWidget);
      expect(run.score, 1);
    },
  );
}
