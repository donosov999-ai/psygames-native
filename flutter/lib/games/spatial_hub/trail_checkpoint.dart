import 'dart:async';
import 'dart:convert';

import '../../shell/game_preset.dart';
import '../../shell/lesson.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_state.dart';

/// A spatial guest resumes by published task ID, not by its ordinal or its
/// personal game ID. Capture the route while the guest is mounted, before the
/// transition restores the host preset.
class SpatialTrailCheckpoint {
  SpatialTrailCheckpoint._(this.state, this.profile, this.store);

  final SharedState state;
  final String profile;
  final ResumeStore store;

  static SpatialTrailCheckpoint? capture(SharedState state) {
    final id = GamePreset.str('spatialTask');
    if (!GamePreset.isTransit ||
        GamePreset.isWarmup ||
        GamePreset.str('ladderGame') != 'spatial_rotation_trail' ||
        id.isEmpty ||
        id.length > 200) {
      return null;
    }
    return SpatialTrailCheckpoint._(
      state,
      state.activeProfile,
      _storeFor(state, state.activeProfile, id, 'spatial_guest'),
    );
  }

  static ResumeStore _storeFor(
    SharedState state, String profile, String id, String game,
  ) {
    final encoded = base64Url.encode(utf8.encode(id)).replaceAll('=', '');
    return ResumeStore(state, '${game}_$encoded', 1, profile: profile);
  }

  static bool has(SharedState state, String profile, String id) =>
      _storeFor(state, profile, id, 'spatial_guest').peek() != null ||
      _storeFor(state, profile, id, 'puzzles_spatial').peek() != null;

  bool get _active => state.activeProfile == profile;

  Map<String, Object?>? read() => _active ? store.peek() : null;

  void write(Map<String, Object?> snapshot, {bool assisted = false}) {
    if (!_active) return;
    unawaited(
      store
          .save({...snapshot, 'lesson': assisted || LessonUsed.inRound})
          .onError((Object _, StackTrace _) {}),
    );
  }

  void clear() {
    if (_active && store.peek() != null) {
      unawaited(store.clear().onError((Object _, StackTrace _) {}));
    }
  }
}
