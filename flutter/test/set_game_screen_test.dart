import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/game_time_strip.dart';
import 'package:psygames_flutter/games/set_game/model.dart';
import 'package:psygames_flutter/games/set_game/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/boss_probe.dart';

/// СТОЛ РАЗБИРАЕТСЯ НАЖАТИЯМИ. Карты проба знает из той же раздачи по зерну,
/// а сет ищет САМА перебором — как человек, а не подглядывая в ответ.
void main() {
  late SharedState state;
  var opens = 0;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await L.load('ru');
  });

  Future<void> startGame(WidgetTester tester) async {
    final rule = find.byKey(const Key('level-rule-ok')).hitTestable();
    if (rule.evaluate().isNotEmpty) {
      await tester.tap(rule);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump();
  }

  Future<void> open(WidgetTester tester, {int level = 1, Size? screen, String seed = 'проба', bool start = true}) async {
    if (screen != null) {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = screen;
      addTearDown(tester.view.reset);
    }
    SharedPreferences.setMockInitialValues({
      if (level != 1) '${SharedState.prefix}set_game_level___shared__': '$level',
    });
    state = await SharedState.open();
    await tester.pumpWidget(MaterialApp(
      home: SetGameScreen(key: ValueKey('открытие${opens += 1}'), state: state, rnd: createRng(seed)),
    ));
    await tester.pumpAndSettle();
    if (start) await startGame(tester);
  }

  testWidgets('🔴 серия проходится нажатиями: сет найден перебором, уровень взят', (tester) async {
    // Та же раздача, что у экрана: одно зерно, один генератор.
    final rnd = createRng('серия');
    await open(tester, seed: 'серия');
    final p = levelParams(1);
    expect(find.text(L.t('setGame')), findsOneWidget);

    for (var i = 1; i <= p.trials; i += 1) {
      expect(find.text('$i/${p.trials}'), findsOneWidget, reason: 'расклад $i');
      final board = buildBoard(rnd);
      expect(find.byKey(Key('карта${board.length - 1}')), findsOneWidget,
          reason: 'на столе ${board.length} карт');
      final found = findAnySet(board)!;
      for (final idx in found) {
        await tester.tap(find.byKey(Key('карта$idx')));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 800));
    }
    expect(find.textContaining(L.t('nextLabel')), findsWidgets, reason: 'без ошибок — уровень взят');
    expect(await SharedLevelStore(state).readStars('set_game'), {1: 3});
  });

  testWidgets('🔴 не-сет засчитывается ошибкой, и две ошибки уровень не берут', (tester) async {
    final rnd = createRng('ошибки');
    await open(tester, seed: 'ошибки');
    final p = levelParams(1);

    for (var i = 1; i <= p.trials; i += 1) {
      final board = buildBoard(rnd);
      if (i <= 2) {
        // Ищем заведомо НЕ сет: первая тройка, которую перебор отверг.
        final bad = <int>[];
        outer:
        for (var a = 0; a < board.length; a += 1) {
          for (var b = a + 1; b < board.length; b += 1) {
            for (var c = b + 1; c < board.length; c += 1) {
              if (!isSet(board[a], board[b], board[c])) {
                bad.addAll([a, b, c]);
                break outer;
              }
            }
          }
        }
        for (final idx in bad) {
          await tester.tap(find.byKey(Key('карта$idx')));
          await tester.pump();
        }
      } else {
        for (final idx in findAnySet(board)!) {
          await tester.tap(find.byKey(Key('карта$idx')));
          await tester.pump();
        }
      }
      await tester.pump(const Duration(milliseconds: 800));
    }
    expect(find.textContaining(L.t('retry')), findsWidgets, reason: 'две ошибки при пороге одна — не взят');
  });

  testWidgets('показ сета не завершает раунд; повтор начинает новую серию этого уровня',
      (tester) async {
    await open(tester, level: 11, screen: const Size(390, 844));
    final store = SharedLevelStore(state);
    final show = L.t('puzzleShowSolution');
    final retry = find.byKey(const Key('puzzle-solution-retry'));
    await tester.tap(find.bySemanticsLabel(show).hitTestable().first);
    await tester.pump(const Duration(seconds: 15));
    expect(retry, findsOneWidget);
    expect(find.byType(LevelResult), findsNothing);
    expect(state.get('psygames_set_game_level___shared__'), '11');
    expect(await store.readStars('set_game'), isEmpty);
    await tester.tap(retry);
    await tester.pump();
    expect(retry, findsNothing);
    expect(find.text('1/${levelParams(11).trials}'), findsOneWidget);
    expect(state.get('psygames_set_game_level___shared__'), '11');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('🔴 лимит времени приходит с одиннадцатого уровня, а не раньше', (tester) async {
    expect(levelParams(10).timeLimit, 0);
    final strip = find.byKey(const Key('game-time-strip'));
    await open(tester, level: 11, seed: 'время', start: false);
    expect(levelParams(11).timeLimit, 26);
    expect(strip, findsNothing);
    await tester.pump(const Duration(minutes: 1));
    expect(find.byKey(const Key('карта0')), findsNothing);
    expect(find.byType(LevelResult), findsNothing);
    await startGame(tester);
    expect(find.text('26'), findsOneWidget, reason: 'остаток лимита показан');
    expect(tester.widget<GameTimeStrip>(strip).progress.totalMs, 26000);
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.widget<GameTimeStrip>(strip).progress.elapsedMs, 500);
    await tester.pump(const Duration(seconds: 27));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('1/1'), findsOneWidget, reason: 'просрочка засчитана ошибкой');
  });

  testWidgets('🔴 РАСКЛАДКА: двенадцать карт влезают в поле — 360×640 и 390×844', (tester) async {
    for (final screen in [const Size(360, 640), const Size(390, 844)]) {
      await open(tester, screen: screen, seed: 'раскладка');
      final table = tester.getRect(find.byKey(const Key('стол')));
      final tops = <double>{};
      for (var i = 0; i < setBoardSize; i += 1) {
        final r = tester.getRect(find.byKey(Key('карта$i')));
        expect(r.width >= setMinCard, isTrue, reason: '$screen карта $i уже пальца: ${r.width}');
        expect(r.left >= 0 && r.right <= screen.width, isTrue, reason: '$screen карта $i за экраном: $r');
        expect(r.top >= table.top - 0.5 && r.bottom <= table.bottom + 0.5, isTrue,
            reason: '$screen карта $i вне стола: $r против $table');
        tops.add(r.top);
      }
      // Три колонки: двенадцать карт ложатся ровно в четыре ряда.
      expect(tops.length, 4, reason: '$screen рядов ${tops.length}, а должно быть четыре');
    }
  });

  testWidgets('🔴 веха: победа на 3-м уровне открывает бой «какой цифры не хватает», на 2-м — нет', (tester) async {
    // В вебе этот экран зовёт BossRound каждые три уровня; при переносе бой пропал молча.
    await expectBossAfterWin(tester, won: find.textContaining(L.t('nextLabel')), hudKey: 'bossHudLightning', play: (level) async {
      final rnd = createRng('босс$level');
      await open(tester, level: level, seed: 'босс$level');
      final p = levelParams(level);
      for (var i = 1; i <= p.trials; i += 1) {
        for (final idx in findAnySet(buildBoard(rnd))!) {
          await tester.tap(find.byKey(Key('карта$idx')));
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 800));
      }
    });
  });

  testWidgets('победа на 16-м открывает 17-й; правило показывается после экрана победы, до старта', (tester) async {
    await tester.runAsync(LevelRules.load);
    final rnd = createRng('шестнадцатый');
    await open(tester, level: 16, seed: 'шестнадцатый');
    final p = levelParams(16);
    for (var i = 1; i <= p.trials; i += 1) {
      final board = buildBoard(rnd);
      for (final idx in findAnySet(board)!) {
        await tester.tap(find.byKey(Key('карта$idx')));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 800));
    }
    await tester.pump();
    await tester.pump();
    expect(state.get('${SharedState.prefix}set_game_level___shared__'), '17', reason: '16-й взят');
    expect(find.text(L.t('lr_set_game_faster_title')), findsNothing);
    final next = find.byKey(const Key('level-result-next'));
    await tester.ensureVisible(next);
    await tester.pumpAndSettle();
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.text(L.t('lr_set_game_faster_title')), findsOneWidget);
    expect(find.byKey(const Key('карта0')), findsNothing);
    await startGame(tester);
    expect(find.byKey(const Key('карта0')), findsOneWidget);
  });
}
