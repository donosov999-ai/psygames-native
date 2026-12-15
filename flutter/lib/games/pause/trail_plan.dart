import '../../shell/trail/generator.dart';
import 'eye_gym.dart' show eyeMaxLevel;

typedef RelaxationTrailTask = ({
  String id,
  String route,
  int level,
  String titleKey,
});

const _breathing = (
  id: 'breathing/box/1',
  route: '/games/breathing?tech=box',
  level: 1,
  titleKey: 'breathing',
);
const _pause = (
  id: 'pause/solo/1',
  route: '/games/pause',
  level: 1,
  titleKey: 'pause',
);

RelaxationTrailTask _eye(int level) => (
  id: 'eye-gym/full/$level',
  route: '/games/eye-gym',
  level: level,
  titleKey: 'eyeGym',
);

List<RelaxationTrailTask> relaxationTrailPlan({
  int eyeLevels = eyeMaxLevel,
  List<RelaxationTrailTask> published = const [],
}) {
  return TrailGenerator<RelaxationTrailTask>(
    idOf: (step) => step.id,
    identityOf: (step) => [step.route, step.level],
    blockSize: 1,
    allocation: TrailAllocation.roundRobin,
  ).generate(
    [
      [_breathing],
      [for (var level = 1; level <= eyeLevels; level++) _eye(level)],
      [_pause],
    ],
    published: published,
    opening: [_breathing.id, 'eye-gym/full/1', _pause.id],
  );
}
