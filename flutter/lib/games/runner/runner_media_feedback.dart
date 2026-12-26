import 'dart:async';

import '../../shell/answer_feedback.dart';
import '../../shell/app_haptics.dart';
import '../../shell/audio_host.dart';
import '../../shell/game_effect_audio.dart';
import '../../shell/shared_state.dart';
import 'runner_cues.dart';
import 'runner_hubs.dart';

/// One playback owner per run screen. Uses the same two preferences as the
/// rest of the app. It never owns music, voice, or the physics clock.
class RunnerMediaFeedback {
  RunnerMediaFeedback(
    SharedState state, {
    GameSoundBackend? backend,
    Duration Function()? elapsed,
    this.profile = RunnerFeedbackProfile.standard,
  }) : _haptics = AppHaptics(state),
       _audio = GameEffectAudio(
         backend: backend ?? AnswerFeedback.backendFactory(),
         enabled: () =>
             profile == RunnerFeedbackProfile.standard && appSoundOn(state),
       ),
       _elapsed = elapsed ?? (() => _clock.elapsed) {
    _audio.volume = .18;
  }

  static final _clock = Stopwatch()..start();
  final AppHaptics _haptics;
  final RunnerFeedbackProfile profile;
  final GameEffectAudio _audio;
  final Duration Function() _elapsed;
  int _lastId = 0;
  Duration? _lastTarget;
  bool _suspended = false, _disposed = false;

  Future<void> get settled => _audio.settled;

  /// Multiple impacts in the same frame still each update score/art, but
  /// only the most important sound and vibration are allowed to play.
  void present(List<RunnerCue> cues) {
    if (_disposed || _suspended) return;
    RunnerCue? sound, touch;
    for (final cue in cues) {
      if (cue.id <= _lastId) continue;
      _lastId = cue.id;
      final last = _lastTarget;
      if (cue.kind == RunnerCueKind.targetHit &&
          last != null &&
          _elapsed() - last < const Duration(milliseconds: 185)) {
        continue;
      }
      if (sound == null || _priority(cue.kind) >= _priority(sound.kind)) {
        sound = cue;
      }
      // The automatic gun does not turn a wave of enemies into a buzzing motor.
      if (profile != RunnerFeedbackProfile.quiet &&
          cue.kind != RunnerCueKind.targetHit &&
          (touch == null || _priority(cue.kind) >= _priority(touch.kind))) {
        touch = cue;
      }
    }

    if (sound != null) {
      if (sound.kind == RunnerCueKind.targetHit) _lastTarget = _elapsed();
      _audio.emit(switch (sound.kind) {
        RunnerCueKind.targetHit ||
        RunnerCueKind.boardMove => GameSound.selection,
        RunnerCueKind.gateCorrect => GameSound.correct,
        RunnerCueKind.gateWrong || RunnerCueKind.lost => GameSound.wrong,
        RunnerCueKind.pointsPickup => GameSound.transfer,
        RunnerCueKind.shieldPickup ||
        RunnerCueKind.checkpoint => GameSound.group,
        RunnerCueKind.damaged => GameSound.landing,
        RunnerCueKind.won => GameSound.victory,
      }, 'runner-${sound.id}');
    }
    if (touch != null) unawaited(_buzz(touch.kind));
  }

  int _priority(RunnerCueKind kind) => switch (kind) {
    RunnerCueKind.won || RunnerCueKind.lost => 4,
    RunnerCueKind.gateCorrect ||
    RunnerCueKind.gateWrong ||
    RunnerCueKind.damaged => 3,
    RunnerCueKind.pointsPickup ||
    RunnerCueKind.shieldPickup ||
    RunnerCueKind.checkpoint => 2,
    RunnerCueKind.targetHit || RunnerCueKind.boardMove => 1,
  };

  Future<void> _buzz(RunnerCueKind kind) async {
    try {
      await switch (kind) {
        RunnerCueKind.checkpoint ||
        RunnerCueKind.boardMove ||
        RunnerCueKind.gateCorrect ||
        RunnerCueKind.pointsPickup => _haptics.hit(),
        RunnerCueKind.shieldPickup || RunnerCueKind.won => _haptics.win(),
        RunnerCueKind.gateWrong ||
        RunnerCueKind.damaged ||
        RunnerCueKind.lost => _haptics.miss(),
        RunnerCueKind.targetHit => Future<void>.value(),
      };
    } catch (_) {
      // Unsupported desktop/simulator haptics must never interrupt the run.
    }
  }

  Future<void> suspend(bool suspended) {
    _suspended = suspended;
    return _audio.suspend(suspended);
  }

  void reset() {
    _lastTarget = null;
    _audio.reset();
  }

  Future<void> dispose() {
    _disposed = true;
    return _audio.dispose();
  }
}
