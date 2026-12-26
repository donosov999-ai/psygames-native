import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/runner_cues.dart';
import 'package:psygames_flutter/games/runner/runner_hubs.dart';
import 'package:psygames_flutter/games/runner/runner_media_feedback.dart';
import 'package:psygames_flutter/shell/app_haptics.dart';
import 'package:psygames_flutter/shell/game_effect_audio.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SoundSpy implements GameSoundBackend {
  final played = <(GameSound, double)>[];
  int stopped = 0;

  @override
  Future<void> play(
    GameSound sound,
    double volume,
    bool Function() current,
  ) async {
    if (current()) played.add((sound, volume));
  }

  @override
  Future<void> stop() async => stopped++;

  @override
  Future<void> dispose() async {}
}

final vocabularyPilot = GateLesson(
  id: 1,
  goal: 2,
  questions: const [
    RunnerQuestion('Яблоко', ['Apple', 'Pear', 'Peach'], 0),
    RunnerQuestion('Книга', ['Glass', 'Book', 'Chair'], 1),
    RunnerQuestion('Окно', ['Door', 'Floor', 'Window'], 2),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const soundKey = 'psygames_sound_enabled';

  test('a committed lane answer drains once and is not repeated on resume', () {
    final run = GateRun(vocabularyPilot)
      ..resume()
      ..choose(0);
    for (var i = 0; i < 50; i++) {
      run.advance(.1);
    }
    final cue = run.takeCues().single;
    expect(cue.kind, RunnerCueKind.gateCorrect);
    run.pause();
    run.resume();
    run.advance(.02);
    expect(run.takeCues(), isEmpty);
    run.restart();
    run.resume();
    run.choose(2);
    for (var i = 0; i < 50; i++) {
      run.advance(.1);
    }
    final retry = run.takeCues().single;
    expect(retry.kind, RunnerCueKind.gateWrong);
    expect(retry.id, greaterThan(cue.id));
  });

  test(
    'calm stays visual-only, and listening keeps incidental audio silent',
    () async {
      SharedPreferences.setMockInitialValues({
        soundKey: 'true',
        hapticKey: 'true',
      });
      final state = SharedState(await SharedPreferences.getInstance());
      final sounds = _SoundSpy();
      final haptics = <String>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add('${call.arguments}');
        }
        return null;
      });
      final quiet = RunnerMediaFeedback(
        state,
        backend: sounds,
        profile: RunnerHub.relaxation.feedback,
      );
      final listening = RunnerMediaFeedback(
        state,
        backend: sounds,
        profile: RunnerHub.hearing.feedback,
      );
      addTearDown(() async {
        await quiet.dispose();
        await listening.dispose();
        messenger.setMockMethodCallHandler(SystemChannels.platform, null);
        state.dispose();
      });
      const checkpoint = [RunnerCue(1, RunnerCueKind.checkpoint)];
      quiet.present(checkpoint);
      await quiet.settled;
      expect(haptics, isEmpty);
      listening.present(checkpoint);
      await listening.settled;
      await Future<void>.delayed(Duration.zero);
      expect(sounds.played, isEmpty);
      expect(haptics, ['HapticFeedbackType.selectionClick']);
    },
  );

  test('Orbit emits hit, confirmed gate and collected bonus at the physical position', () {
    final run = SpaceRun(spacePilot)..resume();
    for (var i = 0; i < 12; i++) {
      run.advance(.1);
    }
    expect(run.takeCues().single.kind, RunnerCueKind.targetHit);
    run.aim(-2.65 / SpaceRun.maxX, .8 / SpaceRun.maxY);
    for (var i = 0; i < 48; i++) {
      run.advance(.1);
    }
    final cues = run.takeCues();
    expect(cues.map((cue) => cue.kind), [
      RunnerCueKind.gateCorrect,
      RunnerCueKind.pointsPickup,
    ]);
    expect(cues[0].location, (x: -2.65, y: .8, depth: 42.0));
    expect(cues[1].location, (x: -2.6, y: .8, depth: 50.0));
    expect(run.takeCues(), isEmpty);
  });

  test(
    'independent settings, quiet SFX, deduplication and rapid target hits',
    () async {
      SharedPreferences.setMockInitialValues({
        soundKey: 'false',
        hapticKey: 'true',
      });
      final state = SharedState(await SharedPreferences.getInstance());
      final sounds = _SoundSpy();
      final haptics = <String>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add('${call.arguments}');
        }
        return null;
      });
      Duration time = Duration.zero;
      final feedback = RunnerMediaFeedback(
        state,
        backend: sounds,
        elapsed: () => time,
      );
      addTearDown(() async {
        await feedback.dispose();
        messenger.setMockMethodCallHandler(SystemChannels.platform, null);
        state.dispose();
      });
      const first = [RunnerCue(1, RunnerCueKind.gateCorrect)];
      feedback.present(first);
      feedback.present(first);
      await feedback.settled;
      await Future<void>.delayed(Duration.zero);
      expect(haptics, ['HapticFeedbackType.selectionClick']);
      expect(sounds.played, isEmpty);

      await state.set(soundKey, 'true');
      await state.set(hapticKey, 'false');
      feedback.present(const [RunnerCue(2, RunnerCueKind.pointsPickup)]);
      feedback.present(const [RunnerCue(3, RunnerCueKind.targetHit)]);
      time += const Duration(milliseconds: 75);
      feedback.present(const [RunnerCue(4, RunnerCueKind.targetHit)]);
      time += const Duration(milliseconds: 150);
      feedback.present(const [RunnerCue(5, RunnerCueKind.targetHit)]);
      await feedback.settled;
      expect(sounds.played, [
        (GameSound.transfer, .18),
        (GameSound.selection, .18),
        (GameSound.selection, .18),
      ]);
      expect(haptics, hasLength(1));

      await feedback.suspend(true);
      feedback.present(const [RunnerCue(6, RunnerCueKind.gateWrong)]);
      await feedback.suspend(false);
      feedback.present(const [
        RunnerCue(7, RunnerCueKind.shieldPickup),
        RunnerCue(8, RunnerCueKind.won),
      ]);
      await feedback.settled;
      expect(sounds.played.last, (GameSound.victory, .18));
      expect(sounds.played, hasLength(4));
      expect(sounds.stopped, greaterThanOrEqualTo(1));

      // A valid board move is neither a victory nor a wrong answer.
      feedback.present(const [RunnerCue(9, RunnerCueKind.boardMove)]);
      await feedback.settled;
      expect(sounds.played.last, (GameSound.selection, .18));
      expect(haptics, hasLength(1));
      await state.set(soundKey, 'false');
      await state.set(hapticKey, 'true');
      feedback.present(const [RunnerCue(10, RunnerCueKind.boardMove)]);
      await feedback.settled;
      await Future<void>.delayed(Duration.zero);
      expect(sounds.played, hasLength(5));
      expect(haptics.last, 'HapticFeedbackType.selectionClick');
      expect(haptics, hasLength(2));
    },
  );
}
