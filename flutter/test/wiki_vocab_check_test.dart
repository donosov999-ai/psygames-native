import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:psygames_flutter/games/languages/wiki_vocab_check.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _bank = [
  'stimulus,correct_answer',
  for (var n = 0; n < 31; n++) ...['real$n,correct', 'fake$n,incorrect'],
  'ambiguous,correct',
  'ambiguous,incorrect',
  'real0,correct',
].join('\r\n');

void main() {
  test('uses 30 distinct items per label and ignores ambiguous spellings', () {
    final items = sampleWikiVocab('\uFEFF$_bank', Random(7));
    expect(items.where((item) => item.real), hasLength(30));
    expect(items.where((item) => !item.real), hasLength(30));
    expect(items.map((item) => item.word).toSet(), hasLength(60));
    expect(items.any((item) => item.word == 'ambiguous'), isFalse);
    expect(
      () => sampleWikiVocab('$_bank\r\nword,unknown', Random(7)),
      throwsFormatException,
    );
    expect(
      () => sampleWikiVocab('stimulus,correct_answer\nx,correct', Random(7)),
      throwsFormatException,
    );
  });

  testWidgets('loads on demand, retries, hides the stimulus, and scores', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    await L.load('ru');
    var calls = 0;
    bool? outcome;
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  outcome = await showWikiVocabCheck(
                    context,
                    language: 'es',
                    canFindStartingSet: true,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(calls, 0);
        expect(find.text('Открыть тест авторов'), findsNothing);
        await tester.tap(find.text('Начать тест'));
        await tester.pumpAndSettle();
        expect(find.text('Повторить загрузку'), findsOneWidget);
        await tester.tap(find.text('Повторить загрузку'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 2));
        expect(find.text('…'), findsOneWidget);
        for (var i = 0; i < 60; i++) {
          await tester.tap(find.text('Реальное слово'));
          await tester.pump();
        }
        await tester.pumpAndSettle();
        expect(find.text('Верно: 30 из 60'), findsOneWidget);
        await tester.tap(find.text('Подобрать набор PsyGames'));
        await tester.pumpAndSettle();
        expect(outcome, isTrue);
      },
      () => MockClient((request) async {
        expect(
          request.url.toString(),
          'https://vocabtest.org/data/tests/wikivocab/stan1288-es.csv',
        );
        expect(request.followRedirects, isFalse);
        return ++calls == 1
            ? http.Response('', 503)
            : http.Response(_bank, 200);
      }),
    );
  });
}
