import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/today_model.dart';
import 'package:psygames_flutter/shell/today_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// «Сегодня» (чек-лист тренажёров 07.12.2026, пункт 3): состав по датам, отметка по партиям, отдельный
/// экран с адресом `/today`.
void main() {
  test('каждый день — три разных навыка; соседние дни навыков не делят', () {
    Set<int> skills(int day) => {
      for (final g in todayGames(day)) todaySkills.indexWhere((s) => s.any((x) => x.id == g.id)),
    };
    final start = dayIndex(DateTime(2026, 12, 7));
    for (var d = start; d < start + 14; d++) {
      expect(skills(d).length, 3, reason: 'день $d');
      expect(skills(d).intersection(skills(d + 1)), isEmpty, reason: 'дни $d и ${d + 1}');
    }
    // За неделю — не меньше 8 разных игр из 11: подборка не застывает на шести.
    final week = {for (var d = start; d < start + 7; d++) ...todayGames(d).map((g) => g.id)};
    expect(week.length, greaterThanOrEqualTo(8));
  });

  test('игры круга есть в каталоге, адрес и подпись навыка — те же', () {
    final catalog = (jsonDecode(File('assets/catalog.json').readAsStringSync()) as Map)['games'] as List;
    final byId = <Object?, Map>{for (final g in catalog) (g as Map)['id']: g};
    for (final skill in todaySkills) {
      for (final g in skill) {
        final c = byId[g.id]!;
        expect(byId.containsKey(g.id), isTrue, reason: g.id);
        expect(c['route'], g.route, reason: g.id);
        expect(c['skillKey'], g.skillKey, reason: g.id);
        expect(c['nameKey'], g.nameKey, reason: g.id);
      }
    }
  });

  test('отметка — по партии этой игры за сегодня; итог — сегодня против прежней партии', () {
    final now = DateTime(2026, 12, 7, 15);
    final first = todayGames(dayIndex(now)).first;
    final tasks = todayTasks([
      {'game_type': first.id, 'score': 18, 'timestamp': DateTime(2026, 12, 5, 9).toUtc().toIso8601String()},
      {'game_type': first.id, 'score': 23, 'timestamp': DateTime(2026, 12, 7, 10).toUtc().toIso8601String()},
    ], now);
    expect(tasks.first.done, isTrue);
    expect((tasks.first.before, tasks.first.today), (18.0, 23.0));
    expect(tasks.skip(1).every((t) => !t.done), isTrue);
  });

  test('`/today` — экран оболочки, открывается сам, без модели страницы', () {
    expect(HybridApp.shell.containsKey(TodayScreen.route), isTrue);
    expect(HybridApp.opensThroughPage(TodayScreen.route), isFalse);
    expect(HybridApp.routeOf('http://127.0.0.1:1/today'), TodayScreen.route);
  });

  testWidgets('экран: задача открывает игру, после трёх партий — итог; карточка Главной ведёт на /today', (tester) async {
    L.useForTest('ru', const {'todayPlanSummary': 'Итог дня', 'todayPlanCard': 'План на сегодня: {n} из {total}'});
    final now = DateTime(2026, 12, 7, 15);
    final games = todayGames(dayIndex(now));
    SharedPreferences.setMockInitialValues({
      'psygames_sessions': jsonEncode([
        for (final g in games.take(2)) {'game_type': g.id, 'score': 10, 'timestamp': now.toUtc().toIso8601String()},
      ]),
    });
    final state = await SharedState.open();
    final opened = <String>[];
    await tester.pumpWidget(MaterialApp(home: TodayScreen(state: state, onOpen: opened.add, now: () => now)));
    expect(find.byKey(const ValueKey('today-summary')), findsNothing);
    await tester.tap(find.byKey(ValueKey('today-task-${games[2].id}')));
    expect(opened, [games[2].route]);

    await state.set('psygames_sessions', jsonEncode([
      for (final g in games) {'game_type': g.id, 'score': 10, 'timestamp': now.toUtc().toIso8601String()},
    ]));
    await tester.pump();
    await tester.scrollUntilVisible(find.byKey(const ValueKey('today-summary')), 200, scrollable: find.byType(Scrollable).first);
    expect(find.byKey(const ValueKey('today-summary')), findsOneWidget);
    for (final g in todayGames(dayIndex(now) + 1)) {
      expect(find.byKey(ValueKey('today-tomorrow-${g.id}'), skipOffstage: false), findsOneWidget);
    }

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: TodayHomeCard(state: state, onOpen: opened.add, now: () => now))));
    expect(find.text('План на сегодня: 3 из 3'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('home-today-card')));
    expect(opened.last, TodayScreen.route);
  });
}
