import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/object_tracker/ball.dart';
import 'package:psygames_flutter/games/quick_count/free.dart';
import 'package:psygames_flutter/games/quick_count/model.dart';
import 'package:psygames_flutter/games/quick_count/screen.dart';
import 'package:psygames_flutter/shell/answer_feedback.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/boss_probe.dart';
import 'support/game_clock_fake.dart';

/// ПАРТИЯ ИГРАЕТСЯ НАЖАТИЯМИ, а число точек проба СЧИТАЕТ С ЭКРАНА — как человек.
///
/// ⚠️ Подписи «точек N» на экране НЕТ и быть не должно: она выдала бы ответ
/// любому, кто слушает экран чтецом. Поэтому проба считает нарисованные точки,
/// а не читает готовое число.
void main() {
  setUpAll(() async {
    // Подписи — из общего словаря, как в приложении (экран переведён на L.t, задача 4b6f863e).
    TestWidgetsFlutterBinding.ensureInitialized();
    await L.load('ru');
  });

  late SharedState state;
  var opens = 0;

  Future<void> open(WidgetTester tester, {int level = 1, Size? screen, int seed = 5, bool ruleSeen = true}) async {
    LevelLadder.newScreen();
    // Таймеры пробы — на часах партии (shell/game_clock.dart): в пробе они идут с поддельным временем.
    useFakeGameClock(tester);
    if (screen != null) {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = screen;
      addTearDown(tester.view.reset);
    }
    SharedPreferences.setMockInitialValues({
      if (level != 1) '${SharedState.prefix}quick_count_level___shared__': '$level',
      // Карточка «Вспышки-приманки» на 42-м перехватывала бы нажатия — её проверяет своя проба.
      if (ruleSeen) LevelRules.seenKey('quick_count', 'decoys'): '1',
    });
    state = await SharedState.open();
    // ⚠️ КЛЮЧ ОБЯЗАТЕЛЕН. Без него повторный pumpWidget переиспользует СТАРОЕ
    // состояние экрана: проба «открывала уровень 8», а меряла недоигранную
    // партию первого уровня — и находила не те кнопки.
    await tester.pumpWidget(MaterialApp(
      home: QuickCountScreen(key: ValueKey('открытие${opens += 1}'), state: state, rnd: math.Random(seed)),
    ));
    await tester.pump();
    await tester.pump();
  }

  int dotsOnScreen(WidgetTester tester) {
    var count = 0;
    for (var i = 0; i < maxDots + 5; i += 1) {
      if (find.byKey(Key('точка$i')).evaluate().isNotEmpty) count += 1;
    }
    return count;
  }

  testWidgets('preview shows the selected dot count without running a flash', (tester) async {
    const level = 43;
    await open(tester, level: level, screen: const Size(312, 568));
    final preview = find.byKey(const Key('quick-count-preview-43'));
    final field = find.byKey(const Key('quick-count-preview-dots'));
    final p = levelParams(level);
    final count = (p.minN + p.maxN) ~/ 2;
    expect(preview, findsOneWidget);
    final frame = tester.getRect(field);
    final first = tester.getRect(find.byKey(const Key('quick-count-preview-dot-0')));
    for (var i = 0; i < count; i++) {
      expect(frame.contains(tester.getCenter(find.byKey(Key('quick-count-preview-dot-$i')))), isTrue);
    }
    expect(find.byKey(Key('quick-count-preview-dot-$count')), findsNothing);
    await tester.pump(const Duration(seconds: 10));
    expect(tester.getRect(find.byKey(const Key('quick-count-preview-dot-0'))), first);
    expect(find.byKey(const Key('ряд-ответов')), findsNothing);
    expect(find.byKey(const Key('поле')), findsNothing);
    await tester.tap(find.byKey(const Key('начать')));
    await tester.pump();
    expect(preview, findsNothing);
    expect(find.byKey(const Key('поле')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Corsi auto-start gives the full flash after the entrance', (tester) async {
    useFakeGameClock(tester);
    GamePreset.set({'auto': '1', 'awaitQuickCountEntrance': '1'});
    addTearDown(GamePreset.clear);
    SharedPreferences.setMockInitialValues({});
    final profile = await SharedState.open();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(navigatorKey: navigator, home: const Scaffold()));
    unawaited(navigator.currentState!.push<void>(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 600),
      pageBuilder: (_, _, _) => QuickCountScreen(state: profile),
    )));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(dotsOnScreen(tester), 0);
    await tester.pump(const Duration(milliseconds: 120));
    expect(dotsOnScreen(tester), greaterThan(0));
    await tester.pump(const Duration(milliseconds: 1200));
    expect(dotsOnScreen(tester), greaterThan(0));
    await tester.pump(const Duration(milliseconds: 120));
    expect(dotsOnScreen(tester), 0);
  });

  for (final (level, side) in [(1, 3), (16, 6), (31, 9)]) {
    testWidgets('L$level shows a $side×$side preview and keeps the grid when dots disappear', (tester) async {
      await open(tester, level: level, screen: const Size(312, 568));
      final cells = find.byWidgetPredicate(
        (widget) => widget.key is ValueKey<String> &&
            (widget.key as ValueKey<String>).value.startsWith('quick-count-cell-'),
      );
      final cellFinders = [
        for (var i = 0; i < side * side; i++) find.byKey(ValueKey('quick-count-cell-$i')),
      ];
      expect(cells, findsNWidgets(side * side));
      await tester.tap(find.byKey(const Key('начать')));
      await tester.pump();
      expect(cells, findsNWidgets(side * side));
      final before = cellFinders.map(tester.getRect).toList();
      final dots = dotsOnScreen(tester);
      final params = levelParams(level);
      expect(dots, inInclusiveRange(params.minN, params.maxN));
      final positions = <Offset>{
        for (var i = 0; i < dots; i++) tester.getCenter(find.byKey(Key('точка$i'))),
      };
      expect(positions, hasLength(dots));
      expect(positions.every((p) => before.any((cell) => (cell.center - p).distance < .01)), isTrue);
      await tester.pump(Duration(milliseconds: params.exposureMs + 10));
      expect(dotsOnScreen(tester), 0);
      expect(cellFinders.map(tester.getRect), orderedEquals(before));
      expect(find.byKey(Key('ответ$dots')), findsOneWidget);
    });
  }

  /// После ошибки шары возвращаются и сосчитаны: последний номер — верный ответ.
  Future<void> watchReview(WidgetTester tester, int n) async {
    expect(find.byKey(const Key('qc-review-0')), findsOneWidget, reason: 'шары вернулись');
    expect(find.byKey(Key('qc-count-$n')), findsOneWidget, reason: 'qc-count- по тройкам дошёл до $n');
    await tester.pump(Duration(milliseconds: 1300 + 250 * (n / 3).ceil() + 1));
    await tester.pump();
  }

  /// Проходит одну пробу: смотрит, сколько точек, ждёт показ и задержку, отвечает.
  Future<int> playTrial(WidgetTester tester, LevelParams p, {bool correct = true}) async {
    final n = dotsOnScreen(tester);
    expect(n >= p.minN && n <= p.maxN, isTrue, reason: 'точек $n — внутри границ уровня ${p.minN}..${p.maxN}');
    await tester.pump(Duration(milliseconds: p.exposureMs + 10));
    if (p.holdMs > 0) {
      expect(find.byKey(Key('ответ$n')).evaluate().isEmpty, isTrue,
          reason: 'пока идёт задержка, кнопок ещё нет');
      await tester.pump(Duration(milliseconds: p.holdMs + 10));
    }
    final answer = correct ? n : (find.byKey(Key('ответ${n + 1}')).evaluate().isNotEmpty ? n + 1 : n - 1);
    await tester.tap(find.byKey(Key('ответ$answer')));
    await tester.pump();
    // Отклик на ответ (задача 5d4d04bb): выбранное горит ✓/✗ [AnswerFeedback.hold], потом следующая проба.
    expect(find.byKey(Key(correct ? 'answer-mark-good' : 'answer-mark-bad')), findsOneWidget,
        reason: 'ответ подсвечен: ${correct ? 'зелёный ✓' : 'красный ✗'}');
    if (!correct) expect(find.byKey(const Key('answer-mark-good')), findsOneWidget, reason: 'при ошибке верный — зелёным');
    await tester.pump(AnswerFeedback.hold);
    await tester.pump();
    if (!correct) await watchReview(tester, n);
    return n;
  }

  testWidgets('🔴 точки на L1 и L5 держатся на экране больше секунды (задача 62888e28)', (tester) async {
    for (final level in [1, 5]) {
      await open(tester, level: level);
      final p = levelParams(level);
      await tester.tap(find.byKey(const Key('начать')));
      await tester.pump();
      expect(dotsOnScreen(tester), greaterThan(0), reason: 'L$level: точки показаны');
      // 1100 мс спустя, как раньше не бывало (700 мс на L5), точки ещё на экране.
      await tester.pump(const Duration(milliseconds: 1100));
      expect(dotsOnScreen(tester), greaterThan(0), reason: 'L$level: через 1,1 с точки ещё видны');
      // По истечении показа они пропадают, и появляются кнопки ответа.
      await tester.pump(Duration(milliseconds: p.exposureMs - 1100 + 10));
      expect(dotsOnScreen(tester), 0, reason: 'L$level: показ ${p.exposureMs} мс истёк, точек нет');
    }
  });

  testWidgets('🔴 партия из двенадцати проб играется нажатиями и берёт уровень', (tester) async {
    final p = levelParams(1);
    await open(tester);
    expect(find.text(L.t('quickCount')), findsOneWidget);
    await tester.tap(find.byKey(const Key('начать')));
    await tester.pump();

    for (var i = 0; i < trialsPerRound; i += 1) {
      expect(find.text('${i + 1}/$trialsPerRound'), findsOneWidget, reason: 'проба ${i + 1}');
      await playTrial(tester, p);
    }
    expect(find.textContaining(L.t('nextLabel')), findsOneWidget, reason: 'двенадцать из двенадцати — уровень взят');
    final ladder = LevelLadder.current!;
    expect(await ladder.stars(), {1: 3});
    expect(ladder.lastUnlock, (from: 1, to: 2, stars: 3));
  });

  testWidgets('setup replay of milestone keeps progress, earns stars and skips the boss', (tester) async {
    const replay = 3;
    await open(tester, level: 4);
    final trail = tester.widget<LevelSetupTrail>(find.byType(LevelSetupTrail));
    trail.onPick(replay);
    await tester.pump();
    final before = state.snapshot();
    expect(before['psygames_quick_count_level___shared__'], '4');
    expect(dotsOnScreen(tester), 0);
    await tester.tap(find.byKey(const Key('начать')));
    await tester.pump();
    for (var i = 0; i < trialsPerRound; i++) {
      await playTrial(tester, levelParams(replay), correct: i != 0);
    }
    final ladder = LevelLadder.current!;
    expect(ladder.level, 4);
    expect(await ladder.stars(), {replay: 2});
    expect(ladder.lastUnlock, isNull);
    expect(find.byType(LevelResult), findsOneWidget, reason: 'the replay must not open the boss');
    await tester.tap(find.byKey(const Key('level-result-next')));
    await tester.pump();
    expect(ladder.level, replay, reason: 'retry keeps the selected replay');
  });

  testWidgets('🔴 верный ответ ВСЕГДА есть среди кнопок, и их не больше шести', (tester) async {
    for (final level in [1, 8, 20, 33]) {
      final p = levelParams(level);
      await open(tester, level: level, seed: level);
      await tester.tap(find.byKey(const Key('начать')));
      await tester.pump();
      for (var i = 0; i < 4; i += 1) {
        final n = dotsOnScreen(tester);
        await tester.pump(Duration(milliseconds: p.exposureMs + p.holdMs + 20));
        expect(find.byKey(Key('ответ$n')), findsOneWidget, reason: 'L$level: кнопка с ответом $n на экране');
        var buttons = 0;
        for (var v = 0; v <= maxDots + 4; v += 1) {
          if (find.byKey(Key('ответ$v')).evaluate().isNotEmpty) buttons += 1;
        }
        expect(buttons <= answerMax, isTrue, reason: 'L$level: кнопок $buttons, не больше шести');
        await tester.tap(find.byKey(Key('ответ$n')));
        await tester.pump();
        await tester.pump(AnswerFeedback.hold); // отклик на ответ (5d4d04bb)
      }
    }
  });

  testWidgets('🔴 три ошибки из двенадцати уровень не берут — порог 80%', (tester) async {
    final p = levelParams(1);
    await open(tester);
    await tester.tap(find.byKey(const Key('начать')));
    await tester.pump();
    // Три мимо из двенадцати — уже не больше 75 %: партия кончается сразу, доигрывать нечего.
    for (final right in [false, true, false, true, false]) {
      expect(find.text(L.t('retry')), findsNothing);
      await playTrial(tester, p, correct: right);
    }
    expect(find.text(L.t('retry')), findsOneWidget, reason: 'после третьей ошибки уровень не взят');
    expect(find.textContaining('нужно 80%'), findsOneWidget);
  });

  testWidgets('🔴 РАСКЛАДКА: точки внутри поля и не слипаются, ряд ответов 3×2 на 360 и 390', (tester) async {
    for (final screen in [const Size(360, 640), const Size(390, 844)]) {
      final p = levelParams(31);   // 18..20 точек — самая плотная раздача
      await open(tester, level: 31, screen: screen, seed: 3);
      await tester.tap(find.byKey(const Key('начать')));
      await tester.pump();

      final field = tester.getRect(find.byKey(const Key('поле')));
      final n = dotsOnScreen(tester);
      expect(n >= p.minN, isTrue);
      final dots = <Rect>[];
      for (var i = 0; i < n; i += 1) {
        final dot = tester.getRect(find.byKey(Key('точка$i')));
        expect(dot.left >= field.left - 0.01 && dot.right <= field.right + 0.01, isTrue,
            reason: '$screen точка $i вылезла вбок: $dot против $field');
        expect(dot.top >= field.top - 0.01 && dot.bottom <= field.bottom + 0.01, isTrue,
            reason: '$screen точка $i вылезла по высоте: $dot против $field');
        dots.add(dot);
      }
      for (var i = 0; i < dots.length; i += 1) {
        for (var j = i + 1; j < dots.length; j += 1) {
          final edgeGap = (dots[i].center - dots[j].center).distance -
              (dots[i].width + dots[j].width) / 2;
          expect(edgeGap, greaterThan(3), reason: '$screen: точки $i и $j различимы');
        }
      }

      await tester.pump(Duration(milliseconds: p.exposureMs + p.holdMs + 20));
      final row = tester.getRect(find.byKey(const Key('ряд-ответов')));
      final grid = answerGrid(answerMax, screen.width);
      expect(grid.cols, 3, reason: '$screen: три столбца на любом телефоне');
      expect(grid.rows, 2, reason: '$screen: два ряда');
      expect(row.height, closeTo(grid.rows * grid.size + (grid.rows - 1) * btnGap, 0.5),
          reason: '$screen: высота ряда — та, что считает правило, а не та, что вышла');
      expect(row.width <= screen.width, isTrue, reason: '$screen: ряд ответов помещается по ширине');
    }
  });

  testWidgets('🔴 веха: победа на 3-м уровне открывает бой «тапни только зелёный», на 2-м — нет', (tester) async {
    // В вебе этот экран зовёт BossRound каждые три уровня; при переносе бой пропал молча.
    await expectBossAfterWin(tester, won: find.textContaining(L.t('nextLabel')), hudKey: 'bossHudGonogo', play: (level) async {
      final p = levelParams(level);
      await open(tester, level: level, seed: level);
      await tester.tap(find.byKey(const Key('начать')));
      await tester.pump();
      for (var i = 0; i < trialsPerRound; i += 1) {
        await playTrial(tester, p);
      }
    });
  });

  // ─────── С 42-го: серия вспышек с приманками (задача 7f81fbc6, правило «потолков нет») ───────

  int keysOnScreen(WidgetTester tester, String prefix) {
    var count = 0;
    for (var i = 0; i < maxDots + 5; i += 1) {
      if (find.byKey(Key('$prefix$i')).evaluate().isNotEmpty) count += 1;
    }
    return count;
  }

  Color colorOf(WidgetTester tester, Finder f) {
    final paint = tester.widget<CustomPaint>(find.descendant(of: f, matching: find.byType(CustomPaint)).first);
    return (paint.painter! as GlossyBall).ball;
  }

  /// Самая большая разница по каналу между двумя цветами, 0…255.
  int channelGap(Color a, Color b) =>
      [16, 8, 0].map((s) => (((a.toARGB32() >> s) & 0xFF) - ((b.toARGB32() >> s) & 0xFF)).abs()).reduce(math.max);

  /// Смотрит серию вспышек ГЛАЗАМИ, как человек: по одной, считая точки каждого цвета.
  /// Возвращается в начале задержки — ответ ещё не открыт.
  Future<({int own, int ownAt, List<int> decoys, Color ownColor, Color? lureColor})> watchSeries(
      WidgetTester tester, LevelParams p) async {
    int? own, ownAt;
    Color? ownColor, lureColor;
    final decoys = <int>[];
    for (var flash = 0; flash < 60; flash += 1) {
      final mine = keysOnScreen(tester, 'точка');
      final lure = keysOnScreen(tester, 'чужая');
      expect(mine == 0 || lure == 0, isTrue, reason: 'в одной вспышке точки одного цвета: $mine и $lure');
      expect(mine + lure, greaterThan(0), reason: 'вспышка ${flash + 1} не пуста');
      if (mine > 0) {
        expect(own, isNull, reason: 'своя вспышка в серии ровно одна');
        own = mine;
        ownAt = flash;
        ownColor = colorOf(tester, find.byKey(const Key('точка0')));
      } else {
        decoys.add(lure);
        lureColor = colorOf(tester, find.byKey(const Key('чужая0')));
      }
      await tester.pump(Duration(milliseconds: p.exposureMs + 1));
      expect(keysOnScreen(tester, 'точка') + keysOnScreen(tester, 'чужая'), 0, reason: 'вспышка погасла');
      if (find.byIcon(Icons.hourglass_empty).evaluate().isNotEmpty) break;   // серия кончилась — задержка
      await tester.pump(const Duration(milliseconds: qcFlashGapMs + 1));
    }
    expect(own, isNotNull, reason: 'своя вспышка была');
    return (own: own!, ownAt: ownAt!, decoys: decoys, ownColor: ownColor!, lureColor: lureColor);
  }

  testWidgets('🔴 ПОТОЛКА НЕТ: победа на 41-м открывает 42-й, а до 42-го приманок нет', (tester) async {
    // Правило Дениса 06.09.2026. Прежде лестница стояла на 41-м: выше номер не рос вовсе.
    await tester.runAsync(LevelRules.load);
    final p = levelParams(41);
    await open(tester, level: 41, seed: 41, ruleSeen: false);
    expect(find.byKey(const Key('образец')), findsNothing, reason: 'до 42-го образца цвета нет');
    await tester.tap(find.byKey(const Key('начать')));
    await tester.pump();
    for (var i = 0; i < trialsPerRound; i += 1) {
      expect(keysOnScreen(tester, 'чужая'), 0, reason: 'проба ${i + 1}: до 42-го приманок нет');
      await playTrial(tester, p);
    }
    expect(find.textContaining(L.t('nextLabel')), findsOneWidget, reason: 'уровень взят');
    expect(state.get('${SharedState.prefix}quick_count_level___shared__'), '42', reason: 'лестница не упирается в 41-й');
    final title = find.text(L.t('lr_quick_count_decoys_title'));
    expect(title, findsNothing, reason: 'the new rule cannot cover the victory');
    await tester.tap(find.byKey(const Key('level-result-next')));
    await tester.pumpAndSettle();
    expect(title, findsOneWidget);
    expect(dotsOnScreen(tester), 0);
    await tester.tap(find.byKey(const Key('level-rule-ok')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('начать')).hitTestable(), findsOneWidget);
  });

  testWidgets('🔴 с 42-го серия: своя вспышка одна и цвета образца, приманки другого; счёт — по своим', (tester) async {
    final p = levelParams(44);
    await open(tester, level: 44, seed: 44);
    expect(find.text(L.t('qcOwnColorHint')), findsOneWidget, reason: 'подсказка — считать только свой цвет');
    final legend = tester.widget<Container>(find.byKey(const Key('образец')));
    final sample = (legend.decoration! as BoxDecoration).color;
    await tester.tap(find.byKey(const Key('начать')));
    await tester.pump();
    final primary = ballViolet;
    expect(sample, primary, reason: 'образец — того же цвета, что свои точки');
    var longest = 0;
    final places = <int>{};
    for (var i = 0; i < trialsPerRound; i += 1) {
      final seen = await watchSeries(tester, p);
      places.add(seen.ownAt);
      expect(seen.decoys, isNotEmpty, reason: 'проба ${i + 1}: хотя бы одна приманка');
      expect(seen.ownColor, primary, reason: 'проба ${i + 1}: свои — цвета образца');
      expect(channelGap(seen.lureColor!, primary), greaterThan(20), reason: 'проба ${i + 1}: приманки другого цвета');
      longest = math.max(longest, seen.decoys.length + 1);
      await tester.pump(Duration(milliseconds: p.holdMs + 1));
      await tester.tap(find.byKey(Key('ответ${seen.own}')));
      await tester.pump();
      await tester.pump(AnswerFeedback.hold); // отклик на ответ (5d4d04bb)
    }
    expect(longest, 3, reason: 'на 44-м приманок в среднем 1,25 — в части проб их две');
    expect(places.length, greaterThan(1), reason: 'своя вспышка стоит в серии на разных местах: $places');
    expect(find.textContaining(L.t('nextLabel')), findsOneWidget, reason: 'все ответы по своим — уровень взят');
    expect(state.get('${SharedState.prefix}quick_count_level___shared__'), '45');
  });

  testWidgets('🔴 ответ по приманке — ошибка: так уровень не взять', (tester) async {
    final p = levelParams(44);
    await open(tester, level: 44, seed: 7);
    await tester.tap(find.byKey(const Key('начать')));
    await tester.pump();
    var byLure = 0;
    while (find.text(L.t('retry')).evaluate().isEmpty) {
      final seen = await watchSeries(tester, p);
      await tester.pump(Duration(milliseconds: p.holdMs + 1));
      final lure = seen.decoys.first;
      final canLure = lure != seen.own && find.byKey(Key('ответ$lure')).evaluate().isNotEmpty;
      if (canLure) byLure += 1;
      await tester.tap(find.byKey(Key('ответ${canLure ? lure : seen.own}')));
      await tester.pump();
      await tester.pump(AnswerFeedback.hold); // отклик на ответ (5d4d04bb)
      await tester.pump();
      if (canLure) await watchReview(tester, seen.own);
    }
    expect(byLure, qcWrongLimit, reason: 'проба осмысленна: по приманке отвечено $byLure раз');
    expect(find.text(L.t('retry')), findsOneWidget, reason: 'ответы по приманке засчитаны ошибками');
    expect(state.get('${SharedState.prefix}quick_count_level___shared__'), '44', reason: 'лестница не шагнула');
  });

  testWidgets('🔴 цвет приманок с уровнем ближе к своему, но не сливается с ним', (tester) async {
    final gaps = <int, int>{};
    for (final level in [42, 60, 400]) {
      final p = levelParams(level);
      await open(tester, level: level, seed: level);
      await tester.tap(find.byKey(const Key('начать')));
      await tester.pump();
      final primary = ballViolet;
      final seen = await watchSeries(tester, p);
      gaps[level] = channelGap(seen.lureColor!, primary);
    }
    expect(gaps[42]! > gaps[60]! && gaps[60]! > gaps[400]!, isTrue, reason: 'разница цвета по уровням: $gaps');
    expect(gaps[400], greaterThanOrEqualTo(20), reason: 'на 400-м цвета ещё различимы: $gaps');
  });

  testWidgets('🔴 пауза держит вспышку: пока открыто меню, показ не истекает', (tester) async {
    final p = levelParams(42);
    await open(tester, level: 42, seed: 42);
    await tester.tap(find.byKey(const Key('начать')));
    await tester.pump();
    // Экран игры под меню паузы — за кадром, поэтому точки ищутся и там.
    int shown() {
      var count = 0;
      for (var i = 0; i < maxDots + 5; i += 1) {
        for (final k in ['точка$i', 'чужая$i']) {
          if (find.byKey(Key(k), skipOffstage: false).evaluate().isNotEmpty) count += 1;
        }
      }
      return count;
    }

    final before = shown();
    expect(before, greaterThan(0));
    await tester.tap(find.byTooltip('Пауза'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('pause-resume')), findsOneWidget, reason: 'меню паузы открылось');
    expect(isGameHeld(), isTrue);
    await tester.pump(Duration(milliseconds: p.exposureMs * 10));
    expect(shown(), before, reason: 'на паузе вспышка стоит — показ не истёк под меню');
    await tester.tap(find.byKey(const Key('pause-resume')));
    // Часы пошли, когда страница паузы ушла из дерева, — это кадр-другой после конца анимации.
    await tester.pumpAndSettle();
    expect(isGameHeld(), isFalse, reason: 'меню закрыто — часы идут');
    await tester.pump(const Duration(seconds: 5));
    expect(find.byKey(const Key('ряд-ответов')), findsOneWidget, reason: 'после паузы серия дошла до ответа');
  });

  testWidgets('🔴 на 42-м до серии — карточка правила «Вспышки-приманки»', (tester) async {
    await tester.runAsync(LevelRules.load);
    await open(tester, level: 42, ruleSeen: false);
    await tester.pump();
    expect(find.text(L.t('lr_quick_count_decoys_title')), findsOneWidget,
        reason: 'новая механика объявлена до партии, как у остальных игр с правилами уровня');
  });

  // ─────── Режим «Вразброс» (задача 09aa6496) ───────

  final answers = find.byKey(const Key('ряд-ответов'));

  /// Играет пробу «Вразброс» глазами: считает вспышки, читает вопрос, отвечает.
  Future<CountTask> playFree(WidgetTester tester, {bool correct = true}) async {
    final seen = <(int, int)>[];
    List<Offset> places = const [];
    for (var i = 0; i < 400 && answers.evaluate().isEmpty; i += 1) {
      final now = (keysOnScreen(tester, 'точка'), keysOnScreen(tester, 'чужая'));
      if (now.$1 + now.$2 > 0) {
        if (seen.isEmpty || places.isEmpty) seen.add(now);
        places = [
          for (var k = 0; k < now.$1; k += 1) tester.getCenter(find.byKey(Key('точка$k'))),
          for (var k = 0; k < now.$2; k += 1) tester.getCenter(find.byKey(Key('чужая$k'))),
        ];
      } else if (seen.length < 2) {
        places = const [];
      }
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(answers, findsOneWidget);
    final line = tester.widget<Text>(find.byKey(const Key('строка'))).data;
    final (task, want) = switch (line) {
      _ when line == L.t('qcAskColour') => (
        CountTask.colour,
        colorOf(tester, find.byKey(const Key('qc-asked'))) == ballAmber ? seen.single.$2 : seen.single.$1,
      ),
      _ when line == L.t('qcAskMore') => (CountTask.more, seen.single.$2 > seen.single.$1 ? 1 : 0),
      _ when line == L.t('qcAskSum') => (CountTask.sum, seen[0].$1 + seen[1].$1),
      _ => (CountTask.count, seen.single.$1),
    };
    expect(find.byKey(Key('ответ$want')), findsOneWidget, reason: '$task: верный ответ среди кнопок');
    final wrong = find.descendant(of: answers, matching: find.byWidgetPredicate(
      (w) => w is FilledButton && w.key != Key('ответ$want')));
    await tester.tap(correct ? find.byKey(Key('ответ$want')) : wrong.first);
    await tester.pump();
    expect(find.byKey(Key(correct ? 'answer-mark-good' : 'answer-mark-bad')), findsOneWidget);
    await tester.pump(AnswerFeedback.hold);
    await tester.pump();
    if (!correct) {
      if (task != CountTask.sum) {
        expect([for (var k = 0; k < places.length; k += 1) tester.getCenter(find.byKey(Key('qc-review-$k')))],
            places, reason: 'в разборе шары на тех же местах');
      }
      for (var i = 0; i < 400 && find.byKey(const Key('qc-review-0')).evaluate().isNotEmpty; i += 1) {
        await tester.pump(const Duration(milliseconds: 20));
      }
    }
    return task;
  }

  Future<void> openFree(WidgetTester tester, int level, {int seed = 5}) async {
    await open(tester, level: 7, seed: seed, screen: const Size(390, 844));
    await state.set('${SharedState.prefix}quick_count_free_level___shared__', '$level');
    await tester.pumpWidget(MaterialApp(
      home: QuickCountScreen(key: ValueKey('вразброс${opens += 1}'), state: state, rnd: math.Random(seed)),
    ));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text(L.t('layoutScatter')));
    await tester.pump();
  }

  testWidgets('🔴 у режимов свои уровни, выбор запоминается', (tester) async {
    await openFree(tester, 1);
    expect(LevelLadder.current!.gameId, 'quick_count_free');
    expect(LevelLadder.current!.level, 1);
    await tester.tap(find.byKey(const Key('начать')));
    await tester.pump();
    for (var i = 0; i < trialsPerRound; i += 1) {
      await playFree(tester);
    }
    expect(state.get('${SharedState.prefix}quick_count_free_level___shared__'), '2');
    expect(state.get('${SharedState.prefix}quick_count_level___shared__'), '7', reason: '«Сетка» не тронута');
    await tester.pumpWidget(MaterialApp(home: QuickCountScreen(key: const Key('снова'), state: state)));
    await tester.pump();
    await tester.pump();
    expect(LevelLadder.current!.gameId, 'quick_count_free', reason: 'режим запомнен');
  });

  testWidgets('🔴 «Вразброс» на 25-м: все четыре вопроса играются по увиденному', (tester) async {
    final met = <CountTask>{};
    for (var seed = 1; seed < 5 && met.length < 4; seed += 1) {
      await openFree(tester, 25, seed: seed);
      await tester.tap(find.byKey(const Key('начать')));
      await tester.pump();
      for (var i = 0; i < trialsPerRound; i += 1) {
        met.add(await playFree(tester));
      }
      expect(state.get('${SharedState.prefix}quick_count_free_level___shared__'), '26');
    }
    expect(met, CountTask.values.toSet());
  });

  testWidgets('🔴 «Вразброс»: разбор на месте вспышки, третья ошибка кончает уровень', (tester) async {
    for (final seed in [1, 2, 3, 4]) {
      await openFree(tester, 25, seed: seed);
      await tester.tap(find.byKey(const Key('начать')));
      await tester.pump();
      final at = tester.getRect(find.byKey(const Key('поле')));
      for (var i = 0; i < qcWrongLimit; i += 1) {
        expect(tester.getRect(find.byKey(const Key('поле'))), at, reason: 'поле не прыгает');
        await playFree(tester, correct: false);
      }
      expect(find.text(L.t('retry')), findsOneWidget);
    }
  });
}
