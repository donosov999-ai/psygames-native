class ShootingGallery {
  ShootingGallery(this.size, this.target, List<int> values)
    : values = List.unmodifiable(values) {
    assert(values.length == size * size);
  }

  final int size;
  final int target;
  final List<int> values;

  late final int bestDistance = _minimumDistance(0, 0, 0);

  int _minimumDistance(int row, int usedColumns, int total) {
    if (row == size) return (total - target).abs();
    var closest = 1 << 30;
    for (var column = 0; column < size; column++) {
      final bit = 1 << column;
      if (usedColumns & bit != 0) continue;
      final distance = _minimumDistance(
        row + 1,
        usedColumns | bit,
        total + values[row * size + column],
      );
      if (distance == 0) return 0;
      if (distance < closest) closest = distance;
    }
    return closest;
  }

  bool canSelect(Set<int> shots, int cell) =>
      cell >= 0 &&
      cell < values.length &&
      shots.every(
        (shot) => shot ~/ size != cell ~/ size && shot % size != cell % size,
      );

  int total(Set<int> shots) => shots.fold(0, (sum, cell) => sum + values[cell]);

  bool solves(Set<int> shots) {
    if (shots.length != size) return false;
    final checked = <int>{};
    for (final shot in shots) {
      if (!canSelect(checked, shot)) return false;
      checked.add(shot);
    }
    return (total(shots) - target).abs() == bestDistance;
  }

  static final stages = List<ShootingGallery>.unmodifiable([
    ShootingGallery(4, 100, [
      41,
      24,
      55,
      76,
      48,
      71,
      46,
      24,
      75,
      57,
      31,
      38,
      21,
      41,
      26,
      55,
    ]),
    ShootingGallery(5, 251, [
      50,
      20,
      72,
      44,
      78,
      40,
      36,
      20,
      22,
      34,
      58,
      36,
      56,
      62,
      42,
      50,
      76,
      56,
      58,
      20,
      24,
      72,
      32,
      38,
      60,
    ]),
    ShootingGallery(7, 350, [
      29,
      53,
      62,
      72,
      47,
      42,
      36,
      71,
      37,
      71,
      37,
      28,
      46,
      34,
      43,
      44,
      77,
      78,
      22,
      31,
      43,
      26,
      54,
      44,
      66,
      61,
      56,
      76,
      23,
      30,
      22,
      77,
      73,
      20,
      75,
      36,
      30,
      44,
      22,
      74,
      65,
      77,
      46,
      69,
      37,
      32,
      60,
      49,
      57,
    ]),
  ]);
}
