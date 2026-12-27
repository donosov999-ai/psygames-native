import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show StringCharacters;

import '../word_puzzles/locale.dart';

/// A shared number key encodes every singular/plural pair on this board.
class WordConnectionsPuzzle {
  const WordConnectionsPuzzle(
    this.id,
    this.roots,
    this.alphabet,
    this.suffix,
    this.clues, {
    this.plurals = const {},
    this.tiles,
  });

  final String id;
  final List<String> roots;

  /// Index plus one is the code for a letter.
  final String alphabet;

  final List<String>? tiles;

  List<String> get symbols => tiles ?? alphabet.characters.toList();

  List<int> code(String word) {
    final key = symbols;
    return word.characters.map((letter) => key.indexOf(letter) + 1).toList();
  }

  final String suffix;
  final Map<int, String> clues;
  final Map<String, String> plurals;

  String plural(String root) => plurals[root] ?? root + suffix;

  bool accepts(Map<int, String> key) {
    final expected = symbols;
    return key.length == expected.length &&
        expected.indexed.every((entry) => key[entry.$1 + 1] == entry.$2);
  }
}

Future<List<WordConnectionsPuzzle>> loadWordConnections(String language) async {
  final locale = wordPuzzleLocale(language);
  final legacy = locale == 'ru' || locale == 'en';
  final bank = legacy ? 'diogen-words' : 'diogen-connections';
  final bytes = await rootBundle.load('assets/words/$bank.$locale.json');
  final data = jsonDecode(
    utf8.decode(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    ),
  ) as Map;
  if (!legacy && (data['schema'] != 1 || data['language'] != locale)) {
    throw FormatException('Invalid word connections bank: $locale');
  }
  return [
    for (final item in data['connections'] as List)
      WordConnectionsPuzzle(
        item['id'] as String,
        (item['roots'] as List).cast<String>(),
        item['alphabet'] as String? ?? '',
        item['suffix'] as String? ?? '',
        (item['clues'] as Map).map(
          (k, v) => MapEntry(int.parse(k as String), v as String),
        ),
        plurals: (item['plurals'] as Map?)?.cast<String, String>() ?? const {},
        tiles: legacy ? null : List<String>.unmodifiable(item['tiles'] as List),
      ),
  ];
}
