import 'dart:convert';

import 'package:flutter/services.dart';

import '../../shell/authored_hub_trail.dart';
import '../../shell/l10n.dart';
import '../../shell/level_transition.dart';
import '../../shell/trail_step_preview.dart';
import '../puzzles/fixed_task.dart';
import '../puzzles/screen.dart';

/// Сколько шагов было в `sorting-trail-candidate.json`, когда за ними встали шаги этого файла.
const sortingTrailFirstEdition = 325;

/// Games present in the hub that were not in its original 325-task catalog.
/// Stock skins use the engine's authored levels; unbounded games contribute a
/// finite authored range. This does not infer a match with old personal stars.
Future<List<AuthoredTrailStep>> sortingTrailSiblings() async {
  final bytes = await rootBundle.load(
    'assets/levels/sorting-trail-siblings.json',
  );
  final catalog = jsonDecode(
    utf8.decode(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    ),
  ) as Map;
  if (catalog['version'] != 1 || catalog['steps'] is! List) {
    throw const FormatException('Unknown supplemental Sorting catalog');
  }
  return [
    for (final row in (catalog['steps'] as List).cast<Map<String, Object?>>())
      if (row['slug'] case final String slug)
        _guest(row['id'] as String, slug, row['level'] as int)
      else
        _puzzle(
          row['id'] as String,
          row['mode'] as String,
          row['params'] as String,
          row['level'] as int,
          row['seed'] as int,
        ),
  ];
}

AuthoredTrailStep _guest(String id, String slug, int level) {
  final route = '/games/$slug';
  final label = switch (slug) {
    'nut-sort' => L.t('nutSort'),
    'pizza-sort' => L.t('pizzaSort'),
    'hanoi' => L.t('hanoi'),
    'animal-queue' => L.t('animalQueue'),
    'kids-sort' => L.t('kidsSort'),
    'card-solitaire' => L.t('cardSolitaire'),
    'cake-place' => L.t('cakePlace'),
    _ => throw FormatException('Unknown Sorting game $slug'),
  };
  return AuthoredTrailStep(
    id,
    label,
    (context, state, host, {skipAction}) => LevelTransition.play(
      context,
      state: state,
      host: host,
      step: LadderTransit(game: route, gameLevel: level, taskId: id),
      skipAction: skipAction,
    ),
    level: level,
    preview: TrailStepPreview(taskId: id, route: route),
  );
}

AuthoredTrailStep _puzzle(
  String id,
  String mode,
  String params,
  int level,
  int seed,
) {
  final route = '/games/puzzles?mode=${Uri.encodeComponent(mode)}';
  final task = FixedPuzzleTask(
    id: id,
    mode: mode,
    params: params,
    seed: seed,
    level: level,
  );
  return AuthoredTrailStep(
    id,
    mode == 'Flood' ? L.t('puzzlesFlood') : L.t('puzzlesSameGame'),
    (context, state, host, {skipAction}) => LevelTransition.play(
      context,
      state: state,
      host: host,
      step: LadderTransit(game: route, gameLevel: level, taskId: id),
      buildGuest: (state) =>
          PuzzlesScreen(state: state, mode: mode, fixedTask: task),
      skipAction: skipAction,
    ),
    level: level,
    preview: TrailStepPreview(taskId: id, route: route),
  );
}
