import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/runner/reading_runner.dart';

import 'runner_followup_ios_test.dart' show drive, open, result, seek;
import 'runner_pilot_native_test.dart' show key;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Anagrams: letters, auto advance, real skip and final result', (
    tester,
  ) async {
    final run = await open<AnagramRunner>(tester, 'anagrams');
    final words = <String>{};
    while (run.completed < run.possible) {
      expect(words.add(run.word.target), isTrue);
      if (run.completed == 1) {
        final z = run.road.z;
        await tester.tap(key('runner-anagram-skip'));
        expect(run.completed, 2);
        expect(run.road.z, z);
        await tester.pump();
        continue;
      }
      for (final (index, letter) in run.word.target.runes.indexed) {
        final lane = run.question!.choices.indexOf(String.fromCharCode(letter));
        await drive(
          tester,
          run,
          lane,
          realtime: run.completed == 0 && index == 0,
        );
        if (index == 0) {
          expect(run.assembled.runes, [letter]);
          expect(
            tester
                .widget<OutlinedButton>(key('runner-pilot-lane-$lane'))
                .onPressed,
            isNull,
          );
        }
      }
      if (run.completed < run.possible) {
        await seek(tester, run, () => run.inputUnlocked);
      }
    }
    expect(run.score, 9);
    await result(tester);
  });

  testWidgets('Read the Emotion: actual bundled eyes, four gates, real score', (
    tester,
  ) async {
    final run = await open<EmotionRunner>(tester, 'rmet');
    final image = key('runner-emotion-image');
    for (var index = 0; index < run.possible; index++) {
      expect(image, findsOneWidget);
      final provider = tester.widget<Image>(image).image as AssetImage;
      expect(provider.assetName, 'assets/rmet/${run.session.currentFile}');
      for (var lane = 0; lane < 4; lane++) {
        expect(key('runner-pilot-lane-$lane').hitTestable(), findsOneWidget);
      }
      final answer = run.question!.correctLane;
      await drive(
        tester,
        run,
        index >= 3 ? answer : (answer + 1) % 4,
        realtime: index == 0,
      );
      if (!run.session.finished) {
        expect(run.inputUnlocked, isFalse);
        await seek(tester, run, () => run.inputUnlocked);
      }
    }
    expect(run.score, 6);
    await result(tester);
  });
}
