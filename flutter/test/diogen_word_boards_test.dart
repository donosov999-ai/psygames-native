import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/semantic_sort/odd_word_glyphs.dart';
import 'package:psygames_flutter/games/word_connections/model.dart';
import 'package:psygames_flutter/shell/catalog.dart';

import 'support/diogen_words_answers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'the generated catalog indexes the native word game in RU and EN',
    () async {
      final catalog = await Catalog.load();
      const route = '/games/word-connections';
      for (final query in ['Связи', 'Word Connections']) {
        expect(
          catalog.find(query, null).where((entry) => entry.route == route),
          hasLength(1),
          reason: query,
        );
      }
    },
  );

  test('each odd word round has exactly one exception', () async {
    final oddWordGlyphs = await loadOddWordGlyphs();
    final oddWordBoards = await loadOddWordBoards('en', oddWordGlyphs);
    final russianOddWordBoards = await loadOddWordBoards('ru', oddWordGlyphs);
    expect(oddWordBoards, hasLength(10));
    expect(russianOddWordBoards, hasLength(10));
    for (final board in [...oddWordBoards, ...russianOddWordBoards]) {
      final words = board.words;
      expect(
        words.expand((word) => word.split('')).every(oddWordGlyphs.containsKey),
        isTrue,
      );
      expect(
        words.where(board.accepts),
        hasLength(1),
        reason: words.join(', '),
      );
      expect(words.toSet(), hasLength(words.length));
      expect(words.length, inInclusiveRange(3, 6));
    }
  });

  test(
    'glyph reflection is independent of spelling order in both alphabets',
    () async {
      final glyphs = await loadOddWordGlyphs();
      for (final (palindrome, symmetric) in [
        ('TOOT', 'CODE'),
        ('ТОТ', 'СОН'),
      ]) {
        expect(palindrome.split('').reversed.join(), palindrome);
        expect(hasHorizontalGlyphSymmetry(palindrome, glyphs), isFalse);
        expect(symmetric.split('').reversed.join(), isNot(symmetric));
        expect(hasHorizontalGlyphSymmetry(symmetric, glyphs), isTrue);
        final board = OddWordRound([palindrome, symmetric], glyphs);
        expect(board.accepts(palindrome), isTrue);
        expect(board.accepts(symmetric), isFalse);
        expect(board.accepts('???'), isFalse);
      }
    },
  );

  test('the shown clues make every shared code unique', () async {
    final wordConnectionsPuzzles = await loadWordConnections('en');
    final russianWordConnectionsPuzzles = await loadWordConnections('ru');
    expect(wordConnectionsPuzzles, hasLength(10));
    expect(russianWordConnectionsPuzzles, hasLength(10));
    for (final board in [
      ...wordConnectionsPuzzles,
      ...russianWordConnectionsPuzzles,
    ]) {
      final roots = board.roots;
      final solution = {
        for (var i = 0; i < board.alphabet.length; i++)
          i + 1: board.alphabet[i],
      };
      final free = solution.keys
          .where((code) => !board.clues.containsKey(code))
          .take(2)
          .toList();
      expect(free, hasLength(2));
      final swapped = {
        ...solution,
        free.first: solution[free.last]!,
        free.last: solution[free.first]!,
      };
      expect(board.accepts(swapped), isFalse, reason: board.id);
      expect(
        board.accepts({...solution}..remove(free.first)),
        isFalse,
        reason: board.id,
      );
      final answers = permutations(roots).where((ordering) {
        final key = {...board.clues};
        for (var i = 0; i < roots.length; i++) {
          final source = board.code(board.plural(roots[i]));
          final candidate = board.plural(ordering[i]);
          if (source.length != candidate.length) return false;
          for (var j = 0; j < source.length; j++) {
            if (key.putIfAbsent(source[j], () => candidate[j]) !=
                candidate[j]) {
              return false;
            }
          }
        }
        expect(key.values.toSet(), hasLength(key.length));
        expect(board.accepts(key), isTrue);
        return true;
      });
      expect(answers, hasLength(1), reason: board.id);
    }
  });
}
