class OpenPairsPuzzle {
  OpenPairsPuzzle({required this.side, required List<String> pictures})
    : pictures = List.unmodifiable(pictures) {
    if (side < 2 ||
        pictures.length < requiredPairs * 2 ||
        pictures.any(
          (picture) =>
              picture.length != side * side ||
              !RegExp(r'^[012]+$').hasMatch(picture),
        )) {
      throw ArgumentError('Invalid open-pairs grid');
    }
    final repeats = <String, int>{};
    for (final picture in pictures) {
      repeats.update(picture, (count) => count + 1, ifAbsent: () => 1);
    }
    if (repeats.values.where((count) => count == 2).length != requiredPairs ||
        repeats.values.any((count) => count > 2)) {
      throw ArgumentError(
        'Exactly three pictures must each have one exact match',
      );
    }
  }

  static const requiredPairs = 3;

  final int side;
  final List<String> pictures;

  bool _valid(int index) => index >= 0 && index < pictures.length;

  /// Pixel order is part of a picture's identity. Do not canonicalize by shape.
  bool matches(int left, int right) =>
      left != right &&
      _valid(left) &&
      _valid(right) &&
      pictures[left] == pictures[right];

  bool validFound(Set<int> found) =>
      found.length <= requiredPairs * 2 &&
      found.every((i) => _valid(i) && found.any((j) => matches(i, j)));

  bool solved(Set<int> found) =>
      found.length == requiredPairs * 2 && validFound(found);
}
