import '../../shell/shared_state.dart';

/// Keep the same choice per profile whether it was changed before a game or in pause.
String kidsInputKey(SharedState state) =>
    '${SharedState.prefix}kids_sort_input_${state.activeProfile}';

bool kidsDragMode(SharedState state) => state.get(kidsInputKey(state)) != 'tap';
