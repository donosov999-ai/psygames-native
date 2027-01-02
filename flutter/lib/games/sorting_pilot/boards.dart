import '../animal_queue/model.dart';

const beforeQueueRoute = '/games/animal-queue?mode=before';
const beforeQueueId = 'animal_queue_before';
const flipTubesRoute = '/games/ball-sort?mode=flip';
const flipTubesId = 'ball_sort_flip';

final beforeQueues = List<AnimalQueue>.unmodifiable([
  AnimalQueue(
    const ['🐢', '🦉', '🐸'],
    const [QueueClue(ClueKind.before, 2, 0), QueueClue(ClueKind.before, 0, 1)],
  ),
  AnimalQueue(
    const ['🐻', '🐦', '🦁', '🐟'],
    const [
      QueueClue(ClueKind.last, 3),
      QueueClue(ClueKind.before, 1, 2),
      QueueClue(ClueKind.before, 2, 0),
    ],
  ),
  AnimalQueue(
    const ['🐼', '🐢', '🐰', '🐸', '🦊'],
    const [
      QueueClue(ClueKind.last, 2),
      QueueClue(ClueKind.next, 4, 3),
      QueueClue(ClueKind.before, 1, 3),
      QueueClue(ClueKind.before, 4, 0),
    ],
  ),
  AnimalQueue(
    const ['🦁', '🐰', '🦊', '🐻', '🐼'],
    const [
      QueueClue(ClueKind.before, 0, 1),
      QueueClue(ClueKind.before, 3, 0),
      QueueClue(ClueKind.before, 1, 4),
      QueueClue(ClueKind.before, 2, 3),
      QueueClue(ClueKind.before, 2, 1),
    ],
  ),
  AnimalQueue(
    const ['🐻', '🐼', '🦊', '🦁', '🐰', '🐦'],
    const [
      QueueClue(ClueKind.before, 3, 2),
      QueueClue(ClueKind.before, 0, 4),
      QueueClue(ClueKind.before, 5, 0),
      QueueClue(ClueKind.before, 2, 5),
      QueueClue(ClueKind.before, 4, 1),
      QueueClue(ClueKind.before, 3, 4),
    ],
  ),
  AnimalQueue(
    const ['🐻', '🐼', '🦊', '🦁', '🐰', '🐦', '🐟'],
    const [
      QueueClue(ClueKind.before, 6, 2),
      QueueClue(ClueKind.before, 4, 0),
      QueueClue(ClueKind.before, 2, 5),
      QueueClue(ClueKind.before, 3, 4),
      QueueClue(ClueKind.before, 1, 6),
      QueueClue(ClueKind.before, 5, 3),
      QueueClue(ClueKind.before, 2, 4),
    ],
  ),
]);

List<int> queueSteps(AnimalQueue board) {
  final moves = <int>[];
  while (!board.done) {
    final legal = board.legal();
    if (legal.isEmpty) return const [];
    final move = legal.first;
    moves.add(move);
    board = board.play(move)!;
  }
  return moves;
}

final class FlipTubes {
  FlipTubes(List<List<int>> tubes, {this.next = 1})
    : tubes = List.unmodifiable(tubes.map(List<int>.unmodifiable));

  // The first element is at the opening.
  final List<List<int>> tubes;
  final int next;
  bool get solved => tubes.every((tube) => tube.isEmpty);

  // Positive actions take the current front ball, negative ones turn the tube.
  FlipTubes? move(int action) {
    final slot = action.abs() - 1;
    if (slot < 0 || slot >= tubes.length) return null;
    final tube = tubes[slot];
    if (tube.isEmpty) return null;
    if (action < 0 ? tube.length < 2 : tube.first != next) return null;
    final changed = tubes.toList();
    changed[slot] = action < 0 ? tube.reversed.toList() : tube.sublist(1);
    return FlipTubes(changed, next: next + (action > 0 ? 1 : 0));
  }
}

final flipTubeBoards = List<FlipTubes>.unmodifiable([
  FlipTubes(const [
    [3, 1],
    [2, 4],
  ]),
  FlipTubes(const [
    [4, 5, 1],
    [6, 3, 2],
  ]),
  FlipTubes(const [
    [8, 3, 1],
    [9, 5, 2],
    [4, 6, 7],
  ]),
]);

/// The next number has exactly one source. Turning is only necessary when that
/// ball is at the far end. If it is buried, no other ball can legally come out.
List<int> flipTubeSteps(FlipTubes board) {
  final moves = <int>[];
  while (!board.solved) {
    final slot = board.tubes.indexWhere((tube) => tube.contains(board.next));
    if (slot < 0) return const [];
    final tube = board.tubes[slot];
    if (tube.first != board.next) {
      if (tube.last != board.next) return const [];
      moves.add(-slot - 1);
      board = board.move(-slot - 1)!;
    }
    moves.add(slot + 1);
    board = board.move(slot + 1)!;
  }
  return moves;
}

const traitChainRoute = '/games/animal-queue?mode=trait-chain';
const traitChainId = 'animal_queue_trait_chain';

class TraitChain {
  const TraitChain(this.start, this.end, this.strips, [this.order = const []]);

  final String start, end;
  final List<String> strips;
  final List<int> order;

  bool get solved => order.length == strips.length;
  String get tail => order.isEmpty ? start : strips[order.last];

  static bool oneChange(String a, String b) {
    if (a.length != b.length) return false;
    var changes = 0;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) changes++;
    }
    return changes == 1;
  }

  TraitChain? place(int slot) {
    if (slot < 0 || slot >= strips.length || order.contains(slot)) return null;
    final strip = strips[slot];
    if (!oneChange(tail, strip)) return null;
    if (order.length == strips.length - 1 && !oneChange(strip, end)) {
      return null;
    }
    return TraitChain(start, end, strips, List.unmodifiable([...order, slot]));
  }
}

const traitChainBoards = [
  TraitChain('010', '100', ['012', '102', '112']),
  TraitChain('011', '001', ['101', '111', '121', '211']),
  TraitChain('222', '100', ['120', '122', '220', '200', '210']),
];

List<int> traitChainSteps(TraitChain board) {
  if (board.solved) return const [];
  for (var slot = 0; slot < board.strips.length; slot++) {
    final next = board.place(slot);
    if (next == null) continue;
    if (next.solved) return [slot];
    final rest = traitChainSteps(next);
    if (rest.isNotEmpty) return [slot, ...rest];
  }
  return const [];
}
