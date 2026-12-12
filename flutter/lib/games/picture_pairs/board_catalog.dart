/// Authored levels for each card family. IDs use the source number, never the
/// position in the main game. Add new boards to the relevant source below.
const pairsBoardSources = <String, Map<int, List<int>>>{
  'pictures': {
    1: [0, 1],
    2: [0, 1, 2],
    3: [0, 1, 2, 3],
  },
  'numbers': {
    1: [2, 7],
    2: [2, 7, 4],
    3: [2, 7, 4, 8],
  },
  'icons': {
    1: [0, 1],
    2: [0, 1, 2],
    3: [0, 1, 2, 3],
  },
  'letters': {
    1: [0, 5],
    2: [0, 5, 6],
    3: [0, 5, 6, 8],
  },
  'dots': {
    1: [0, 6],
    2: [0, 6, 3],
    3: [0, 6, 3, 5],
  },
};

/// A mode can add a board for one group size without adding it to the others.
const pairsExtraBoards = <String, Map<int, List<int>>>{
  'numbers/2': {4: [2, 7, 4, 8, 0]},
};

Map<String, List<int>> collectPairsBoards(
  Map<String, Map<int, List<int>>> sources,
  Map<String, Map<int, List<int>>> extras,
) {
  final boards = <String, List<int>>{};
  for (final size in [2, 3, 4]) {
    for (final face in sources.keys) {
      final mode = '$face/$size';
      final byNumber = sources[face]!;
      final extra = extras[mode] ?? const <int, List<int>>{};
      for (final number in extra.keys) {
        if (byNumber.containsKey(number)) {
          throw FormatException('Duplicate board $mode/$number');
        }
      }
      final combined = {...byNumber, ...extra};
      for (final number in combined.keys.toList()..sort()) {
        final symbols = combined[number]!;
        final limit = face == 'numbers' ? 10 : 12;
        if (number < 1 ||
            symbols.length < 2 ||
            symbols.toSet().length != symbols.length ||
            symbols.any((symbol) => symbol < 0 || symbol >= limit)) {
          throw FormatException('Invalid board $mode/$number');
        }
        boards['$mode/$number'] = symbols;
      }
    }
  }
  for (final mode in extras.keys) {
    if (!sources.keys.any(
      (face) => [2, 3, 4].any((size) => mode == '$face/$size'),
    )) {
      throw FormatException('Unknown mode $mode');
    }
  }
  return boards;
}

final pairsBoards = collectPairsBoards(pairsBoardSources, pairsExtraBoards);

/// The first three tasks per mode form the agreed 45 steps.
final pairsFixedOpening = [
  for (final size in [2, 3, 4])
    for (final face in pairsBoardSources.keys)
      for (final number in [1, 2, 3]) '$face/$size/$number',
];

List<String> planPairsProgression(
  Map<String, List<int>> boards,
  List<String> previous,
) {
  final required = {...pairsFixedOpening, ...previous};
  final missing = required.difference(boards.keys.toSet());
  if (missing.isNotEmpty) {
    throw StateError('Missing authored boards: ${missing.join(', ')}');
  }
  if (previous.toSet().length != previous.length ||
      (previous.isNotEmpty &&
          (previous.length < pairsFixedOpening.length ||
              List.generate(
                pairsFixedOpening.length,
                (i) => i,
              ).any((i) => previous[i] != pairsFixedOpening[i])))) {
    throw StateError('Invalid published map or changed opening');
  }
  final result = previous.isEmpty ? [...pairsFixedOpening] : [...previous];
  final known = result.toSet();
  final queues = <String, List<String>>{};
  for (final key in boards.keys.where((key) => !known.contains(key))) {
    final mode = key.substring(0, key.lastIndexOf('/'));
    queues.putIfAbsent(mode, () => []).add(key);
  }
  final longest = queues.values.fold(
    0,
    (maxLength, queue) => queue.length > maxLength ? queue.length : maxLength,
  );
  for (var round = 0; round < longest; round++) {
    for (final queue in queues.values) {
      if (round < queue.length) result.add(queue[round]);
    }
  }
  return result;
}
