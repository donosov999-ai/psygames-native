import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/math_sprint/model.dart';
import 'package:psygames_flutter/games/math_sprint/screen.dart';
import 'package:psygames_flutter/shell/game_hud.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_time_strip.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/boss_probe.dart';

/// ПАРТИЯ ИГРАЕТСЯ НАЖАТИЯМИ ПО КЛАВИШАМ. Что за задача на экране, проба читает
/// с экрана — и набирает ответ цифрами, как человек.
void main() {
  setUpAll(() async {
    // Подписи — из общего словаря, как в приложении (экран переведён на L.t, задача 4b6f863e).
    TestWidgetsFlutterBinding.ensureInitialized();
    await L.load('ru');
  });

  late SharedState state;
  var opens = 0;
  tearDown(() {
    GamePreset.clear();
    SessionReport.sink = null;
  });

  Future<void> open(WidgetTester tester,
      {int level = 1, Size? screen, String seed = 'проба', int seconds = sprintSeconds, int? savedSeconds}) async {
    if (screen != null) {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = screen;
      addTearDown(tester.view.reset);
    }
    SharedPreferences.setMockInitialValues({
      if (level != 1) '${SharedState.prefix}math_sprint_level_nzt48': '$level',
      if (savedSeconds != null) 'psygames_math_sprint_duration_nzt48': '$savedSeconds',
    });
    state = await SharedState.open();
    await tester.pumpWidget(MaterialApp(
      home: MathSprintScreen(
        key: ValueKey('открытие${opens += 1}'),
        state: state,
        rnd: createRng(seed),
        seconds: seconds,
      ),
    ));
    await tester.pump();
    await tester.pump();
  }

  String taskOnScreen(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('задача'))).data ?? '';

  void expectTimeStripPlacement(WidgetTester tester, Finder strip) {
    final bounds = tester.getRect(strip);
    expect(bounds.height, 22);
    expect(bounds.top, tester.getRect(find.byType(GameHud)).bottom);
    expect(bounds.bottom, tester.getRect(find.byKey(const Key('game-field'))).top);
    expect(find.descendant(of: strip, matching: find.byType(Text)), findsNothing);
  }

  testWidgets('a workout uses only its own duration, without a home or preference write', (tester) async {
    for (final (address, shown) in [(null, 60), (45, 45)]) {
      GamePreset.set({'wu': '1', if (address != null) 'duration': '$address'});
      await open(tester, savedSeconds: 90);
      expect(find.byType(GameSetupPreview), findsNothing);
      expect(find.byKey(const Key('начать')), findsNothing);
      expect(find.byKey(const Key('клавиатура')), findsOneWidget);
      final strip = find.byKey(const Key('game-time-strip'));
      expect(tester.widget<GameTimeStrip>(strip).progress.totalMs, shown * 1000);
      expectTimeStripPlacement(tester, strip);
      expect(find.text('$shown ${L.t('secShort')}'), findsOneWidget);
      expect(state.get('psygames_math_sprint_duration_nzt48'), '90');
    }
  });

  /// Набирает число клавишами — ровно так, как человек.
  Future<void> type(WidgetTester tester, int value, {bool settle = true}) async {
    if (value < 0) {
      await tester.tap(find.byKey(const Key('клавиша−')));
      await tester.pump();
    }
    for (final ch in value.abs().toString().split('')) {
      await tester.tap(find.byKey(Key('клавиша$ch')));
      await tester.pump();
    }
    if (settle) await tester.pump(const Duration(milliseconds: 650));
  }

  testWidgets('the timer strip is above the field and the clock freezes in the real pause menu', (tester) async {
    await open(tester, seconds: 10, screen: const Size(320, 568));
    final strip = find.byKey(const Key('game-time-strip'), skipOffstage: false);
    final start = find.byKey(const Key('начать'));
    expect(find.byKey(const Key('sprint-preview-1')), findsOneWidget);
    expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
    expect(strip, findsNothing);
    expect(find.byKey(const Key('клавиатура')), findsNothing);
    await tester.pump(const Duration(seconds: 15));
    await tester.tap(start);
    await tester.pump();
    GameTimeProgress progress() => tester.widget<GameTimeStrip>(strip).progress;
    expect(progress().elapsedMs, 0);
    expectTimeStripPlacement(tester, strip);
    await tester.pump(const Duration(seconds: 2));
    expect(progress().fraction, closeTo(0.20, 0.01));
    final semantics = tester.widget<Semantics>(
      find.descendant(of: strip, matching: find.byType(Semantics)).first,
    );
    expect(semantics.properties.value, '8 ${L.t('secShort')}');
    await tester.tap(find.byTooltip(L.t('teachPause')));
    await tester.pumpAndSettle();
    final before = progress().elapsedMs;
    await tester.pump(const Duration(seconds: 3));
    expect(progress().elapsedMs, before);
    await tester.tap(find.byKey(const Key('pause-resume')));
    await tester.pumpAndSettle();
    expect(progress().remainingSeconds, 8);
    await tester.pump(const Duration(seconds: 9));
    expect(strip, findsNothing);
    expect(find.byKey(const Key('level-result')), findsOneWidget);
  });

  testWidgets('eleven correct and zero errors still miss the speed goal; history keeps actual stats', (tester) async {
    final reports = <Map<String, dynamic>>[];
    SessionReport.sink = (json) async => reports.add(jsonDecode(json) as Map<String, dynamic>);
    final rnd = createRng('speed goal');
    await open(tester, seed: 'speed goal', seconds: 15);
    await tester.tap(find.byKey(const Key('начать')));
    await tester.pump();
    for (var i = 0; i < sprintCorrectToPass - 1; i++) {
      await type(tester, generateSprintProblem(1, rnd).answer);
    }
    expect(find.text('11/12'), findsOneWidget);
    final score = [for (var i = 1; i <= 11; i++) pointsForStreak(i)].reduce((a, b) => a + b);
    await tester.pump(const Duration(seconds: 15));
    expect(find.text(L.t('retry')), findsOneWidget);
    expect(find.text(L.f('sprintResultFail', {'correct': '11', 'need': '12'})), findsOneWidget);
    final report = reports.single;
    expect((report['score'], report['time_seconds'], report['errors']), (score, 15, 0));
    expect(state.get(SharedState.levelKey('math_sprint', state.activeProfile)) ?? '1', '1');
  });

  testWidgets('🔴 партия играется клавишами: двенадцать верных берут уровень', (tester) async {
    // Та же раздача, что у экрана: одно зерно, один генератор.
    final rnd = createRng('партия');
    await open(tester, seed: 'партия');
    await tester.tap(find.byKey(const Key('начать')));
    await tester.pump();

    for (var i = 0; i < sprintCorrectToPass; i += 1) {
      final p = generateSprintProblem(1, rnd);
      expect(taskOnScreen(tester), p.display, reason: 'задача ${i + 1} — та, что раздал генератор');
      await type(tester, p.answer, settle: false);   // верный ответ засчитывается САМ
      expect(find.byKey(const Key('answer-feedback-center-good')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 650));
      expect(find.text('${i + 1}/$sprintCorrectToPass'), findsOneWidget,
          reason: 'после ${i + 1}-го верного счётчик вырос без нажатия «Проверить»');
    }
    // Время вышло — партия закрывается сама.
    await tester.pump(const Duration(seconds: 61));
    expect(find.textContaining(L.t('nextLabel')), findsOneWidget, reason: 'двенадцать верных — уровень взят');
  });

  testWidgets('матспринт: подтверждённая победа открывает дорожку Синапса', (tester) async {
    final oldEffects = LevelResult.effects;
    LevelResult.effects = true;
    addTearDown(() => LevelResult.effects = oldEffects);
    final rnd = createRng('дорожка');
    await open(tester, seed: 'дорожка');
    await tester.tap(find.byKey(const Key('начать')));
    await tester.pump();
    for (var i = 0; i < sprintCorrectToPass; i++) {
      await type(tester, generateSprintProblem(1, rnd).answer);
    }
    await tester.pump(const Duration(seconds: 61));
    expect(find.text(L.f('levelDone', {'n': '1'})), findsOneWidget);
    expect(find.byKey(const Key('level-result-stars')), findsOneWidget);
    expect(state.get(SharedState.levelKey('math_sprint', state.activeProfile)), '2');
    await tester.tap(find.byKey(const Key('level-result-next')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final map = find.byKey(const Key('level-advance-trail'));
    expect(map, findsOneWidget);
    expect(find.byKey(const Key('level-map-synapse')), findsOneWidget);
    Navigator.of(tester.element(map)).pop();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('неверный ответ сам НЕ засчитывается: «Проверить» — ошибка обнуляет серию и уменьшает очки', (tester) async {
    final rnd = createRng('ошибка');
    await open(tester, seed: 'ошибка');
    await tester.tap(find.byKey(const Key('начать')));
    await tester.pump();

    // Три верных подряд — серия видна в счётчиках.
    for (var i = 0; i < 3; i += 1) {
      final p = generateSprintProblem(1, rnd);
      await type(tester, p.answer);
    }
    expect(find.text('3'), findsWidgets, reason: 'серия из трёх показана');
    final scoreAfterThree = 12 + 14 + 16;   // 10 + серия×2
    expect(find.text('$scoreAfterThree'), findsOneWidget, reason: 'очки считаются по серии');

    final p = generateSprintProblem(1, rnd);
    final last = p.answer.abs() % 10;
    final wrong = p.answer + (p.answer < 0 ? -1 : 1) * (last == 9 ? -1 : 1);
    await type(tester, wrong, settle: false);
    expect(find.byKey(const Key('answer-feedback-center-bad')), findsNothing,
        reason: 'неверный ответ нужной длины сам не засчитывается');
    expect(taskOnScreen(tester), p.display, reason: 'задача та же — можно поправить');
    await tester.tap(find.byKey(const Key('check')));
    await tester.pump();
    expect(find.byKey(const Key('answer-feedback-center-bad')), findsOneWidget);
    expect(find.text('${scoreAfterThree - sprintPenalty}'), findsOneWidget, reason: 'штраф пять очков');
    expect(find.text('1'), findsWidgets, reason: 'ошибка засчитана');
  });

  testWidgets('🔴 опечатку можно стереть: неверный ответ стёрт, верный засчитан, ошибок 0', (tester) async {
    final rnd = createRng('опечатка');
    await open(tester, seed: 'опечатка');
    await tester.tap(find.byKey(const Key('начать')));
    await tester.pump();
    final p = generateSprintProblem(1, rnd);
    final last = p.answer.abs() % 10;
    final wrong = p.answer + (p.answer < 0 ? -1 : 1) * (last == 9 ? -1 : 1);
    await type(tester, wrong, settle: false);
    await tester.pump(const Duration(milliseconds: 650));
    expect(find.byKey(const Key('answer-feedback-center-bad')), findsNothing);
    expect(taskOnScreen(tester), p.display);
    for (var i = 0; i < wrong.abs().toString().length + (wrong < 0 ? 1 : 0); i += 1) {
      await tester.tap(find.byKey(const Key('клавиша⌫')));
      await tester.pump();
    }
    await type(tester, p.answer, settle: false);
    expect(find.byKey(const Key('answer-feedback-center-bad')), findsNothing);
    await tester.pump(const Duration(milliseconds: 650));
    expect(taskOnScreen(tester), isNot(p.display), reason: 'верный ответ засчитан сам — новая задача');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('двузначный ответ не проверяется после первой цифры', (tester) async {
    final seed = List.generate(64, (i) => 'две цифры $i').firstWhere((seed) {
      final answer = generateSprintProblem(1, createRng(seed)).answer;
      return answer >= 10 && answer <= 99;
    });
    final problem = generateSprintProblem(1, createRng(seed));
    await open(tester, seed: seed);
    await tester.tap(find.byKey(const Key('начать')));
    await tester.pump();
    final digits = problem.answer.toString();
    await tester.tap(find.byKey(Key('клавиша${digits[0]}')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(taskOnScreen(tester), problem.display);
    expect(find.byKey(const Key('answer-feedback-center-bad')), findsNothing);
    await tester.tap(find.byKey(Key('клавиша${digits[1]}')));
    await tester.pump();
    expect(find.byKey(const Key('answer-feedback-center-bad')), findsNothing);
    await tester.pump(const Duration(milliseconds: 650));
    expect(tester.widget<Container>(find.byKey(const Key('набрано'))).child, isA<Text>().having((t) => t.data, 'data', '—'));
  });

  testWidgets('🔴 время кончается само и уровень не берётся без двенадцати верных', (tester) async {
    await open(tester, seed: 'время', seconds: 5);
    await tester.tap(find.byKey(const Key('начать')));
    await tester.pump();
    expect(find.text('5 ${L.t('secShort')}'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('2 ${L.t('secShort')}'), findsOneWidget, reason: 'часы идут');
    await tester.pump(const Duration(seconds: 3));
    expect(find.text(L.t('retry')), findsOneWidget, reason: 'верных мало — уровень не взят');
    expect(find.textContaining('нужно $sprintCorrectToPass'), findsOneWidget);
  });

  testWidgets('🔴 РАСКЛАДКА: клавиши не мельче пальца и три в ряд — 360×640 и 390×844', (tester) async {
    for (final screen in [const Size(320, 568), const Size(360, 640), const Size(390, 844)]) {
      await open(tester, screen: screen, seed: 'раскладка');
      await tester.tap(find.byKey(const Key('начать')));
      await tester.pump();

      final input = tester.getRect(find.byKey(const Key('строка-ответа')));
      final keypad = tester.getRect(find.byKey(const Key('клавиатура')));
      expect(keypad.left, closeTo(input.left, 0.1));
      expect(keypad.right, closeTo(input.right, 0.1));
      final rects = <Rect>[];
      for (final k in ['1', '2', '3', '4', '5', '6', '7', '8', '9', '−', '0', '⌫']) {
        final r = tester.getRect(find.byKey(Key('клавиша$k')));
        rects.add(r);
        expect(r.width, closeTo((keypad.width - 12) / 3, 0.01));
        expect(r.width >= fingerSize && r.height >= fingerSize, isTrue,
            reason: '$screen клавиша $k мельче пальца: ${r.width}×${r.height}');
        expect(r.left >= 0 && r.right <= screen.width, isTrue, reason: '$screen клавиша $k за экраном: $r');
      }
      // Три клавиши в ряд: у первых трёх один верх, а четвёртая — уже ниже.
      expect(rects[1].top, closeTo(rects[0].top, 0.5), reason: '$screen: вторая клавиша в том же ряду');
      expect(rects[2].top, closeTo(rects[0].top, 0.5), reason: '$screen: третья клавиша в том же ряду');
      expect(rects[3].top > rects[0].top, isTrue, reason: '$screen: четвёртая клавиша ушла на второй ряд');
      // «Проверить» справа от поля ответа (решение Дениса 06.12.2026): не мельче пальца, в строке ответа.
      final check = tester.getRect(find.byKey(const Key('check')));
      final typed = tester.getRect(find.byKey(const Key('набрано')));
      expect(check.width >= fingerSize && check.height >= fingerSize, isTrue,
          reason: '$screen: «Проверить» мельче пальца: ${check.size}');
      expect(check.left > typed.right && check.right <= input.right + 0.1, isTrue,
          reason: '$screen: «Проверить» справа от поля, в строке ответа');
      expect(check.center.dy, closeTo(typed.center.dy, 0.5), reason: '$screen: «Проверить» на одной линии с полем');
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('🔴 веха: победа на 3-м уровне открывает бой «дополни ряд до 1–9», на 2-м — нет', (tester) async {
    // В вебе этот экран зовёт BossRound каждые три уровня; при переносе бой пропал молча.
    await expectBossAfterWin(tester, won: find.textContaining(L.t('nextLabel')), hudKey: 'bossHudCompleteline', play: (level) async {
      final rnd = createRng('босс$level');
      await open(tester, level: level, seed: 'босс$level');
      await tester.tap(find.byKey(const Key('начать')));
      await tester.pump();
      for (var i = 0; i < sprintCorrectToPass; i += 1) {
        await type(tester, generateSprintProblem(level, rnd).answer);
      }
      await tester.pump(const Duration(seconds: 61));
    });
  });
}
