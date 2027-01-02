typedef Lever = ({int left, int right, int leftArm, int rightArm});

class MobileBalance {
  MobileBalance(this.weights, this.levers, this.given)
    : _slots = List.generate(weights.length, (i) => given[i]);

  static List<MobileBalance> levels() => [
    MobileBalance(
      const [2, 3, 6, 8, 9, 12, 20],
      const {
        0: (left: 1, right: 2, leftArm: 3, rightArm: 2),
        1: (left: 3, right: 4, leftArm: 3, rightArm: 1),
        2: (left: 5, right: 6, leftArm: 1, rightArm: 3),
      },
      const {0: 20, 3: 2},
    ),
    MobileBalance(
      const [2, 3, 4, 6, 8, 9, 12, 18, 26],
      const {
        0: (left: 1, right: 2, leftArm: 4, rightArm: 9),
        1: (left: 3, right: 4, leftArm: 2, rightArm: 1),
        3: (left: 5, right: 6, leftArm: 2, rightArm: 1),
        4: (left: 7, right: 8, leftArm: 3, rightArm: 1),
      },
      const {0: 26, 2: 8},
    ),
    for (final (solution, givens) in _practice)
      _practiceBoard(solution, givens),
  ];

  // Node order matches the two diagrams above. Reduced arm ratios require
  // equal torque, while each parent still requires the sum of its two loads.
  static const _practice = [
    ([20, 12, 8, 7, 5, 2, 6], [0, 3]),
    ([26, 18, 8, 4, 14, 5, 3], [0, 6]),
    ([39, 15, 24, 7, 8, 14, 10], [0]),
    ([32, 20, 12, 6, 14, 4, 8], [0]),
    ([34, 18, 16, 8, 10, 2, 14], [0]),
    ([36, 12, 24, 4, 8, 9, 15], [0]),
    ([48, 30, 18, 20, 10, 5, 15, 4, 6], [0, 2]),
    ([45, 30, 15, 18, 12, 16, 2, 9, 3], [0, 2]),
    ([56, 49, 7, 21, 28, 15, 6, 18, 10], [0]),
    ([42, 36, 6, 24, 12, 9, 15, 4, 8], [0]),
    ([54, 45, 9, 27, 18, 12, 15, 16, 2], [0]),
    ([56, 42, 14, 27, 15, 9, 18, 3, 12], [0]),
  ];

  static MobileBalance _practiceBoard(
    List<int> solution,
    List<int> givenNodes,
  ) {
    final branches = solution.length == 7
        ? const {0: (1, 2), 1: (3, 4), 2: (5, 6)}
        : const {0: (1, 2), 1: (3, 4), 3: (5, 6), 4: (7, 8)};
    final levers = <int, Lever>{};
    for (final MapEntry(key: node, value: (left, right)) in branches.entries) {
      final common = solution[left].gcd(solution[right]);
      levers[node] = (
        left: left,
        right: right,
        leftArm: solution[right] ~/ common,
        rightArm: solution[left] ~/ common,
      );
    }
    return MobileBalance(
      List.unmodifiable([...solution]..sort()),
      Map.unmodifiable(levers),
      {for (final node in givenNodes) node: solution[node]},
    );
  }

  final List<int> weights;
  final Map<int, Lever> levers;
  final Map<int, int> given;
  final List<int?> _slots;

  int? weightAt(int node) => _slots[node];
  bool isUnused(int weight) =>
      weights.contains(weight) && !_slots.contains(weight);

  bool setWeight(int node, int? weight) {
    if (node < 0 ||
        node >= _slots.length ||
        given.containsKey(node) ||
        (weight != null && !isUnused(weight))) {
      return false;
    }
    _slots[node] = weight;
    return true;
  }

  bool? leverCorrect(int node) {
    final lever = levers[node]!;
    final total = _slots[node];
    final left = _slots[lever.left];
    final right = _slots[lever.right];
    if (total == null || left == null || right == null) return null;
    return total == left + right &&
        left * lever.leftArm == right * lever.rightArm;
  }

  bool get solved =>
      !_slots.contains(null) &&
      levers.keys.every((node) => leverCorrect(node) == true);
}
