import '../diogen/logic_model.dart';
import '../mental_rotation/cube_faces.dart';
import '../mental_rotation/net.dart';

class SuguruDiceDeal {
  SuguruDiceDeal({
    required this.width,
    required this.height,
    required this.active,
    required this.givens,
  }) : layout = LogicLayout.square(width, height) {
    if (active.isEmpty ||
        active.length % 6 != 0 ||
        active.any((i) => i < 0 || i >= width * height) ||
        givens.entries.any(
          (entry) =>
              !active.contains(entry.key) || entry.value < 1 || entry.value > 6,
        )) {
      throw ArgumentError('Invalid Suguru dice deal');
    }
  }

  final int width;
  final int height;
  final Set<int> active;
  final Map<int, int> givens;
  final LogicLayout layout;

  int get cellCount => width * height;

  List<int> opening() => [
    for (var i = 0; i < cellCount; i++)
      if (active.contains(i)) givens[i] ?? unentered else 0,
  ];

  Iterable<int> neighbors(int i) => layout.neighbors(i).where(active.contains);

  bool duplicate(int i, List<int> digits) =>
      digits[i] > 0 &&
      layout.neighbors(i, corners: true).any((j) => digits[j] == digits[i]);

  Map<int, CubeFace>? fold(Set<int> region) {
    if (region.length != 6 || !active.containsAll(region)) return null;
    final edges = region.fold(
      0,
      (n, i) => n + neighbors(i).where(region.contains).length,
    );
    if (edges != 10) return null;
    final cells = {for (final i in region) i: NetCell(i % width, i ~/ width)};
    final faces = foldNet(CubeNet('suguru', cells.values.toList()));
    return faces == null
        ? null
        : {
            for (final entry in cells.entries)
              entry.key: faces[netCellKey(entry.value)]!,
          };
  }

  bool formsDie(Map<int, CubeFace> folded, List<int> digits) {
    final numbers = {
      for (final entry in folded.entries) entry.value: digits[entry.key],
    };
    if (numbers.length != 6 ||
        numbers.values.toSet().length != 6 ||
        numbers.values.any((d) => d < 1 || d > 6)) {
      return false;
    }
    return numbers[CubeFace.up]! + numbers[CubeFace.down]! == 7 &&
        numbers[CubeFace.front]! + numbers[CubeFace.back]! == 7 &&
        numbers[CubeFace.left]! + numbers[CubeFace.right]! == 7;
  }

  Set<int> cellsFor(List<int> regions, int group) => {
    for (final cell in active)
      if (regions[cell] == group) cell,
  };

  bool canRestore(List<int> digits, List<int> regions) =>
      digits.length == cellCount &&
      regions.length == cellCount &&
      digits.indexed.every((entry) {
        final (i, value) = entry;
        if (!active.contains(i)) return value == 0 && regions[i] == -1;
        return (givens[i] == null
                ? value == unentered || (value >= 1 && value <= 6)
                : value == givens[i]) &&
            regions[i] >= -1 &&
            regions[i] < active.length ~/ 6;
      }) &&
      regions
          .toSet()
          .where((id) => id >= 0)
          .every((id) => fold(cellsFor(regions, id)) != null);

  bool solved(List<int> digits, List<int> regions) {
    if (!canRestore(digits, regions) ||
        active.any(
          (i) =>
              digits[i] == unentered || duplicate(i, digits) || regions[i] < 0,
        )) {
      return false;
    }
    return regions
        .toSet()
        .where((i) => i >= 0)
        .every((id) => formsDie(fold(cellsFor(regions, id))!, digits));
  }
}
