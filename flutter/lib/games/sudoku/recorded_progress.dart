import 'package:flutter/foundation.dart';

import '../../shell/game_outcome_adapter.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';

/// Keep the existing web step key and store stars in the standard shell
/// format. A replay may improve stars but may never unlock another level.
Future<({int stars, RecordedLevelJourney? journey})> recordFiniteSudokuWin({
  required SharedState state,
  required String gameId,
  required String stepKey,
  required int played,
  required int current,
  required int last,
  required int stars,
  bool replay = false,
}) async {
  final store = SharedLevelStore(state, profile: state.activeProfile);
  final saved = {...await store.readStars(gameId)};
  if ((saved[played] ?? 0) < stars) {
    saved[played] = stars;
    await store.writeStars(gameId, saved);
  }
  if (replay || played != current || current >= last) {
    return (stars: stars, journey: null);
  }
  await state.set(stepKey, '${current + 1}');
  return (
    stars: stars,
    journey: RecordedLevelJourney(
      from: played,
      to: played + 1,
      last: last,
      earnedStars: stars,
      stars: Map.unmodifiable(saved),
      starsKey: const Key('level-result-stars'),
    ),
  );
}
