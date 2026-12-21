import '../../shell/shared_state.dart';
import 'ladder.dart';
import 'soft_entry.dart';

// The two starters are shared by the personal introduction and the Sudoku trail.
// Mosaic and Pattern reuse the parameters from the Counting pilot (#290).
const _sudokuCountingParams = <String, List<String>>{
  'Tents': ['4x4de', '6x6de', '9x9de', '9x9de', '9x9dt', '9x9dt'],
  'Rectangles': ['4x4', '6x6', '9x9', '9x9', '9x9', '9x9'],
  'Palisade': ['5x5n5', '6x5n5', '9x5n5', '9x5n5', '9x5n5', '9x5n5'],
  'Mosaic': ['3x3h0', '5x5', '9x9h0', '9x9h0', '9x9h1', '9x9h1'],
  'Pattern': ['5x5', '7x7', '9x9', '9x9', '9x9', '9x9'],
  'Range': ['4x4', '6x6', '9x9', '9x9', '9x9', '9x9'],
  'Light Up': [
    '4x4b20s0d0',
    '6x6b20s0d0',
    '9x9b20s0d0',
    '9x9b20s0d1',
    '9x9b20s0d1',
    '9x9b20s0d2',
  ],
  'Magnets': ['4x3de', '6x5de', '8x8de', '8x8dt', '8x8dt', '8x8dtS'],
};

List<PuzzleStep> sudokuCountingTrailSteps(String mode) {
  final params = _sudokuCountingParams[mode];
  if (params == null) return const [];
  return _sizeSteps(mode, params, seedBase: 20261210);
}

/// The native hub keeps separate progress for the size ladder. Presets are
/// restricted to sizes the bundled Tatham engine can generate and solve.
List<PuzzleStep> puzzleSizeLadder(String? mode) {
  if (mode != null && _sudokuCountingParams.containsKey(mode)) {
    return sudokuCountingTrailSteps(mode).take(2).toList();
  }
  final params = switch (mode) {
    'Towers' || 'Keen' || 'Unequal' => [for (var n = 4; n <= 9; n++) '${n}de'],
    'Solo' => ['2x2db', '5jdb', '3x2db', '7jdb', '4x2db', '3x3db'],
    'Unruly' => ['6x6', '8x8'],
    'Singles' => [for (var n = 4; n <= 9; n++) '${n}x${n}de'],
    'Filling' => [for (var n = 4; n <= 9; n++) '${n}x$n'],
    'Undead' => ['4x4de', '5x5de', '6x6de', '7x6de', '8x6de', '9x6de'],
    _ => const <String>[],
  };
  final steps = _sizeSteps(mode, params);
  // Первая ступень входа — проверенная раздача из каталога мягкого входа:
  // зерно закреплено, поэтому «лёгкая 4×4» больше не случайна от часов.
  // Номера ступеней и старый прогресс не меняются — только раздача первой.
  final soft = mode == null ? null : tathamSoftEntry(mode);
  if (soft != null && steps.isNotEmpty && steps.first.seed == null) {
    final scored = soft.scored;
    final first = steps.first;
    if (first.params == scored.params) {
      steps[0] = PuzzleStep(first.title, first.params, first.parts, scored.seed);
    }
  }
  return steps;
}

List<PuzzleStep> _sizeSteps(
  String? mode,
  List<String> params, {
  int? seedBase,
}) {
  final sizePattern = RegExp(r'^(\d+)(?:x(\d+))?');
  return [
    for (final (index, p) in params.indexed)
      if (sizePattern.firstMatch(p) case final match?)
        _sizeStep(
          p,
          int.parse(match[1]!),
          int.tryParse(match[2] ?? ''),
          mode,
          seedBase == null ? null : seedBase + index,
        ),
  ];
}

PuzzleStep _sizeStep(
  String params,
  int width,
  int? height,
  String? mode,
  int? seed,
) {
  final side = mode == 'Solo' ? width * (height ?? 1) : width;
  final other = mode == 'Solo' ? side : height ?? side;
  final label = '$side×$other';
  return PuzzleStep(label, params, [StepPart(text: label)], seed);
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
      state.get(SharedState.levelKey(levelKey, state.activeProfile)) == null,
  };
}

bool puzzleUsesJigsaw(String mode, String params) =>
    mode == 'Solo' && params.contains('j');
