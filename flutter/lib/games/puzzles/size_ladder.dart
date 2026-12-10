import '../../shell/shared_state.dart';
import 'ladder.dart';

/// The native hub keeps separate progress for the size ladder. Presets are
/// restricted to sizes the bundled Tatham engine can generate and solve.
List<PuzzleStep> puzzleSizeLadder(String? mode) {
  final params = switch (mode) {
    'Towers' || 'Keen' || 'Unequal' => [for (var n = 4; n <= 9; n++) '${n}de'],
    'Solo' => ['2x2db', '5jdb', '3x2db', '7jdb', '4x2db', '3x3db'],
    'Unruly' => ['6x6', '8x8'],
    'Singles' => [for (var n = 4; n <= 9; n++) '${n}x${n}de'],
    'Filling' => [for (var n = 4; n <= 9; n++) '${n}x$n'],
    'Undead' => ['4x4de', '5x5de', '6x6de', '7x6de', '8x6de', '9x6de'],
    _ => const <String>[],
  };
  final sizePattern = RegExp(r'^(\d+)(?:x(\d+))?');
  return [
    for (final p in params)
      if (sizePattern.firstMatch(p) case final match?)
        _sizeStep(p, int.parse(match[1]!), int.tryParse(match[2] ?? ''), mode),
  ];
}

PuzzleStep _sizeStep(String params, int width, int? height, String? mode) {
  final side = mode == 'Solo' ? width * (height ?? 1) : width;
  final other = mode == 'Solo' ? side : height ?? side;
  final label = '$side×$other';
  return PuzzleStep(label, params, [StepPart(text: label)]);
}

String puzzleSizeLevelKey(String levelKey) => '${levelKey}_sizes';

String puzzleSizeChoiceKey(SharedState state, String levelKey) =>
    '${SharedState.prefix}${levelKey}_size_track_${state.activeProfile}';

bool prefersPuzzleSizeLadder(
  SharedState state,
  String? mode,
  String? levelKey,
) {
  if (levelKey == null || puzzleSizeLadder(mode).isEmpty) return false;
  return switch (state.get(puzzleSizeChoiceKey(state, levelKey))) {
    '1' => true,
    '0' => false,
    _ =>
      state.get(
            '${SharedState.prefix}${levelKey}_level_${state.activeProfile}',
          ) ==
          null,
  };
}

bool puzzleUsesJigsaw(String mode, String params) => mode == 'Solo' && params.contains('j');
