import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/goods_sort/board.dart';
import 'package:psygames_flutter/games/goods_sort/model.dart';
import 'package:psygames_flutter/games/goods_sort/screen.dart';
import 'package:psygames_flutter/games/goods_sort/solver.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> boot(WidgetTester tester, SharedState state) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.runAsync(() async {
    await tester.pumpWidget(MaterialApp(home: GoodsSortScreen(state: state)));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      if (find.byType(GoodsField).evaluate().isNotEmpty) break;
    }
  });
  await tester.pumpAndSettle();
  if (find.text(L.t('btn_got_it')).evaluate().isNotEmpty) {
    await tester.tap(find.text(L.t('btn_got_it')));
    await tester.pumpAndSettle();
  }
  expect(find.byType(GoodsField), findsOneWidget);
}

Future<void> tapMove(WidgetTester tester, String item, int to) async {
  await tester.tap(find.byKey(ValueKey(item)));
  await tester.pump();
  await tester.tap(find.byKey(ValueKey('niche-$to')));
  await tester.pump();
}

Future<List<GoodsMove>> solveRound(WidgetTester tester) async {
  final initial = tester.widget<GoodsField>(find.byType(GoodsField));
  final solution = solveStrict(GoodsPlay.start(initial.level));
  expect(solution.solvable, isTrue);
  for (final move in solution.path) {
    final field = tester.widget<GoodsField>(find.byType(GoodsField));
    await tapMove(tester, 'item-${move.from}-${field.board.cells[move.from].length - 1}', move.to);
  }
  return solution.path;
}

// Real exported L16: shuttle type21 between niches0 and1. No clears, no
// invented failure flag: the model's actual 26-move limit ends the game.
Future<void> exhaust(WidgetTester tester) async {
  final field = tester.widget<GoodsField>(find.byType(GoodsField));
  expect(field.level.level, 16);
  expect(field.level.moveLimit, 26);
  for (var i = 0; i < 13; i++) {
    await tapMove(tester, 'item-0-2', 1);
    await tapMove(tester, 'item-1-0', 0);
  }
  await tester.pump();
  expect(find.text(L.t('outOfMovesRetry')), findsOneWidget);
}

void main() {
  setUpAll(() async => L.load('ru'));
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'psygames_goods_sort_level___shared__': '16',
      'psygames_goods_sort_best___shared__': '16',
      'psygames_goods_sort_set___shared__': 'mix',
    });
    GamePreset.clear();
  });
  tearDown(() {
    SessionReport.sink = null;
    LevelLadder.onOutcome = null;
    GamePreset.clear();
  });

  for (final launch in ['ordinary', 'wu', 'transit']) {
    testWidgets('$launch: actual loss reports once, Undo does not recredit, retry is a new attempt', (tester) async {
      if (launch == 'wu') GamePreset.set({'wu': '1', 'mode': 'mix'});
      if (launch == 'transit') {
        GamePreset.set({'ladderGame': 'sudoku', 'ladderLevel': '77', 'lvl': '16'});
      }
      final state = await SharedState.open();
      final reports = <Map<String, dynamic>>[];
      final outcomes = <bool>[];
      SessionReport.sink = (body) async => reports.add(jsonDecode(body) as Map<String, dynamic>);
      LevelLadder.onOutcome = (passed, lesson) {
        expect(lesson, isFalse);
        outcomes.add(passed);
      };
      await boot(tester, state);
      await exhaust(tester);
      expect(reports, hasLength(1), reason: 'loss must reach statistics and the warm-up listener');
      expect(outcomes, [false], reason: 'transit must receive a terminal outcome');
      expect(reports.single['game_type'], 'goods_sort');
      expect(state.get('psygames_goods_sort_level___shared__'), '16');
      if (launch == 'transit') {
        expect(reports.single['details']['ladderGame'], 'sudoku');
      }
      if (launch == 'wu') expect(reports.single['mode'], 'mix');
      final failBefore = state.get('psygames_goods_sort_failStreak___shared__');

      await tester.tap(find.bySemanticsLabel(L.t('btn_undo')).first);
      await tester.pump();
      expect(find.text(L.t('outOfMovesRetry')), findsNothing);
      expect(find.text(L.t('puzzleLossReview')), findsOneWidget,
          reason: 'Undo of a recorded loss is explicitly labelled as review');
      await tapMove(tester, 'item-1-0', 0);
      expect(find.text(L.t('outOfMovesRetry')), findsOneWidget);
      expect(reports, hasLength(1));
      expect(outcomes, [false]);
      expect(state.get('psygames_goods_sort_failStreak___shared__'), failBefore);

      await tester.tap(find.text(L.t('outOfMovesRetry')));
      await tester.pump();
      await exhaust(tester);
      expect(reports, hasLength(2), reason: 'explicit retry begins a new attempt');
      expect(outcomes, [false, false]);
      expect(state.get('psygames_goods_sort_level___shared__'), '16');
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  for (final run in [
    (timer: false, restart: false),
    (timer: true, restart: false),
    (timer: false, restart: true),
  ]) {
    testWidgets('win: ${run.timer ? 'timer' : 'manual'} first, restart=${run.restart}, delayed save stays in its deal', (tester) async {
      final state = await SharedState.open();
      LevelResult.autoAdvance = true;
      addTearDown(() => LevelResult.autoAdvance = false);
      await state.set('psygames_goods_sort_level___shared__', '1');
      await state.set('psygames_goods_sort_best___shared__', '1');
      final gate = Completer<void>();
      final reports = <Map<String, dynamic>>[];
      final outcomes = <bool>[];
      SessionReport.sink = (body) async {
        reports.add(jsonDecode(body) as Map<String, dynamic>);
        await gate.future;
      };
      LevelLadder.onOutcome = (passed, lesson) => outcomes.add(passed);
      await boot(tester, state);
      await solveRound(tester);
      final next = find.byKey(const Key('goods-confirm-win'));
      expect(next, findsOneWidget);
      if (run.timer) {
        await tester.pump(const Duration(milliseconds: 1400));
      } else {
        await tester.tap(next);
        await tester.pump();
      }
      expect(tester.widget<FilledButton>(next).onPressed, isNull);
      expect(find.byKey(const Key('level-result-sparks')), findsNothing);
      await tester.pump(const Duration(milliseconds: 1400));
      expect(reports, hasLength(1));
      expect(outcomes, isEmpty, reason: 'outcome waits for the existing save contract');
      expect(state.get('psygames_goods_sort_level___shared__'), '2');
      if (run.restart) {
        await tester.tap(find.bySemanticsLabel(L.t('restart')).first);
        await tester.pump();
        expect(tester.widget<GoodsField>(find.byType(GoodsField)).level.level, 1);
      }
      gate.complete();
      await tester.pumpAndSettle();
      expect(reports, hasLength(1));
      expect(outcomes, [true]);
      expect(tester.widget<GoodsField>(find.byType(GoodsField)).level.level, run.restart ? 1 : 2,
          reason: 'late Next must not replace the explicit restart');
      expect(next, findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('a confirmed win below the best continues without a false unlock', (tester) async {
    LevelResult.effects = true;
    addTearDown(() => LevelResult.effects = false);
    final state = await SharedState.open();
    await state.set('psygames_goods_sort_level___shared__', '1');
    await boot(tester, state);
    await solveRound(tester);
    await tester.tap(find.byKey(const Key('goods-confirm-win')));
    final sparks = find.byKey(const Key('level-result-sparks'));
    for (var i = 0; i < 7 && sparks.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(sparks, findsOneWidget);
    expect(find.byKey(const Key('level-result-stars')), findsNothing);
    await tester.pumpAndSettle();
    expect(state.get('psygames_goods_sort_best___shared__'), '16');
    expect(state.get('psygames_goods_sort_level___shared__'), '2');
    expect(find.byKey(const Key('level-result-stars')), findsOneWidget);
    expect(sparks, findsNothing);
    expect(find.byKey(const Key('level-result-open-map')), findsNothing);
    expect(find.byKey(const Key('level-advance-trail')), findsNothing);
    await tester.tap(find.byKey(const Key('level-result-next')));
    await tester.pumpAndSettle();
    expect(tester.widget<GoodsField>(find.byType(GoodsField)).level.level, 2);
  });

  // 🔴 В уровень пишутся те же звёзды, что видит игрок: по ходам, а не всегда
  // три (b443ac87). Лишние ходы — верхний товар в соседнюю нишу и обратно.
  for (final (atLeast, stars) in [(0, 3), (12, 2), (16, 1)]) {
    testWidgets('🔴 «Товары»: ${atLeast == 0 ? 'кратчайшее решение' : '$atLeast+ ходов'} — звёзд $stars', (tester) async {
      final state = await SharedState.open();
      await state.set('psygames_goods_sort_level___shared__', '1');
      await boot(tester, state);
      final level = tester.widget<GoodsField>(find.byType(GoodsField)).level;
      expect(level.reference, 9);
      final start = GoodsPlay.start(level);
      final cells = jsonEncode(start.board.cells);
      final shuttle = [
        for (var from = 0; from < start.board.cells.length; from++)
          if (start.board.cells[from].isNotEmpty)
            for (var to = 0; to < start.board.cells.length; to++)
              if (to != from)
                if (start.moveTopOf(from, to)?.moveTopOf(to, from) case final back?)
                  if (jsonEncode(back.board.cells) == cells) (from: from, to: to),
      ].first;
      var made = 0;
      final shortest = solveStrict(start).path.length;
      while (made + shortest < atLeast) {
        for (final (from, to) in [(shuttle.from, shuttle.to), (shuttle.to, shuttle.from)]) {
          final now = tester.widget<GoodsField>(find.byType(GoodsField)).board.cells;
          await tapMove(tester, 'item-$from-${now[from].length - 1}', to);
          made++;
        }
      }
      await solveRound(tester);
      await tester.tap(find.byKey(const Key('goods-confirm-win')));
      await tester.pumpAndSettle();
      expect(jsonDecode(state.get('psygames_goods_sort_stars___shared__')!), {'1': stars});
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('Undo before submission removes provisional win and writes nothing', (tester) async {
    final state = await SharedState.open();
    await state.set('psygames_goods_sort_level___shared__', '1');
    final reports = <String>[];
    SessionReport.sink = (body) async => reports.add(body);
    await boot(tester, state);
    final moves = await solveRound(tester);
    final confirm = find.byKey(const Key('goods-confirm-win'));
    expect(confirm, findsOneWidget);
    expect(reports, isEmpty);
    await tester.tap(find.bySemanticsLabel(L.t('btn_undo')).first);
    await tester.pump(const Duration(seconds: 2));
    expect(confirm, findsNothing);
    expect(reports, isEmpty);
    expect(state.get('psygames_goods_sort_level___shared__'), '1');
    expect(state.get('psygames_goods_sort_stars___shared__'), isNull);

    final move = moves.last;
    final field = tester.widget<GoodsField>(find.byType(GoodsField));
    await tapMove(tester, 'item-${move.from}-${field.board.cells[move.from].length - 1}', move.to);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(reports, hasLength(1));
    expect(state.get('psygames_goods_sort_level___shared__'), '2');
    expect(state.get('psygames_goods_sort_stars___shared__'), '{"1":3}');
    expect(find.text(L.f('levelDone', {'n': '1'})), findsOneWidget);
  });
}
