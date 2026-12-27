import 'dart:convert';

import 'package:flutter/services.dart';

import '../word_puzzles/locale.dart';

typedef OddWordGlyphs = Map<String, List<int>>;

/// The renderer reads exactly the same bitmap as the reflection check.
Future<OddWordGlyphs> loadOddWordGlyphs() async => (jsonDecode(
  await rootBundle.loadString('assets/words/odd-word-glyphs.json'),
) as Map).map((k, v) => MapEntry(k as String, (v as List).cast<int>()));

Future<List<OddWordRound>> loadOddWordBoards(
  String language,
  OddWordGlyphs glyphs,
) async {
  final raw = await rootBundle.loadString(
    'assets/words/diogen-words.${wordPuzzleLocale(language)}.json',
  );
  final data = jsonDecode(raw) as Map;
  return [
    for (final row in data['oddWords'] as List)
      OddWordRound(
        (row['words'] as List).cast<String>(),
        glyphs,
        showAxis: row['showAxis'] == true,
      ),
  ];
}

bool hasHorizontalGlyphSymmetry(String word, OddWordGlyphs glyphs) {
  if (word.isEmpty) return false;
  for (final letter in word.split('')) {
    final rows = glyphs[letter];
    if (rows == null) return false;
    for (var i = 0; i < rows.length ~/ 2; i++) {
      if (rows[i] != rows[rows.length - 1 - i]) return false;
    }
  }
  return true;
}

class OddWordRound {
  const OddWordRound(this.words, this.glyphs, {this.showAxis = false});

  final List<String> words;
  final OddWordGlyphs glyphs;
  final bool showAxis;

  bool accepts(String word) =>
      words.contains(word) &&
      word.split('').every(glyphs.containsKey) &&
      !hasHorizontalGlyphSymmetry(word, glyphs);
}
