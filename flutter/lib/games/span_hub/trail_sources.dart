import '../../shell/trail/generator.dart';
import '../memory_matrix/model.dart'
    show matrixPictureTrailLevels, matrixOrderTrailLevels;
import '../corsi/model.dart' show corsiTrailLevels;
import '../digit_span/trail_levels.dart';
import '../listening_span/trail_levels.dart';
import '../mnemonics/model.dart' show mnemonicsSequenceLevels;
import '../quick_count/model.dart' show quickCountTrailLevels;
import '../spatial_span/model.dart' show spatialSpanTrailLevels;
import '../n_back/model.dart' show nBackLevelsFor, nBackTrailLevels;
import 'trail_map.g.dart';
import '../ospan/model.dart' show ospanShapedLevels;
import '../picture_pairs/board_catalog.dart';
import '../picture_pairs/progression_map.g.dart';
import '../reading_span/trail_levels.dart';

/// The numeric sources below use each game's normal level configuration.
/// Only selected levels enter the trail; procedural tails stay in their games.
const spanTrailModes = <String, (String, String, String?)>{
  'matrix/static': (
    '/games/memory-matrix',
    'memoryMatrix',
    'label_mode_static',
  ),
  'corsi/grid': ('/games/corsi', 'corsi', 'corsiGridLabel'),
  'quick-count/grid': ('/games/quick-count', 'quickCount', null),
  'corsi/classic': ('/games/corsi', 'corsi', 'classicLabel'),
  'matrix/sequential': (
    '/games/memory-matrix',
    'memoryMatrix',
    'label_mode_sequential',
  ),
  'spatial/reverse': ('/games/spatial-span', 'spatialSpan', null),
  'n-back/main': ('/games/n-back', 'nBack', null),
  'n-back/shape': ('/games/n-back', 'nBack', 'shapeMode'),
  'n-back/color': ('/games/n-back', 'nBack', 'colorMode'),
  'n-back/multi': ('/games/n-back', 'nBack', 'multiMode'),
  'n-back/cross': ('/games/n-back', 'nBack', 'crossMode'),
  'n-back/reverse': ('/games/n-back', 'nBack', 'reverseMode'),
  'n-back/count': ('/games/n-back', 'nBack', 'countMode'),
  'n-back/arithmetic': ('/games/n-back', 'nBack', 'arithmeticMode'),
  'n-back/self': ('/games/n-back', 'nBack', 'selfPacedMode'),
  'targets/field': ('/games/targets', 'targets', 'field'),
  'targets/joker': ('/games/targets', 'targets', 'joker'),
  'reading-span/main': ('/games/reading-span', 'readingSpan', null),
  'digit-span/all': ('/games/digit-span', 'digitSpan', null),
  'listening-span/main': ('/games/listening-span', 'listeningSpan', null),
};

final spanSourceLevelNumbers = <String, List<int>>{
  'matrix/static': matrixPictureTrailLevels,
  'corsi/grid': corsiTrailLevels,
  'quick-count/grid': quickCountTrailLevels,
  'corsi/classic': corsiTrailLevels,
  'matrix/sequential': matrixOrderTrailLevels,
  'spatial/reverse': spatialSpanTrailLevels,
  'n-back/main': nBackTrailLevels,
  'n-back/shape': nBackLevelsFor('shape'),
  'n-back/color': nBackLevelsFor('color'),
  'n-back/multi': nBackLevelsFor('multi'),
  'n-back/cross': nBackLevelsFor('cross'),
  'n-back/reverse': nBackLevelsFor('reverse'),
  'n-back/count': nBackLevelsFor('count'),
  'n-back/arithmetic': nBackLevelsFor('arithmetic'),
  'n-back/self': nBackLevelsFor('self'),
  // Two initial steps after the published 110, played with ordinary L1
  // parameters. Only the guest launch makes the session single-level.
  'targets/field': [1],
  'targets/joker': [1],
  'reading-span/main': readingSpanTrailLevels,
  'digit-span/all': digitSpanTrailLevels,
  'listening-span/main': listeningSpanTrailLevels,
};

class SpanTrailStep {
  const SpanTrailStep(
    this.id,
    this.route,
    this.level,
    this.name,
    this.modeLabel,
  );

  final String id;
  final String route;
  final int level;
  final String name;
  final String? modeLabel;
}

Map<String, List<SpanTrailStep>> spanTrailSources() => {
  for (final entry in spanTrailModes.entries)
    entry.key: [
      for (final level in spanSourceLevelNumbers[entry.key]!)
        SpanTrailStep(
          '${entry.key}/$level',
          switch (entry.key) {
            'corsi/grid' => '${entry.value.$1}?spanTrail=1&layout=grid',
            'corsi/classic' => '${entry.value.$1}?spanTrail=1&layout=classic',
            'matrix/sequential' =>
              '${entry.value.$1}?spanTrail=1&mode=sequential',
            'targets/field' => '${entry.value.$1}?spanTrail=1&mode=field',
            'targets/joker' => '${entry.value.$1}?spanTrail=1&mode=joker',
            'listening-span/main' =>
              '${entry.value.$1}?spanTrail=1&targetLang=en',
            'n-back/shape' => '${entry.value.$1}?spanTrail=1&nbMode=shape',
            'n-back/color' => '${entry.value.$1}?spanTrail=1&nbMode=color',
            'n-back/multi' => '${entry.value.$1}?spanTrail=1&nbMode=multi',
            'n-back/cross' => '${entry.value.$1}?spanTrail=1&nbMode=cross',
            'n-back/reverse' => '${entry.value.$1}?spanTrail=1&nbMode=reverse',
            'n-back/count' => '${entry.value.$1}?spanTrail=1&nbMode=count',
            'n-back/arithmetic' =>
              '${entry.value.$1}?spanTrail=1&nbMode=arithmetic',
            'n-back/self' => '${entry.value.$1}?spanTrail=1&nbMode=self',
            _ => '${entry.value.$1}?spanTrail=1',
          },
          level,
          entry.value.$2,
          entry.value.$3,
        ),
    ],
  'picture-pairs': [
    for (final (index, key) in pairsProgressionMap.indexed)
      if (pairsBoards.containsKey(key))
        SpanTrailStep(
          'picture-pairs/$key',
          '/games/picture-pairs?spanTrail=1',
          index + 1,
          'picturePairs',
          null,
        ),
  ],
  'ospan/main': [
    for (var level = 1; level <= ospanShapedLevels; level++)
      SpanTrailStep(
        'ospan/main/$level',
        '/games/ospan?spanTrail=1',
        level,
        'ospan',
        null,
      ),
  ],
  for (final mode in const ['words', 'numbers'])
    'mnemonics/$mode': [
      for (var level = 1; level <= mnemonicsSequenceLevels; level++)
        SpanTrailStep(
          'mnemonics/$mode/$level',
          '/games/mnemonics?spanTrail=1&mode=$mode',
          level,
          'mnemonics',
          mode == 'words' ? 'label_words' : 'catVocab_numbers',
        ),
    ],
};

List<String> planSpanTrail(
  Map<String, List<SpanTrailStep>> sources, {
  List<String> published = const [],
  Map<String, (String, int)> publishedRoutes = const {},
}) {
  final current = {
    for (final steps in sources.values)
      for (final step in steps) step.id: step,
  };
  final rows = [
    for (final id in published)
      SpanTrailStep(
        id,
        publishedRoutes[id]?.$1 ?? current[id]?.route ?? '',
        publishedRoutes[id]?.$2 ?? current[id]?.level ?? 0,
        '',
        null,
      ),
  ];
  return const TrailGenerator<SpanTrailStep>(
    idOf: _spanId,
    identityOf: _spanIdentity,
    blockSize: 3,
  ).generate(sources.values.toList(), published: rows).map(_spanId).toList();
}

String _spanId(SpanTrailStep step) => step.id;
Object _spanIdentity(SpanTrailStep step) => [step.route, step.level];

List<SpanTrailStep> spanTrailStepsFrom(
  Map<String, List<SpanTrailStep>> sources,
) {
  final current = <String, SpanTrailStep>{
    for (final group in sources.values)
      for (final step in group) step.id: step,
  };
  final ids = planSpanTrail(sources, published: spanTrailMap);
  return List.unmodifiable([
    for (final id in ids)
      current[id] ?? (throw StateError('Missing published memory task: $id')),
  ]);
}
