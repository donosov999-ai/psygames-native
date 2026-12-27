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
  ];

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
