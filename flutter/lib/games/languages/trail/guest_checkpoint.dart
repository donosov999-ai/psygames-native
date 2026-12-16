import '../../../shell/game_preset.dart';
import '../../../shell/shared_state.dart';
import '../../../shell/trail_checkpoint.dart';

TrailCheckpoint? languageGameCheckpoint(SharedState state) {
  final host = GamePreset.str('ladderGame');
  if (host != 'languages_hub_trail' && !host.startsWith('words_hub_trail_')) {
    return null;
  }
  return TrailCheckpoint.current(state, host: host);
}
