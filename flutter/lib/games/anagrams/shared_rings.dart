import 'package:flutter/widgets.dart' show StringCharacters;

import 'ring.dart';

typedef _Side = ({String word, String start, String end, bool reversed});

/// Finds four distinct words which share their corner tiles. The map is in
/// study order, and each value tells whether the word is already introduced.
Ring? buildSharedRing(
  Map<String, bool> words, {
  required int newLimit,
  required int preferredLength,
  required bool rightToLeft,
  required Set<String> preferredWords,
  Ring? previous,
}) {
  final ranks = {for (final (rank, word) in words.keys.indexed) word: rank};
  final all = <int, List<_Side>>{};
  final byStart = <(int, String), List<_Side>>{};
  final byCorners = <(int, String, String), List<_Side>>{};
  for (final word in words.keys) {
    if (newLimit == 0 && !words[word]!) continue;
    final tiles = word.characters;
    final length = tiles.length;
    if (length < 2 || length > 4) continue;
    for (final reversed in [false, true]) {
      if (reversed && tiles.first == tiles.last) continue;
      final start = reversed ? tiles.last : tiles.first;
      final end = reversed ? tiles.first : tiles.last;
      final side = (word: word, start: start, end: end, reversed: reversed);
      (all[length] ??= []).add(side);
      (byStart[(length, start)] ??= []).add(side);
      (byCorners[(length, start, end)] ??= []).add(side);
    }
  }

  Ring? best;
  List<int>? bestRank;
  final previousWords = previous?.words.toSet() ?? const <String>{};
  final lengths = all.keys.toList()
    ..sort(
      (a, b) =>
          (a - preferredLength).abs().compareTo((b - preferredLength).abs()),
    );
  bool precedes(List<int> a, List<int> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return a[i] < b[i];
    }
    return false;
  }

  for (final length in lengths) {
    for (final top in all[length]!) {
      for (final left in byStart[(length, top.start)]!) {
        if (left.word == top.word) continue;
        for (final right in byStart[(length, top.end)] ?? const <_Side>[]) {
          if (right.word == top.word || right.word == left.word) continue;
          for (final bottom
              in byCorners[(length, left.end, right.end)] ?? const <_Side>[]) {
            if (bottom.word == left.word ||
                bottom.word == top.word ||
                bottom.word == right.word) {
              continue;
            }
            final sides = [top, right, bottom, left];
            if (sides.where((side) => !words[side.word]!).length > newLimit) {
              continue;
            }
            final ladder = sides.map((side) => ranks[side.word]!).toList()
              ..sort();
            final firstReview = sides
                .where((side) => words[side.word]!)
                .map((side) => ranks[side.word]!)
                .fold(
                  words.length,
                  (first, next) => first < next ? first : next,
                );
            final rank = [
              sides.every((side) => previousWords.contains(side.word)) ? 1 : 0,
              firstReview,
              sides.any((side) => preferredWords.contains(side.word)) ? 0 : 1,
              ladder.first,
              (length - preferredLength).abs(),
              ladder.reduce((a, b) => a + b),
              (top.reversed == rightToLeft ? 0 : 1) +
                  (bottom.reversed == rightToLeft ? 0 : 1) +
                  (left.reversed ? 1 : 0) +
                  (right.reversed ? 1 : 0),
            ];
            if (bestRank != null && !precedes(rank, bestRank)) continue;
            final bank = ringBankOf(
              top.word,
              right.word,
              bottom.word,
              left.word,
            );
            if (bank.length > ringBankMax) continue;
            bestRank = rank;
            best = Ring(
              top: top.word,
              right: right.word,
              bottom: bottom.word,
              left: left.word,
              bank: bank,
              reversedSides: {
                for (final (i, side) in sides.indexed)
                  if (side.reversed) Ring.sides[i],
              },
            );
          }
        }
      }
    }
  }
  return best;
}
