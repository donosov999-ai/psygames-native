/// A committed gameplay event. Audio, touch and rendering are consumers, not
/// part of the rules. In particular an incoming shot is not a scored hit.
enum RunnerCueKind {
  targetHit,
  boardMove,
  checkpoint,
  gateCorrect,
  gateWrong,
  pointsPickup,
  shieldPickup,
  damaged,
  won,
  lost,
}

typedef RunnerCueLocation = ({double x, double y, double depth});

class RunnerCue {
  const RunnerCue(this.id, this.kind, {this.location, this.value});
  final int id;
  final RunnerCueKind kind;
  final RunnerCueLocation? location;
  final int? value;
}

mixin RunnerCueSource {
  int _sequence = 0;
  List<RunnerCue> _pending = [];

  void emitCue(RunnerCueKind kind, {RunnerCueLocation? location, int? value}) {
    _pending.add(
      RunnerCue(++_sequence, kind, location: location, value: value),
    );
  }

  List<RunnerCue> takeCues() {
    if (_pending.isEmpty) return const [];
    final cues = _pending;
    _pending = [];
    return List.unmodifiable(cues);
  }

  void clearCues() => _pending.clear();
}
