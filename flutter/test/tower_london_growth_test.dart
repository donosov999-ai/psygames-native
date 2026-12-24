import 'dart:collection';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/tower_london/board.dart';
import 'package:psygames_flutter/games/tower_london/model.dart';
import 'package:psygames_flutter/games/tower_london/puzzle.dart';
import 'package:psygames_flutter/games/tower_london/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Рост дальше 25-го уровня, показ собранной задачи и звёзды (24.12.2026).
void main() {
  late TolLevelSet set;
  setUpAll(() async {
    await L.load('ru');
    set = TolLevelSet.fromJsonString(File('assets/levels/tower_london.json').readAsStringSync());
  });

  Future<SharedState> boot(WidgetTester t, {int level = 1}) async {
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({'psygames_tower_london_level___shared__': '$level'});
    final state = await SharedState.open();
    await t.runAsync(() async {
      await t.pumpWidget(MaterialApp(home: TowerLondonScreen(state: state)));
      for (var i = 0; i < 80 && find.byType(TolBoard).evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await t.pump();
    return state;
  }

  TolBoard board(WidgetTester t) => t.widget<TolBoard>(find.byType(TolBoard));

  Future<void> move(WidgetTester t, int from, int to) async {
    await t.tap(find.byKey(ValueKey('peg-$from')));
    await t.pump();
    await t.tap(find.byKey(ValueKey('peg-$to')));
    await t.pump();
  }

  Future<void> solve(WidgetTester t) async {
    for (final m in tolRoute(board(t).state, board(t).goal)) {
      await move(t, m.from, m.to);
    }
  }

  test('с 21-го по 31-й уровень план каждый раз длиннее на ход', () {
    expect(set.levels.length, 31);
    expect([for (var l = 21; l <= 31; l++) set.byLevel(l).targetMoves], [for (var p = 17; p <= 27; p++) p]);
  });

  test('после конца лестницы задачи не повторяются, а минимум ходов точный', () {
    final seen = <String>{};
    for (var l = 26; l <= 80; l++) {
      final level = set.byLevel(l);
      expect(level.level, l);
      expect(level.targetMoves, greaterThanOrEqualTo(l < 32 ? 22 : 25));
      for (final p in level.puzzles.take(set.rounds)) {
        expect(seen.add('${p.start.key}>${p.goal.key}'), isTrue, reason: 'L$l: задача уже была');
      }
    }
    for (final l in [32, 33, 34, 57]) {
      final p = set.byLevel(l).puzzles.first;
      expect(tolRoute(p.start, p.goal).length, p.minMoves, reason: 'L$l');
      expect(set.byLevel(l).puzzles.first.start.key, p.start.key, reason: 'предпросмотр и партия обязаны совпасть');
    }
  });

  test('встречный поиск даёт кратчайший путь — сверка с полным обходом', () {
    for (final l in [1, 5, 10, 14, 20]) {
      for (final p in set.byLevel(l).puzzles) {
        final dist = <String, int>{p.start.key: 0};
        final q = Queue<TolState>()..add(p.start);
        while (q.isNotEmpty && !dist.containsKey(p.goal.key)) {
          final s = q.removeFirst();
          for (final m in s.legalMoves()) {
            final n = s.move(m.from, m.to)!;
            if (dist.containsKey(n.key)) continue;
            dist[n.key] = dist[s.key]! + 1;
            q.add(n);
          }
        }
        var at = p.start;
        final route = tolRoute(p.start, p.goal);
        for (final m in route) {
          at = at.move(m.from, m.to)!;
        }
        expect(at.key, p.goal.key);
        expect(route.length, dist[p.goal.key], reason: 'L$l');
      }
    }
  });

  test('звёзды: 0 лишних — три, до двух — две, дальше одна', () {
    expect([0, 1, 2, 3, 5].map(tolStars), [3, 2, 2, 1, 1]);
  });

  testWidgets('собранная задача остаётся на экране с галочкой, ввод закрыт, потом следующая', (t) async {
    await boot(t);
    final goal = board(t).goal.key;
    final route = tolRoute(board(t).state, board(t).goal);
    await move(t, route.first.from, route.first.to);
    expect(find.byKey(const Key('answer-feedback-center-good')), findsNothing, reason: 'обычный ход — без галочки');
    for (final m in route.skip(1)) {
      await move(t, m.from, m.to);
    }
    expect(find.byKey(const Key('answer-feedback-center-good')), findsOneWidget);
    expect(board(t).state.key, goal, reason: 'собранную башню должно быть видно');
    final m = board(t).state.legalMoves().first;
    board(t).onDrop!(m.from, m.to);
    await t.pump();
    expect(board(t).state.key, goal, reason: 'пока показываем решённое, ходить нельзя');
    await t.pump(const Duration(milliseconds: 700));
    await t.pump();
    expect(board(t).state.key, set.byLevel(1).puzzles[1].start.key);
    expect(board(t).goal.key, set.byLevel(1).puzzles[1].goal.key);
  });

  testWidgets('два лишних хода за партию — две звезды', (t) async {
    final state = await boot(t);
    final first = board(t).state.legalMoves().first;
    await move(t, first.from, first.to);
    await move(t, first.to, first.from);
    for (var r = 0; r < 5; r++) {
      await solve(t);
      await t.pump(const Duration(milliseconds: 700));
      await t.pump();
    }
    expect(state.get('psygames_tower_london_stars___shared__'), '{"1":2}');
  });

  testWidgets('на верхней ступени восемь разных шаров', (t) async {
    await boot(t, level: 31);
    final balls = board(t).state.pegs.expand((p) => p).toSet();
    expect(balls.length, 8);
    expect(balls.every(ballColors.containsKey), isTrue);
  });
}
