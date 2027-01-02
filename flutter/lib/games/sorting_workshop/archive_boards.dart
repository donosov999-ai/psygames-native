part of 'model.dart';

final class CoinCycle extends WorkshopBoard {
  const CoinCycle(this.slots, [this.buffer]);

  final List<int?> slots;
  final int? buffer;

  int get misplaced => slots.indexed.where((e) => e.$2 != e.$1 + 1).length;
  @override
  int get actionCount => slots.length + 1;
  @override
  bool get won => misplaced == 0;
  @override
  Object get position => (slots.join(','), buffer);

  @override
  CoinCycle? play(int action) {
    if (won) return null;
    final held = buffer;
    if (held == null) {
      final first = slots.indexed.firstWhere((e) => e.$2 != e.$1 + 1).$1;
      return action == first
          ? CoinCycle(_replace(slots, first, null), slots[first])
          : null;
    }
    final hole = slots.indexOf(null);
    if (held == hole + 1) {
      return action == slots.length
          ? CoinCycle(_replace(slots, hole, held))
          : null;
    }
    final next = slots.indexOf(hole + 1);
    if (action != next) return null;
    return CoinCycle(
      _replace(_replace(slots, hole, hole + 1), next, null),
      held,
    );
  }
}

const coinBoards = [
  CoinCycle([2, 3, 1, 4]),
  CoinCycle([3, 1, 2, 5, 4]),
  CoinCycle([4, 6, 2, 5, 1, 3]),
];

final class QueueMerge extends WorkshopBoard {
  const QueueMerge(this.rows, this.target, [this.offsets = const []]);

  final List<List<int>> rows;
  final List<int> target, offsets;

  int taken(int lane) => offsets.isEmpty ? 0 : offsets[lane];
  int get emitted => offsets.fold(0, (sum, used) => sum + used);

  @override
  int get actionCount => rows.length;
  @override
  bool get won => emitted == target.length;
  @override
  Object get position => offsets.join(',');

  @override
  QueueMerge? play(int action) {
    if (!_valid(action, rows.length) || won) return null;
    final lane = rows[action];
    final offset = taken(action);
    if (offset == lane.length || lane[offset] != target[emitted]) return null;
    final offsets = [for (var i = 0; i < rows.length; i++) taken(i)];
    offsets[action]++;
    return QueueMerge(rows, target, List.unmodifiable(offsets));
  }
}

const queueMergeBoards = [
  QueueMerge(
    [
      [1, 4],
      [2, 3, 5],
    ],
    [1, 2, 3, 4, 5],
  ),
  QueueMerge(
    [
      [1, 3, 5],
      [1, 2, 6],
    ],
    [1, 1, 2, 3, 5, 6],
  ),
  QueueMerge(
    [
      [2, 4],
      [1, 4, 8],
      [3, 6, 9],
    ],
    [1, 2, 3, 4, 4, 6, 8, 9],
  ),
  QueueMerge(
    [
      [4, 1],
      [3, 2],
    ],
    [3, 4, 2, 1],
  ),
  QueueMerge(
    [
      [5, 1],
      [3, 6],
      [4, 2],
    ],
    [4, 5, 3, 6, 2, 1],
  ),
  QueueMerge(
    [
      [3, 1, 4],
      [6, 2, 5],
      [7, 8],
    ],
    [3, 6, 7, 1, 8, 2, 4, 5],
  ),
];

final class RunScore extends WorkshopBoard {
  const RunScore(
    this.row,
    this.replacements,
    this.target, [
    this.changed = const [],
  ]);

  final List<int> row, replacements, changed;
  final int target;

  int get score => row.indexed.where((e) {
    final (i, value) = e;
    return (i > 0 && row[i - 1] == value) ||
        (i + 1 < row.length && row[i + 1] == value);
  }).length;

  @override
  int get actionCount => row.length;
  @override
  bool get won => changed.length == replacements.length && score >= target;
  @override
  Object get position =>
      (row.join(','), changed.fold<int>(0, (mask, i) => mask | 1 << i));

  @override
  RunScore? play(int action) {
    if (!_valid(action, row.length) ||
        changed.contains(action) ||
        changed.length == replacements.length) {
      return null;
    }
    return RunScore(
      _replace(row, action, replacements[changed.length]),
      replacements,
      target,
      List.unmodifiable([...changed, action]),
    );
  }
}

const runScoreBoards = [
  RunScore([1, 2, 1, 2], [1], 3),
  RunScore([1, 2, 3, 2, 1], [1, 1], 4),
  RunScore([1, 2, 3, 2, 3, 1, 2], [2, 2, 3], 6),
];

final class RailTransfer extends WorkshopBoard {
  const RailTransfer(
    this.depots,
    this.target,
    this.capacity, [
    this.rail = const [],
  ]);

  final List<List<int>> depots;
  final List<int> target, rail;
  final int capacity;

  @override
  int get actionCount => depots.length * 2;
  @override
  bool get won =>
      depots.first.length == target.length &&
      depots.first.indexed.every((e) => e.$2 == target[e.$1]);
  @override
  Object get position =>
      (depots.map((d) => d.join(',')).join('|'), rail.join(','));

  @override
  RailTransfer? play(int action) {
    if (!_valid(action, actionCount)) return null;
    final slot = action ~/ 2;
    final depot = depots[slot];
    if (action.isEven) {
      if (depot.isEmpty || rail.length == capacity) return null;
      return RailTransfer(
        _replace(depots, slot, List.unmodifiable(depot.take(depot.length - 1))),
        target,
        capacity,
        List.unmodifiable([depot.last, ...rail]),
      );
    }
    if (rail.isEmpty || depot.length == capacity) return null;
    return RailTransfer(
      _replace(depots, slot, List.unmodifiable([...depot, rail.first])),
      target,
      capacity,
      List.unmodifiable(rail.skip(1)),
    );
  }
}

const railBoards = [
  RailTransfer(
    [
      [3],
      [2, 1],
      [],
    ],
    [1, 2, 3],
    3,
  ),
  RailTransfer(
    [
      [5, 3],
      [4, 1],
      [2],
    ],
    [1, 2, 3],
    3,
  ),
  RailTransfer(
    [
      [3, 1, 7],
      [4, 5],
      [2, 6],
    ],
    [1, 2, 3],
    3,
  ),
];

final class DominoChain extends WorkshopBoard {
  const DominoChain(this.tiles, [this.order = const []]);

  final List<(int, int)> tiles;
  final List<int> order;

  (int, int) oriented(int action) {
    final (left, right) = tiles[action ~/ 2];
    return action.isEven ? (left, right) : (right, left);
  }

  bool used(int action) => order.any((other) => other ~/ 2 == action ~/ 2);
  bool duplicateSide(int action) {
    final (left, right) = tiles[action ~/ 2];
    return action.isOdd && left == right;
  }

  @override
  int get actionCount => tiles.length * 2;
  @override
  bool get won => order.length == tiles.length;
  @override
  Object get position => (
    order.fold<int>(0, (mask, step) => mask | (1 << (step ~/ 2))),
    order.isEmpty ? -1 : oriented(order.last).$2,
  );

  @override
  DominoChain? play(int action) {
    if (!_valid(action, actionCount) || used(action) || duplicateSide(action)) {
      return null;
    }
    if (order.isNotEmpty && oriented(order.last).$2 != oriented(action).$1) {
      return null;
    }
    return DominoChain(tiles, List.unmodifiable([...order, action]));
  }
}

const dominoChainBoards = [
  DominoChain([(1, 4), (2, 4), (1, 3), (3, 3)]),
  DominoChain([(2, 3), (4, 5), (1, 4), (1, 3), (5, 5)]),
  DominoChain([(1, 4), (0, 1), (2, 2), (2, 4), (1, 3), (0, 3), (2, 5)]),
];

class CrewJob {
  const CrewJob(this.days, this.crewA, this.crewB, {this.after});
  final int days, crewA, crewB;
  final int? after;
}

final class CrewSchedule extends WorkshopBoard {
  const CrewSchedule(
    this.jobs,
    this.capacityA,
    this.capacityB,
    this.deadline, [
    this.starts = const [],
  ]);

  final List<CrewJob> jobs;
  final int capacityA, capacityB, deadline;
  final List<int> starts;

  @override
  int get actionCount => deadline;
  @override
  bool get won => starts.length == jobs.length;
  @override
  Object get position => starts.join(',');

  @override
  CrewSchedule? play(int action) {
    if (!_valid(action, deadline) || won) return null;
    final job = jobs[starts.length];
    final end = action + job.days;
    if (end > deadline) return null;
    if (job.after case final predecessor?) {
      if (predecessor >= starts.length ||
          starts[predecessor] + jobs[predecessor].days > action) {
        return null;
      }
    }
    for (var day = action; day < end; day++) {
      var crewA = job.crewA;
      var crewB = job.crewB;
      for (final (i, start) in starts.indexed) {
        final previous = jobs[i];
        if (start <= day && day < start + previous.days) {
          crewA += previous.crewA;
          crewB += previous.crewB;
        }
      }
      if (crewA > capacityA || crewB > capacityB) return null;
    }
    return CrewSchedule(
      jobs,
      capacityA,
      capacityB,
      deadline,
      List.unmodifiable([...starts, action]),
    );
  }
}

const scheduleBoards = [
  CrewSchedule(
    [CrewJob(2, 2, 1), CrewJob(2, 1, 2), CrewJob(2, 2, 2, after: 0)],
    3,
    3,
    4,
  ),
  CrewSchedule(
    [
      CrewJob(2, 3, 1),
      CrewJob(3, 1, 2),
      CrewJob(2, 2, 2, after: 0),
      CrewJob(2, 2, 2),
    ],
    4,
    3,
    7,
  ),
  CrewSchedule(
    [
      CrewJob(2, 3, 1),
      CrewJob(3, 2, 2),
      CrewJob(2, 1, 3, after: 0),
      CrewJob(3, 3, 2, after: 1),
    ],
    5,
    4,
    8,
  ),
];

sealed class SortRule {
  const SortRule();

  int destination(int traits);
}

final class SortBranch extends SortRule {
  const SortBranch(this.trait, this.yes, this.no);
  final int trait;
  final SortRule yes, no;

  @override
  int destination(int traits) =>
      (traits & (1 << trait) != 0 ? yes : no).destination(traits);
}

final class SortLeaf extends SortRule {
  const SortLeaf(this.zone);
  final int zone;

  @override
  int destination(int traits) => zone;
}

final class DecisionSort extends WorkshopBoard {
  const DecisionSort(this.rules, this.items, this.zones, [this.index = 0]);

  final SortRule rules;
  final List<int> items;
  final int zones, index;

  String label(int mask) => [
    for (var i = 0; i < 3; i++)
      if (mask & (1 << i) != 0) _letter(i),
  ].join(' + ');

  @override
  int get actionCount => zones;
  @override
  bool get won => index == items.length;
  @override
  Object get position => index;

  @override
  DecisionSort? play(int action) {
    if (won || rules.destination(items[index]) != action) return null;
    return DecisionSort(rules, items, zones, index + 1);
  }
}

const decisionBoards = [
  DecisionSort(
    SortBranch(0, SortLeaf(0), SortBranch(1, SortLeaf(1), SortLeaf(2))),
    [1, 0, 3, 2],
    3,
  ),
  DecisionSort(
    SortBranch(2, SortBranch(0, SortLeaf(0), SortLeaf(1)), SortLeaf(2)),
    [5, 2, 4, 7, 0],
    3,
  ),
  DecisionSort(
    SortBranch(
      1,
      SortBranch(2, SortLeaf(0), SortLeaf(1)),
      SortBranch(0, SortLeaf(2), SortLeaf(3)),
    ),
    [3, 5, 6, 4, 1, 2, 7, 0],
    4,
  ),
];

final class ConditionalKit extends WorkshopBoard {
  const ConditionalKit(
    this.total,
    this.minimumA,
    this.minimumB,
    this.stock, [
    this.order = const [],
  ]);

  final int total, minimumA, minimumB;
  final List<int> stock, order;

  int countOf(int item) => order.where((id) => id == item).length;
  int get requiredFlowers => order.isEmpty
      ? 0
      : order.first == 0
      ? minimumA
      : minimumB;

  @override
  int get actionCount => 3;
  @override
  bool get won => order.length == total && countOf(2) > 0;
  @override
  Object get position => order.join(',');

  @override
  ConditionalKit? play(int action) {
    if (!_valid(action, stock.length) ||
        won ||
        order.length == total ||
        countOf(action) == stock[action]) {
      return null;
    }
    if (order.isEmpty && action == 2) return null;
    if (order.isNotEmpty) {
      final required = order.length < requiredFlowers ? order.first : 2;
      if (action != required) return null;
    }
    return ConditionalKit(
      total,
      minimumA,
      minimumB,
      stock,
      List.unmodifiable([...order, action]),
    );
  }
}

const bouquetBoards = [
  ConditionalKit(4, 2, 1, [2, 1, 3]),
  ConditionalKit(5, 2, 3, [2, 3, 2]),
  ConditionalKit(6, 3, 2, [3, 2, 3]),
];

final class Subsequence extends WorkshopBoard {
  const Subsequence(
    this.queue,
    this.increasing,
    this.byLength,
    this.target, {
    this.index = 0,
    this.selected = const [],
  });

  final List<int> queue, selected;
  final bool increasing, byLength;
  final int target, index;

  int get score =>
      byLength ? selected.length : selected.fold(0, (sum, n) => sum + n);

  @override
  int get actionCount => 2;
  @override
  bool get won => index == queue.length && score >= target;
  @override
  Object get position => (index, selected.lastOrNull, score);

  @override
  Subsequence? play(int action) {
    if (!_valid(action, actionCount) || index == queue.length) return null;
    final value = queue[index];
    if (action == 1 && selected.isNotEmpty) {
      final legal = increasing ? value > selected.last : value < selected.last;
      if (!legal) return null;
    }
    return Subsequence(
      queue,
      increasing,
      byLength,
      target,
      index: index + 1,
      selected: action == 0
          ? selected
          : List.unmodifiable([...selected, value]),
    );
  }
}

const subsequenceBoards = [
  Subsequence([4, 1, 3, 5, 2], true, true, 3),
  Subsequence([6, 2, 5, 3, 7, 4, 8], true, true, 4),
  Subsequence([3, 5, 2, 8, 4, 6, 9, 7, 10], true, true, 5),
  Subsequence([7, 9, 5, 4, 6], false, false, 18),
  Subsequence([3, 11, 9, 10, 7, 8, 6], false, false, 35),
  Subsequence([10, 16, 12, 8, 14, 11, 9, 7, 4], false, false, 61),
];

final class IntersectionEvidence extends WorkshopBoard {
  const IntersectionEvidence(this.groups, this.items, [this.index = 0]);

  final List<List<int>> groups;
  final List<int> items;
  final int index;

  String label(int mask) => [
    for (var i = 0; i < groups.length; i++)
      if (mask & (1 << i) != 0) _letter(i),
  ].join(' + ');

  @override
  int get actionCount => 1 << groups.length;
  @override
  bool get won => index == items.length;
  @override
  Object get position => index;

  @override
  IntersectionEvidence? play(int action) {
    if (won) return null;
    var mask = 0;
    for (final (i, group) in groups.indexed) {
      if (group.contains(items[index])) mask |= 1 << i;
    }
    return action == mask
        ? IntersectionEvidence(groups, items, index + 1)
        : null;
  }
}

const evidenceBoards = [
  IntersectionEvidence(
    [
      [2, 3, 5],
      [1, 3, 5],
    ],
    [1, 2, 3, 4, 5],
  ),
  IntersectionEvidence(
    [
      [2, 4, 6],
      [3, 5, 6],
    ],
    [3, 1, 4, 5, 6, 2],
  ),
  IntersectionEvidence(
    [
      [1, 3, 5, 7],
      [2, 3, 6, 7],
      [4, 5, 6, 7],
    ],
    [6, 3, 2, 1, 4, 5, 7, 8],
  ),
];

final class CrewIntervals extends WorkshopBoard {
  const CrewIntervals(this.shifts, this.target, [this.picked = 0]);

  final List<(int, int)> shifts;
  final int target, picked;

  bool used(int action) => picked & (1 << action) != 0;
  int get count => shifts.indexed.where((entry) => used(entry.$1)).length;

  @override
  int get actionCount => shifts.length;
  @override
  bool get won => count == target;
  @override
  Object get position => picked;

  @override
  CrewIntervals? play(int action) {
    if (!_valid(action, shifts.length) || used(action) || won) return null;
    final (start, end) = shifts[action];
    for (final (i, (otherStart, otherEnd)) in shifts.indexed) {
      if (used(i) && start < otherEnd && otherStart < end) return null;
    }
    return CrewIntervals(shifts, target, picked | (1 << action));
  }
}

const intervalBoards = [
  CrewIntervals([(0, 3), (1, 5), (3, 5), (5, 7)], 3),
  CrewIntervals([(0, 4), (1, 3), (3, 5), (2, 6), (5, 9), (7, 10)], 3),
  CrewIntervals([(0, 5), (1, 3), (3, 5), (2, 8), (5, 7), (7, 8), (8, 10)], 5),
];
