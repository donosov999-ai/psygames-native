import '../memory_matrix/model.dart'
    show matrixPictureTrailLevels, matrixOrderTrailLevels;
import '../corsi/model.dart' show corsiTrailLevels;
import '../quick_count/model.dart' show quickCountTrailLevels;
import '../spatial_span/model.dart' show spatialSpanTrailLevels;
import '../n_back/model.dart' show nBackTrailLevels;
import '../picture_pairs/board_catalog.dart';
import '../picture_pairs/progression_map.g.dart';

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
  'targets/field': ('/games/targets', 'targets', 'field'),
  'targets/joker': ('/games/targets', 'targets', 'joker'),
};

const spanSourceLevelNumbers = <String, List<int>>{
  'matrix/static': matrixPictureTrailLevels,
  'corsi/grid': corsiTrailLevels,
  'quick-count/grid': quickCountTrailLevels,
  'corsi/classic': corsiTrailLevels,
  'matrix/sequential': matrixOrderTrailLevels,
  'spatial/reverse': spatialSpanTrailLevels,
  'n-back/main': nBackTrailLevels,
  // Two initial steps after the published 110, played with ordinary L1
  // parameters. Only the guest launch makes the session single-level.
  'targets/field': [1],
  'targets/joker': [1],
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
};

List<String> planSpanTrail(
  Map<String, List<SpanTrailStep>> sources, {
  List<String> published = const [],
}) {
  final available = <String>{
    for (final steps in sources.values)
      for (final step in steps) step.id,
  };
  if (available.length !=
          sources.values.fold(0, (n, steps) => n + steps.length) ||
      published.toSet().length != published.length) {
    throw StateError('Duplicate task in the grid trail');
  }
  final missing = published.toSet().difference(available);
  if (missing.isNotEmpty) {
    throw StateError('Missing published tasks: ${missing.join(', ')}');
  }
  final result = [...published];
  final known = published.toSet();
  final queues = [
    for (final steps in sources.values)
      steps.where((step) => !known.contains(step.id)).toList(),
  ];
  int? last;
  void addBlock(int i) {
    final block = queues[i].take(3).toList();
    result.addAll(block.map((step) => step.id));
    queues[i].removeRange(0, block.length);
    last = i;
  }

  // Introduce each mode once in the agreed order. Then alternate the fullest
  // queues so a mode with a large catalog doesn't occupy the final stretch.
  if (published.isEmpty) {
    for (var i = 0; i < queues.length; i++) {
      if (queues[i].isNotEmpty) addBlock(i);
    }
  } else {
    last = sources.values.toList().indexWhere(
      (steps) => steps.any((step) => step.id == published.last),
    );
  }
  while (queues.any((queue) => queue.isNotEmpty)) {
    final candidates = [
      for (var i = 0; i < queues.length; i++)
        if (queues[i].isNotEmpty) i,
    ];
    candidates.sort((a, b) {
      final difference = queues[b].length.compareTo(queues[a].length);
      return difference != 0 ? difference : a.compareTo(b);
    });
    addBlock(
      candidates.where((i) => i != last).firstOrNull ?? candidates.first,
    );
  }
  return result;
}
