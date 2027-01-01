import 'package:flutter/material.dart';

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/ring.dart';
import 'package:psygames_flutter/games/anagrams/ring_board.dart';
import 'package:psygames_flutter/games/anagrams/ring_screen.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/lesson.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Пробы экрана «Слово-квадрат» — партия играется НАЖАТИЯМИ по банку букв.
Future<void> _boot(WidgetTester tester, SharedState state) async {
  await tester.runAsync(() async {
    await tester.pumpWidget(
      MaterialApp(
        home: RingScreen(state: state, locale: 'ru'),
      ),
    );
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (find.byType(SetupScroll).evaluate().isNotEmpty ||
          find.byType(RingBoard).evaluate().isNotEmpty) {
        break;
      }
    }
  });
  await tester.pump();
  if (find.byType(SetupScroll).evaluate().isNotEmpty) {
    await tester.tap(find.text(L.t('start')));
    await tester.pumpAndSettle();
  }
}

RingBoard _board(WidgetTester t) => t.widget<RingBoard>(find.byType(RingBoard));

Future<void> _spell(WidgetTester tester, String word) async {
  final letters = _board(tester).letters;
  final used = <int>{};
  for (final ch in word.toUpperCase().split('')) {
    var idx = -1;
    for (var k = 0; k < letters.length; k++) {
      if (!used.contains(k) && letters[k].toUpperCase() == ch) {
        idx = k;
        break;
      }
    }
    expect(idx, isNot(-1), reason: 'буквы «$ch» нет в банке: $letters');
    used.add(idx);
    await tester.tap(find.byKey(ValueKey('letter-$idx')));
    await tester.pump();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedState state;
  setUp(() async {
    GamePreset.clear();
    SharedPreferences.setMockInitialValues({});
    state = await SharedState.open();
    if (languageLearningPilot) {
      await LearningStore(state, now: DateTime.now).setStart('ru', 0);
    }
    // Подписи — из ТОГО ЖЕ словаря, что и в сборке: проба заодно проверяет, что
    // `assets/l10n/ru.json` собран и читается, а не сверяется с переписанной строкой.
    await L.load('ru');
  });
  tearDown(GamePreset.clear);

  for (final hintsLast in [true, false]) {
    for (final preset in [false, true]) {
      testWidgets(
        'Квадрат: ${hintsLast ? 'последняя подсказка' : 'последний ответ'} завершает ${preset ? 'preset' : 'обычную'} партию',
        (tester) async {
          if (preset) GamePreset.set({'wu': '1'});
          final reports = <Map<String, dynamic>>[];
          SessionReport.sink = (body) async =>
              reports.add(jsonDecode(body) as Map<String, dynamic>);
          addTearDown(() => SessionReport.sink = null);
          await _boot(tester, state);
          final ring = _board(tester).ring;
          Future<void> hints() async {
            for (var i = 0; i < 2; i++) {
              await tester.tap(find.byTooltip(L.t('btn_hint')));
              await tester.pumpAndSettle();
            }
          }

          Future<void> answers(List<String> words) async {
            for (final word in words) {
              await _spell(tester, word);
              await tester.tap(find.byKey(const ValueKey('ring-check')));
              await tester.pumpAndSettle();
            }
          }

          if (hintsLast) {
            await answers([ring.top, ring.right]);
            await hints();
          } else {
            await hints();
            await answers([ring.bottom, ring.left]);
          }
          expect(
            reports.length,
            1,
            reason: 'закрытая доска не должна оставаться тупиком на 4/4',
          );
          // Две стороны взяты самим человеком, две открыты подсказкой.
          expect(reports.single['score'], 200);
          expect(reports.single['time_seconds'], greaterThan(0));
          expect(reports.single['errors'], 0);
          expect(reports.single['details'], containsPair('hint_uses', 2));
          // Шаг зарядки сверяет режим дословно — свою подпись экран туда не ставит.
          expect(reports.single['mode'], preset ? isNot('lvl1') : 'lvl1');
          final title = find.byKey(const Key('level-result-title'));
          if (preset) {
            expect(
              title,
              findsNothing,
              reason: 'шаг зарядки не выдаёт личную победу',
            );
          } else {
            expect(title, findsOneWidget);
            expect(
              tester.widget<Text>(title).data,
              hintsLast ? L.t('done') : L.f('levelDone', {'n': '1'}),
            );
            await tester.tap(find.byKey(const Key('level-result-next')));
            await tester.pumpAndSettle();
          }
          expect(
            _board(tester).solved,
            isEmpty,
            reason: 'настоящая новая партия, не только новое название кнопки',
          );
          expect(
            state.get(SharedState.levelKey('anagrams_square', 'nzt48')),
            preset || hintsLast ? isNull : '2',
          );
          expect(
            state.get('psygames_anagrams_square_stars___shared__'),
            preset || hintsLast ? isNull : isNotNull,
          );
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  }

  testWidgets('🔴 рамка 5×5 нарисована, внутренность в игре не участвует', (
    tester,
  ) async {
    await _boot(tester, state);
    expect(find.byType(GameShell), findsOneWidget);
    // Клетки рамки есть, центральная — нет.
    expect(find.byKey(const ValueKey('ring-cell-0-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('ring-cell-4-4')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('ring-cell-2-2')),
      findsNothing,
      reason: 'середина квадрата не играет',
    );
    expect(_board(tester).solved, isEmpty);
  });

  testWidgets('frame cells grow into the available field and stay centered', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _boot(tester, state);
    final first = find.byKey(const ValueKey('ring-cell-0-0'));
    final last = find.byKey(const ValueKey('ring-cell-4-4'));
    expect(tester.getSize(first).width, greaterThan(52));
    final board = tester.getRect(find.byType(RingBoard));
    expect(
      (tester.getCenter(first).dx + tester.getCenter(last).dx) / 2,
      closeTo(board.center.dx, 0.1),
    );
    expect(
      tester.getRect(find.byKey(const Key('letter-ring'))).bottom,
      closeTo(board.bottom, 0.1),
    );
    final scheme = Theme.of(tester.element(first)).colorScheme;
    final container = find.descendant(
      of: first,
      matching: find.byType(Container),
    );
    final decoration =
        tester.widget<Container>(container).decoration! as BoxDecoration;
    final border = decoration.border! as Border;
    expect(decoration.color, scheme.surfaceContainerHighest);
    expect(border.top.color, scheme.outline);
    expect(border.top.width, 1.5);
    expect(decoration.borderRadius, BorderRadius.circular(10));
  });

  testWidgets('🔴 банк собирает все четыре слова кольца', (tester) async {
    await _boot(tester, state);
    final b = _board(tester);
    for (final w in b.ring.words) {
      expect(
        madeOfBank(w, b.ring.bank),
        isTrue,
        reason: 'банк не собирает «$w»',
      );
    }
  });

  testWidgets('🔴 слово стороны, набранное пальцем, закрывает СВОЮ сторону', (
    tester,
  ) async {
    await _boot(tester, state);
    final word = _board(tester).ring.top;
    await _spell(tester, word);
    await tester.tap(find.byKey(const ValueKey('ring-check')));
    await tester.pump();

    final b = _board(tester);
    expect(b.solved, contains('top'));
    expect(b.solved.length, 1, reason: 'одно слово — одна сторона');
    expect(b.picked, isEmpty);
    final hud = tester.widget<GameShell>(find.byType(GameShell)).hud;
    expect(hud.firstWhere((h) => h.label == L.t('label_found')).value, '1/4');
  });

  testWidgets('🔴 чужое слово не засчитывается, и человек это видит', (
    tester,
  ) async {
    await _boot(tester, state);
    await tester.tap(find.byKey(const ValueKey('letter-0')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('ring-check')));
    await tester.pump();
    expect(_board(tester).solved, isEmpty);
    expect(_board(tester).wrong, isTrue);
  });

  testWidgets('🔴 повтор уже закрытой стороны не засчитывается второй раз', (
    tester,
  ) async {
    await _boot(tester, state);
    final word = _board(tester).ring.top;
    for (var i = 0; i < 2; i++) {
      await _spell(tester, word);
      await tester.tap(find.byKey(const ValueKey('ring-check')));
      await tester.pump();
    }
    expect(
      _board(tester).solved.length,
      1,
      reason: 'та же сторона не закрывается дважды',
    );
  });

  testWidgets('🔴 подсказка открывает сторону целиком и запас КОНЕЧЕН', (
    tester,
  ) async {
    await _boot(tester, state);
    for (var i = 1; i <= 2; i++) {
      await tester.tap(find.byTooltip(L.t('btn_hint')));
      await tester.pump();
      expect(
        _board(tester).solved.length,
        i,
        reason: 'подсказка $i открывает сторону',
      );
    }
    await tester.tap(find.byTooltip(L.t('btn_hint')), warnIfMissed: false);
    await tester.pump();
    expect(
      _board(tester).solved.length,
      2,
      reason: 'третья подсказка не выдаётся',
    );
  });

  testWidgets('🔴 «Перемешать» меняет порядок, но не буквы и не закрытое', (
    tester,
  ) async {
    await _boot(tester, state);
    await tester.tap(find.byTooltip(L.t('btn_hint')));
    await tester.pump();
    final before = _board(tester);
    final lettersBefore = before.letters.toList()..sort();
    final solvedBefore = before.solved.length;

    await tester.tap(find.byTooltip(L.t('shuffleBtn')));
    await tester.pump();
    final after = _board(tester);
    expect(
      after.letters.toList()..sort(),
      lettersBefore,
      reason: 'буквы те же',
    );
    expect(
      after.solved.length,
      solvedBefore,
      reason: 'перемешивание не отнимает закрытое',
    );
    expect(after.picked, isEmpty);
  });

  /* ═══════════ РАЗБОР ПО ШАГАМ ═══════════
   *
   * Перепись разбора пропускает адреса с `?`, а квадрат живёт на
   * `/games/anagrams?mode=square`. Кнопку и поведение разбора сторожат только эти пробы.
   */
  testWidgets(
    '🔴 разбор ставит все четыре стороны — и только слова этого кольца',
    (tester) async {
      await _boot(tester, state);
      final ring = _board(tester).ring;
      expect(
        find.byKey(const Key('game-lesson')),
        findsOneWidget,
        reason: 'на первом уровне разбор есть',
      );
      await tester.tap(find.byKey(const Key('game-lesson')));
      await tester.pumpAndSettle();
      for (var i = 0; i < 10; i++) {
        final next = find.byTooltip(L.t('puzzleNextStep'));
        if (next.evaluate().isEmpty) break;
        await tester.tap(next);
        await tester.pump(const Duration(milliseconds: 20));
      }
      final board = tester.widgetList<RingBoard>(find.byType(RingBoard)).last;
      expect(board.solved, Ring.sides.toSet());
      for (final (column, tile) in ring.tiles('top').indexed) {
        expect(
          find.descendant(
            of: find.byKey(ValueKey('ring-cell-0-$column')),
            matching: find.text(tile.toUpperCase()),
          ),
          findsOneWidget,
        );
      }
    },
  );

  testWidgets('🔴 партия с разбором перестаёт быть зачётной', (tester) async {
    LessonUsed.reset();
    await _boot(tester, state);
    await tester.tap(find.byKey(const Key('game-lesson')));
    await tester.pumpAndSettle();
    expect(
      LessonUsed.inRound,
      isTrue,
      reason: 'иначе лестница пошла бы вверх по показанному решению',
    );
    LessonUsed.reset();
  });

  testWidgets('🔴 с четвёртого уровня разбора нет', (tester) async {
    // Ключ лестницы — тот, что пишет сам экран (`gameId: 'anagrams_square'`).
    await state.set(SharedState.levelKey('anagrams_square', 'nzt48'), '4');
    await _boot(tester, state);
    expect(find.byType(RingBoard), findsOneWidget, reason: 'партия на месте');
    expect(
      find.byKey(const Key('game-lesson')),
      findsNothing,
      reason: 'как у остальных режимов: разбор до третьего уровня включительно',
    );
  });
}
