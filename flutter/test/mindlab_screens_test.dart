import 'dart:math';
import 'dart:convert';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/animal_queue/model.dart';
import 'package:psygames_flutter/games/animal_queue/screen.dart';
import 'package:psygames_flutter/games/kids_sort/model.dart';
import 'package:psygames_flutter/games/kids_sort/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/lesson.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ЭКРАНЫ MINDLAB ИГРАЮТСЯ ПАЛЬЦЕМ ДО КОНЦА ПАРТИИ, А НЕ ТОЛЬКО РИСУЮТСЯ.
///
/// Раздачу проба повторяет тем же зерном, что отдаёт экрану: так она знает ответ
/// и проходит партию нажатиями, как человек. Проверяется то, что модельные пробы
/// не видят: нажатие доходит до модели, отказ не ставит зверя, в конце есть кнопка
/// следующей ступени, а ступень после неё действительно крупнее.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => L.load('ru'));
  tearDown(LessonUsed.reset);

  /// Профиль «дети». Карточки правил уровня помечены виденными: проба играет партию, а
  /// не читает объявления. Сама карточка проверяется отдельной пробой ниже.
  Future<SharedState> freshState({Map<String, Object> extra = const {}, bool rulesSeen = true}) async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'kids',
      if (rulesSeen) ...{
        for (final k in ['glued', 'last', 'apart']) 'psygames_rulehint_animal_queue_$k': '1',
        'psygames_rulehint_kids_sort_switches': '1',
      },
      ...extra,
    });
    return SharedState.open();
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  /// Та же раздача, что у экрана: тот же генератор с тем же зерном.
  List<int> queueOrder(int seed, int level) => generateQueue(level, Random(seed)).order;

  testWidgets('«Очередь зверей»: отказ не ставит зверя, верный порядок ведёт на ступень выше',
      (tester) async {
    final state = await freshState();
    await tester.pumpWidget(MaterialApp(home: AnimalQueueScreen(state: state, seed: 7)));
    await settle(tester);

    final order = queueOrder(7, 1);
    expect(order.length, 3, reason: 'первая ступень — три зверя');
    for (var i = 0; i < 3; i += 1) {
      expect(find.byKey(ValueKey('aq-animal-$i')), findsOneWidget);
    }

    // Последний по ответу зверь первым встать не может.
    await tester.tap(find.byKey(ValueKey('aq-animal-${order.last}')));
    await tester.pump();
    expect(find.byKey(ValueKey('aq-animal-${order.last}')), findsOneWidget,
        reason: 'зверь, с которым очередь не достроить, встал в очередь');
    await tester.pump(const Duration(milliseconds: 500));

    for (final a in order) {
      await tester.tap(find.byKey(ValueKey('aq-animal-$a')));
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 650));
    await tester.pump();
    expect(find.text(L.t('levelDone').replaceAll('{n}', '1')), findsOneWidget);
    expect(find.byKey(const ValueKey('aq-next')), findsOneWidget, reason: 'партия собрана, а кнопки дальше нет');
    final stars = find.byKey(const Key('level-result-stars'));
    expect(find.descendant(of: stars, matching: find.byIcon(Icons.star_rounded)),
        findsNWidgets(2), reason: 'одна ошибка — две звезды');
    expect(find.descendant(of: stars, matching: find.byIcon(Icons.star_outline_rounded)), findsOneWidget);
    expect(state.get('psygames_animal_queue_level___shared__'), '2');

    await tester.tap(find.byKey(const ValueKey('aq-next')));
    await settle(tester);
    expect(find.byKey(const ValueKey('aq-animal-3')), findsOneWidget, reason: 'вторая ступень — четыре зверя');
  });

  testWidgets('«Очередь зверей»: подсмотренная очередь не открывает ступень, повтор засчитывается', (tester) async {
    final state = await freshState();
    await tester.pumpWidget(MaterialApp(home: AnimalQueueScreen(state: state, seed: 7)));
    await settle(tester);
    final order = queueOrder(7, 1);
    Future<void> solve() async {
      for (final a in order) {
        await tester.tap(find.byKey(ValueKey('aq-animal-$a')));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 650));
      await tester.pump();
    }

    LessonUsed.mark();
    await solve();
    final result = tester.widget<LevelResult>(find.byType(LevelResult));
    expect(result.report, isNotNull);
    expect(find.byKey(const Key('level-result-stars')), findsNothing);
    expect(state.get('psygames_animal_queue_level___shared__'), isNull);
    await tester.tap(find.text(L.t('retry')));
    await settle(tester);
    await solve();
    expect(find.byKey(const Key('level-result-stars')), findsOneWidget);
    expect(state.get('psygames_animal_queue_level___shared__'), '2');
  });

  testWidgets('«Очередь зверей»: общий результат держится до дорожки с Синапсом', (tester) async {
    final oldEffects = LevelResult.effects;
    final oldAuto = LevelResult.autoAdvance;
    LevelResult.effects = true;
    LevelResult.autoAdvance = true;
    addTearDown(() {
      LevelResult.effects = oldEffects;
      LevelResult.autoAdvance = oldAuto;
    });
    final state = await freshState();
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: AnimalQueueScreen(state: state, seed: 7),
    ));
    await settle(tester);
    for (final animal in queueOrder(7, 1)) {
      await tester.tap(find.byKey(ValueKey('aq-animal-$animal')));
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 650));
    await tester.pump();
    await tester.pump(VictoryTrailTiming.result - const Duration(milliseconds: 50));
    expect(find.byKey(const Key('level-result-stars')), findsOneWidget);
    expect(find.byKey(const Key('level-map-synapse')), findsNothing);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(find.byKey(const Key('level-map-synapse')), findsOneWidget);
    expect(find.byKey(const Key('level-stars-1')), findsOneWidget);
    await tester.pump(VictoryTrailTiming.destination - const Duration(milliseconds: 50));
    expect(find.byKey(const Key('level-map-synapse')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('level-map-synapse')), findsNothing);
    expect(find.byKey(const Key('aq-animal-3')), findsOneWidget);
  });

  testWidgets('«Очередь зверей»: шаг зарядки сдаёт один итог и не двигает личный уровень', (tester) async {
    GamePreset.set({'wu': '1'});
    addTearDown(GamePreset.clear);
    final reports = <String>[];
    SessionReport.sink = (body) async => reports.add(body);
    addTearDown(() => SessionReport.sink = null);
    final state = await freshState();
    await tester.pumpWidget(MaterialApp(home: AnimalQueueScreen(state: state, seed: 7)));
    await settle(tester);
    for (final animal in queueOrder(7, 1)) {
      await tester.tap(find.byKey(ValueKey('aq-animal-$animal')));
      await tester.pump();
    }
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(reports, hasLength(1));
    expect(find.byKey(const Key('aq-next')), findsNothing);
    expect(find.byKey(const Key('level-result-stars')), findsNothing);
    expect(state.get('psygames_animal_queue_level___shared__'), isNull);
  });

  testWidgets('«Очередь зверей»: разбор открывается и называет приём', (tester) async {
    final state = await freshState();
    await tester.pumpWidget(MaterialApp(home: AnimalQueueScreen(state: state, seed: 3)));
    await settle(tester);
    await tester.tap(find.byKey(const Key('game-lesson')));
    await settle(tester);
    expect(find.byKey(const Key('lesson-counter')), findsOneWidget, reason: 'плеер не открылся');
    expect(find.textContaining('Шаг 1 из 3'), findsOneWidget);
    final g = generateQueue(1, Random(3));
    final key = queueLessonKey(AnimalQueue(g.game.animals, g.game.clues), g.order.first);
    expect(find.textContaining(L.t(key)), findsOneWidget, reason: 'шаг без имени приёма — показ ответа');
    expect(LessonUsed.inRound, isTrue);
  });

  List<KidsCard> kidsCards(int seed, int level, int phase) {
    final s = KidsSortSession(Random(seed), nCards: kidsCardsFor(level), phases: kidsPhasesFor(level));
    return s.phases[phase - 1].cards;
  }

  int byColor(KidsCard c) => kidsTargets.indexWhere((t) => t.color == c.color);
  int byShape(KidsCard c) => kidsTargets.indexWhere((t) => t.shape == c.shape);

  for (final level in [5, 8]) {
    for (final lose in [false, true]) {
      testWidgets('Цвета и формы: вся серия L$level ${lose ? 'поражение' : 'победа'} завершается и повторяется',
          (tester) async {
        final reports = <Map<String, dynamic>>[];
        SessionReport.sink = (body) async => reports.add(jsonDecode(body) as Map<String, dynamic>);
        addTearDown(() => SessionReport.sink = null);
        final state = await freshState(extra: {'psygames_kids_sort_level___shared__': '$level'});
        await tester.pumpWidget(MaterialApp(home: KidsSortScreen(state: state, seed: 11)));
        await settle(tester);
        final session = KidsSortSession(Random(11), nCards: kidsCardsFor(level), phases: kidsPhasesFor(level));
        for (final phase in session.phases) {
          for (final card in phase.cards) {
            final answer = phase.rule == KidsRule.color ? byColor(card) : byShape(card);
            await tester.tap(find.byKey(ValueKey('ks-box-${lose ? 1 - answer : answer}')));
            await tester.pump();
          }
        }
        await tester.pump(const Duration(milliseconds: 650));
        await tester.pump();
        expect(find.byKey(const ValueKey('ks-next')), findsOneWidget,
            reason: 'последняя фаза должна закончиться, а не снова стать второй');
        final result = tester.widget<LevelResult>(find.byType(LevelResult));
        expect(result.level, level);
        expect(result.passed, !lose);
        expect(reports, hasLength(1), reason: 'итог записан до «Дальше»');
        expect(find.byKey(const Key('level-result-stars')), lose ? findsNothing : findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('ks-next')));
        await settle(tester);
        expect(reports.length, 1);
        expect(state.get('psygames_kids_sort_level___shared__'), '${lose ? level : level + 1}');
        expect(find.byKey(const ValueKey('ks-next')), findsNothing);
        expect(find.byKey(const ValueKey('ks-box-0')), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }

  for (final transit in [false, true]) {
    testWidgets('Цвета и формы: L5 завершает ${transit ? 'transit' : 'warmup'}, не двигая личную лестницу',
        (tester) async {
      GamePreset.set(transit ? {'ladderGame': 'sudoku', 'lvl': '5'} : {'wu': '1'});
      addTearDown(GamePreset.clear);
      final outcomes = <bool>[];
      final reports = <String>[];
      final saved = Completer<void>();
      LevelLadder.onOutcome = (passed, lesson) => outcomes.add(passed);
      SessionReport.sink = (body) async { reports.add(body); await saved.future; };
      addTearDown(() { LevelLadder.onOutcome = null; SessionReport.sink = null; });
      final savedLevel = transit ? 1 : 5;
      final state = await freshState(extra: {'psygames_kids_sort_level___shared__': '$savedLevel'});
      await tester.pumpWidget(MaterialApp(home: KidsSortScreen(state: state, seed: 11)));
      await settle(tester);
      final session = KidsSortSession(Random(11), nCards: kidsCardsFor(5), phases: kidsPhasesFor(5));
      for (final phase in session.phases) {
        for (final card in phase.cards) {
          final answer = phase.rule == KidsRule.color ? byColor(card) : byShape(card);
          await tester.tap(find.byKey(ValueKey('ks-box-$answer')));
          await tester.pump();
        }
      }
      expect(find.byKey(const ValueKey('ks-next')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('ks-next')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('ks-next')));
      await tester.pump();
      expect(reports.length, 1, reason: 'двойной тап во время сохранения не завершает попытку дважды');
      saved.complete();
      await settle(tester);
      expect(reports.length, 1);
      expect(outcomes, [true]);
      expect(state.get('psygames_kids_sort_level___shared__'), '$savedLevel');
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('«Цвета и формы»: верная серия по обоим правилам — без ошибок и с кнопкой дальше',
      (tester) async {
    final state = await freshState();
    await tester.pumpWidget(MaterialApp(home: KidsSortScreen(state: state, seed: 11)));
    await settle(tester);

    for (final c in kidsCards(11, 1, 1)) {
      await tester.tap(find.byKey(ValueKey('ks-box-${byColor(c)}')));
      await tester.pump();
      expect(find.byKey(const ValueKey('ks-feedback-ok')), findsOneWidget);
    }
    for (final c in kidsCards(11, 1, 2)) {
      await tester.tap(find.byKey(ValueKey('ks-box-${byShape(c)}')));
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 650));
    await tester.pump();
    expect(find.byKey(const ValueKey('ks-next')), findsOneWidget);
    expect(find.text('${L.t('errors')}: 0 · ${L.t('kidsSortPersev')}: 0'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 700));
  });

  testWidgets('«Цвета и формы»: ответы по цвету после смены считаются персеверациями', (tester) async {
    final state = await freshState();
    await tester.pumpWidget(MaterialApp(home: KidsSortScreen(state: state, seed: 11)));
    await settle(tester);

    for (final c in kidsCards(11, 1, 1)) {
      await tester.tap(find.byKey(ValueKey('ks-box-${byColor(c)}')));
      await tester.pump();
    }
    final phase2 = kidsCards(11, 1, 2);
    // Карточка-конфликт: цвет ведёт в одну коробку, форма — в другую.
    final conflicts = phase2.where((c) => byColor(c) != byShape(c)).length;
    expect(conflicts, greaterThan(0), reason: 'на этом зерне нечему показать персеверацию — смени зерно');
    for (final c in phase2) {
      await tester.tap(find.byKey(ValueKey('ks-box-${byColor(c)}')));
      await tester.pump();
    }
    expect(find.text('${L.t('errors')}: $conflicts · ${L.t('kidsSortPersev')}: $conflicts'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 700));
  });

  testWidgets('«Цвета и формы»: разбор — три шага словами', (tester) async {
    final state = await freshState();
    await tester.pumpWidget(MaterialApp(home: KidsSortScreen(state: state, seed: 1)));
    await settle(tester);
    await tester.tap(find.byKey(const Key('game-lesson')));
    await settle(tester);
    expect(find.textContaining('Шаг 1 из 3'), findsOneWidget);
    expect(find.textContaining(L.t('teachKidsSortRule')), findsOneWidget);
    expect(LessonUsed.inRound, isTrue);
  });

  testWidgets('«Очередь зверей»: дверь у головы очереди и подписи подсказок для чтеца', (tester) async {
    final state = await freshState();
    await tester.pumpWidget(MaterialApp(home: AnimalQueueScreen(state: state, seed: 7)));
    await settle(tester);
    expect(find.byKey(const ValueKey('aq-door')), findsOneWidget, reason: 'без двери направление угадывается');
    final g = generateQueue(1, Random(7));
    for (final c in g.game.clues) {
      final label = tester.getSemantics(find.byKey(ValueKey('aq-clue-${c.kind.name}-${c.a}-${c.b}'))).label;
      expect(label, isNot(contains('{')), reason: 'подстановка не сработала: $label');
      expect(label, contains(g.game.animals[c.a]), reason: 'подсказка $c названа без своего зверя');
    }
  });

  testWidgets('«Очередь зверей»: на первой ступени каркас объявляет дверь и сцепку', (tester) async {
    final state = await freshState(rulesSeen: false);
    await tester.pumpWidget(MaterialApp(home: AnimalQueueScreen(state: state, seed: 7)));
    await settle(tester);
    await tester.pump(const Duration(seconds: 2));
    expect(find.byKey(const Key('level-rule-card')), findsOneWidget, reason: 'карточка правила не показана');
    expect(find.textContaining(L.t('lr_animal_queue_glued_title')), findsOneWidget);
  });

  testWidgets('«Цвета и формы»: с пятой ступени три фазы — счётчик и разбор знают об этом', (tester) async {
    final state = await freshState(extra: {'psygames_kids_sort_level___shared__': '5'});
    await tester.pumpWidget(MaterialApp(home: KidsSortScreen(state: state, seed: 2)));
    await settle(tester);
    expect(find.text('0/${kidsPhasesFor(5) * kidsCardsFor(5)}'), findsOneWidget, reason: 'счётчик карточек не знает о третьей фазе');
    await tester.tap(find.byKey(const Key('game-lesson')));
    await settle(tester);
    expect(find.textContaining('Шаг 1 из 4'), findsOneWidget, reason: 'нет шага про возврат правила');
  });

  testWidgets('«Очередь зверей»: десять зверей и дверь встают в один ряд на узком телефоне', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final state = await freshState(extra: {'psygames_animal_queue_level___shared__': '14'});
    await tester.pumpWidget(MaterialApp(home: AnimalQueueScreen(state: state, seed: 5)));
    await settle(tester);
    expect(tester.takeException(), isNull, reason: 'раскладка переполнилась');
    expect(queueSizeFor(14), 10);
    final door = tester.getRect(find.byKey(const ValueKey('aq-door')));
    expect(door.left, greaterThanOrEqualTo(0), reason: 'дверь уехала за левый край');
    for (var i = 0; i < 10; i += 1) {
      expect(find.byKey(ValueKey('aq-animal-$i')), findsOneWidget);
    }
  });
}
