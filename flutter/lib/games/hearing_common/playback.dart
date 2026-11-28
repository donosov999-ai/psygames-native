/// Confirms that a prompt played before enabling answers. A late result from
/// a previous prompt must never enable the current prompt's buttons.
class HearingPlayback {
  var _generation = 0;
  bool _playing = false;
  bool _ready = false;
  bool _failed = false;

  bool get playing => _playing;
  bool get ready => _ready;
  bool get failed => _failed;

  void reset() {
    _generation++;
    _playing = false;
    _ready = false;
    _failed = false;
  }

  Future<void> play(
    Future<bool> Function() speak,
    void Function() onChanged,
  ) async {
    if (_playing) return;
    final generation = _generation;
    _playing = true;
    try {
      final heard = await speak();
      if (generation != _generation) return;
      _ready |= heard;
      _failed = !_ready;
    } finally {
      if (generation == _generation) {
        _playing = false;
        onChanged();
      }
    }
  }
}
