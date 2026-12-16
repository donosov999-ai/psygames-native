import '../../shell/game_preset.dart';
import '../../shell/lesson.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail_checkpoint.dart';

TrailCheckpoint? hearingTrailCheckpoint(SharedState state) {
  final host = GamePreset.str('ladderGame');
  return switch (host) {
    'hearing_trail' ||
    'languages_hub_trail' => TrailCheckpoint.current(state, host: host),
    _ => null,
  };
}

/// Completed answers are committed before their feedback animation finishes.
/// On return, replay the next prompt and exclude time spent outside the game.
class HearingTrailAnswers {
  const HearingTrailAnswers({
    this.hits = 0,
    this.errors = 0,
    this.replays = 0,
    this.elapsedMs = 0,
  });

  final int hits, errors, replays, elapsedMs;
  int get answered => hits + errors;

  static HearingTrailAnswers read(
    TrailCheckpoint? slot, {
    required int length,
    required String stimulus,
  }) {
    final data = slot?.read();
    if (data
        case {
          'stimulus': final String savedStimulus,
          'hits': final int hits,
          'errors': final int errors,
          'replays': final int replays,
          'elapsedMs': final int elapsedMs,
        }
        when savedStimulus == stimulus &&
            hits >= 0 &&
            errors >= 0 &&
            hits + errors < length &&
            replays >= 0 &&
            elapsedMs >= 0) {
      return HearingTrailAnswers(
        hits: hits,
        errors: errors,
        replays: replays,
        elapsedMs: elapsedMs,
      );
    }
    return const HearingTrailAnswers();
  }

  Future<void> save(
    TrailCheckpoint? slot, {
    required int length,
    required String stimulus,
  }) async {
    if (slot == null || answered >= length || LessonUsed.inRound) return;
    await slot.save({
      'stimulus': stimulus,
      'hits': hits,
      'errors': errors,
      'replays': replays,
      'elapsedMs': elapsedMs,
    });
  }
}
