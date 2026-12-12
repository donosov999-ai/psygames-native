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
    final key = base64Url.encode(utf8.encode(id)).replaceAll('=', '');
    return SpanTrailCheckpoint._(
      state,
      state.activeProfile,
      ResumeStore(state, 'span_timed_$key', 1),
    );
  }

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
