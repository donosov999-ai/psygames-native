import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pattern/model.dart';
import 'package:psygames_flutter/games/pattern/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ПАРТИЯ ИГРАЕТСЯ НАЖАТИЯМИ. Что за ряд на экране, проба узнаёт из КЛЕТОК,
/// а не из состояния: читает подписи и сама решает, какую кнопку жать.
void main() {
  setUpAll(() async {
    // Подписи — из общего словаря, как в приложении (экран переведён на L.t, задача 4b6f863e).
    TestWidgetsFlutterBinding.ensureInitialized();
    await L.load('ru');
  });

  late SharedState state;
  var opens = 0;

  Future<void> open(WidgetTester tester, {int level = 1, Size? screen, String seed = 'проба', bool start = true}) async {
    LevelLadder.newScreen();
    if (screen != null) {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = screen;
      addTearDown(tester.view.reset);
    }
    SharedPreferences.setMockInitialValues({
      if (level != 1) '${SharedState.prefix}pattern_level_nzt48': '$level',
    });
    state = await SharedState.open();
    // Ключ на каждое открытие: без него повторный pumpWidget переиспользует
    // старое состояние экрана (поймано на «Быстром счёте»).
    await tester.pumpWidget(MaterialApp(
      home: PatternScreen(key: ValueKey('открытие${opens += 1}'), state: state, rnd: createRng(seed)),
    ));
    await tester.pump();
    await tester.pump();
    if (start) {
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump();
    }
  }

  /// Числа ряда, прочитанные с экрана.
  List<String> rowOnScreen(WidgetTester tester) {
    final out = <String>[];
    for (var i = 0; i < 12; i += 1) {
      final f = find.byKey(Key('клетка$i'));
      if (f.evaluate().isEmpty) break;
      out.add(tester.widget<Text>(find.descendant(of: f, matching: find.byType(Text))).data ?? '');
    }
    return out;
  }

  Sequence personalSequence(int level, int round, Rng rng) =>
      practiceSequence(level, round) ?? makeSequence(level, rng);

  testWidgets('settings show a real generated sequence without dealing the round', (tester) async {
    const level = 35;
    await open(tester, level: level, screen: const Size(312, 568), seed: 'round', start: false);
    final preview = find.byKey(const Key('pattern-preview-35'));
    final setup = makeSequence(level, createRng('setup:pattern:$level'));
    expect(preview, findsOneWidget);
    for (final (i, value) in setup.items.indexed) {
      expect(find.descendant(
        of: find.byKey(Key('pattern-preview-cell-$i')),
        matching: find.text(showNumber(value)),
      ), findsOneWidget);
    }
    expect(find.byKey(const Key('ряд')), findsNothing);
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump();
    expect(preview, findsNothing);
    expect(rowOnScreen(tester), makeSequence(level, createRng('round')).items.map(showNumber));
    expect(tester.takeException(), isNull);
  });

  testWidgets('🔴 партия из десяти проб играется нажатиями и берёт уровень', (tester) async {
    // Та же раздача, что у экрана: одно зерно, один генератор.
    final rng = createRng('партия');
    await open(tester, seed: 'партия');

    for (var i = 1; i <= trialsPerRound; i += 1) {
      expect(find.text('$i/$trialsPerRound'), findsOneWidget, reason: 'проба $i');
      final seq = personalSequence(1, i, rng);
      makeOptions(seq.answer, rng, tail: tailLure(seq.items));   // тот же бросок, что у экрана
      expect(rowOnScreen(tester), seq.items.map(showNumber).toList(),
          reason: 'на экране тот ряд, что раздал генератор');
      expect(find.byKey(const Key('клетка-вопрос')), findsOneWidget);
      await tester.tap(find.byKey(Key('ответ${seq.answer}')));
      await tester.pump();
      expect(find.byKey(const Key('answer-mark-good')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 800));
    }
    expect(find.textContaining(L.t('nextLabel')), findsOneWidget, reason: 'десять из десяти — уровень взят');
    final stars = find.byKey(const Key('level-result-stars'));
    expect(find.descendant(of: stars, matching: find.byIcon(Icons.star_rounded)), findsNWidgets(3));
    final ladder = LevelLadder.current!;
    expect(await ladder.stars(), {1: 3});
    expect(ladder.lastUnlock, (from: 1, to: 2, stars: 3));
  });

  testWidgets('🔴 верный ответ всегда среди кнопок, и кнопок ровно четыре', (tester) async {
    for (final level in [1, 9, 17, 25]) {
      final rng = createRng('кнопки$level');
      await open(tester, level: level, seed: 'кнопки$level');
      for (var i = 0; i < 3; i += 1) {
        final seq = personalSequence(level, i + 1, rng);
        final opts = makeOptions(seq.answer, rng, tail: tailLure(seq.items));
        for (final o in opts) {
          expect(find.byKey(Key('ответ$o')), findsOneWidget, reason: 'L$level кнопка $o на экране');
        }
        expect(opts.contains(seq.answer), isTrue, reason: 'L$level верный ответ среди кнопок');
        await tester.tap(find.byKey(Key('ответ${seq.answer}')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));
      }
    }
  });

  testWidgets('🔴 подсказка идёт двумя ступенями и опускает потолок звёзд', (tester) async {
    final rng = createRng('подсказка');
    await open(tester, seed: 'подсказка');
    final seq = personalSequence(1, 1, rng);
    makeOptions(seq.answer, rng, tail: tailLure(seq.items));

    expect(find.byKey(const Key('подсказка')), findsNothing);
    await tester.tap(find.bySemanticsLabel(L.t('btn_hint')));
    await tester.pump();
    expect(find.text(L.t(seq.classKey)), findsOneWidget, reason: 'первая ступень — класс ряда');

    await tester.tap(find.bySemanticsLabel(L.t('hintMoreRule')));
    await tester.pump();
    expect(find.text(fillParams(L.t(seq.ruleKey), seq.ruleParams)), findsOneWidget,
        reason: 'вторая ступень — само правило');

    // Партия без ошибок, но с подсказкой: потолок две звезды.
    var s = seq;
    for (var i = 1; i <= trialsPerRound; i += 1) {
      await tester.tap(find.byKey(Key('ответ${s.answer}')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      if (i < trialsPerRound) {
        s = personalSequence(1, i + 1, rng);
        makeOptions(s.answer, rng, tail: tailLure(s.items));   // та же тень экрана (на L1 хвост = ответ)
      }
    }
    final stars = find.byKey(const Key('level-result-stars'));
    expect(find.descendant(of: stars, matching: find.byIcon(Icons.star_rounded)), findsNWidgets(2));
    expect(find.descendant(of: stars, matching: find.byIcon(Icons.star_outline_rounded)), findsOneWidget);
    final ladder = LevelLadder.current!;
    expect(await ladder.stars(), {1: 2});
    expect(ladder.lastUnlock, (from: 1, to: 2, stars: 2));
  });

  testWidgets('a round after showing the walkthrough has no stars or unlock', (tester) async {
    const seed = 'demo';
    await open(tester, seed: seed, start: false);
    final before = state.snapshot();
    expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
    expect(find.byKey(const Key('ряд')), findsNothing);
    await tester.tap(find.byKey(const Key('game-lesson')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('lesson-close')));
    await tester.pumpAndSettle();
    expect(state.snapshot(), before, reason: 'viewing setup must not create progress');
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump();
    final rng = createRng(seed);
    for (var i = 0; i < trialsPerRound; i++) {
      final seq = personalSequence(1, i + 1, rng);
      makeOptions(seq.answer, rng, tail: tailLure(seq.items));
      await tester.tap(find.byKey(Key('ответ${seq.answer}')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
    }
    expect(tester.widget<LevelResult>(find.byType(LevelResult)).report, isNotNull);
    final ladder = LevelLadder.current!;
    expect(ladder.level, 1);
    expect(ladder.lastUnlock, isNull);
    expect(await ladder.stars(), isEmpty);
    expect(find.byKey(const Key('level-result-stars')), findsNothing);
  });

  testWidgets('🔴 четыре ошибки из десяти уровень не берут — порог 70%', (tester) async {
    final rng = createRng('порог');
    await open(tester, seed: 'порог');
    for (var i = 1; i <= trialsPerRound; i += 1) {
      final seq = personalSequence(1, i, rng);
      final opts = makeOptions(seq.answer, rng, tail: tailLure(seq.items));
      final wrong = opts.firstWhere((o) => o != seq.answer);
      await tester.tap(find.byKey(Key('ответ${i <= 4 ? wrong : seq.answer}')));
      await tester.pump();
      if (i == 1) {
        expect(find.byKey(const Key('answer-mark-bad')), findsOneWidget);
        expect(find.byKey(const Key('answer-mark-good')), findsOneWidget);
      }
      await tester.pump(const Duration(milliseconds: 800));
    }
    expect(find.text(L.t('retry')), findsOneWidget, reason: '60% — уровень не взят');
    expect(find.textContaining('нужно 70%'), findsOneWidget);
  });

  testWidgets('🔴 РАСКЛАДКА: ряд с «?» встаёт В ОДНУ строку на 360 и 390 — даже длинный', (tester) async {
    for (final screen in [const Size(360, 640), const Size(390, 844)]) {
      // L19 — шесть чисел в ряду, самый широкий случай обещанной лестницы.
      await open(tester, level: 19, screen: screen, seed: 'раскладка');
      final cells = <Rect>[];
      for (var i = 0; i < 12; i += 1) {
        final f = find.byKey(Key('клетка$i'));
        if (f.evaluate().isEmpty) break;
        cells.add(tester.getRect(f));
      }
      cells.add(tester.getRect(find.byKey(const Key('клетка-вопрос'))));
      expect(cells.length >= 5, isTrue, reason: '$screen: в ряду ${cells.length} клеток');
      final top = cells.first.top;
      for (var i = 0; i < cells.length; i += 1) {
        expect(cells[i].top, closeTo(top, 0.5),
            reason: '$screen: клетка $i уехала на вторую строку (${cells[i]})');
        expect(cells[i].height >= 48, isTrue, reason: '$screen: клетка $i ниже 48 точек');
        expect(cells[i].left >= 0 && cells[i].right <= screen.width, isTrue,
            reason: '$screen: клетка $i вышла за экран (${cells[i]})');
      }
    }
  });
}
