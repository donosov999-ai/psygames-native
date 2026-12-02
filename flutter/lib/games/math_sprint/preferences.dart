import '../../shell/shared_state.dart';

const sprintDurations = [30, 60, 90];

String sprintDurationKey(SharedState state) =>
    'psygames_math_sprint_duration_${state.activeProfile}';

int savedSprintDuration(SharedState state, {required int fallback}) {
  final value = int.tryParse(state.get(sprintDurationKey(state)) ?? '');
  return sprintDurations.contains(value) ? value! : fallback;
}
