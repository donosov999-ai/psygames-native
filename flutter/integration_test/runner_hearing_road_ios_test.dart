import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/runner/hearing_road.dart';
import 'package:psygames_flutter/games/runner/hearing_road_hud.dart';
import 'package:psygames_flutter/shell/l10n.dart';

import '../test/runner_hearing_road_test.dart' show dictationInput;
import 'runner_followup_ios_test.dart' show drive, result, seek;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_open_response_ios_test.dart' show write;
import 'runner_pilot_native_test.dart' show key, until;

Future<T> open<T extends HearingRoad>(WidgetTester tester, String slug) async {
  await openPilot(tester, slug, waitForSteering: false);
  final hud = find.byType(HearingRoadHud);
  await until(tester, hud);
  return tester.widget<HearingRoadHud>(hud).run as T;
}

Future<void> heard(WidgetTester tester, HearingRoad run) async {
  final watch = Stopwatch()..start();
  while (!run.inputUnlocked && watch.elapsed.inSeconds < 20) {
    await tester.pump(const Duration(milliseconds: 80));
    final status = key('runner-hearing-error');
    if (status.evaluate().isNotEmpty) {
      fail('Playback failed at prompt ${run.promptId}: ${run.runtimeType}');
    }
  }
  expect(
    run.inputUnlocked,
    isTrue,
    reason: 'actual native playback must finish',
  );
  await tester.pump();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  for (final slug in ['chinese-tones', 'pseudoword-echo']) {
    testWidgets(
      '$slug: native playback unlocks each original station and choices pass the level',
      (tester) async {
        final run = await open<HearingChoiceRoad>(tester, slug);
        expect(key('runner-pilot-lane-0'), findsNothing);
        for (var i = 0; i < run.possible; i++) {
          await heard(tester, run);
          if (slug == 'chinese-tones') expect(run.speech!.asset, isNotNull);
          await drive(tester, run, run.trial.answer, realtime: i == 0);
        }
        expect(run.score, 8);
        await result(tester);
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );
  }

  testWidgets(
    'Dictation: all four audible phrases typed and driven through short gates',
    (tester) async {
      final run = await open<DictationRoad>(tester, 'dictation');
      expect(key('runner-open-editor'), findsNothing);
      for (var i = 0; i < run.possible; i++) {
        await heard(tester, run);
        final before = run.typing.pos;
        await write(tester, dictationInput(run));
        expect(run.typing.pos, before);
        while (run.index == i) {
          expect(run.draft, isNotEmpty);
          await drive(tester, run, 1, realtime: run.road.nextRow == 0);
        }
      }
      expect(run.metrics.accuracy, 100);
      await result(tester);
      expect(key('runner-dictation-result'), findsOneWidget);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  testWidgets(
    'Rhythm: genuine audio sample, timed pad and physical confirmation',
    (tester) async {
      final run = await open<RhythmRoad>(tester, 'rhythm-pitch');
      expect(key('runner-rhythm-tap'), findsNothing);
      await heard(tester, run);
      final time = run.elapsed;
      for (final beat in run.round.beats) {
        await seek(
          tester,
          run,
          () => run.elapsed >= time + beat.onsetMs / 1000,
        );
        await tester.tap(key('runner-rhythm-tap').hitTestable());
      }
      expect(run.taps, run.round.beatCount);
      await tester.tap(find.byTooltip(L.t('runnerPilotPause')));
      await until(tester, key('runner-pilot-start').hitTestable());
      await tester.pump(const Duration(milliseconds: 240));
      await tester.tap(key('runner-pilot-start').hitTestable());
      await heard(tester, run);
      expect(
        run.taps,
        run.round.beatCount,
        reason: 'pause preserves timed answers',
      );
      await drive(tester, run, 1, realtime: true);
      expect(run.score, greaterThanOrEqualTo(70));
      await result(tester);
    },
  );
}
