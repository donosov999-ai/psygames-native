import '../../shell/game_preset.dart';

/// A trail task regenerates the same stimuli when restoring its checkpoint.
int? spanTrailSeed() {
  if (!GamePreset.isTransit || !GamePreset.flag('spanTrail')) return null;
  final key = GamePreset.str('spanTrailTask');
  if (key.isEmpty) return null;
  return key.codeUnits.fold<int>(7, (hash, ch) => (hash * 31 + ch) & 0x7fffffff);
}
