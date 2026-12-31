import 'package:flutter/widgets.dart' show StringCharacters;

abstract class WordSearchBoard {
  const WordSearchBoard(this.rows, this.words, {required this.stride});

  final List<String> rows;
  final List<String> words;
  final int stride;

  int get width => rows.first.characters.length;
  int get cellCount => width * rows.length;

  String letter(int index) =>
      rows[index ~/ width].characters.elementAt(index % width);

  Iterable<String> get letterChoices =>
      {for (final word in words) ...word.characters}.toList()..sort();

  bool isBlank(int index) => letter(index) == '.';

  List<int> path(int from, int to) {
    if (from < 0 ||
        to < 0 ||
        from >= cellCount ||
        to >= cellCount ||
        from == to) {
      return const [];
    }
    final dy = to ~/ width - from ~/ width;
    final dx = to % width - from % width;
    if (dy != 0 && dx != 0 && dy.abs() != dx.abs()) return const [];
    final distance = dy == 0 ? dx.abs() : dy.abs();
    if (distance % stride != 0) return const [];
    final step = stride * (dy.sign * width + dx.sign);
    return [for (var i = 0; i <= distance ~/ stride; i++) from + i * step];
  }

  String? wordAt(int from, int to, {Map<int, String> filled = const {}}) {
    final candidate = path(
      from,
      to,
    ).map((cell) => filled[cell] ?? letter(cell)).join();
    return words.contains(candidate) ? candidate : null;
  }

  Iterable<List<int>> pathsWith(String word, Map<int, String> filled);
}
