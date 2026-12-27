import 'dart:convert';

import 'package:flutter/services.dart';

/// Script and board data, identical for all UI locales.
final class PentominoLetterTiles {
  const PentominoLetterTiles(this.opening, this.fill, this.sequence, this.sharedGlyphs);
  final List<String> opening;
  final String fill, sequence;
  final Map<String, String> sharedGlyphs;

  static Future<void>? _pending;
  static PentominoLetterTiles? data;

  static Future<void> load() => _pending ??= _load();

  static Future<void> _load() async {
    final input = await rootBundle.loadString('assets/words/pentomino-letter-tiles.json');
    final root = jsonDecode(input) as Map<String, dynamic>;
    data = PentominoLetterTiles(
      (root['opening'] as List).cast<String>(),
      root['fill'] as String,
      root['sequence'] as String,
      (root['sharedGlyphs'] as Map).cast<String, String>(),
    );
  }
}
