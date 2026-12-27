import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/links/model.dart';
import 'package:psygames_flutter/games/anagrams/links/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/diogen_words_answers.dart';

void main() {
  test('authored boards have one solution, and both relations are exact', () {
    expect(wordLinkMatches('CARE', 'RACE', WordLink.anagram), isTrue);
    expect(wordLinkMatches('NOON', 'ONNO', WordLink.anagram), isTrue);
    expect(wordLinkMatches('NOON', 'NNOOZ', WordLink.anagram), isFalse);
    expect(wordLinkMatches('NOON', 'NNNO', WordLink.anagram), isFalse);
    expect(wordLinkMatches('CARE', 'RACE', WordLink.substitution), isFalse);
    expect(wordLinkMatches('RACE', 'RICE', WordLink.substitution), isTrue);
    expect(wordLinkMatches('CARE', 'RICE', WordLink.substitution), isFalse);
    expect(wordLinkPuzzles, hasLength(10));
    expect(russianWordLinkPuzzles, hasLength(10));
    for (final puzzle in [...wordLinkPuzzles, ...russianWordLinkPuzzles]) {
      final solutions =
          permutations(puzzle.words.skip(puzzle.clueCount).toList())
              .where(
                (tail) => puzzle.accepts([
                  ...puzzle.words.take(puzzle.clueCount),
                  ...tail,
                ]),
              )
              .toList();
      expect(solutions, hasLength(1), reason: puzzle.id);
      expect(
        puzzle.accepts([
          puzzle.words.first,
          puzzle.words[1],
          puzzle.words[1],
          puzzle.words[3],
        ]),
        isFalse,
      );
    }
  });
  testWidgets(
    'draft resumes, correct play wins, old classic progress stays intact',
    (t) async {
      await t.binding.setSurfaceSize(const Size(430, 900));
      addTearDown(() => t.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({
        'language': 'en',
        'psygames_anagrams_level___shared__': '8',
      });
      await L.load('en');
      final state = await SharedState.open();
      Future<void> open() async {
        await t.pumpWidget(MaterialApp(home: WordLinksScreen(state: state)));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('game-start')));
        await t.pumpAndSettle();
      }

      await open();
      await t.tap(find.byKey(const Key('links-word-RICE')));
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
      await open();
      expect(
        find.descendant(
          of: find.byKey(const Key('links-slot-2')),
          matching: find.text('RICE'),
        ),
        findsOneWidget,
      );
      await t.tap(find.byKey(const Key('links-word-ICER')));
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const Key('links-check')));
      await t.tap(find.byKey(const Key('links-check')));
      await t.pumpAndSettle();
      expect(state.get('psygames_anagrams_level___shared__'), '8');
      expect(state.get('psygames_anagrams_links_level___shared__'), '2');

      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
      await state.set('language', 'ru');
      await L.load('ru');
      await open();
      expect(find.text('ВОИН'), findsOneWidget);
      expect(find.text('ВИНО'), findsOneWidget);

      // A locale change while this route is mounted cannot move a Russian
      // board into the English progress key.
      await state.set('language', 'en');
      await t.pumpWidget(MaterialApp(home: WordLinksScreen(state: state)));
      await t.pumpAndSettle();
      expect(find.text('ВОИН'), findsOneWidget);
      await t.tap(find.byKey(const Key('links-word-КИНО')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('links-word-ИНОК')));
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const Key('links-check')));
      await t.tap(find.byKey(const Key('links-check')));
      await t.pumpAndSettle();
      expect(state.get('psygames_anagrams_links_ru_level___shared__'), '2');
      expect(state.get('psygames_anagrams_links_level___shared__'), '2');
    },
  );
}
