import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/dots_connect/board.dart';
import 'package:psygames_flutter/games/dots_connect/screen.dart';
import 'package:psygames_flutter/games/one_line/board.dart';
import 'package:psygames_flutter/games/one_line/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => L.load('ru'));

  for (final gameId in ['dots_connect', 'one_line']) {
    final dots = gameId == 'dots_connect';
    final boardFinder = find.byType(dots ? DotsBoard : OneLineBoard);
    for (final fromPause in [false, true]) {
      testWidgets('$gameId preview (pause=$fromPause) does not progress', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(780, 1688);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final auto = LevelResult.autoAdvance;
        final originalSink = SessionReport.sink;
        final reports = <String>[];
        SessionReport.sink = (body) async => reports.add(body);
        LevelResult.autoAdvance = true;
        addTearDown(() {
          SessionReport.sink = originalSink;
          LevelResult.autoAdvance = auto;
        });
        final levelKey = 'psygames_${gameId}_level_nzt48';
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': 'nzt48',
          levelKey: '1',
          'psygames_${gameId}_stars_nzt48': '{"1":2}',
        });
        final state = await SharedState.open();
        final store = SharedLevelStore(state);
        await tester.runAsync(() async {
          await tester.pumpWidget(
            MaterialApp(
              home: dots
                  ? DotsConnectScreen(state: state)
                  : OneLineScreen(state: state),
            ),
          );
          for (var i = 0; i < 80 && boardFinder.evaluate().isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 15));
            await tester.pump(const Duration(milliseconds: 30));
          }
        });
        await tester.pumpAndSettle();
        final gotIt = find.text(L.t('btn_got_it'));
        if (gotIt.evaluate().isNotEmpty) {
          await tester.tap(gotIt);
          await tester.pumpAndSettle();
        }
        if (!dots) {
          await tester.tap(find.byKey(const Key('game-start')));
          await tester.pump();
        }
        bool isSolved() => dots
            ? tester.widget<DotsBoard>(boardFinder).game.isWon
            : tester.widget<OneLineBoard>(boardFinder).game.isWon;
        int level() => dots
            ? tester.widget<DotsBoard>(boardFinder).level.level
            : tester.widget<OneLineBoard>(boardFinder).level.level;
        expect(level(), 1);
        expect(isSolved(), isFalse);

        final show = L.t('puzzleShowSolution');
        if (fromPause) {
          await tester.tap(
            find.byTooltip(L.t('teachPause')).hitTestable().first,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text(show).hitTestable().last);
        } else {
          await tester.tap(find.bySemanticsLabel(show).hitTestable().first);
        }
        await tester.pumpAndSettle();
        final retry = find.byKey(const Key('puzzle-solution-retry'));
        expect(retry, findsOneWidget);
        expect(isSolved(), isTrue, reason: 'the worked solution is visible');
        expect(find.byType(LevelResult), findsNothing);
        await tester.pump(const Duration(seconds: 5));
        expect(retry, findsOneWidget, reason: 'no automatic transition');
        expect(state.get(levelKey), '1');
        expect(await store.readStars(gameId), {1: 2});
        expect(reports, isEmpty);

        await tester.tap(retry);
        await tester.pumpAndSettle();
        expect(retry, findsNothing);
        expect(level(), 1);
        expect(isSolved(), isFalse);
        expect(await store.readStars(gameId), {1: 2});
        if (dots) {
          final board = tester.widget<DotsBoard>(boardFinder);
          expect(board.game.paths, isEmpty);
          for (final entry in board.level.solution.entries) {
            board.game.drawPath(entry.key, entry.value);
          }
          final onChanged = board.onChanged;
          expect(onChanged, isNotNull, reason: 'the independent retry accepts moves');
          onChanged!();
        } else {
          final board = tester.widget<OneLineBoard>(boardFinder);
          expect(board.game.trail, isEmpty);
          board.game.startAt(board.level.solutionVertexIds.first);
          for (final id in board.level.solutionEdgeIds) {
            board.game.walk(id);
          }
          board.onChanged();
        }
        await tester.pump();
        if (dots) {
          expect(reports, hasLength(1), reason: 'winning is saved at the last move');
          await tester.pump(const Duration(milliseconds: 650));
          await tester.pump();
          expect(find.byKey(const Key('level-result-stars')), findsOneWidget);
          expect(find.byKey(const Key('level-result-encouragement')), findsOneWidget);
        }
        expect(find.byType(LevelResult), findsOneWidget);
        await tester.tap(find.byKey(const Key('level-result-next')));
        await tester.pumpAndSettle();
        expect(level(), 2);
        expect(await store.readStars(gameId), {1: 3});
        expect(reports, hasLength(1));
      });
    }
  }
}
