import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/languages/learning_course.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/games/vocab_srs/model.dart';
import 'package:psygames_flutter/games/vocab_srs/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final bilingual in [false, true]) {
    testWidgets(
      'fresh SRS reaches normal recognition (bilingual: $bilingual)',
      (tester) async {
        final languages = ['en', if (bilingual) 'es'];
        final vocab = await loadLearningVocabulary();
        final intro = find.byKey(const Key('vocab-gentle-intro'));
        final start = find.byKey(const Key('vocab-start'));
        final first = find.byKey(const Key('vocab-word'));
        final second = find.byKey(const Key('vocab-word-second'));
        final answers = find.byWidgetPredicate(
          (widget) =>
              widget.key is ValueKey<String> &&
              (widget.key! as ValueKey<String>).value.startsWith(
                'vocab-option-',
              ),
        );
        const familiar = {
          'книга',
          'вода',
          'хлеб',
          'молоко',
          'яблоко',
          'дом',
          'собака',
          'кошка',
          'солнце',
          'дверь',
          'рука',
          'стол',
          'дождь',
          'дерево',
          'цветок',
          'школа',
        };
        var now = 20000;

        Future<LearningStore> mount({required bool placed}) async {
          await tester.pumpWidget(const SizedBox.shrink());
          SharedPreferences.setMockInitialValues({'language': 'ru'});
          await L.load('ru');
          final state = await SharedState.open();
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
            'device_vocab_srs_settings_${state.activeProfile}',
            jsonEncode({
              'targetLang': 'en',
              'bilingual': bilingual,
              'lang2': 'es',
            }),
          );
          now = 20000;
          final store = LearningStore(state, now: DateTime.now);
          if (placed) {
            for (final lang in languages) {
              await store.setStart(lang, 0);
            }
          }
          await tester.pumpWidget(
            MaterialApp(
              home: VocabSrsScreen(
                state: state,
                clock: () => now,
                random: () => 0,
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(start);
          await tester.pumpAndSettle();
          return store;
        }

        Future<List<({String word, String right, List<String> options})>>
        play() async {
          final questions =
              <({String word, String right, List<String> options})>[];
          while (first.evaluate().isNotEmpty) {
            final shown = tester.widget<Text>(first).data!;
            expect(second, bilingual ? findsOneWidget : findsNothing);
            final partner = bilingual
                ? tester.widget<Text>(second).data!
                : null;
            final card = vocab.firstWhere(
              (row) =>
                  row['en'] == shown && (!bilingual || row['es'] == partner),
            );
            expect(answers, findsNWidgets(4));
            expect(find.byKey(const Key('vocab-speak-first')), findsOneWidget);
            expect(
              find.byKey(const Key('vocab-speak-second')),
              bilingual ? findsOneWidget : findsNothing,
            );
            final options = tester
                .widgetList(answers)
                .map(
                  (widget) => (widget.key! as ValueKey<String>).value.substring(
                    'vocab-option-'.length,
                  ),
                )
                .toList();
            final right = card['ru']!;
            expect(options.toSet(), hasLength(4));
            questions.add((word: shown, right: right, options: options));
            now += 3000;
            await tester.tap(find.byKey(ValueKey('vocab-option-$right')));
            await tester.pumpAndSettle();
          }
          return questions;
        }

        final beginner = await mount(placed: false);
        expect(intro, findsOneWidget);
        expect(find.byKey(const Key('demo-listen')), findsOneWidget);
        final example = tester
            .widget<Text>(find.byKey(const Key('demo-stimulus')))
            .data!;
        for (final lang in languages) {
          expect(beginner.read(lang).startGroup, isNull);
          expect(beginner.read(lang).words, isEmpty);
          expect(await beginner.decks.read(deckKeyFor('ru', lang)), isNull);
        }
        await tester.tap(find.byKey(const Key('vocab-gentle-play')));
        await tester.pumpAndSettle();
        expect(intro, findsNothing);
        final guided = await play();
        expect(guided.length, bilingual ? 4 : 5);
        expect(
          guided.any((q) => example.split(' / ').first == q.word),
          isFalse,
        );
        expect(
          guided
              .take(3)
              .map(
                (q) => q.options
                    .where((word) => word != q.right && familiar.contains(word))
                    .length,
              ),
          [3, 2, 1],
        );
        final playedDecks = [
          for (final lang in languages)
            await beginner.decks.read(deckKeyFor('ru', lang)),
        ];
        expect(playedDecks, everyElement(isNotNull));

        final regular = await mount(placed: true);
        expect(intro, findsNothing);
        final ordinary = await play();
        expect(guided.map((q) => q.word), ordinary.map((q) => q.word));
        // The fourth question and every following answer use the existing selector.
        for (var index = 3; index < guided.length; index++) {
          expect(guided[index].options, ordinary[index].options);
        }
        expect([
          for (final lang in languages)
            await regular.decks.read(deckKeyFor('ru', lang)),
        ], playedDecks);
      },
      skip: !languageLearningPilot,
    );
  }
  testWidgets('a saved personal deck keeps the existing start flow', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    await L.load('ru');
    final state = await SharedState.open();
    final store = LearningStore(state, now: DateTime.now);
    final deck = deckKeyFor('ru', 'en');
    const custom =
        '{"custom":[{"id":"personal","base":"лампа","target":"lamp"}]}';
    await store.decks.write(deck, custom);
    await tester.pumpWidget(MaterialApp(home: VocabSrsScreen(state: state)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('vocab-start')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('vocab-gentle-intro')), findsNothing);
    expect(find.text(L.t('pgStudyCheckMyVocabulary')), findsOneWidget);
    expect(await store.decks.read(deck), custom);
  }, skip: !languageLearningPilot);
}
