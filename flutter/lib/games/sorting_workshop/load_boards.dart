part of 'model.dart';

final class Kits extends WorkshopBoard {
  const Kits(this.stock, this.recipes, this.target, [this.chosen = 0]);

  final List<int> stock;
  final List<List<int>> recipes;
  final int target, chosen;

  @override
  int get actionCount => recipes.length;
  @override
  bool get won => completed == target;
  @override
  Object get position => chosen;
  int get completed => recipes.indexed.where((e) => included(e.$1)).length;
  bool included(int index) => chosen & (1 << index) != 0;

  List<int> get remaining {
    final available = stock.toList();
    for (final (i, recipe) in recipes.indexed) {
      if (!included(i)) continue;
      for (final (type, amount) in recipe.indexed) {
        available[type] -= amount;
      }
    }
    return available;
  }

  @override
  Kits? play(int action) {
    if (!_valid(action, recipes.length) || included(action) || won) return null;
    final rest = remaining;
    if (recipes[action].indexed.any((e) => e.$2 > rest[e.$1])) return null;
    return Kits(stock, recipes, target, chosen | (1 << action));
  }
}

const kitBoards = [
  Kits(
    [2, 2],
    [
      [2, 2],
      [2, 0],
      [0, 2],
    ],
    2,
  ),
  Kits(
    [3, 3, 2],
    [
      [2, 2, 2],
      [2, 1, 0],
      [1, 1, 0],
      [0, 1, 2],
    ],
    3,
  ),
  Kits(
    [4, 3, 3],
    [
      [2, 2, 0],
      [0, 1, 3],
      [2, 0, 1],
      [0, 1, 1],
      [1, 1, 1],
      [1, 1, 0],
    ],
    4,
  ),
];

final class ParkingStacks extends WorkshopBoard {
  const ParkingStacks(
    this.capacity,
    this.departure,
    this.stacks, {
    this.arrived = 0,
    this.departed = 0,
  });

  final List<int> capacity, departure;
  final List<List<int>> stacks;
  final int arrived, departed;
  bool get arriving => arrived < departure.length;
  int? get next => arriving
      ? arrived
      : won
      ? null
      : departure[departed];

  @override
  int get actionCount => stacks.length;
  @override
  bool get won => departed == departure.length;
  @override
  Object get position =>
      (arrived, departed, stacks.map((stack) => stack.join(',')).join('|'));

  @override
  ParkingStacks? play(int action) {
    if (!_valid(action, stacks.length) || won) return null;
    final stack = stacks[action];
    if (arriving) {
      if (stack.length == capacity[action]) return null;
      return ParkingStacks(
        capacity,
        departure,
        _replace(stacks, action, List.unmodifiable([...stack, arrived])),
        arrived: arrived + 1,
        departed: departed,
      );
    }
    if (stack.isEmpty || stack.last != next) return null;
    return ParkingStacks(
      capacity,
      departure,
      _replace(stacks, action, List.unmodifiable(stack.take(stack.length - 1))),
      arrived: arrived,
      departed: departed + 1,
    );
  }
}

const parkingBoards = [
  ParkingStacks([2, 2], [1, 2, 0], [[], []]),
  ParkingStacks([2, 3], [2, 4, 1, 3, 0], [[], []]),
  ParkingStacks([2, 2, 3], [2, 5, 0, 4, 3, 6, 1], [[], [], []]),
];

final class WeightBins extends WorkshopBoard {
  const WeightBins(
    this.capacity,
    this.weights,
    this.limit,
    this.loads, [
    this.index = 0,
  ]);

  final int capacity, limit, index;
  final List<int> weights, loads;
  int get used => loads.where((value) => value != 0).length;

  @override
  int get actionCount => loads.length;
  @override
  bool get won => index == weights.length && used <= limit;
  @override
  Object get position => (index, loads.join(','));

  @override
  WeightBins? play(int action) {
    if (!_valid(action, loads.length) || index == weights.length) return null;
    final total = loads[action] + weights[index];
    if (total > capacity) return null;
    return WeightBins(
      capacity,
      weights,
      limit,
      _replace(loads, action, total),
      index + 1,
    );
  }
}

const weightBoards = [
  WeightBins(8, [5, 4, 3, 4], 2, [0, 0, 0]),
  WeightBins(10, [6, 5, 3, 4, 2], 2, [0, 0, 0]),
  WeightBins(9, [6, 3, 4, 5, 2, 7], 3, [0, 0, 0, 0]),
];

final class Preferences extends WorkshopBoard {
  const Preferences(this.scores, this.target, [this.order = const []]);

  final List<List<int>> scores;
  final int target;
  final List<int> order;
  int get score =>
      order.indexed.fold(0, (total, e) => total + scores[e.$1][e.$2]);

  @override
  int get actionCount => scores.first.length;
  @override
  bool get won => order.length == scores.length && score >= target;
  @override
  Object get position => order.join(',');

  @override
  Preferences? play(int action) {
    if (!_valid(action, actionCount) ||
        order.length == scores.length ||
        order.contains(action) ||
        scores[order.length][action] == 0) {
      return null;
    }
    return Preferences(scores, target, List.unmodifiable([...order, action]));
  }
}

const preferenceBoards = [
  Preferences([
    [3, 2, 0],
    [3, 0, 1],
    [0, 2, 3],
  ], 8),
  Preferences([
    [3, 3, 1, 0],
    [3, 3, 0, 0],
    [0, 1, 2, 3],
    [0, 0, 3, 2],
  ], 12),
  Preferences([
    [3, 1, 3, 0, 0],
    [3, 0, 2, 0, 2],
    [0, 3, 0, 2, 1],
    [0, 0, 2, 3, 2],
    [2, 0, 0, 3, 2],
  ], 14),
];

final class FirstFit extends WorkshopBoard {
  const FirstFit(this.widths, this.blocks, this.slots);

  final List<int> widths, blocks;
  final List<List<int>> slots;

  int occupied(int slot) =>
      slots[slot].fold(0, (total, id) => total + blocks[id]);
  bool placed(int action) => slots.any((slot) => slot.contains(action));

  @override
  int get actionCount => blocks.length;
  @override
  bool get won =>
      slots.fold(0, (int total, row) => total + row.length) == blocks.length;
  @override
  Object get position => slots.map((slot) => slot.join(',')).join('|');

  @override
  FirstFit? play(int action) {
    if (!_valid(action, blocks.length) || placed(action)) return null;
    for (var i = 0; i < widths.length; i++) {
      if (widths[i] - occupied(i) >= blocks[action]) {
        return FirstFit(
          widths,
          blocks,
          _replace(slots, i, List.unmodifiable([...slots[i], action])),
        );
      }
    }
    return null;
  }
}

const firstFitBoards = [
  FirstFit([6, 3], [3, 2, 4], [[], []]),
  FirstFit([6, 4, 3], [2, 4, 3, 2, 2], [[], [], []]),
  FirstFit([7, 5, 4], [2, 4, 3, 3, 2, 2], [[], [], []]),
];

final class Dispatch extends WorkshopBoard {
  const Dispatch(
    this.durations,
    this.jobs,
    this.cutoff,
    this.goal, {
    this.loads = const [0, 0],
    this.lanes = const [[], []],
  });

  final List<(int, int)> durations;
  final List<int> jobs, loads;
  final List<List<int>> lanes;
  final int cutoff, goal;

  bool sent(int action) => lanes.any((lane) => lane.contains(action));
  int get makespan => _max(loads);
  bool get allSent =>
      lanes.fold(0, (int total, row) => total + row.length) == jobs.length;
  (int, int) times(int action) => durations[jobs[action]];

  @override
  int get actionCount => jobs.length;
  @override
  bool get won => allSent && makespan > goal;
  @override
  Object get position =>
      (lanes.map((lane) => lane.join(',')).join('|'), loads.join(','));

  @override
  Dispatch? play(int action) {
    if (!_valid(action, jobs.length) || sent(action)) return null;
    final (left, right) = times(action);
    // Equal service times prefer the worker on the left.
    final preferred = left <= right ? 0 : 1;
    final worker = loads[preferred] >= cutoff ? 1 - preferred : preferred;
    final time = worker == 0 ? left : right;
    return Dispatch(
      durations,
      jobs,
      cutoff,
      goal,
      loads: _replace(loads, worker, loads[worker] + time),
      lanes: _replace(
        lanes,
        worker,
        List.unmodifiable([...lanes[worker], action]),
      ),
    );
  }
}

const dispatchBoards = [
  Dispatch([(2, 5), (4, 2)], [0, 0, 0, 1], 4, 7),
  Dispatch([(2, 7), (5, 2), (3, 4)], [0, 0, 0, 1, 2], 5, 9),
  Dispatch([(2, 7), (6, 2), (3, 3)], [0, 0, 0, 1, 1, 2], 4, 12),
];
