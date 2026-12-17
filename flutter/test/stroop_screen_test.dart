import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/stroop/model.dart';
import 'package:psygames_flutter/games/stroop/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/boss_probe.dart';
import 'support/slow_write_state.dart';

/// ПАРТИЯ В СТРУПА ИГРАЕТСЯ НАЖАТИЯМИ, а не вызовом правил.
///
/// Проба нажимает настоящие кнопки ответа и читает то, что видно на экране:
/// стимул, подпись правила пробы, счётчики каркаса. Правила через модель здесь
/// НЕ зовутся — иначе экран мог бы быть подключён к ним как угодно и проба
/// осталась бы зелёной.
///
/// 🔴 ВРЕМЯ РЕАКЦИИ — ГЛАВНОЕ ПРИ ПЕРЕЕЗДЕ. Часы подставные: между показом стимула
/// и нажатием проходит ровно заданное число миллисекунд, и проба требует, чтобы
/// именно оно попало в копилку времени. Отсчёт не от планирования таймера и не от
/// первого кадра — от показа стимула.
void main() {
  late SharedState state;

  setUp(() async {
    GamePreset.clear();
    SharedPreferences.setMockInitialValues({});
    state = await SharedState.open();
    // Тексты экрана — из общего словаря, поэтому проба сверяет их через L.t():
    // так она заодно требует, чтобы assets/l10n/ru.json собрался и читался.
    await L.load('ru');
  });
  tearDown(GamePreset.clear);

  /// Кнопка ответа того цвета, который сейчас верен по правилу ПРОБЫ.
  Finder rightAnswer(WidgetTester tester) {
    final rule = tester.widget<Text>(find.byKey(const Key('stroop-rule'))).data;
    final stimulus = tester.widget<Text>(
      find.byKey(const Key('stroop-stimulus')),
    );
    final word = stroopColorsDefault.firstWhere(
      (c) => stroopWord(c) == stimulus.data,
    );
    final ink = stroopColorsDefault.firstWhere(
      (c) => _hexOf(c) == (stimulus.style!.color!.toARGB32() & 0xFFFFFF),
    );
    final need = rule == L.t('stroopByInk') ? ink : word;
    return find.byKey(Key('stroop-answer-${need.name}'));
  }

  Finder wrongAnswer(WidgetTester tester) {
    final right = rightAnswer(tester);
    final key = tester.widget(right).key.toString();
    return find.byKey(
      Key(
        'stroop-answer-${stroopColorsDefault.firstWhere((c) => !key.contains(c.name)).name}',
      ),
    );
  }

  testWidgets(
    '🔴 партия проходится нажатиями, и в копилку времени идёт ровно то, что прошло',
    (tester) async {
      var clock = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: StroopScreen(state: state, clock: () => clock),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(L.t('start')));
      await tester.pump();
      expect(
        find.byKey(const Key('stroop-stimulus')),
        findsOneWidget,
        reason: 'после «Начать» должен быть стимул',
      );

      // Уровень 1: 20 проб, окно 3500 мс. Отвечаем верно через 500 мс после показа.
      for (var i = 0; i < 20; i++) {
        expect(
          find.byKey(const Key('stroop-stimulus')),
          findsOneWidget,
          reason: 'проба ${i + 1}: нет стимула',
        );
        clock += 500;
        await tester.tap(rightAnswer(tester));
        await tester.pump();
        expect(
          find.byKey(const Key('stroop-hit')),
          findsOneWidget,
          reason: 'проба ${i + 1}: верный ответ не засчитан',
        );
        await tester.pump(const Duration(milliseconds: stroopFeedbackMs + 30));
      }
      await tester.pumpAndSettle();

      expect(
        find.textContaining(L.t('levelDone').split('{').first.trim()),
        findsOneWidget,
        reason: '20 верных из 20 — это проход',
      );
      expect(
        find.textContaining('${L.t('hud_correct')}: 20/20'),
        findsOneWidget,
      );
      // Все верные пробы шли ровно 500 мс, поэтому разность средних — ноль,
      // а не «нет обеих половин»: на L1 смен правила нет, обе половины набираются.
      // 🔴 Именно это число ловит сдвиг отсчёта: разность половин сдвиг сокращает, среднее — нет.
      expect(
        find.textContaining('${L.t('meanReaction')}: 500 ${L.t('msShort')}'),
        findsOneWidget,
        reason: 'отсчёт обязан идти от показа стимула: между показом и нажатием прошло ровно 500 мс',
      );
      expect(
        find.textContaining('${L.t('hud_interference')}: 0 ${L.t('msShort')}'),
        findsOneWidget,
        reason: 'все пробы шли поровну, значит разность половин — ноль',
      );
      final shell = tester.widget<GameShell>(find.byType(GameShell));
      expect(
        shell.hud.first.value,
        '1',
        reason: 'HUD must show the completed level, not the newly unlocked one',
      );
      expect(state.get('${SharedState.prefix}stroop_level___shared__'), '2');
      expect(
        find.byKey(const Key('stroop-stimulus')),
        findsNothing,
        reason: 'no automatic next round',
      );
      expect(
        find.text(L.t('nextLevelBtn').replaceAll('{n}', '2')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('stroop-next-level')));
      await tester.pump();
      expect(find.byKey(const Key('stroop-stimulus')), findsOneWidget);
      expect(
        tester.widget<GameShell>(find.byType(GameShell)).hud.first.value,
        '2',
      );
      expect(
        state.get('${SharedState.prefix}stroop_level___shared__'),
        '2',
        reason: 'starting a level is not another win',
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final params in [
    {'wu': '1'},
    {'ladderGame': 'sudoku', 'ladderLevel': '77'},
  ]) {
    testWidgets('preset/transit does not offer personal next level: $params', (
      tester,
    ) async {
      GamePreset.set(params);
      await tester.pumpWidget(MaterialApp(home: StroopScreen(state: state)));
      await tester.pump();
      await tester.pump();
      if (!GamePreset.autostart) {
        await tester.pumpAndSettle();
        await tester.tap(find.text(L.t('start')));
        await tester.pump();
      }
      for (var i = 0; i < 20; i++) {
        await tester.tap(rightAnswer(tester));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: stroopFeedbackMs + 30));
      }
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('stroop-next-level')), findsNothing);
      expect(state.get('${SharedState.prefix}stroop_level___shared__'), isNot('2'));
      expect(
        tester.widget<GameShell>(find.byType(GameShell)).hud.first.value,
        '1',
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('🔴 просрочка окна — ошибка, и уровень не засчитан', (
    tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: StroopScreen(state: state)));
    await tester.pumpAndSettle();
    await tester.tap(find.text(L.t('start')));
    await tester.pump();

    // Молчим всю партию: окно ответа на L1 — 3500 мс, отклик 220 мс.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 3600));
      await tester.pump(const Duration(milliseconds: stroopFeedbackMs + 30));
    }
    await tester.pumpAndSettle();
    expect(find.text(L.t('sameLevelRetry')), findsOneWidget);
    expect(
      find.textContaining(
        '${L.t('hud_correct')}: 0/20 · ${L.t('hud_errors')}: 20',
      ),
      findsOneWidget,
      reason:
          'каждая просрочка обязана считаться ошибкой, а не пропускаться молча',
    );
    expect(find.textContaining('${L.t('meanReaction')}: —'), findsOneWidget);
    expect(
      find.textContaining('${L.t('hud_interference')}: —'),
      findsOneWidget,
      reason:
          'без верных проб интерференции нет — ноль означал бы «эффекта нет»',
    );
  });

  testWidgets('🔴 неверный ответ считается ошибкой, а не пропускается молча', (
    tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: StroopScreen(state: state)));
    await tester.pumpAndSettle();
    await tester.tap(find.text(L.t('start')));
    await tester.pump();

    await tester.tap(wrongAnswer(tester));
    await tester.pump();
    expect(find.byKey(const Key('stroop-wrong')), findsOneWidget);
    expect(find.byKey(const Key('answer-mark-bad')), findsOneWidget);
    expect(find.byKey(const Key('answer-mark-good')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: stroopFeedbackMs + 30));
    // Счётчик ошибок каркаса показывает 1.
    expect(find.text('1'), findsWidgets);
  });

  testWidgets(
    '🔴 настройка уровня называет смену правила: до L4 строки нет, с L5 — доля из модели',
    (tester) async {
      // Модель с L5 подмешивает пробы с другим правилом (до 40 % на L15), а настройка молчала:
      // человек узнавал о смене правила только ошибкой посреди партии.
      expect(
        StroopLevel.of(4).switchRate,
        0,
        reason: 'до L4 смены правила нет',
      );
      expect(
        StroopLevel.of(5).switchRate,
        greaterThan(0),
        reason: 'с L5 смена правила есть',
      );
      for (final level in [1, 4, 5, 10, 15]) {
        SharedPreferences.setMockInitialValues({
          '${SharedState.prefix}stroop_level___shared__': '$level',
        });
        state = await SharedState.open();
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('L$level'),
            home: StroopScreen(state: state),
          ),
        );
        await tester.pumpAndSettle();
        final rate = StroopLevel.of(level).switchRate;
        final line = find.byKey(const Key('stroop-switch-line'));
        if (rate == 0) {
          expect(
            line,
            findsNothing,
            reason: 'L$level: смены правила нет, а строка есть',
          );
        } else {
          expect(
            tester.widget<Text>(line).data,
            L.t('stroopLvlSwitch').replaceAll('{s}', '${(rate * 100).round()}'),
            reason: 'L$level: доля в строке не та, что у модели',
          );
        }
      }
    },
  );

  testWidgets(
    '🔴 слово-стимул и подписи кнопок — на языке интерфейса, все двенадцать языков',
    (tester) async {
      // Веб показывает слово по языку, перенос брал `.ru` везде: в английской локали стимул был
      // «КРАСНЫЙ», а слово, которого человек не читает, не мешает назвать цвет — Струп не мерил бы
      // ничего. Ожидание — из словаря С ДИСКА (assets/l10n/<язык>.json), а не из той же функции,
      // что у экрана: иначе подмена ключа прошла бы незамеченной.
      final cyrillic = RegExp('[А-Яа-яЁё]');
      for (final lang in [
        'ru',
        'en',
        'de',
        'es',
        'pt',
        'fr',
        'it',
        'zh',
        'ja',
        'ko',
        'hi',
        'ar',
      ]) {
        await L.load(lang);
        final dict = jsonDecode(
          File('assets/l10n/$lang.json').readAsStringSync(),
        ) as Map<String, dynamic>;
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(lang),
            home: StroopScreen(state: state),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(L.t('start')));
        await tester.pump();
        final words = <String>{};
        for (final name in ['red', 'blue', 'green', 'yellow']) {
          final want = (dict['color_$name'] as String).toUpperCase();
          final label = tester
              .widget<Text>(
                find.descendant(
                  of: find.byKey(Key('stroop-answer-$name')),
                  matching: find.byType(Text),
                ),
              )
              .data;
          expect(
            label,
            want,
            reason: '$lang: кнопка «$name» подписана «$label»',
          );
          words.add(want);
        }
        final word = tester
            .widget<Text>(find.byKey(const Key('stroop-stimulus')))
            .data!;
        expect(
          words,
          contains(word),
          reason: '$lang: стимул «$word» не из слов языка',
        );
        if (lang != 'ru') {
          expect(
            cyrillic.hasMatch(word),
            isFalse,
            reason: '$lang: в стимуле кириллица',
          );
        }
      }
    },
  );

  testWidgets(
    '🔴 сданную партию не сдать второй раз: нажатие, пока пишется победа, уровень не двигает',
    (tester) async {
      // Запись лестницы растянута до 300 мс, как канал к платформе на телефоне
      // (support/slow_write_state.dart): партия сдана, а фаза ещё «игра» и последняя проба на экране.
      SharedPreferences.setMockInitialValues({});
      state = await SlowWriteState.open();
      var clock = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: StroopScreen(state: state, clock: () => clock),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(L.t('start')));
      await tester.pump();
      final stim = find.byKey(const Key('stroop-stimulus'));
      late Finder last;
      for (var i = 0; i < StroopLevel.of(1).trials; i++) {
        for (var k = 0; k < 40 && stim.evaluate().isEmpty; k++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        last = rightAnswer(tester);
        clock += 500;
        await tester.tap(last);
        await tester.pump();
        // Общий отклик держится 600 мс, затем следующая проба или сдача партии.
        await tester.pump(const Duration(milliseconds: stroopFeedbackMs + 30));
      }
      final done = find.textContaining(L.t('levelDone').split('}').last);
      // Партия сдана 30 мс назад, победа ещё пишется: щель открыта.
      expect(
        stim,
        findsOneWidget,
        reason: 'щель не воспроизведена: последней пробы на экране нет',
      );
      expect(
        done,
        findsNothing,
        reason: 'итог уже на экране — щели нет, проба ничего не проверяет',
      );
      await tester.tap(last);
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(done, findsOneWidget);
      expect(
        state.get('${SharedState.prefix}stroop_level___shared__'),
        '2',
        reason: 'партия сдана дважды — уровень прыгнул через ступень',
      );
    },
  );

  testWidgets(
    '🔴 веха: победа на 3-м уровне открывает бой «жми / не жми», на 2-м — нет',
    (tester) async {
      // В вебе Струп зовёт BossRound каждые три уровня; при переносе бой пропал молча.
      // Признак взятого уровня — хвост строки «Уровень {n} пройден!»: номер у двух партий разный.
      final won = find.textContaining(L.t('levelDone').split('}').last);
      var opens = 0;
      var clock = 0;
      await expectBossAfterWin(
        tester,
        won: won,
        hudKey: 'bossHudGonogo',
        play: (level) async {
          SharedPreferences.setMockInitialValues({
            '${SharedState.prefix}stroop_level___shared__': '$level',
          });
          state = await SharedState.open();
          // Свежее приложение на каждую партию: всплывшее после прошлой (карточка правила
          // нового уровня) иначе осталось бы поверх «Начать» следующей.
          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey('app${opens += 1}'),
              home: StroopScreen(state: state, clock: () => clock),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text(L.t('start')));
          await tester.pump();
          for (
            var i = 0;
            i < 60 &&
                won.evaluate().isEmpty &&
                find.byKey(const Key('boss-round')).evaluate().isEmpty;
            i++
          ) {
            if (find.byKey(const Key('stroop-stimulus')).evaluate().isEmpty) {
              await tester.pump(const Duration(milliseconds: 100));
              continue;
            }
            clock += 500;
            await tester.tap(rightAnswer(tester));
            await tester.pump();
            await tester.pump(
              const Duration(milliseconds: stroopFeedbackMs + 30),
            );
          }
        },
      );
    },
  );
}

/// Цвет чернил стимула — числом, чтобы сравнить с палитрой.
int _hexOf(StroopColor c) => int.parse(c.hex.substring(1), radix: 16);
