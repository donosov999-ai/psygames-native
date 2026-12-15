import 'dart:convert';

import 'game_preset.dart';
import 'resume_store.dart';
import 'shared_state.dart';

typedef TimedTrailAnswer = ({String? choice, int elapsedMs});

/// A persistent timed attempt addressed by profile, host and authored task.
/// The guest owns stimulus data and its validation; the shell owns the slot.
class TrailCheckpoint {
  TrailCheckpoint._(this._state, this._profile, this._store, this.seed);

  final SharedState _state;
  final String _profile;
  final ResumeStore _store;
  final int seed;

  static TrailCheckpoint? current(SharedState state, {required String host}) {
    final id = GamePreset.str('trailTask');
    if (GamePreset.str('ladderGame') != host || id.isEmpty) return null;
    return forTask(state, profile: state.activeProfile, host: host, id: id);
  }

  static TrailCheckpoint forTask(
    SharedState state, {
    required String profile,
    required String host,
    required String id,
  }) {
    final key = base64Url.encode(utf8.encode(id)).replaceAll('=', '');
    return TrailCheckpoint._(
      state,
      profile,
      ResumeStore(state, 'trail_${host}_$key', 1, profile: profile),
      seedForTask(id),
    );
  }

  static int seedForTask(String id) =>
      id.codeUnits.fold<int>(7, (hash, ch) => (hash * 31 + ch) & 0x7fffffff);

  Map<String, Object?>? read() =>
      _state.activeProfile == _profile ? _store.peek() : null;

  Future<void> save(Map<String, Object?> attempt) async {
    if (_state.activeProfile == _profile) await _store.save(attempt);
  }

  Future<void> clear() async {
    if (_state.activeProfile == _profile) await _store.clear();
  }
}
