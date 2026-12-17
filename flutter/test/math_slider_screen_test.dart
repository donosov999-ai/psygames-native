import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/counting_trail/guest.dart' as counting_guest;
import 'package:psygames_flutter/games/counting_trail/plan.dart' as counting_plan;
import 'package:psygames_flutter/games/counting_trail/trail_credit.dart';
import 'package:psygames_flutter/games/math_slider/model.dart';
import 'package:psygames_flutter/games/math_slider/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ПАРТИЯ ИГРАЕТСЯ ПЕРЕТАСКИВАНИЕМ МАРКЕРА, а не вызовом правил.
///
/// Куда попал маркер, проба узнаёт из ПОДПИСИ на экране (Semantics), а не из
/// состояния экрана: так проверяется ровно то, что видит человек. Где лежит
/// ответ, проба знает из той же раздачи по зерну — уровень задаёт зерно
/// `math-slider-<уровень>`, поэтому доска у экрана и у пробы одна.
void main() {
  tearDown(GamePreset.clear);
  setUpAll(() async {
    // Подписи — из общего словаря, как в приложении (экран переведён на L.t, задача 4b6f863e).
    TestWidgetsFlutterBinding.ensureInitialized();
    await L.load('ru');
  });

  late SharedState state;

  double estimateOnScreen(WidgetTester tester) {
    final s = tester.widget<Semantics>(find.byKey(const Key('маркер')));
    final label = s.properties.label ?? '';
    final raw = label.split('оценка').last.trim().replaceAll(',', '.');
    return double.parse(raw);
  }

  for (final brightness in Brightness.values) {
    testWidgets('personal home shows the selected real field without starting ($brightness)', (tester) async {
      tester.view
        ..physicalSize = const Size(320, 568)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      LevelLadder.newScreen();
      SharedPreferences.setMockInitialValues({
        'psygames_math_slider_level___shared__': '55',
        'psygames_math_slider_stars___shared__': '{"54":3}',
      });
      state = await SharedState.open();
      await tester.pumpWidget(MaterialApp(
        theme: applyUiTemplate(classicShellTheme(brightness), UiTemplate.aurora),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.4)),
          child: child!,
        ),
        home: MathSliderScreen(state: state),
      ));
      await tester.pumpAndSettle();
      final preview = find.byKey(const Key('math-slider-preview-question'));
      final graph = find.byKey(const Key('math-slider-preview-graph'));
      final trail = find.byKey(const Key('setup-level-trail'));
      final scale = find.byKey(const Key('math-slider-preview-scale'));
      final start = find.byKey(const Key('game-start')).hitTestable();
      final confirm = find.byKey(const Key('подтвердить'));
      final initial = generateMathSliderQuestions('math-slider-55', 55, 1).single;
      expect(tester.widget<Text>(preview).data, initial.text);
      expect(graph, findsOneWidget);
      expect(tester.getRect(scale).bottom, lessThan(tester.getRect(trail).top));
      expect(find.byKey(const Key('setup-level-stars-54')), findsOneWidget);
      expect(start, findsOneWidget);
      final initialEstimate = estimateOnScreen(tester);
      await tester.dragFrom(tester.getCenter(scale), const Offset(45, 0));
      await tester.pump(const Duration(seconds: 5));
      expect(estimateOnScreen(tester), initialEstimate);
      expect(confirm, findsNothing);
      expect(find.byKey(const Key('разбор')), findsNothing);
      expect(find.byKey(const Key('шкала')), findsNothing);

      final previous = find.descendant(of: trail, matching: find.text('54')).hitTestable();
      await tester.tap(previous);
      await tester.pumpAndSettle();
      final selected = generateMathSliderQuestions('math-slider-54', 54, 1).single;
      expect(tester.widget<Text>(preview).data, selected.text);
      final midpoint = snapValue(selected.midpoint, selected.scale);
      expect(estimateOnScreen(tester), midpoint);
      expect(state.get('psygames_math_slider_level___shared__'), '55');
      expect(tester.takeException(), isNull);

      await tester.tap(start);
      await tester.pumpAndSettle();
      expect(preview, findsNothing);
      expect(confirm, findsOneWidget);
      expect(find.text(generateTrainingQuestion('math-slider-54').text), findsOneWidget);
    });

    testWidgets('large amber estimate stays in bounds and clear of the exact answer ($brightness)', (tester) async {
      tester.view
        ..physicalSize = const Size(360, 780)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        'psygames_math_slider_level___shared__': '2',
      });
      state = await SharedState.open();
      await tester.pumpWidget(MaterialApp(
        theme: applyUiTemplate(classicShellTheme(brightness), UiTemplate.aurora),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.4)),
          child: child!,
        ),
        home: MathSliderScreen(state: state),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pumpAndSettle();
      final scale = find.byKey(const Key('шкала'));
      final estimate = find.byKey(const Key('slider-estimate-value'));
      final digits = find.descendant(of: estimate, matching: find.byType(Text));
      final text = tester.widget<Text>(digits);
      final bubble = tester.widget<Container>(
        find.descendant(of: estimate, matching: find.byType(Container)),
      );
      final fill = (bubble.decoration! as BoxDecoration).color!;
      expect(text.style!.fontSize, 28);
      expect(HSLColor.fromColor(fill).hue, inInclusiveRange(25, 50));
      expect((fill.computeLuminance() + .05) / (text.style!.color!.computeLuminance() + .05),
          greaterThanOrEqualTo(7));

      final track = tester.getRect(scale);
      for (final edge in [track.left + 1, track.right - 1]) {
        await tester.tapAt(Offset(edge, track.top + 72));
        await tester.pump();
        final badge = tester.getRect(estimate);
        expect(badge.left, greaterThanOrEqualTo(track.left));
        expect(badge.right, lessThanOrEqualTo(track.right + .01));
      }

      final q = generateTrainingQuestion('math-slider-2');
      final x = track.left + 26 +
          (q.answer - q.scale.min) / q.scale.width * (track.width - 52);
      await tester.tapAt(Offset(x, track.top + 72));
      await tester.pump();
      final confirm = find.byKey(const Key('подтвердить'));
      final style = tester.widget<FilledButton>(confirm).style!;
      final fillConfirm = style.backgroundColor!.resolve({})!;
      expect(HSLColor.fromColor(fillConfirm).hue, inInclusiveRange(25, 60));
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(tester.getRect(estimate).overlaps(tester.getRect(find.byKey(const Key('ответ')))), isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  Future<void> open(WidgetTester tester, {int level = 1}) async {
    LevelLadder.newScreen();
    SharedPreferences.setMockInitialValues({
      if (level != 1) '${SharedState.prefix}math_slider_level___shared__': '$level',
    });
    state = await SharedState.open();
    await tester.pumpWidget(MaterialApp(home: MathSliderScreen(state: state)));
    await tester.pump();
    await tester.pump();
    if (!GamePreset.autostart) {
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump();
    }
  }

  /// Ведёт маркер пальцем к нужному значению шкалы и возвращает, что вышло.
  /// ПРИЦЕЛИВАНИЕ ПО ПОКАЗАНИЯМ ЭКРАНА, А НЕ ПО ФОРМУЛЕ РАСКЛАДКИ.
  ///
  /// Раньше проба сама считала, где на дорожке лежит число, повторяя формулу
  /// экрана. Стоило дорожке сжаться на полподписи с каждой стороны (чтобы
  /// крайняя подпись не вылезала за поле) — и проба промахнулась, хотя игра
  /// работала. Теперь маркер водят как рукой: тащат, читают, что показал экран,
  /// и правят направление — половинным делением. Формулы проба не знает вовсе.
  Future<double> dragTo(WidgetTester tester, MathSliderScale scale, double value) async {
    final rect = tester.getRect(find.byKey(const Key('шкала')));
    final y = rect.top + 50;
    var lo = rect.left + 1;
    var hi = rect.right - 1;
    var cur = rect.center.dx;
    for (var step = 0; step < 24; step += 1) {
      final mid = (lo + hi) / 2;
      await tester.dragFrom(Offset(cur, y), Offset(mid - cur, 0));
      await tester.pump();
      cur = mid;
      final got = estimateOnScreen(tester);
      if ((got - value).abs() <= scale.keyboardStep) return got;
      if (got < value) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return estimateOnScreen(tester);
  }

  testWidgets('🔴 партия проходится перетаскиванием: восемь заданий, уровень взят', (tester) async {
    // Та же раздача, что у экрана: одно зерно, один генератор.
    final questions = generateMathSliderQuestions('math-slider-1', 1, trialsPerRound);
    final training = generateTrainingQuestion('math-slider-1');

    await open(tester);
    expect(find.text(L.t('mathSlider')), findsOneWidget);
    expect(find.byKey(const Key('тренировка')), findsOneWidget, reason: 'первой идёт проба');
    expect(find.text(training.text), findsOneWidget);

    // Тренировочная попытка — и она НЕ должна попасть в счёт.
    await dragTo(tester, training.scale, training.answer);
    await tester.tap(find.byKey(const Key('подтвердить')));
    await tester.pump();
    expect(find.byKey(const Key('answer-feedback-center-good')), findsOneWidget);
    expect(find.text(L.t('sliderTrialValue')), findsOneWidget, reason: 'счётчик заданий ещё не начался');
    await tester.tap(find.byKey(const Key('дальше')));
    await tester.pump();

    for (var i = 0; i < questions.length; i += 1) {
      final q = questions[i];
      expect(find.text('${i + 1}/${questions.length}'), findsOneWidget, reason: 'задание ${i + 1}');
      expect(find.text(q.text), findsOneWidget, reason: 'вопрос ${i + 1} тот же, что раздал генератор');
      final got = await dragTo(tester, q.scale, q.answer);
      expect((got - q.answer).abs() <= q.scale.keyboardStep, isTrue,
          reason: 'маркер встал на ответ с точностью до шага шкалы: $got против ${q.answer}');
      await tester.tap(find.byKey(const Key('подтвердить')));
      await tester.pump();
      expect(find.byKey(const Key('разбор')), findsOneWidget, reason: 'после ответа виден разбор');
      await tester.tap(find.byKey(const Key('дальше')));
      await tester.pump();
    }

    expect(find.byKey(const Key('level-result-score')), findsOneWidget, reason: 'итог — общий каркаса');
    expect(find.text(L.t('levelDone').replaceAll('{n}', '1')), findsOneWidget, reason: 'точность ≥ 90% — уровень взят');
    final result = tester.widget<LevelResult>(find.byType(LevelResult));
    expect(result.advanceLadder!.lastUnlock, (from: 1, to: 2, stars: 3));
    expect(state.get('psygames_math_slider_level___shared__'), '2');
    final credit = (await tester.runAsync(() => countingCreditService(state)))!;
    expect(credit.stars(countingCreditHub, state.activeProfile), {
      'math-slider/${sliderStepKey(1)}': 3,
    });
  });

  testWidgets('a real full Math Slider trail round credits only its own personal deck', (tester) async {
    SharedPreferences.setMockInitialValues({
      'psygames_math_slider_level___shared__': '5',
      'psygames_math_slider_stars___shared__': '{"4":2}',
    });
    state = await SharedState.open();
    final profile = state.activeProfile;
    final credit = (await tester.runAsync(() => countingCreditService(state)))!;
    final step = counting_plan.sources['/games/math-slider']!.first;
    final store = SharedLevelStore(state);
    final host = LevelLadder(gameId: countingCreditHub, store: MemoryLevelStore(), lastLevel: 1);
    final previous = LevelResult.effects;
    LevelResult.effects = false;
    addTearDown(() => LevelResult.effects = previous);
    TransitOutcome? outcome;
    await host.load();
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) {
      return Scaffold(body: TextButton(
        onPressed: () async {
          outcome = await counting_guest.playStep(context, state, host, step);
        },
        child: const Text('Play fixed test deck'),
      ));
    })));
    await tester.tap(find.text('Play fixed test deck'));
    final scale = find.byKey(const Key('шкала'));
    await tester.runAsync(() async {
      for (var i = 0; i < 60 && scale.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 20));
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    expect(scale, findsOneWidget, reason: 'outcome so far: $outcome');
    for (final (index, question) in [
      generateTrainingQuestion('math-slider-1'),
      ...generateMathSliderQuestions('math-slider-1', 1, trialsPerRound),
    ].indexed) {
      expect(scale, findsOneWidget, reason: 'awaiting answer to question $index, outcome $outcome');
      await dragTo(tester, question.scale, question.answer);
      await tester.tap(find.byKey(const Key('подтвердить')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('дальше')));
      await tester.pump();
    }
    await tester.runAsync(() async {
      for (var i = 0; i < 50 && outcome == null; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        await Future<void>.delayed(const Duration(milliseconds: 8));
      }
    });
    await tester.pumpAndSettle();
    expect(outcome, TransitOutcome.passed);
    expect(credit.stars(countingCreditHub, profile), {step.taskId: 3});
    expect(await store.readStars('math_slider'), {1: 3, 4: 2});
    expect(await store.readInt('math_slider.level'), 5);
    expect(credit.guest(countingCreditHub, 'math-slider/intro-one'), isNull);
  });

  testWidgets('a different level specified in a direct link cannot advance the personal ladder', (tester) async {
    GamePreset.set({'auto': '1', 'level': '1', 'trials': '1'});
    await open(tester, level: 4);
    expect(find.byKey(const Key('game-start')), findsNothing);
    final training = generateTrainingQuestion('math-slider-1');
    final trial = generateMathSliderQuestions('math-slider-1', 1, 1).single;
    for (final question in [training, trial]) {
      await dragTo(tester, question.scale, question.answer);
      await tester.tap(find.byKey(const Key('подтвердить')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('дальше')));
      await tester.pump();
    }
    final result = tester.widget<LevelResult>(find.byType(LevelResult));
    expect(result.report, isNotNull);
    expect(state.get('psygames_math_slider_level___shared__'), '4');
    expect(state.get('psygames_math_slider_stars___shared__'), isNull);
    expect(find.byKey(const Key('level-advance-trail')), findsNothing);
  });

  testWidgets('🔴 куда бы ни попал палец, оценка прилипает к шагу шкалы', (tester) async {
    // ⚠️ УРОВЕНЬ ВЫБРАН ПО ШАГУ, А НЕ НАУГАД. На первом уровне шаг шкалы равен 1,
    // и «кратно шагу» выполняется для любого целого — проверка была бы слепой:
    // мутация «не прилипать» её не красила. Берём уровень с ДРОБНЫМ шагом.
    const level = 8;
    final training = generateTrainingQuestion('math-slider-$level');
    final first = generateMathSliderQuestions('math-slider-$level', level, trialsPerRound).first;
    await open(tester, level: level);
    expect(first.scale.keyboardStep > 1, isTrue,
        reason: 'шаг ${first.scale.keyboardStep} обязан быть больше 1, иначе проверка слепа');

    await dragTo(tester, training.scale, training.answer);
    await tester.tap(find.byKey(const Key('подтвердить')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('дальше')));
    await tester.pump();

    final scale = first.scale;
    final rect = tester.getRect(find.byKey(const Key('шкала')));

    for (final f in [0.07, 0.31, 0.5, 0.73, 0.99]) {
      await tester.dragFrom(Offset(rect.left + 1, rect.top + 50), Offset(rect.width * f - 1, 0));
      await tester.pump();
      final got = estimateOnScreen(tester);
      expect(got >= scale.min && got <= scale.max, isTrue, reason: 'оценка $got внутри шкалы');
      final steps = (got - scale.min) / scale.keyboardStep;
      expect((steps - steps.roundToDouble()).abs() < 1e-6, isTrue,
          reason: 'оценка $got кратна шагу ${scale.keyboardStep}');
    }
  });

  testWidgets('🔴 отпустил — засчитается само через три секунды', (tester) async {
    final training = generateTrainingQuestion('math-slider-1');
    await open(tester);

    // Пока шкалу не тронули, отсчёт не идёт: игра не засчитывает значение,
    // к которому никто не прикасался.
    await tester.pump(const Duration(seconds: 5));
    expect(find.byKey(const Key('подтвердить')), findsOneWidget, reason: 'без касания ничего не засчитано');

    await dragTo(tester, training.scale, training.answer);
    expect(find.text(L.f('sliderAutoConfirmHint', {'n': '3'})), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2500));
    expect(find.byKey(const Key('разбор')), findsNothing, reason: 'до трёх секунд ещё рано');
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byKey(const Key('разбор')), findsOneWidget, reason: 'через три секунды засчиталось само');
  });

  testWidgets('🔴 на уровне с фигурой вопрос задаётся площадью, а не выражением', (tester) async {
    await open(tester, level: 55);
    // Тренировка ВСЕГДА первого уровня — так же в вебе: пробный вопрос берётся
    // с отдельного зерна «…-training» и уровня 1, каким бы ни был текущий.
    final training = generateTrainingQuestion('math-slider-55');
    expect(find.text(training.text), findsOneWidget);
    await dragTo(tester, training.scale, training.answer);
    await tester.tap(find.byKey(const Key('подтвердить')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('дальше')));
    await tester.pump();

    expect(find.text('S ≈ ?'), findsOneWidget, reason: 'у интеграла подпись одна на все фигуры');
    final prompt = find.textContaining('площадь');
    expect(prompt, findsOneWidget, reason: 'спрашивают площадь под графиком');
    expect(find.byKey(const Key('шкала')), findsOneWidget);
  });

  testWidgets('🔴 порог уровня именно 90%: точность 80% его НЕ берёт', (tester) async {
    // ⚠️ Без этой пробы порог не проверен ничем: «мимо всей шкалы» не проходит
    // ни при 90%, ни при 50%, и подмена порога оставалась незамеченной.
    // Здесь маркер ставится ровно на пятую часть ширины от ответа — это 80%.
    final questions = generateMathSliderQuestions('math-slider-1', 1, trialsPerRound);
    final training = generateTrainingQuestion('math-slider-1');
    await open(tester);

    await dragTo(tester, training.scale, training.answer);
    await tester.tap(find.byKey(const Key('подтвердить')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('дальше')));
    await tester.pump();

    for (final q in questions) {
      final shift = q.scale.width * 0.2;
      final aim = q.answer + shift <= q.scale.max ? q.answer + shift : q.answer - shift;
      final got = await dragTo(tester, q.scale, aim);
      final accuracy = 1 - (got - q.answer).abs() / q.scale.width;
      expect(accuracy > 0.5 && accuracy < 0.9, isTrue,
          reason: 'точность попытки $accuracy обязана лежать между порогами');
      await tester.tap(find.byKey(const Key('подтвердить')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('дальше')));
      await tester.pump();
    }

    expect(find.text(L.t('retry')), findsOneWidget, reason: '80% — уровень не взят');
    expect(find.textContaining('нужно 90%'), findsOneWidget);
  });

  testWidgets('🔴 промах по всем заданиям уровень не засчитывает', (tester) async {
    final questions = generateMathSliderQuestions('math-slider-1', 1, trialsPerRound);
    final training = generateTrainingQuestion('math-slider-1');
    await open(tester);

    await dragTo(tester, training.scale, training.answer);
    await tester.tap(find.byKey(const Key('подтвердить')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('дальше')));
    await tester.pump();

    for (final q in questions) {
      // Промах на всю шкалу: ставим маркер у дальнего от ответа края.
      final far = (q.answer - q.scale.min) > (q.scale.max - q.answer) ? q.scale.min : q.scale.max;
      await dragTo(tester, q.scale, far);
      await tester.tap(find.byKey(const Key('подтвердить')));
      await tester.pump();
      expect(find.byKey(const Key('answer-feedback-center-bad')), findsOneWidget);
      await tester.tap(find.byKey(const Key('дальше')));
      await tester.pump();
    }

    expect(find.text(L.t('retry')), findsOneWidget, reason: 'точность ниже 90% — уровень не взят');
  });

  testWidgets('🔴 до ответа показаны инструкция и Confirm, после — разбор и Next', (tester) async {
    final training = generateTrainingQuestion('math-slider-1');
    await open(tester);

    expect(find.text(L.t('sliderDragOrTap')), findsOneWidget, reason: 'подсказка как в рефе v2');
    expect(find.byKey(const Key('подтвердить')), findsOneWidget, reason: 'кнопка Confirm до ответа');
    expect(find.byKey(const Key('дальше')), findsNothing, reason: 'Next скрыт до ответа');

    await dragTo(tester, training.scale, training.answer);
    await tester.tap(find.byKey(const Key('подтвердить')));
    await tester.pump();

    expect(find.byKey(const Key('разбор')), findsOneWidget, reason: 'карточка разбора видна');
    expect(find.text(L.t('sliderYourAnswer')), findsOneWidget);
    expect(find.text(L.t('sliderExactAnswer')), findsOneWidget);
    expect(find.text(L.t('sliderError')), findsOneWidget);
    expect(find.text(L.t('hudAccuracy')), findsOneWidget);
    expect(find.byKey(const Key('подтвердить')), findsNothing, reason: 'Confirm заменён на Next');
    expect(find.byKey(const Key('дальше')), findsOneWidget, reason: 'кнопка Next после ответа');
  });

  testWidgets('🔴 маркер живого значения читается через accessibility', (tester) async {
    final training = generateTrainingQuestion('math-slider-1');
    await open(tester);

    await dragTo(tester, training.scale, training.answer);
    final got = estimateOnScreen(tester);
    expect((got - training.answer).abs() <= training.scale.keyboardStep, isTrue,
        reason: 'оценка на экране совпадает с ответом');
  });
}
