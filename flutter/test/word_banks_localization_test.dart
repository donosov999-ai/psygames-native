import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/authored_bank.dart';
import 'package:psygames_flutter/games/anagrams/letter_grids/model.dart';
import 'package:psygames_flutter/games/semantic_sort/odd_word_glyphs.dart';

import 'support/diogen_words_answers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const linkedCounts = {
    'de': 20,
    'es': 20,
    'pt': 20,
    'fr': 20,
    'it': 20,
    'zh': 20,
    'ja': 20,
    'ko': 20,
    'hi': 20,
    'ar': 20,
    'tr': 20,
  };
  for (final (language, linkedCount) in linkedCounts.entries.map(
    (e) => (e.key, e.value),
  )) {
    test('$language anagrams, rings and linked grids are solvable', () async {
      final bank = await AuthoredAnagramBank.load(language);
      expect(bank.links, hasLength(20));
      expect(bank.honeycomb, hasLength(20));
      expect(bank.linked, hasLength(linkedCount));
      for (final board in bank.links) {
        final fixed = board.words.take(board.clueCount).toList();
        final open = board.words.skip(board.clueCount).toList();
        final valid = permutations(open)
            .where((tail) => board.accepts([...fixed, ...tail]));
        expect(valid, hasLength(1), reason: board.id);
        final duplicated = board.words.toList()
          ..[board.clueCount] = board.words.first;
        expect(board.accepts(duplicated), isFalse, reason: board.id);
      }
      for (final (mode, boards) in [
        (LetterGridMode.linked, bank.linked),
        (LetterGridMode.honeycomb, bank.honeycomb),
      ]) {
        for (final board in boards) {
          final legal = solutions(
            board,
            mode,
            0,
            board.givens,
            board.words,
          ).take(2).toList();
          expect(legal, hasLength(1), reason: board.id);
          final placement = legal.single;
          expect(board.accepts(placement, mode), isTrue, reason: board.id);
          final empty = board.cells.firstWhere(
            (cell) => !board.givens.containsKey(cell),
          );
          expect(
            board.accepts({...placement}..remove(empty), mode),
            isFalse,
            reason: board.id,
          );
        }
      }
    });
  }
  for (final (language, palindrome, symmetric) in [
    ('de', 'OTTO', 'EICHE'),
    ('es', 'OSO', 'COCHE'),
    ('pt', 'ASA', 'DEDO'),
    ('fr', 'ÉTÉ', 'BICHE'),
    ('it', 'ANNA', 'CECE'),
    ('tr', 'ATA', 'DEDE'),
    ('zh', '白白', '口中'),
    ('ja', '山山', '車中'),
    ('ko', '달달', '테마'),
    ('ar', 'باب', 'لما'),
    ('hi', 'जज', 'नमक'),
  ]) {
    test('all $language reflection boards show one asymmetric word', () async {
      final bank = await loadOddWordBoards(language, await loadOddWordGlyphs());
      expect(bank, hasLength(20));
      final glyphs = bank.first.glyphs;
      final shapes = bank.first.shapes;
      expect(palindrome.characters.toList().reversed.join(), palindrome);
      expect(symmetric.characters.toList().reversed.join(), isNot(symmetric));
      final counterexample = OddWordRound(
        [palindrome, symmetric],
        glyphs,
        shapes: shapes,
      );
      expect(counterexample.canDraw(palindrome), isTrue);
      expect(counterexample.canDraw(symmetric), isTrue);
      expect(counterexample.accepts(palindrome), isTrue);
      expect(counterexample.accepts(symmetric), isFalse);
      for (final board in bank) {
        expect(board.words.where(board.accepts), hasLength(1));
        expect(
          board.words.where(board.isSymmetric),
          hasLength(board.words.length - 1),
        );
        expect(board.accepts('???'), isFalse);
      }
    });
  }
}
