import 'dart:async';
import 'dart:convert';

import '../../shell/game_preset.dart';
import '../../shell/lesson.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_state.dart';

/// Keep in-flight trail attempts separate from both ordinary progress and
/// warmups. The encoded published ID remains stable if the map grows.
class SpanTrailCheckpoint {
  SpanTrailCheckpoint._(this._state, this._profile, this._store);

  final SharedState _state;
  final String _profile;
  final ResumeStore _store;

  static SpanTrailCheckpoint? capture(SharedState state) {
    final id = GamePreset.str('spanTrailTask');
    if (!GamePreset.isTransit ||
        GamePreset.isWarmup ||
        !GamePreset.flag('spanTrail') ||
        id.isEmpty ||
        id.length > 200) {
      return null;
    }
    final profile = state.activeProfile;
    return SpanTrailCheckpoint._(
      state,
      profile,
      _resumeSlot(state, profile, id),
    );
  }

  static ResumeStore _resumeSlot(SharedState state, String profile, String id) {
    final key = base64Url.encode(utf8.encode(id)).replaceAll('=', '');
    return ResumeStore(state, 'span_timed_$key', 1, profile: profile);
  }

  static bool has(SharedState state, String profile, String id) =>
      _resumeSlot(state, profile, id).peek() != null;

  bool get _active => _state.activeProfile == _profile;

  Map<String, Object?>? read() => _active ? _store.peek() : null;

  void write(Map<String, Object?> body) {
    if (!_active) return;
    unawaited(
      _store
          .save({...body, 'lesson': LessonUsed.inRound})
          .onError((Object _, StackTrace _) {}),
    );
  }

  void clear() {
    if (_active && _store.peek() != null) {
      unawaited(_store.clear().onError((Object _, StackTrace _) {}));
    }
  }
}
