/// Replay the deterministic chess engine using the same accepted actions and
/// timestamps. Only ticks that changed the position or verdict are recorded.
/// The real game clock is rebased to exclude time while the app was closed.
class ChessTrailTape {
  ChessTrailTape(this._clock) : _base = _clock() - 1;

  final int Function() _clock;
  int _base;
  int? _playingAt;
  final List<List<Object?>> _events = [];

  int now() => _playingAt ?? (_clock() - _base);

  void record(String name, [Object? value]) => _events.add([now(), name, value]);

  Map<String, Object?> snapshot() => {
    'events': [for (final event in _events) [...event]],
    'elapsed': now(),
  };

  void restore(Map<String, Object?>? save, void Function(String, Object?) dispatch) {
    if (save == null) return;
    final elapsed = save['elapsed'];
    final raw = save['events'];
    if (elapsed is! int || elapsed < 1 || raw is! List || raw.length > 30000) return;
    var last = 1;
    final events = <List<Object?>>[];
    for (final event in raw) {
      if (event is! List || event.length != 3) return;
      final time = event[0], type = event[1], arg = event[2];
      if (time is! int || time < last || time > elapsed || type is! String ||
          (arg != null && arg is! String && arg is! bool && arg is! int)) {
        return;
      }
      last = time;
      events.add([time, type, arg]);
    }
    try {
      for (final event in events) {
        _playingAt = event[0] as int;
        dispatch(event[1] as String, event[2]);
        _events.add(event);
      }
    } finally {
      _playingAt = null;
      _base = _clock() - elapsed;
    }
  }
}
