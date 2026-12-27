import 'dart:convert';

import 'package:flutter/services.dart';

import '../word_puzzles/locale.dart';

/// A shared number key encodes every singular/plural pair on this board.
class WordConnectionsPuzzle {
  const WordConnectionsPuzzle(
    this.id,
    this.roots,
    this.alphabet,
    this.suffix,
    this.clues,
  );

  final String id;
  final List<String> roots;

  /// Index plus one is the code for a letter.
  final String alphabet;

  List<int> code(String word) =>
      word.split('').map((letter) => alphabet.indexOf(letter) + 1).toList();

  final String suffix;
  final Map<int, String> clues;

  String plural(String root) => root + suffix;

  bool accepts(Map<int, String> key) {
    if (key.length != alphabet.length) return false;
    return List.generate(
      alphabet.length,
      (i) => i,
    ).every((i) => key[i + 1] == alphabet[i]);
  }
}

Future<List<WordConnectionsPuzzle>> loadWordConnections(String language) async {
  final raw = await rootBundle.loadString(
    'assets/words/diogen-words.${wordPuzzleLocale(language)}.json',
  );
  final data = jsonDecode(raw) as Map;
  return [
    for (final item in data['connections'] as List)
      WordConnectionsPuzzle(
        item['id'] as String,
        (item['roots'] as List).cast<String>(),
        item['alphabet'] as String,
        item['suffix'] as String,
        (item['clues'] as Map).map(
          (k, v) => MapEntry(int.parse(k as String), v as String),
        ),
      ),
  ];
}
