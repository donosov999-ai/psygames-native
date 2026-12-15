import 'dart:convert';

enum TrailAllocation {
  balanced,
  roundRobin,

  /// Pinned tasks leave an empty slot in their original source round.
  roundRobinBySourcePosition,
}

enum TrailPublishedOrder {
  keep,

  /// Keep the configured opening fixed, but let the new global map interleave
  /// old and new tasks. Consumers must protect any reached prefix by task ID.
  reflowAfterOpening,
}

typedef BandedTrailStep<T> = ({T task, int? band, int? round});

class _BandedTrailQueue<T> {
  _BandedTrailQueue(this.family, this.tasks);
  final int family;
  final List<({T task, int band})> tasks;
  int lastPlayed = -1;
}

/// Trailing rows may be appended. Published rows keep their order and identity.
class TrailGenerator<T> {
  const TrailGenerator({
    required this.idOf,
    required this.identityOf,
    required this.blockSize,
    this.allocation = TrailAllocation.balanced,
  });

  final String Function(T) idOf;

  /// Stable, deterministically ordered JSON data for the full published task,
  /// including route, source version and any fixed parameters.
  final Object Function(T) identityOf;
  final int blockSize;
  final TrailAllocation allocation;

  /// Rotate through source queues, each with its own batch size. The caller
  /// decides which authored sources and batching policy belong in a trail.
  static Iterable<E> interleave<E>(
    List<List<E>> queues,
    List<int> batchSizes,
  ) sync* {
    if (queues.length != batchSizes.length ||
        batchSizes.any((size) => size < 1)) {
      throw ArgumentError('Each source needs a positive batch size');
    }
    final offsets = List<int>.filled(queues.length, 0);
    while (true) {
      var found = false;
      for (final (index, queue) in queues.indexed) {
        final offset = offsets[index];
        if (offset >= queue.length) continue;
        final size = batchSizes[index];
        yield* queue.skip(offset).take(size);
        offsets[index] += size;
        found = true;
      }
      if (!found) return;
    }
  }

  /// Some authored courses put a newly curated exercise between two existing
  /// ones. Validate published identities first, then require the old relative
  /// order to survive the sort. Active attempts are addressed by task ID.
  List<T> generateRanked(
    List<List<T>> sources, {
    required int Function(T a, T b) compare,
    List<T> published = const [],
  }) {
    final result = generate(sources, published: published).toList()
      ..sort(compare);
    final oldIds = published.map(idOf).toSet();
    var index = 0;
    for (final task in result) {
      final id = idOf(task);
      if (oldIds.contains(id) && id != idOf(published[index++])) {
        throw StateError('Ranking would move published trail task: $id');
      }
    }
    return List.unmodifiable(result);
  }

  /// Keep a fixed opening, then spread authored queues across difficulty
  /// bands. Rotation switches families when possible, taking the largest
  /// remaining family and its least recently used queue.
  List<BandedTrailStep<T>> generateBanded(
    List<List<T>> sources, {
    required int Function(T) familyOf,
    required int familyCount,
    required int bandCount,
    required int roundSize,
    required List<String> opening,
    List<T> published = const [],
  }) {
    if (familyCount < 1 || bandCount < 1 || roundSize < 1) {
      throw ArgumentError('Invalid trail bands or rounds');
    }
    final validated = generate(sources, published: published, opening: opening);
    final fixed = validated.take(opening.length).toList();
    final fixedIds = opening.toSet();
    int family(T task) {
      final index = familyOf(task);
      if (index < 0 || index >= familyCount) {
        throw StateError('Missing trail family: ${idOf(task)}');
      }
      return index;
    }

    final tracks = [
      for (final queue in sources)
        if (queue.isNotEmpty)
          _BandedTrailQueue<T>(family(queue.first), [
            for (final (index, task) in queue.indexed)
              if (!fixedIds.contains(idOf(task)))
                (task: task, band: index * bandCount ~/ queue.length),
          ]),
    ];
    final result = <BandedTrailStep<T>>[
      for (final task in fixed) (task: task, band: null, round: null),
    ];
    var previousFamily = fixed.isEmpty ? -1 : family(fixed.last);
    var nextRound = 1;
    for (var band = 0; band < bandCount; band++) {
      final counts = List<int>.filled(familyCount, 0);
      for (final queue in tracks) {
        counts[queue.family] += queue.tasks
            .where((item) => item.band == band)
            .length;
      }
      final remaining = counts.fold<int>(0, (sum, count) => sum + count);
      final firstRoundFamilies = {
        for (final (index, count) in counts.indexed)
          if (count > 0) index,
      };
      for (var turn = 0; turn < remaining; turn++) {
        final available = [
          for (final (index, count) in counts.indexed)
            if (count > 0) index,
        ];
        final alternatives = available
            .where((index) => index != previousFamily)
            .toList();
        final eligible = alternatives.isEmpty ? available : alternatives;
        final firstRound = nextRound == 1
            ? eligible.where(firstRoundFamilies.contains).toList()
            : const <int>[];
        final best = (firstRound.isEmpty ? eligible : firstRound).reduce((
          a,
          b,
        ) {
          if (counts[a] == counts[b]) return a < b ? a : b;
          return counts[a] > counts[b] ? a : b;
        });
        final track = tracks
            .where(
              (queue) =>
                  queue.family == best && queue.tasks.firstOrNull?.band == band,
            )
            .reduce((a, b) => a.lastPlayed <= b.lastPlayed ? a : b);
        final task = track.tasks.removeAt(0).task;
        result.add((
          task: task,
          band: band + 1,
          round: nextRound + turn ~/ roundSize,
        ));
        track.lastPlayed = result.length;
        counts[best]--;
        previousFamily = best;
        firstRoundFamilies.remove(best);
      }
      nextRound += (remaining + roundSize - 1) ~/ roundSize;
    }
    return List.unmodifiable(result);
  }

  List<T> generate(
    List<List<T>> sources, {
    List<T> published = const [],
    List<String> opening = const [],
    TrailPublishedOrder publishedOrder = TrailPublishedOrder.keep,
  }) {
    if (blockSize < 1) throw ArgumentError.value(blockSize, 'blockSize');
    final entries = <String, (int, T)>{};
    for (final (index, queue) in sources.indexed) {
      for (final task in queue) {
        final id = idOf(task);
        if (id.isEmpty || entries.containsKey(id)) {
          throw StateError('Empty or duplicate trail task: $id');
        }
        entries[id] = (index, task);
      }
    }

    final result = <T>[];
    final used = <String>{};
    int? last;
    void pin(String id, T? previous) {
      final entry = entries[id];
      if (entry == null || !used.add(id)) {
        throw StateError('Missing or duplicate pinned trail task: $id');
      }
      if (previous != null &&
          jsonEncode(identityOf(previous)) !=
              jsonEncode(identityOf(entry.$2))) {
        throw StateError('Published trail task changed: $id');
      }
      result.add(entry.$2);
      last = entry.$1;
    }

    for (final (index, task) in published.indexed) {
      final id = idOf(task);
      if (index < opening.length && opening[index] != id) {
        throw StateError('Opening would move published trail task: $id');
      }
      pin(id, task);
    }
    final reflow = publishedOrder == TrailPublishedOrder.reflowAfterOpening;
    if (reflow) {
      // All previous rows have been validated before releasing their position.
      result.clear();
      used.clear();
      last = null;
    }
    for (final id in opening.skip(reflow ? 0 : published.length)) {
      pin(id, null);
    }

    if (allocation != TrailAllocation.balanced) {
      final rounds = allocation == TrailAllocation.roundRobinBySourcePosition
          ? sources
          : [
              for (final source in sources)
                source.where((task) => !used.contains(idOf(task))).toList(),
            ];
      result.addAll(
        interleave(
          rounds,
          List<int>.filled(rounds.length, blockSize),
        ).where((task) => !used.contains(idOf(task))),
      );
      return List.unmodifiable(result);
    }

    final queues = [
      for (final source in sources)
        source.where((task) => !used.contains(idOf(task))).toList(),
    ];
    void addBlock(int index) {
      final queue = queues[index];
      final count = queue.length < blockSize ? queue.length : blockSize;
      result.addAll(queue.take(count));
      queue.removeRange(0, count);
      last = index;
    }

    if (published.isEmpty || reflow) {
      for (final (index, queue) in queues.indexed) {
        if (queue.isNotEmpty) addBlock(index);
      }
    }
    while (true) {
      final candidates =
          [
            for (final (index, queue) in queues.indexed)
              if (queue.isNotEmpty) index,
          ]..sort((a, b) {
            final byCount = queues[b].length.compareTo(queues[a].length);
            return byCount == 0 ? a.compareTo(b) : byCount;
          });
      if (candidates.isEmpty) return List.unmodifiable(result);
      addBlock(
        candidates.where((index) => index != last).firstOrNull ??
            candidates.first,
      );
    }
  }
}

/// The JSON adapter for section-owned inventories. Game-specific identity is
/// part of the published row, not reconstructed from a display position.
List<Map<String, Object?>> generateRoundRobinTrailRows({
  required List<List<Map<String, Object?>>> sources,
  required List<Map<String, Object?>> published,
  List<Map<String, Object?>> opening = const [],
  String idField = 'id',
}) {
  String idOf(Map<String, Object?> row) {
    final id = row[idField];
    if (id is! String || id.isEmpty) {
      throw const FormatException('Missing trail task ID');
    }
    return id;
  }

  return TrailGenerator<Map<String, Object?>>(
    idOf: idOf,
    identityOf: (row) => row,
    blockSize: 1,
    allocation: TrailAllocation.roundRobin,
  ).generate(
    [if (opening.isNotEmpty) opening, ...sources],
    published: published,
    opening: opening.map(idOf).toList(growable: false),
  );
}
