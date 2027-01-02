import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/object_tracker/circle.dart';
import 'package:psygames_flutter/games/object_tracker/field.dart';
import 'package:psygames_flutter/games/object_tracker/screen.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_time_strip.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/tracker_play.dart';

/// КРУГ ИГРАЕТСЯ НАЖАТИЯМИ, а не вызовом правил. Плюс отдельная проба РАСКЛАДКИ:
/// правила и рисунок проверяются РАЗНЫМИ пробами — между формулой и картинкой
/// стоит код поля, которого не видит ни сверка правил, ни сверка очков.
void main() {
  setUpAll(() async {
    // Подписи — из общего словаря, как в приложении (экран переведён на L.t, задача 4b6f863e).
    TestWidgetsFlutterBinding.ensureInitialized();
    await L.load('ru');
  });

  late SharedState state;
  var opens = 0;

  Future<void> open(WidgetTester tester, {int level = 1, Size? screen, bool start = true}) async {
    if (screen != null) {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = screen;
      addTearDown(tester.view.reset);
    }
    SharedPreferences.setMockInitialValues({
      for (final k in ['flash', 'shutter', 'swap']) LevelRules.seenKey('object_tracker', k): '1',
      if (level != 1) '${SharedState.prefix}object_tracker_level___shared__': '$level',
    });
    state = await SharedState.open();
    // Ключ на каждое открытие: иначе повторный pumpWidget переиспользует старое
    // состояние экрана и проба меряет прошлую партию (поймано на «Быстром счёте»).
    await tester.pumpWidget(MaterialApp(
      home: ObjectTrackerScreen(key: ValueKey('открытие${opens += 1}'), state: state),
    ));
    await tester.pump();
    await tester.pump();
    if (start) {
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump();
    }
  }

  String labelOf(WidgetTester tester, int i) {
    final s = tester.widget<Semantics>(
      find.descendant(of: find.byKey(Key('шарик$i')), matching: find.byType(Semantics)).first,
    );
    return s.properties.label ?? '';
  }

  testWidgets('🔴 щадящий режим двигает мир нажатием, а не кадрами', (tester) async {
    final round = TrackerCircle.deal('object-tracker-1', 1, 0).round;
    await open(tester, start: false);
    expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
    expect(find.byKey(const Key('поле')), findsNothing);
    final toggle = find.byKey(const Key('tracker-gentle-toggle'));
    await tester.scrollUntilVisible(toggle, 120, scrollable: find.byType(Scrollable).first);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -80));
    await tester.pump();
    await tester.tap(toggle.hitTestable());
    await tester.pump();
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('поехали')));
    await tester.pump();

    // Кадры не идут: сколько ни жди, фаза не меняется сама.
    await tester.pump(const Duration(seconds: 4));
    expect(find.byKey(const Key('game-time-strip')), findsNothing);
    expect(find.byKey(const Key('шаг')), findsOneWidget, reason: 'мир ждёт нажатия');

    var steps = 0;
    while (find.byKey(const Key('шаг')).evaluate().isNotEmpty && steps < 40) {
      await tester.tap(find.byKey(const Key('шаг')));
      await tester.pump();
      steps += 1;
    }
    expect(find.byKey(const Key('tracker-line-selection')), findsOneWidget);
    expect(steps, (round.durationMs / 250).ceil(), reason: 'шаг щадящего режима — 250 мс');
  });

  testWidgets('the common pause holds tracker positions without using up the round', (tester) async {
    final strip = find.byKey(const Key('game-time-strip'));
    GameTimeProgress progress() => tester.widget<GameTimeStrip>(strip).progress;
    await open(tester);
    expect(progress().elapsedMs, 0, reason: 'полоса стоит с показа: появляясь, она сдвигала поле');
    await tester.tap(find.byKey(const Key('поехали')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    final ball = find.byKey(const Key('шарик0'));
    final before = tester.getCenter(ball);
    final beforeMs = progress().elapsedMs;
    final release = holdGame();
    addTearDown(release);
    await tester.pump(const Duration(seconds: 15));
    expect(tester.getCenter(ball), before);
    expect(progress().elapsedMs, beforeMs);
    expect(find.byKey(const Key('tracker-line-selection')), findsNothing);
    release();
    await tester.pump(const Duration(milliseconds: 32));
    expect(progress().elapsedMs, greaterThan(beforeMs));
    expect((tester.getCenter(ball) - before).distance, lessThan(18));
    expect(find.byKey(const Key('tracker-line-selection')), findsNothing);
  });

  testWidgets('🔴 уровень — два взятых круга из трёх; ответ сдаёт последняя цель, кнопки нет', (tester) async {
    await open(tester, level: 9);
    final first = TrackerCircle.deal('object-tracker-9', 9, 0);
    expect(first.answer.targetCount, 2);
    for (var i = 0; i < first.round.objectCount; i += 1) {
      final target = first.round.targetIds.contains(first.round.initialWorld.objects[i].id);
      expect(labelOf(tester, i).contains('цель'), target, reason: 'показ называет ровно цели');
    }
    await watchTracker(tester);
    for (var i = 0; i < first.round.objectCount; i += 1) {
      expect(labelOf(tester, i).contains('цель'), isFalse, reason: 'шарик $i не выдаёт себя подписью');
    }
    expect(find.byType(FilledButton), findsNothing, reason: 'кнопки ответа нет');

    Future<void> tap(int i) async {
      await tester.tap(find.byKey(Key('шарик$i')));
      await tester.pump();
    }

    // Один выбор — ещё не ответ, и его можно снять.
    final stray = trackerPicks(first, right: false).first;
    await tap(stray);
    expect(labelOf(tester, stray), contains('выбран'));
    await tap(stray);
    expect(labelOf(tester, stray), isNot(contains('выбран')));
    for (final i in trackerPicks(first, right: true)) {
      await tap(i);
    }
    expect(find.byKey(const Key('tracker-line-reveal')), findsOneWidget, reason: 'ответ виден на поле');
    expect(labelOf(tester, trackerPicks(first, right: true).first), contains('была целью'));
    await tester.pump(const Duration(milliseconds: 1250));
    expect(find.byType(LevelResult), findsNothing, reason: 'один круг — ещё не уровень');

    // Второй круг потерян, третий взят.
    for (final (k, right) in [(1, false), (2, true)]) {
      await watchTracker(tester);
      for (final i in trackerPicks(TrackerCircle.deal('object-tracker-9', 9, k), right: right)) {
        await tap(i);
      }
      await tester.pump(const Duration(milliseconds: 1250));
      await tester.pump();
    }
    expect(find.textContaining(L.t('nextLabel')), findsOneWidget, reason: 'два из трёх — уровень взят');
    expect(state.get('${SharedState.prefix}object_tracker_stars___shared__'), contains('"9":2'),
        reason: 'потерянный круг стоит звезды');
  });

  testWidgets('🔴 поле стоит на месте весь круг', (tester) async {
    await open(tester, screen: const Size(390, 844));
    final box = find.byKey(const Key('поле'));
    final at = tester.getRect(box);
    await tester.tap(find.byKey(const Key('поехали')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.getRect(box), at, reason: 'движение');
    await watchTracker(tester);
    expect(tester.getRect(box), at, reason: 'выбор');
    await tester.tap(find.byKey(Key('шарик${trackerPicks(TrackerCircle.deal('object-tracker-1', 1, 0), right: true).single}')));
    await tester.pump();
    expect(tester.getRect(box), at, reason: 'ответ');
    await tester.pump(const Duration(milliseconds: 1250));
    expect(tester.getRect(box), at, reason: 'следующий показ');
  });

  testWidgets('🔴 два потерянных круга — уровень не взят, третьего нет', (tester) async {
    await open(tester);
    await playTracker(tester, level: 1, passed: false);
    await tester.pump(const Duration(milliseconds: 1250));
    await tester.pump();
    expect(find.text(L.t('retry')), findsOneWidget);
    expect(state.get('${SharedState.prefix}object_tracker_level___shared__') ?? '1', '1');
  });

  testWidgets('🔴 помехи видны на поле: вспышка, шторка и смена цели', (tester) async {
    TrackerField field() => tester.widget<TrackerField>(find.byType(TrackerField));
    Future<void> until(double ms) async {
      while (field().world.timeMs < ms) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }
    await open(tester, level: 20);
    await tester.tap(find.byKey(const Key('поехали')));
    await tester.pump();
    expect(find.byKey(const Key('tracker-shutter')), findsNothing);
    await until(field().circle.round.durationMs * 0.5);
    expect(find.byKey(const Key('tracker-shutter')), findsOneWidget, reason: 'шторка закрыта посередине круга');
    await watchTracker(tester);
    expect(find.byKey(const Key('tracker-shutter')), findsNothing, reason: 'к ответу поле открыто');

    await open(tester, level: 30);
    await tester.tap(find.byKey(const Key('поехали')));
    await tester.pump();
    final swap = field().circle.swap!;
    final heir = field().world.objects.indexWhere((o) => o.id == swap.to);
    expect(labelOf(tester, heir), isNot(contains('цель')));
    await until(swap.at + 100);
    expect(labelOf(tester, heir), contains('цель'), reason: 'новая цель обведена на ходу');
    await until(swap.at + TrackerCircle.swapMs + 50);
    expect(labelOf(tester, heir), isNot(contains('цель')));
  });

  testWidgets('🔴 ПОТОЛКА НЕТ: победа на 41-м открывает 42-й, а экран 50-го раздаёт круг 50-го', (tester) async {
    await open(tester, level: 41);
    await playTracker(tester, level: 41, passed: true);
    await tester.pump(const Duration(milliseconds: 1250));
    await tester.pump();
    expect(state.get('${SharedState.prefix}object_tracker_level___shared__'), '42', reason: 'уровень вырос за 41-й');
    await open(tester, level: 50);
    final shown = tester.widget<TrackerField>(find.byType(TrackerField)).circle.round;
    expect(shown.level, 50);
    expect(shown.targetCount, 7);
  });

  testWidgets('🔴 РАСКЛАДКА: поле занимает место, помещается и не режет шарики — 360×640 и 390×844', (tester) async {
    for (final screen in [const Size(360, 640), const Size(390, 844)]) {
      // Уровень 41 — самый плотный: 16 шариков, им же и проверяем зажим по краям.
      await open(tester, level: 41, screen: screen);
      final field = tester.getRect(find.byKey(const Key('поле')));
      expect(field.top >= 0 && field.bottom <= screen.height, isTrue, reason: '$screen поле на экране: $field');
      expect(field.height, greaterThanOrEqualTo(field.width - 0.01), reason: '$screen поле не сплюснуто');
      for (var i = 0; i < 16; i += 1) {
        final ball = tester.getRect(find.byKey(Key('шарик$i')));
        expect(ball.width >= 48, isTrue, reason: '$screen шарик $i не мельче 48 точек');
        expect(ball.left >= field.left - 0.01 && ball.right <= field.right + 0.01, isTrue, reason: '$screen $i вбок');
        expect(ball.top >= field.top - 0.01 && ball.bottom <= field.bottom + 0.01, isTrue, reason: '$screen $i ввысь');
      }
    }
  });

  testWidgets('🔴 «Сетка»: свой уровень, выбор запоминается, шары вписаны в клетки', (tester) async {
    for (final screen in [const Size(312, 568), const Size(390, 844)]) {
      await open(tester, level: 7, screen: screen, start: false);
      await state.set('${SharedState.prefix}object_tracker_grid_level___shared__', '41');
      await tester.pumpWidget(MaterialApp(home: ObjectTrackerScreen(key: ValueKey('сетка$screen'), state: state)));
      await tester.pump();
      await tester.pump();
      final toggle = find.text(L.t('layoutGrid'));
      await tester.scrollUntilVisible(toggle, 120, scrollable: find.byType(Scrollable).first);
      await tester.tap(toggle);
      await tester.pump();
      expect(LevelLadder.current!.gameId, 'object_tracker_grid');
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump();
      final cells = [for (var i = 0; i < 30; i++) tester.getRect(find.byKey(ValueKey('tracker-cell-$i')))];
      for (var i = 0; i < 16; i++) {
        final ball = tester.getRect(find.descendant(of: find.byKey(Key('шарик$i')), matching: find.byType(CustomPaint)).last);
        final cell = cells.singleWhere((c) => c.contains(ball.center));
        expect((cell.center - ball.center).distance, lessThan(.5), reason: '$screen: шар $i посреди клетки');
        expect(ball.width, lessThanOrEqualTo(cell.shortestSide + 3), reason: '$screen: шар $i не шире клетки');
      }
      await playTracker(tester, level: 41, passed: true, seed: 'object-tracker-grid-41', layout: TrackerLayout.grid);
      await tester.pump(const Duration(milliseconds: 1300));
      await tester.pump();
      expect(state.get('${SharedState.prefix}object_tracker_grid_level___shared__'), '42');
      expect(state.get('${SharedState.prefix}object_tracker_level___shared__'), '7', reason: '«Вразброс» не тронут');
      expect(state.get(SharedState.gamePreferenceKey('object_tracker_layout')), 'grid');
      await tester.pumpWidget(const SizedBox());
    }
  });
}
