import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/object_tracker/model.dart';
import 'package:psygames_flutter/games/object_tracker/screen.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_time_strip.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  testWidgets('🔴 круг проходится нажатиями: запомнил, посмотрел движение, отметил цели', (tester) async {
    // Та же раздача, что у экрана: одно зерно, один генератор.
    final round = generateObjectTrackerRound('object-tracker-1', 1);
    await open(tester);
    expect(find.text(L.t('objectTracker')), findsOneWidget);

    // Показ: цели отмечены рамкой и названы в подписи — проба читает то же, что человек.
    final marked = <int>[];
    for (var i = 0; i < round.objectCount; i += 1) {
      if (labelOf(tester, i).contains('цель')) marked.add(i);
    }
    expect(marked.length, round.targetCount, reason: 'отмечено ровно столько целей, сколько в круге');

    await tester.tap(find.byKey(const Key('поехали')));
    await tester.pump();
    // Движение идёт кадрами: прокручиваем круг целиком.
    for (var t = 0; t < round.durationMs + 200; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
      if (find.byKey(const Key('готово')).evaluate().isNotEmpty) break;
    }
    expect(find.byKey(const Key('готово')), findsOneWidget, reason: 'после движения просят отметить');

    // Во время выбора подсказок нет: ни одна подпись не выдаёт цель.
    for (var i = 0; i < round.objectCount; i += 1) {
      expect(labelOf(tester, i).contains('цель'), isFalse, reason: 'шарик $i не выдаёт себя подписью');
    }

    for (final id in round.targetIds) {
      final index = round.initialWorld.objects.indexWhere((o) => o.id == id);
      await tester.tap(find.byKey(Key('шарик$index')));
      await tester.pump();
      expect(labelOf(tester, index), contains('выбран'));
    }
    await tester.tap(find.byKey(const Key('готово')));
    await tester.pump();
    expect(find.textContaining(L.t('nextLabel')), findsOneWidget, reason: 'все цели названы — уровень взят');
  });

  testWidgets('🔴 щадящий режим двигает мир нажатием, а не кадрами', (tester) async {
    final round = generateObjectTrackerRound('object-tracker-1', 1);
    await open(tester, start: false);
    expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
    expect(find.byKey(const Key('поле')), findsNothing);
    final toggle = find.byKey(const Key('tracker-gentle-toggle'));
    await tester.ensureVisible(toggle);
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
    expect(find.byKey(const Key('готово')), findsOneWidget);
    expect(steps, (round.durationMs / 250).ceil(), reason: 'шаг щадящего режима — 250 мс');
  });

  testWidgets('the common pause holds tracker positions without using up the round', (tester) async {
    final strip = find.byKey(const Key('game-time-strip'));
    GameTimeProgress progress() => tester.widget<GameTimeStrip>(strip).progress;
    await open(tester);
    expect(strip, findsNothing);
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
    expect(find.byKey(const Key('готово')), findsNothing);
    release();
    await tester.pump(const Duration(milliseconds: 32));
    expect(progress().elapsedMs, greaterThan(beforeMs));
    expect((tester.getCenter(ball) - before).distance, lessThan(18));
    expect(find.byKey(const Key('готово')), findsNothing);
  });

  testWidgets('🔴 лишний шарик уровень не берёт, а подпись показывает, где была цель', (tester) async {
    final round = generateObjectTrackerRound('object-tracker-1', 1);
    await open(tester);
    await tester.tap(find.byKey(const Key('поехали')));
    await tester.pump();
    for (var t = 0; t < round.durationMs + 200; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
      if (find.byKey(const Key('готово')).evaluate().isNotEmpty) break;
    }
    final wrong = round.initialWorld.objects.indexWhere((o) => !round.targetIds.contains(o.id));
    await tester.tap(find.byKey(Key('шарик$wrong')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('готово')));
    await tester.pump();
    expect(find.text(L.t('retry')), findsOneWidget, reason: 'ни одной цели — уровень не взят');
    final target = round.initialWorld.objects.indexWhere((o) => round.targetIds.contains(o.id));
    expect(labelOf(tester, target), contains('была целью'), reason: 'после круга показывают правду');
  });

  testWidgets('🔴 ПОТОЛКА НЕТ: победа на 41-м открывает 42-й, а экран 50-го раздаёт круг 50-го', (tester) async {
    // Правило Дениса 06.09.2026. До 02.10.2026 лестница стояла на maxLevel: 41, а экран
    // зажимал уровень до 41-го — номер дальше не рос. Подписи не читаем: проба переживёт перевод.
    final round = generateObjectTrackerRound('object-tracker-41', 41);
    await open(tester, level: 41);
    await tester.tap(find.byKey(const Key('поехали')));
    await tester.pump();
    for (var t = 0; t < round.durationMs + 200; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
      if (find.byKey(const Key('готово')).evaluate().isNotEmpty) break;
    }
    for (final id in round.targetIds) {
      await tester.tap(find.byKey(Key('шарик${round.initialWorld.objects.indexWhere((o) => o.id == id)}')));
      await tester.pump();
    }
    await tester.tap(find.byKey(const Key('готово')));
    await tester.pump();
    await tester.pump();
    expect(state.get('${SharedState.prefix}object_tracker_level___shared__'), '42', reason: 'уровень вырос за 41-й');

    await open(tester, level: 50);
    final field = tester.getRect(find.byKey(const Key('поле')));
    final side = field.width;
    double offBy(ObjectTrackerRound r) {
      final d = side * r.objectRadius * 2 < 48 ? 48.0 : side * r.objectRadius * 2;
      var sum = 0.0;
      for (var i = 0; i < r.objectCount; i += 1) {
        final o = r.initialWorld.objects[i];
        final left = (o.x * side - d / 2).clamp(0.0, side - d);
        final top = (o.y * side - d / 2).clamp(0.0, side - d);
        sum += (Offset(field.left + left + d / 2, field.top + top + d / 2) -
                tester.getCenter(find.byKey(Key('шарик$i'))))
            .distance;
      }
      return sum / r.objectCount;
    }

    expect(offBy(generateObjectTrackerRound('object-tracker-50', 50)), lessThan(1.0),
        reason: 'шарики стоят там, где их поставил генератор 50-го уровня');
    expect(offBy(generateObjectTrackerRound('object-tracker-41', 41)), greaterThan(5.0),
        reason: 'а не 41-го — экран не зажимает уровень');
  });

  testWidgets('🔴 РАСКЛАДКА: поле квадратное, помещается и не режет шарики — 360×640 и 390×844', (tester) async {
    for (final screen in [const Size(360, 640), const Size(390, 844)]) {
      // Уровень 41 — самый плотный: 12 шариков, им же и проверяем зажим по краям.
      await open(tester, level: 41, screen: screen);
      final field = tester.getRect(find.byKey(const Key('поле')));
      final side = field.width;
      expect(side, field.height, reason: '$screen поле квадратное');
      expect(field.top >= 0 && field.bottom <= screen.height, isTrue,
          reason: '$screen поле целиком на экране: $field');
      expect(side > 0, isTrue, reason: '$screen сторона поля положительная');

      final round = generateObjectTrackerRound('object-tracker-41', 41);
      final diameter = side * round.objectRadius * 2 < 48 ? 48.0 : side * round.objectRadius * 2;
      for (var i = 0; i < round.objectCount; i += 1) {
        final ball = tester.getRect(find.byKey(Key('шарик$i')));
        expect(ball.width, closeTo(diameter, 0.01), reason: '$screen шарик $i того же размера, что считает раскладка');
        expect(ball.width >= 48, isTrue, reason: '$screen шарик $i не мельче 48 точек — иначе в него не попасть');
        expect(ball.left >= field.left - 0.01 && ball.right <= field.right + 0.01, isTrue,
            reason: '$screen шарик $i не вылезает вбок: $ball против $field');
        expect(ball.top >= field.top - 0.01 && ball.bottom <= field.bottom + 0.01, isTrue,
            reason: '$screen шарик $i не вылезает по высоте: $ball против $field');
      }
    }
  });
}
