import 'dart:convert';

import 'package:flutter/services.dart';

import '../word_puzzles/locale.dart';
import 'letter_grids/model.dart';
import 'links/model.dart';

/// The same authored boards that define progress IDs, bundled with the app.
/// UI locales other than Russian use the English assignments, not translations
/// that would break the word constraints. Examples are never scored levels.
final class AuthoredAnagramBank {
  const AuthoredAnagramBank._({
    required this.linked,
    required this.honeycomb,
    required this.links,
    required this.linkedExample,
    required this.honeycombExample,
    required this.linksExample,
  });

  final List<LetterGridPuzzle> linked, honeycomb;
  final List<WordLinkPuzzle> links;
  final String linkedExample, honeycombExample;
  final List<String> linksExample;

  static Future<AuthoredAnagramBank> load(
    String language, {
    AssetBundle? bundle,
  }) async {
    final locale = wordPuzzleLocale(language);
    final data = await (bundle ?? rootBundle).load(
      'assets/words/anagram-authored.$locale.json',
    );
    final root = jsonDecode(
      utf8.decode(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      ),
    );
    if (root is! Map || root['schema'] != 1 || root['language'] != locale) {
      throw const FormatException('Invalid authored anagram bank header');
    }
    final ids = <String>{};
    bool validWord(String word) =>
        word.runes.isNotEmpty &&
        word.runes.every(
          (code) => locale == 'ru'
              ? code == 0x401 || (code >= 0x410 && code <= 0x42f)
              : code >= 0x41 && code <= 0x5a,
        );

    String idOf(Map row) {
      final id = row['id'];
      if (id is! String || id.isEmpty || !ids.add(id)) {
        throw const FormatException('Invalid or repeated authored board ID');
      }
      return id;
    }

    List<String> wordsOf(Object? raw) {
      if (raw is! List ||
          raw.isEmpty ||
          raw.any((word) => word is! String || !validWord(word))) {
        throw const FormatException('Invalid authored word');
      }
      final words = List<String>.unmodifiable(raw.cast<String>());
      if (words.toSet().length != words.length) {
        throw const FormatException('Repeated authored word');
      }
      return words;
    }

    List<Map> rows(String key) {
      final raw = root[key];
      if (raw is! List || raw.isEmpty || raw.any((item) => item is! Map)) {
        throw FormatException('Invalid authored anagram section: $key');
      }
      return raw.cast<Map>();
    }

    LetterGridPuzzle grid(Map row, {required bool isLinked}) {
      final words = wordsOf(row['words']);
      final id = idOf(row);
      final raw = row['givens'];
      if (raw is! List) throw FormatException('Invalid givens: $id');
      final givens = <GridCell, String>{};
      for (final item in raw) {
        if (item is! List ||
            item.length != 3 ||
            item[0] is! int ||
            item[1] is! int ||
            item[2] is! String ||
            (item[2] as String).length != 1 ||
            !validWord(item[2] as String)) {
          throw FormatException('Invalid given cell: $id');
        }
        final cell = (x: item[0] as int, y: item[1] as int);
        if (givens.containsKey(cell)) {
          throw FormatException('Duplicate given: $id');
        }
        givens[cell] = item[2] as String;
      }
      final LetterGridPuzzle result;
      if (isLinked) {
        final shape = row['dimensions'];
        if (shape is! List ||
            shape.length != 4 ||
            shape.any((size) => size is! int) ||
            shape.take(3).any((n) => n != 4) ||
            (shape.last != 3 && shape.last != 4) ||
            words.length != 8 ||
            words.any(
              (word) => word.length - word.split('').toSet().length != 1,
            )) {
          throw FormatException('Invalid linked board: $id');
        }
        result = linkedWordGrid(
          id,
          shape.cast<int>(),
          words,
          Map.unmodifiable(givens),
        );
      } else {
        if (words.length > 3 || words.any((word) => word.length != 6)) {
          throw FormatException('Invalid ring board: $id');
        }
        result = wordHoneycomb(id, words, Map.unmodifiable(givens));
      }
      if (!result.cells.containsAll(givens.keys)) {
        throw FormatException('Given outside board: $id');
      }
      return result;
    }

    WordLinkPuzzle link(Map row) {
      final id = idOf(row), words = wordsOf(row['words']);
      final clues = row['clueCount'];
      if (clues is! int || clues < 1 || clues >= words.length) {
        throw FormatException('Invalid link clues: $id');
      }
      final result = WordLinkPuzzle(id, words, clueCount: clues);
      if (!result.accepts(words)) throw FormatException('Invalid chain: $id');
      return result;
    }

    final lesson = root['lesson'];
    if (lesson is! Map) throw const FormatException('Missing word examples');
    final line = lesson['linked'], ring = lesson['honeycomb'];
    final chain = wordsOf(lesson['links']);
    if (line is! String ||
        ring is! String ||
        !validWord(line) ||
        !validWord(ring) ||
        line.length != 4 ||
        line.split('').toSet().length != 3 ||
        ring.length != 6 ||
        chain.length != 3 ||
        !WordLinkPuzzle('lesson', chain).accepts(chain)) {
      throw const FormatException('Invalid word examples');
    }
    return AuthoredAnagramBank._(
      linked: List.unmodifiable(
        rows('linked').map((row) => grid(row, isLinked: true)),
      ),
      honeycomb: List.unmodifiable(
        rows('honeycomb').map((row) => grid(row, isLinked: false)),
      ),
      links: List.unmodifiable(rows('links').map(link)),
      linkedExample: line,
      honeycombExample: ring,
      linksExample: chain,
    );
  }
}
