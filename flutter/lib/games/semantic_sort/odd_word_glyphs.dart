import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show StringCharacters;

import '../word_puzzles/locale.dart';

typedef OddWordGlyphs = Map<String, List<int>>;

/// The renderer reads exactly the same bitmap as the reflection check.
Future<OddWordGlyphs> loadOddWordGlyphs() async {
  final data = await _wordAsset('assets/words/odd-word-glyphs.json');
  return data.map((k, v) => MapEntry(k as String, (v as List).cast<int>()));
}

Future<Map> _wordAsset(String path) async {
  final bytes = await rootBundle.load(path);
  return jsonDecode(
    utf8.decode(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    ),
  ) as Map;
}

Future<List<OddWordRound>> loadOddWordBoards(
  String language,
  OddWordGlyphs glyphs,
) async {
  final locale = wordPuzzleLocale(language);
  final legacy = locale == 'ru' || locale == 'en';
  final bank = legacy ? 'diogen-words' : 'diogen-odd-word';
  final data = await _wordAsset('assets/words/$bank.$locale.json');
  if (!legacy && (data['schema'] != 1 || data['language'] != locale)) {
    throw FormatException('Invalid reflection bank: $locale');
  }
  final shapes =
      (data['shapes'] as Map?)?.map(
        (key, value) => MapEntry(key as String, (value as List).cast<String>()),
      ) ??
      const <String, List<String>>{};
  if (!legacy && shapes.isEmpty) {
    glyphs = (data['glyphs'] as Map).map(
      (k, v) => MapEntry(k as String, (v as List).cast<int>()),
    );
  }
  final glyphWidth = data['glyphWidth'] as int? ?? 5;
  if (glyphWidth < 1 || glyphWidth > 24) {
    throw FormatException('Invalid reflection glyph width: $locale');
  }
  final rounds = [
    for (final row in data['oddWords'] as List)
      OddWordRound(
        (row['words'] as List).cast<String>(),
        glyphs,
        showAxis: row['showAxis'] == true,
        glyphWidth: glyphWidth,
        shapes: shapes,
      ),
  ];
  for (final round in rounds) {
    if (round.words.any((word) => !round.canDraw(word)) ||
        round.words.where(round.accepts).length != 1) {
      throw FormatException('Invalid word silhouettes: $locale');
    }
  }
  return rounds;
}

bool hasHorizontalGlyphSymmetry(String word, OddWordGlyphs glyphs) {
  if (word.isEmpty) return false;
  for (final letter in word.characters) {
    final rows = glyphs[letter];
    if (rows == null) return false;
    for (var i = 0; i < rows.length ~/ 2; i++) {
      if (rows[i] != rows[rows.length - 1 - i]) return false;
    }
  }
  return true;
}

class OddWordRound {
  const OddWordRound(
    this.words,
    this.glyphs, {
    this.showAxis = false,
    this.glyphWidth = 5,
    this.shapes = const {},
  });

  final List<String> words;
  final OddWordGlyphs glyphs;
  final bool showAxis;
  final int glyphWidth;

  final Map<String, List<String>> shapes;

  bool canDraw(String word) {
    if (word.isEmpty) return false;
    if (shapes.isEmpty) return word.characters.every(glyphs.containsKey);
    final rows = shapes[word];
    if (rows == null || rows.isEmpty || rows.first.isEmpty) return false;
    return rows.every((row) => row.length == rows.first.length) &&
        rows.any((row) => row.contains('#'));
  }

  bool isSymmetric(String word) {
    if (shapes.isEmpty) return hasHorizontalGlyphSymmetry(word, glyphs);
    final rows = shapes[word];
    if (rows == null) return false;
    return List.generate(
      rows.length ~/ 2,
      (index) => index,
    ).every((index) => rows[index] == rows[rows.length - index - 1]);
  }

  bool accepts(String word) =>
      words.contains(word) && canDraw(word) && !isSymmetric(word);
}
