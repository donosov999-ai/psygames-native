import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:psygames_flutter/games/languages/placement_sources.dart';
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

class _RetryBundle extends CachingAssetBundle {
  int calls = 0;

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    expect(key, wordRecognitionAsset('es'));
    if (++calls == 1) throw FlutterError('Simulated missing asset');
    return rootBundle.loadString(key);
  }

  @override
  Future<ByteData> load(String key) => rootBundle.load(key);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'ships a complete balanced recognition bank for every app locale',
    () async {
      expect(wordRecognitionLanguages, unorderedEquals(L.locales));
      expect(wordRecognitionAsset('../en'), isNull);
      for (final lang in L.locales) {
        final csv = await rootBundle.loadString(wordRecognitionAsset(lang)!);
        final lines = csv.trim().split('\n').skip(1).toList();
        expect(
          lines.where((line) => line.endsWith(',correct')),
          hasLength(120),
          reason: lang,
        );
        expect(
          lines.where((line) => line.endsWith(',incorrect')),
          hasLength(120),
          reason: lang,
        );
        expect(
          lines.map((line) => line.split(',').first.toLowerCase()).toSet(),
          hasLength(240),
          reason: lang,
        );
        final items = sampleWikiVocab(csv, Random(7));
        expect(items.where((item) => item.real), hasLength(30), reason: lang);
        expect(items.where((item) => !item.real), hasLength(30), reason: lang);
      }
    },
  );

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

  testWidgets('loads a bundled bank, retries and completes without HTTP', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    await L.load('ru');
    final bundle = _RetryBundle();
    bool? outcome;
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) =>
                DefaultAssetBundle(bundle: bundle, child: child!),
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
        expect(bundle.calls, 0);
        expect(find.text('Открыть тест авторов'), findsNothing);
        await tester.tap(find.text('Начать тест'));
        await tester.pumpAndSettle();
        expect(find.text('Повторить загрузку'), findsOneWidget);
        await tester.tap(find.text('Повторить загрузку'));
        await tester.pumpAndSettle();
        expect(bundle.calls, 2);
        final answer = find.widgetWithText(FilledButton, 'Реальное слово');
        expect(tester.widget<FilledButton>(answer).onPressed, isNull);
        for (var i = 0; i < 60; i++) {
          await tester.pump(const Duration(seconds: 2));
          expect(find.text('…'), findsOneWidget);
          await tester.tap(answer);
          await tester.pump();
        }
        await tester.pumpAndSettle();
        expect(find.text('Верно: 30 из 60'), findsOneWidget);
        await tester.tap(find.text('Подобрать набор PsyGames'));
        await tester.pumpAndSettle();
        expect(outcome, isTrue);
      },
      () => MockClient(
        (request) async => throw StateError('Unexpected HTTP: ${request.url}'),
      ),
    );
  });
}
