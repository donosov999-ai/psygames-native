import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/hidden_character/model.dart';
import 'package:psygames_flutter/games/hidden_character/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/lesson.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// «КТО СПРЯТАЛСЯ?»: эталон вопросов, раздача и экран до конца раунда пальцем.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => L.load('ru'));
  tearDown(() {
    GamePreset.clear();
    LessonUsed.reset();
    SessionReport.sink = null;
  });

  int mask(List<Feature> fs) => fs.fold(0, (m, f) => m | (1 << f.index));

  group('эталон вопросов', () {
    test('все сочетания k признаков — ровно k вопросов, любой делит пополам', () {
      for (var k = 1; k <= 4; k++) {
        final fs = Feature.values.take(k).toList();
        final all = [for (var c = 0; c < (1 << k); c++) mask([for (var i = 0; i < k; i++) if (c & (1 << i) != 0) fs[i]])];
        expect(worstCaseQuestions(all, fs), k, reason: 'k=$k');
      }
    });

    test('🔴 неудачный вопрос дороже удачного: эталон выбирает делящий', () {
      // Четверо: у первого всё, у второго шляпа, у третьего очки, у четвёртого ничего.
      // «Шляпа?» и «Очки?» делят 2/2 — хватает двух вопросов; «Борода?» делит 1/3,
      // и после «нет» остаются трое — нужно ещё два, всего три.
      final fs = [Feature.hat, Feature.glasses, Feature.beard];
      final people = [
        mask([Feature.hat, Feature.glasses, Feature.beard]),
        mask([Feature.hat]),
        mask([Feature.glasses]),
        mask([]),
      ];
      expect(worstCaseQuestions(people, fs), 2);
      expect(bestQuestion(people, fs), anyOf(Feature.hat, Feature.glasses));
      final afterBeardNo = [for (final m in people) if (!hasFeature(m, Feature.beard)) m];
      expect(1 + worstCaseQuestions(afterBeardNo, fs), 3, reason: 'плохой первый вопрос стоит лишнего');
    });

    test('раздача: все разные, эталон не больше числа признаков', () {
      final rnd = Random(2);
      for (var level = 1; level <= 10; level++) {
        final r = HiddenRound.deal(level, rnd);
        final step = hiddenStep(level);
        expect(r.suspects.toSet().length, r.suspects.length);
        expect(r.features.length, step.features);
        expect(r.optimal, lessThanOrEqualTo(step.features));
        expect(r.optimal, greaterThanOrEqualTo((log(r.suspects.length) / ln2).ceil()));
      }
    });

    test('ответ отсекает несовпавших, выбор проверяется', () {
      final r = HiddenRound(
        features: const [Feature.hat, Feature.glasses],
        suspects: [mask([]), mask([Feature.hat]), mask([Feature.glasses]), mask([Feature.hat, Feature.glasses])],
        target: 3,
      );
      expect(r.ask(Feature.hat), isTrue);
      expect(r.remaining, {1, 3});
      expect(() => r.pick(0), throwsStateError, reason: 'исключённого назвать нельзя');
      expect(r.pick(3), isTrue);
    });
  });

  group('экран', () {
    late List<Map<String, dynamic>> reports;

    Future<SharedState> fresh() async {
      SharedPreferences.setMockInitialValues({'psygames_active_profile': 'kids'});
      reports = [];
      SessionReport.sink = (json) async => reports.add(jsonDecode(json) as Map<String, dynamic>);
      return SharedState.open();
    }

    Future<void> settle(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }

    Future<void> start(WidgetTester tester) async {
      expect(find.byKey(const Key('hc-suspect-0')), findsNothing);
      await tester.tap(find.byKey(const Key('game-start')));
      await settle(tester);
    }

    testWidgets('шаг зарядки открывает поле без отдельной кнопки старта', (tester) async {
      final state = await fresh();
      GamePreset.set({'wu': '1'});
      await tester.pumpWidget(MaterialApp(home: HiddenCharacterScreen(state: state, seed: 21)));
      await settle(tester);
      expect(find.byKey(const Key('hc-suspect-0')), findsOneWidget);
      expect(find.byKey(const Key('game-start')), findsNothing);
    });

    testWidgets('🔴 лучшие вопросы и верный выбор — победа за эталон, три звезды, партия записана',
        (tester) async {
      final state = await fresh();
      await tester.pumpWidget(MaterialApp(home: HiddenCharacterScreen(state: state, seed: 21)));
      await settle(tester);
      await start(tester);
      final r = HiddenRound.deal(1, Random(21));
      // Та же раздача у пробы: задаём лучшие вопросы, отвечая за спрятавшегося.
      var left = [for (var i = 0; i < r.suspects.length; i++) i];
      final avail = List<Feature>.of(r.features);
      while (left.length > 1) {
        final q = bestQuestion([for (final i in left) r.suspects[i]], avail)!;
        avail.remove(q);
        await tester.tap(find.byKey(ValueKey('hc-ask-${q.name}')));
        await tester.pump();
        final yes = hasFeature(r.suspects[r.target], q);
        left = [for (final i in left) if (hasFeature(r.suspects[i], q) == yes) i];
      }
      expect(left, [r.target]);
      await tester.tap(find.byKey(ValueKey('hc-suspect-${r.target}')));
      await settle(tester);
      expect(find.byKey(const Key('level-result-next')), findsOneWidget);
      expect(find.descendant(
        of: find.byKey(const Key('level-result-stars')),
        matching: find.byIcon(Icons.star_rounded),
      ), findsNWidgets(3));
      expect(await SharedLevelStore(state).readStars('hidden_character'), {1: 3});
      expect(reports.length, 1);
      expect(reports.single['game_type'], 'hidden_character');
      final d = reports.single['details'] as Map<String, dynamic>;
      expect(d['won'], true);
      expect(d['questions_used'], lessThanOrEqualTo(d['optimal_questions'] as int));
    });

    testWidgets('назвал не того — провал, партия записана, спрятавшийся показан', (tester) async {
      final state = await fresh();
      await tester.pumpWidget(MaterialApp(home: HiddenCharacterScreen(state: state, seed: 21)));
      await settle(tester);
      await start(tester);
      final r = HiddenRound.deal(1, Random(21));
      final wrong = (r.target + 1) % r.suspects.length;
      await tester.tap(find.byKey(ValueKey('hc-suspect-$wrong')));
      await settle(tester);
      expect(reports.length, 1);
      expect((reports.single['details'] as Map<String, dynamic>)['won'], false);
      expect(find.text(L.t('hcWrong')), findsOneWidget);
    });

    testWidgets('пример на главной не раскрывает раздачу, а разбор в партии не засчитывает уровень', (tester) async {
      final state = await fresh();
      await tester.pumpWidget(MaterialApp(home: HiddenCharacterScreen(state: state, seed: 21)));
      await settle(tester);
      await tester.tap(find.byKey(const Key('game-lesson')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('lesson-counter')), findsOneWidget);
      expect(find.textContaining('Шаг 1 из'), findsOneWidget);
      expect(LessonUsed.inRound, isFalse);
      final close = find.byKey(const Key('lesson-close'));
      await tester.tap(close);
      await tester.pumpAndSettle();
      await start(tester);
      await tester.tap(find.byKey(const Key('game-lesson')));
      await tester.pumpAndSettle();
      expect(LessonUsed.inRound, isTrue);
      await tester.tap(close);
      await tester.pumpAndSettle();
      final r = HiddenRound.deal(1, Random(21));
      await tester.tap(find.byKey(ValueKey('hc-suspect-${r.target}')));
      await settle(tester);
      expect(find.byKey(const Key('level-result-stars')), findsNothing);
      expect(await SharedLevelStore(state).readStars('hidden_character'), isEmpty);
      expect(reports.single['details']['lesson'], true);
    });

    testWidgets('🔴 ступень с «или»: два нажатия задают «A или b?», ответ отсекает, режим снимается',
        (tester) async {
      SharedPreferences.setMockInitialValues(
          {'psygames_active_profile': 'kids', 'psygames_hidden_character_level_kids': '9'});
      reports = [];
      SessionReport.sink = (json) async => reports.add(jsonDecode(json) as Map<String, dynamic>);
      final state = await SharedState.open();
      await tester.pumpWidget(MaterialApp(home: HiddenCharacterScreen(state: state, seed: 21)));
      await settle(tester);
      await start(tester);
      final r = HiddenRound.deal(9, Random(21));
      expect(r.withOr, isTrue, reason: 'ступень 9 — первая с «или»');
      final a = r.features[0], b = r.features[1];

      await tester.tap(find.byKey(const ValueKey('hc-or')));
      await tester.pump();
      await tester.tap(find.byKey(ValueKey('hc-ask-${a.name}')));
      await tester.pump();
      expect(find.text(eitherText(a, null)), findsOneWidget, reason: 'выбран первый — кнопка показывает «A или …?»');

      await tester.tap(find.byKey(ValueKey('hc-ask-${b.name}')));
      await tester.pump();
      final yes = answersYes(r.suspects[r.target], askEither(a, b));
      expect(find.text('${eitherText(a, b)} — ${yes ? L.t('hcYes') : L.t('hcNo')}'), findsOneWidget,
          reason: 'ответ на пару — в записке');
      expect(find.text(eitherText(a, null)), findsNothing, reason: 'режим «или» снят после вопроса');
      expect(find.byKey(ValueKey('hc-ask-${a.name}')), findsOneWidget, reason: 'одиночный вопрос про A ещё не задан');
    });
  });

  test('🔴 «или» — это ИЛИ: «да», если есть хоть один из признаков', () {
    final q = askEither(Feature.hat, Feature.glasses);
    expect(answersYes(mask([Feature.hat]), q), isTrue, reason: 'шляпа без очков — «да»');
    expect(answersYes(mask([Feature.glasses, Feature.beard]), q), isTrue, reason: 'очки без шляпы — «да»');
    expect(answersYes(mask([Feature.hat, Feature.glasses]), q), isTrue);
    expect(answersYes(mask([Feature.beard]), q), isFalse, reason: 'ни шляпы, ни очков — «нет»');
    expect(questionsFor(const [Feature.hat, Feature.glasses, Feature.beard], withOr: true).length, 6,
        reason: '3 одиночных + 3 пары');
    expect(questionsFor(const [Feature.hat, Feature.glasses, Feature.beard]).length, 3);
  });

  test('«или» по-русски: «Шляпа или очки?» — вторая половина со строчной', () {
    expect(eitherText(Feature.hat, Feature.glasses), 'Шляпа или очки?');
    expect(eitherText(Feature.hat, null), 'Шляпа или …?');
    expect(questionText(askEither(Feature.hat, Feature.glasses)), 'Шляпа или очки?');
    expect(questionText(askAbout(Feature.beard)), L.t('hcAskBeard'));
  });

  test('🔴 шаблон «или» во всех 12 словарях: обе половины на месте', () {
    final dir = Directory('assets/l10n');
    // Только словари языков (код языка): в той же папке лежат данные игр.
    final files = dir.listSync().whereType<File>().where((f) => RegExp(r'/([a-z]{2}|zh-Hant)\.json$').hasMatch(f.path)).toList();
    // Языки в бете тоже здесь: шаблон у них обязан быть целым так же.
    expect(files.length, 12 + L.beta.length);
    for (final f in files) {
      final d = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      final t = d['hcEither'] as String?;
      expect(t, isNotNull, reason: '${f.path}: нет hcEither');
      expect(t!.contains('{a}') && (t.contains('{b}') || t.contains('{b~}')), isTrue, reason: '${f.path}: «$t»');
      expect(d['hcOrMode'], isNotNull, reason: '${f.path}: нет hcOrMode');
    }
  });

  // Касание персонажа сразу засчитывается ответом (62b4af208), кнопки «Это он!» нет.
  // До 31.12.2026 правила и урок звали её нажать на всех языках.
  test('🔴 правила и урок не зовут к кнопке, которой нет', () {
    for (final f in Directory('assets/l10n').listSync().whereType<File>().where((f) => RegExp(r'/([a-z]{2}|zh-Hant)\.json$').hasMatch(f.path))) {
      final d = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      for (final key in ['hiddenCharacterDesc', 'teachHiddenLast']) {
        expect(d[key] as String, isNot(matches(RegExp('[!！]'))), reason: '${f.path}: $key зовёт нажать «…!»');
      }
    }
  });
}
