import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/one_line/board.dart';
import 'package:psygames_flutter/games/one_line/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> boot(WidgetTester tester, SharedState state) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.runAsync(() async {
    await tester.pumpWidget(MaterialApp(home: OneLineScreen(state: state)));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      if (find.byType(OneLineBoard).evaluate().isNotEmpty) break;
    }
  });
  await tester.pumpAndSettle();
  if (find.text(L.t('btn_got_it')).evaluate().isNotEmpty) {
    await tester.tap(find.text(L.t('btn_got_it')));
    await tester.pumpAndSettle();
  }
  final start = find.byKey(const Key('game-start')).hitTestable();
  if (start.evaluate().isNotEmpty) {
    await tester.tap(start);
    await tester.pump();
  }
}

Future<void> solve(WidgetTester tester) async {
  final board = tester.widget<OneLineBoard>(find.byType(OneLineBoard));
  final rect = tester.getRect(find.byType(OneLineBoard));
  final area = OneLineBoard.playArea(rect.size).shift(rect.topLeft);
  for (final id in board.level.solutionVertexIds) {
    final v = board.level.vertexById(id);
    await tester.tapAt(area.topLeft + Offset(v.x * area.width, v.y * area.height));
    await tester.pump();
  }
}

void main() {
  setUpAll(() async => L.load('ru'));
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GamePreset.clear();
  });
  tearDown(() {
    GamePreset.clear();
    SessionReport.sink = null;
    LevelLadder.onOutcome = null;
  });
  testWidgets(
    'a completed board records immediately, before Next or leaving',
    (tester) async {
      final state = await SharedState.open();
      final reports = <String>[];
      SessionReport.sink = (body) async => reports.add(body);
      await boot(tester, state);
      await solve(tester);
      expect(reports, hasLength(1));
      expect(find.byKey(const Key('level-result-stars')), findsOneWidget);
      expect(state.get('psygames_one_line_level___shared__'), '2');
      await tester.pumpWidget(const SizedBox.shrink());
      expect(reports, hasLength(1));
    },
  );
  testWidgets(
    'a pending win may finish after unmount without touching a disposed screen',
    (tester) async {
      final state = await SharedState.open();
      final gate = Completer<void>();
      final reports = <String>[];
      SessionReport.sink = (body) async {
        reports.add(body);
        await gate.future;
      };
      await boot(tester, state);
      await solve(tester);
      expect(find.byKey(const Key('level-result-next')), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      gate.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(reports, hasLength(1));
    },
  );
  for (final (previous, nextId) in [
    (30, 'one-line:stencil:owl'),
    (38, 'one-line:silhouette:cat-face'),
  ]) {
    testWidgets('winning level $previous opens the next collection', (tester) async {
      SharedPreferences.setMockInitialValues({
        'psygames_one_line_level___shared__': '$previous',
      });
      final state = await SharedState.open();
      SessionReport.sink = (_) async {};
      await boot(tester, state);
      final field = find.byType(OneLineBoard);
      expect(tester.widget<OneLineBoard>(field).level.level, previous);
      await solve(tester);
      await tester.pumpAndSettle();
      expect(state.get('psygames_one_line_level___shared__'), '${previous + 1}');
      await tester.tap(find.byKey(const Key('level-result-next')));
      await tester.pumpAndSettle();
      expect(tester.widget<OneLineBoard>(field).level.id, nextId);
    });
  }

  for (final mode in ['ordinary', 'wu', 'transit']) {
      testWidgets(
        '$mode: Next waits for a saved outcome and never records it twice',
        (tester) async {
          if (mode == 'wu') GamePreset.set({'wu': '1', 'level': '1'});
          if (mode == 'transit') {
            GamePreset.set({
              'ladderGame': 'sudoku',
              'ladderLevel': '77',
              'lvl': '1',
            });
          }
          final state = await SharedState.open();
          final gate = Completer<void>();
          addTearDown(() {
            if (!gate.isCompleted) gate.complete();
          });
          final reports = <Map<String, dynamic>>[];
          final outcomes = <bool>[];
          SessionReport.sink = (body) async {
            reports.add(jsonDecode(body) as Map<String, dynamic>);
            await gate.future;
          };
          LevelLadder.onOutcome = (passed, lesson) => outcomes.add(passed);
          await boot(tester, state);
          await solve(tester);
          final next = find.byKey(const Key('level-result-next'));
          expect(next, findsNothing);
          expect(reports, hasLength(1));
          expect(outcomes, isEmpty);
          gate.complete();
          await tester.pumpAndSettle();
          expect(next, findsOneWidget);
          await tester.tap(next);
          await tester.pumpAndSettle();
          expect(reports, hasLength(1));
          expect(outcomes, [true]);
          expect(
            state.get('psygames_one_line_level___shared__'),
            mode == 'ordinary' ? '2' : isNull,
          );
          final board = tester.widget<OneLineBoard>(find.byType(OneLineBoard));
          expect(board.level.level, mode == 'ordinary' ? 2 : 1);
          expect(board.game.trail, isEmpty);
          await solve(tester);
          await tester.tap(
            find.byKey(const Key('level-result-next')),
          );
          await tester.pumpAndSettle();
          expect(
            reports,
            hasLength(2),
            reason: 'a genuinely new board may finish again',
          );
          expect(outcomes, [true, true]);
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
  }
}
