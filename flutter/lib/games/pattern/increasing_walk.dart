class IncreasingWalk {
  IncreasingWalk(this.size, this.goal);

  final int size;
  final int goal;

  late final digits = List<int?>.filled(size * size, null);
  final _path = <int>[];

  bool get ready => digits.every((digit) => digit != null);
  List<int> get path => List.unmodifiable(_path);

  List<int> get numbers => [
    for (var i = 1; i < _path.length; i += 2)
      digits[_path[i - 1]]! * 10 + digits[_path[i]]!,
  ];

  bool get solved => _path.length.isEven && _path.length ~/ 2 >= goal;

  bool canStep(int cell) {
    if (!ready || cell < 0 || cell >= digits.length) return false;
    if (_path.isEmpty) return true;
    final last = _path.last;
    final distance =
        (last ~/ size - cell ~/ size).abs() + (last % size - cell % size).abs();
    if (distance > 1) return false;
    if (_path.length.isEven || _path.length == 1) return true;
    final prior =
        digits[_path[_path.length - 3]]! * 10 +
        digits[_path[_path.length - 2]]!;
    return digits[last]! * 10 + digits[cell]! > prior;
  }

  bool step(int cell) {
    if (!canStep(cell)) return false;
    _path.add(cell);
    return true;
  }

  void setDigit(int cell, int? digit) {
    if (cell < 0 ||
        cell >= digits.length ||
        (digit != null && (digit < 0 || digit > 9))) {
      return;
    }
    digits[cell] = digit;
    _path.clear();
  }

  void undo() {
    if (_path.isNotEmpty) _path.removeLast();
  }

  void clearPath() => _path.clear();
}
