import 'dart:math';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart' show StringCharacters;

enum LetterGridMode { linked, honeycomb, hexa }

typedef GridCell = ({int x, int y});

class LetterGridPuzzle {
  const LetterGridPuzzle(
    this.id,
    this.words,
    this.paths,
    this.givens, {
    this.hangulLetters = false,
  });

  final String id;
  final List<String> words;
  final List<List<GridCell>> paths;
  final Map<GridCell, String> givens;
  final bool hangulLetters;

  List<String> tilesFor(String word) =>
      hangulLetters ? hangulGridLetters(word) : word.characters.toList();

  Iterable<List<GridCell>> get linkedRows =>
      paths.where((path) => path.first.y == path.last.y);
  Iterable<List<GridCell>> get linkedColumns =>
      paths.where((path) => path.first.x == path.last.x);

  Set<GridCell> get cells => paths.expand((path) => path).toSet();

  bool accepts(Map<GridCell, String> letters, LetterGridMode mode) {
    if (letters.length != cells.length ||
        !cells.every(letters.containsKey) ||
        !givens.entries.every((entry) => letters[entry.key] == entry.value)) {
      return false;
    }
    final remaining = {for (final word in words) word: tilesFor(word)};
    for (final path in paths) {
      final read = path.map((cell) => letters[cell]!).toList();
      if (mode == LetterGridMode.linked &&
          read.length - read.toSet().length != 1) {
        return false;
      }
      final orientations = mode == LetterGridMode.linked
          ? [read, read.reversed.toList()]
          : [
              for (final direction in [
                read,
                if (mode == LetterGridMode.hexa) read.reversed.toList(),
              ])
                for (var i = 0; i < direction.length; i++)
                  [...direction.skip(i), ...direction.take(i)],
            ];
      final match = remaining.keys
          .where(
            (word) => orientations.any(
              (option) => listEquals(option, remaining[word]),
            ),
          )
          .firstOrNull;
      if (match == null) return false;
      remaining.remove(match);
    }
    return remaining.isEmpty;
  }

  Point<double> center(GridCell cell, LetterGridMode mode) =>
      mode == LetterGridMode.linked
      ? Point(cell.x.toDouble(), cell.y.toDouble())
      : Point(cell.x + cell.y / 2, cell.y * sqrt(3) / 2);
}

/// Compatibility jamo keep isolated letters legible on tiles. The word list
/// still displays fully composed Korean syllables.
List<String> hangulGridLetters(String word) {
  const initials = 'ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ';
  const vowels = 'ㅏㅐㅑㅒㅓㅔㅕㅖㅗㅘㅙㅚㅛㅜㅝㅞㅟㅠㅡㅢㅣ';
  const finals = ' ㄱㄲㄳㄴㄵㄶㄷㄹㄺㄻㄼㄽㄾㄿㅀㅁㅂㅄㅅㅆㅇㅈㅊㅋㅌㅍㅎ';
  return [
    for (final syllable in word.runes)
      if (syllable >= 0xac00 && syllable <= 0xd7a3) ...[
        initials[(syllable - 0xac00) ~/ 588],
        vowels[((syllable - 0xac00) % 588) ~/ 28],
        if ((syllable - 0xac00) % 28 != 0) finals[(syllable - 0xac00) % 28],
      ],
  ];
}

LetterGridPuzzle linkedWordGrid(
  String id,
  List<int> dimensions,
  List<String> words,
  Map<GridCell, String> givens,
) => LetterGridPuzzle(id, words, [
  for (var row = 0; row < dimensions.length; row++)
    [for (var col = 0; col < dimensions[row]; col++) (x: col, y: row)],
  for (var col = 0; col < dimensions.length; col++)
    [for (var row = 0; row < dimensions[col]; row++) (x: col, y: row)],
], givens);

const _clockwise = [
  (x: 1, y: -1),
  (x: 1, y: 0),
  (x: 0, y: 1),
  (x: -1, y: 1),
  (x: -1, y: 0),
  (x: 0, y: -1),
];

List<GridCell> hexCentersFor(int count) => [
  for (var i = 0; i < count; i++) (x: i * 2, y: 0),
];

LetterGridPuzzle wordHoneycomb(
  String id,
  List<String> words,
  Map<GridCell, String> givens,
) => LetterGridPuzzle(id, words, [
  for (final center in hexCentersFor(words.length))
    [
      for (final step in _clockwise)
        (x: center.x + step.x, y: center.y + step.y),
    ],
], givens);
