import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/runner/pilot_screen.dart';
import 'package:psygames_flutter/shell/answer_feedback.dart';
import 'package:psygames_flutter/shell/game_effect_audio.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'runner_pilot_native_test.dart' show key, until;

class _QuietAudioWitness implements GameSoundBackend {
  final played = <GameSound>[];

  @override
  Future<void> play(
    GameSound sound,
    double volume,
    bool Function() current,
  ) async {
    played.add(sound);
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

Finder _score(String score) => find.byWidgetPredicate(
  (w) =>
      w is Text &&
      w.key == const ValueKey('runner-pilot-score') &&
      w.data == score,
  description: 'completed cycles $score',
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'breathing finishes four native checkpoints with no touch or sound',
    (tester) async {
      await L.load('ru');
      SharedPreferences.setMockInitialValues({
        'psygames_haptic_enabled': 'true',
        'psygames_sound_enabled': 'true',
      });
      final state = SharedState(await SharedPreferences.getInstance());
      final audio = _QuietAudioWitness();
      final previous = AnswerFeedback.backendFactory;
      AnswerFeedback.backendFactory = () => audio;
      final vibrations = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            vibrations.add(call.method);
          }
          return null;
        },
      );
      addTearDown(() {
        AnswerFeedback.backendFactory = previous;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
        state.dispose();
      });
      await tester.pumpWidget(
        MaterialApp(home: BreathRunnerEntry(state: state)),
      );
      await until(tester, key('nr-road-3d'));
      await until(tester, key('runner-pilot-start').hitTestable());
      await tester.tap(key('runner-pilot-start'));
      await until(tester, key('runner-breath-inhale'));
      expect(_score('0/4'), findsOneWidget);
      expect(key('runner-pilot-lane-1'), findsNothing);
      await until(tester, key('runner-breath-exhale'));
      await tester.tap(find.byTooltip(L.t('runnerPilotPause')));
      await until(tester, key('runner-pilot-start'));
      expect(_score('0/4'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(key('runner-pilot-start'));
      await until(tester, key('runner-breath-exhale'));
      for (var cycle = 1; cycle <= 4; cycle++) {
        await until(tester, _score('$cycle/4'));
        if (cycle < 4) {
          expect(key('runner-cue-checkpoint'), findsOneWidget);
          expect(key('runner-breath-inhale'), findsOneWidget);
        }
      }
      await until(tester, find.text(L.t('runnerPilotPassed')));
      expect(audio.played, isEmpty);
      expect(vibrations, isEmpty);
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
