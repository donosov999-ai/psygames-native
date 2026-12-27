import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show StringCharacters;

import '../word_puzzles/locale.dart';
import 'letter_grids/model.dart';
import 'links/model.dart';

/// The same authored boards that define progress IDs, bundled with the app.
/// Each selected language has its own word bank. Examples are never scored
/// levels.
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
    final nativeLetters = switch (locale) {
      'zh' => r'\p{Script=Han}',
      'ja' => r'\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}ー',
      'ko' => r'가-힣',
      'hi' => r'\p{Script=Devanagari}\p{M}',
      'ar' => r'\p{Script=Arabic}\p{M}',
      _ => r'\p{Script=Latin}\p{M}',
    };
    final validNativeWord = RegExp('^[$nativeLetters]+\$', unicode: true);
    bool validWord(String word) {
      if (locale == 'en') return RegExp(r'^[A-Z]+$').hasMatch(word);
      if (locale == 'ru') return RegExp(r'^[\u0410-\u042F\u0401]+$').hasMatch(word);
      return validNativeWord.hasMatch(word) &&
          RegExp(r'\p{L}', unicode: true).hasMatch(word);
    }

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
      final hangulLetters =
          isLinked && locale == 'ko' && row['hangulLetters'] == true;
      List<String> gridLetters(String word) =>
          hangulLetters ? hangulGridLetters(word) : word.characters.toList();
      final raw = row['givens'];
      if (raw is! List) throw FormatException('Invalid givens: $id');
      final givens = <GridCell, String>{};
      for (final item in raw) {
        if (item is! List ||
            item.length != 3 ||
            item[0] is! int ||
            item[1] is! int ||
            item[2] is! String ||
            (item[2] as String).characters.length != 1 ||
            !(hangulLetters
                ? RegExp(r'^[ㄱ-ㅣ]$').hasMatch(item[2] as String)
                : validWord(item[2] as String))) {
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
        final rawPaths = row['paths'];
        if (rawPaths is List && rawPaths.isNotEmpty) {
          final paths = [
            for (final path in rawPaths.cast<List>())
              [
                for (final coords in path.cast<List>())
                  (x: coords[0] as int, y: coords[1] as int),
              ],
          ];
          result = LetterGridPuzzle(
            id,
            words,
            paths,
            Map.unmodifiable(givens),
            hangulLetters: hangulLetters,
          );
          if (paths.any((path) => path.length < 2)) {
            throw FormatException(
              'A linked line needs at least two letters: $id',
            );
          }
          final rows = result.linkedRows.toList();
          final columns = result.linkedColumns.toList();
          final rowCells = rows.expand((path) => path).toSet();
          final columnCells = columns.expand((path) => path).toSet();
          if (rows.length < 3 ||
              rows.length > 6 ||
              columns.length < 3 ||
              columns.length > 6 ||
              paths.length != rows.length + columns.length ||
              paths.length != words.length ||
              rowCells.length != columnCells.length ||
              !rowCells.containsAll(columnCells) ||
              rows.indexed.any(
                (entry) =>
                    entry.$2.any(
                      (cell) =>
                          cell.y != entry.$1 ||
                          cell.x < 0 ||
                          cell.x >= columns.length,
                    ) ||
                    !_inReadingOrder(entry.$2.map((cell) => cell.x)),
              ) ||
              columns.indexed.any(
                (entry) =>
                    entry.$2.any(
                      (cell) =>
                          cell.x != entry.$1 ||
                          cell.y < 0 ||
                          cell.y >= rows.length,
                    ) ||
                    !_inReadingOrder(entry.$2.map((cell) => cell.y)),
              ) ||
              words.any(
                (word) =>
                    gridLetters(word).length -
                        gridLetters(word).toSet().length !=
                    1,
              )) {
            throw FormatException('Invalid linked board: $id');
          }
        } else {
          if (shape is! List ||
              shape.length != 4 ||
              shape.any((size) => size is! int) ||
              shape.take(3).any((n) => n != 4) ||
              (shape.last != 3 && shape.last != 4) ||
              words.length != 8 ||
              words.any(
                (word) =>
                    gridLetters(word).length -
                        gridLetters(word).toSet().length !=
                    1,
              )) {
            throw FormatException('Invalid linked board: $id');
          }
          result = linkedWordGrid(
            id,
            shape.cast<int>(),
            words,
            Map.unmodifiable(givens),
          );
        }
      } else {
        if (words.length > 3 ||
            words.any((word) => word.characters.length != 6)) {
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
        (locale == 'ko'
            ? hangulGridLetters(line).length -
                      hangulGridLetters(line).toSet().length !=
                  1
            : line.characters.length < 3 ||
                  line.characters.length - line.characters.toSet().length !=
                      1) ||
        ring.characters.length != 6 ||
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

bool _inReadingOrder(Iterable<int> coordinates) {
  var previous = -1;
  for (final coordinate in coordinates) {
    if (coordinate <= previous) return false;
    previous = coordinate;
  }
  return true;
}
