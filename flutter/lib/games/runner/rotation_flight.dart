import '../mental_rotation/rng.dart';
import '../mental_rotation/rotation.dart';
import 'pilot_run.dart';

/// The intro band from Mental Rotation, not a quiz about the outline of a
/// ring. Each gate carries one of the generator's verified 3D candidates.
SpaceFlightLevel buildRotationFlight({String seed = 'spatial-lab-flight'}) {
  final rng = createRng(seed);
  const depths = [48.0, 110.0, 172.0];
  const layout = [
    [(-2.65, .85), (0.0, -.68), (2.65, .85)],
    [(-2.65, -.85), (0.0, .98), (2.65, -.85)],
    [(-2.65, .85), (0.0, -.68), (2.65, .85)],
  ];
  return SpaceFlightLevel(
    length: 210,
    goal: 1,
    autoFire: true,
    gateGoal: 2,
    targets: spacePilot.targets,
    bonuses: spacePilot.bonuses,
    stations: [
      for (final (i, depth) in depths.indexed)
        FlightStation(depth, FlightGlyph.ring, [
          for (final (x, y) in layout[i]) FlightGate(x, y, FlightGlyph.ring),
        ], rotation: buildRotationTask(i + 1, rng)),
    ],
  );
}
