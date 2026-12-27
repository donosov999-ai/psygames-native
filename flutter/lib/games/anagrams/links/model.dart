import 'package:flutter/widgets.dart' show StringCharacters;

/// Authored exercises, independent of the external competition bank.
enum WordLink { anagram, substitution }

class WordLinkPuzzle {
  const WordLinkPuzzle(this.id, this.words, {this.clueCount = 1});
  final String id;
  final int clueCount;

  /// Leading words are fixed clues. Edges alternate between the two rules.
  final List<String> words;

  bool accepts(List<String?> placed) {
    if (placed.length != words.length ||
        placed.toSet().length != words.length ||
        !placed.every(words.contains)) {
      return false;
    }
    for (var i = 0; i < clueCount; i++) {
      if (placed[i] != words[i]) return false;
    }
    for (var i = 1; i < placed.length; i++) {
      if (!wordLinkMatches(
        placed[i - 1]!,
        placed[i]!,
        i.isOdd ? WordLink.anagram : WordLink.substitution,
      )) {
        return false;
      }
    }
    return true;
  }
}

bool wordLinkMatches(String a, String b, WordLink link) {
  if (a == b) return false;
  final first = a.characters.toList();
  final second = b.characters.toList();
  if (first.length != second.length) return false;
  if (link == WordLink.substitution) {
    return List.generate(
          first.length,
          (i) => first[i] != second[i],
        ).where((x) => x).length ==
        1;
  }
  first.sort();
  second.sort();
  return Iterable.generate(first.length).every((i) => first[i] == second[i]);
}
