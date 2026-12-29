/// «ПАРЫ СЛОВ» В ПРИЛОЖЕНИИ: РЕЖИМ «ПЕРЕВОД» ДОСТИЖИМ, ШАГ ЗАРЯДКИ ЧИТАЕТСЯ.
///
/// 🔴 До 30.09.2026 режим приходил только параметром конструктора, а перехват строит экран без
/// него: «Перевод» в приложении был недостижим, а шаги зарядки (profiles.ts: mode=translation,
/// targetLang=en, pairCount 10/15) молча играли случайные пары. Пробы игры этого не видели —
/// они стартовали экран в режиме по умолчанию.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/languages/learning_course.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/games/word_pairs/learning_pairs.dart';
import 'package:psygames_flutter/games/word_pairs/model.dart';
import 'package:psygames_flutter/games/word_pairs/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/setup_controls.dart';

void main() {
  late SharedState state;
  late WordPairsContent content;

  setUpAll(() {
    content = WordPairsContent.fromJsonStrings(
      File('assets/word-pairs.json').readAsStringSync(),
      File('assets/vocab/translation-vocab.json').readAsStringSync(),
    );
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = await SharedState.open();
    await L.load('ru');
  });

  tearDown(GamePreset.clear);

  Future<void> boot(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(home: WordPairsScreen(state: state, content: content)));
    await tester.pump();
    await tester.pump();
  }

  WordPairsSession? session(WidgetTester tester) =>
      (tester.state(find.byType(WordPairsScreen)) as dynamic).session as WordPairsSession?;

  /// Каждая пара — одна запись словаря: слева на языке интерфейса, справа на языке перевода.
  bool isTranslation(WordPair p, String from, String to) =>
      content.vocab.any((e) => e[from] == p.left && e[to] == p.right);

  test('shared translation pairs are unique for every anchor and target set', () async {
    final store = LearningStore(state, now: DateTime.now);
    await store.loadCourse();
    final vocabulary = await loadLearningVocabulary();
    final byId = {for (final row in vocabulary) vocabularyId(row): row};
    for (final target in L.locales) {
      for (final (group, groupIds) in store.course.bands[target]!.indexed) {
        await store.setStart(target, group);
        for (final anchor in L.locales.where((lang) => lang != target)) {
          final reason = '$anchor / $target / $group';
          final pairs = selectLearningWordPairs(
            vocabulary: vocabulary,
            store: store,
            anchor: anchor,
            target: target,
            count: 8,
          );
          expect(pairs, hasLength(8), reason: reason);
          expect(pairs.map((pair) => pair.left.toLowerCase()).toSet(),
              hasLength(pairs.length), reason: reason);
          expect(pairs.map((pair) => pair.right.toLowerCase()).toSet(),
              hasLength(pairs.length), reason: reason);
          expect(pairs.any((pair) => groupIds.contains(pair.id)), isTrue, reason: reason);
          for (final pair in pairs) {
            expect(pair.left, byId[pair.id]![anchor], reason: reason);
            expect(pair.right, byId[pair.id]![target], reason: reason);
          }
        }
        expect(store.read(target).words, isEmpty);
      }
    }
  });

  testWidgets('Russian target uses English reference and records only recognition', (
    tester,
  ) async {
    final store = LearningStore(state, now: DateTime.now);
    await store.setStart('ru', 0);
    await state.set(learningAnchorKey(state), 'en');
    for (final id in ['v:water', 'v:book', for (var i = 1; i <= dailyWordLimit - 2; i++) 'own:$i']) {
      expect(await store.show((lang: 'ru', id: id)), isTrue);
    }
    final reports = <String>[];
    SessionReport.sink = (report) async => reports.add(report);
    addTearDown(() => SessionReport.sink = null);
    GamePreset.set({'mode': 'translation', 'targetLang': 'ru'});
    await tester.pumpWidget(MaterialApp(home: WordPairsScreen(state: state)));
    await tester.pumpAndSettle();
    expect(find.text('Язык перевода: English'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('wp-start')));
    await tester.pumpAndSettle();

    final round = session(tester)!;
    expect(round.pairs.map((pair) => pair.left), unorderedEquals(['water', 'book']));
    expect(round.pairs.map((pair) => pair.right), unorderedEquals(['вода', 'книга']));
    await tester.tap(find.byKey(const ValueKey('wp-check')));
    await tester.pumpAndSettle();
    final water = round.pairs.singleWhere((pair) => pair.wordId == 'v:water');
    await tester.tap(find.byKey(ValueKey('wp-left-${water.id}')));
    await tester.tap(find.byKey(const ValueKey('wp-right-книга')));
    await tester.pumpAndSettle();
    expect(store.read('ru').words['v:water']!.recognized, isFalse);

    for (final pair in round.pairs) {
      await tester.tap(find.byKey(ValueKey('wp-left-${pair.id}')));
      await tester.tap(find.byKey(ValueKey('wp-right-${pair.right}')));
      await tester.pumpAndSettle();
    }
    final words = store.read('ru').words;
    expect(words.length, dailyWordLimit);
    expect(store.read('en').words, isEmpty);
    for (final id in ['v:water', 'v:book']) {
      expect(words[id]!.recognized, isTrue);
      expect(words[id]!.heard, isFalse);
      expect(words[id]!.recallDays, isEmpty);
      expect(words[id]!.mastered, isFalse);
    }
    expect(reports, hasLength(1));
    expect(reports.single, contains('"practice":true'));
    expect(find.text(L.t('levelDone').replaceAll('{n}', '1')), findsNothing);
    expect(state.get(SharedState.levelKey('word_pairs', state.activeProfile)), isNull);
  }, skip: !languageLearningPilot);

  testWidgets('a shared translation warmup automatically uses its study language', (
    tester,
  ) async {
    GamePreset.set({'wu': '1', 'mode': 'translation', 'targetLang': 'es', 'pairCount': '15'});
    await tester.pumpWidget(MaterialApp(home: WordPairsScreen(state: state)));
    await tester.pumpAndSettle();
    final store = LearningStore(state, now: DateTime.now);
    await store.loadCourse();
    final round = session(tester)!;
    final spanish = store.read('es');
    expect(round.pairs, hasLength(5));
    expect(spanish.startGroup, isNull);
    expect(spanish.words.keys, unorderedEquals(round.pairs.map((pair) => pair.wordId)));
    expect(spanish.words.keys, everyElement(isIn(store.course.bands['es']!.first)));
    expect(find.byKey(const ValueKey('wp-check')), findsOneWidget);
  }, skip: !languageLearningPilot);

  test('языки перевода приехали данными: все со словарём, названия на своём языке', () {
    expect(content.targetLanguages.length, greaterThanOrEqualTo(2));
    expect(content.targetLanguages.map((l) => l.code), containsAll(['en', 'de']));
    expect(content.targetLanguages.firstWhere((l) => l.code == 'de').name, 'Deutsch');
  });

  testWidgets('🔴 «Перевод» выбирается на настройке, язык — списком, пары — из словаря', (tester) async {
    await boot(tester);
    expect(find.byKey(const ValueKey('wp-mode-random')), findsOneWidget);
    await tapSetupControl(tester, find.byKey(const ValueKey('wp-mode-translation')));
    await tester.pump();
    expect(find.byKey(const ValueKey('wp-target')), findsOneWidget);
    await tapSetupControl(tester, find.byKey(const ValueKey('wp-target')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('wp-target-ru')), findsNothing, reason: 'язык интерфейса в переводе не предлагается');
    await tester.tap(find.byKey(const ValueKey('wp-target-de')).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('wp-start')));
    await tester.pump();
    final s = session(tester)!;
    expect(s.pairs, isNotEmpty);
    for (final p in s.pairs) {
      expect(isTranslation(p, 'ru', 'de'), isTrue, reason: '«${p.left} → ${p.right}» не пара ru→de из словаря');
    }
  });

  testWidgets('🔴 шаг зарядки: перевод на английский, стартует сам, пар не больше уровня + 1, показ без лимита',
      (tester) async {
    GamePreset.set({'wu': '1', 'mode': 'translation', 'targetLang': 'en', 'pairCount': '15'});
    await boot(tester);
    final s = session(tester);
    expect(s, isNotNull, reason: 'шаг зарядки стартует сам');
    expect(s!.pairs, hasLength(wordPairsLevelParams(1).pairCount + 1), reason: '15 из шага режутся потолком уровня');
    for (final p in s.pairs) {
      expect(isTranslation(p, 'ru', 'en'), isTrue, reason: 'шаг просит перевод ru→en');
    }
    await tester.pump(const Duration(seconds: 90));
    expect(s.phase, WordPairsPhase.memorize, reason: 'у шага зарядки показ без лимита — кончается кнопкой');
    expect(find.byKey(const ValueKey('wp-check')), findsOneWidget);
  });

  testWidgets('🔴 показ пар не тает под паузой: страница поверх игры останавливает отсчёт', (tester) async {
    await boot(tester);
    await tester.tap(find.byKey(const ValueKey('wp-start')));
    await tester.pump();
    final s = session(tester)!;
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: SizedBox())));
    await tester.pumpAndSettle();
    await tester.pump(Duration(milliseconds: s.memorizeMs + 5000));
    expect(s.phase, WordPairsPhase.memorize, reason: 'под паузой время показа не должно сгорать');
    nav.pop();
    await tester.pumpAndSettle();
    await tester.pump(Duration(milliseconds: s.memorizeMs + 400));
    expect(s.phase, WordPairsPhase.match, reason: 'после паузы отсчёт идёт дальше и заканчивает показ');
  });
}
