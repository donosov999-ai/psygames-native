import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/chess_common/board.dart';
import 'package:psygames_flutter/games/knights_queens/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    await L.load('ru');
    LevelRules.debugSetTable({});
  });
  tearDownAll(() => LevelRules.debugSetTable(null));
  tearDown(() {
    GamePreset.clear();
    SessionReport.sink = null;
  });

  for (final (slug, prefix, clock) in [
    ('chess-blind', 'cb', 'cb-expose-bar'),
    ('find-move', 'fm', 'fm-time'),
    ('knights-queens', 'kq', 'kq-time'),
    ('scholars-mate', 'sm', 'sm-time'),
    ('solitaire-chess', 'sol', 'sol-time'),
  ]) {
    testWidgets('$slug: passive board before Start on a 312 px screen', (
      t,
    ) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(312, 650);
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        if (prefix == 'fm') 'psygames_find_move_level_nzt48': '4',
      });
      LevelLadder.newScreen();
      GamePreset.clear();
      final reports = <String>[];
      SessionReport.sink = (report) async => reports.add(report);
      final state = await SharedState.open();
      final entry = HybridApp.native['/games/$slug']!;
      final preview = find.byKey(Key('$prefix-setup-field'));
      final start = find.byKey(Key('$prefix-start'));
      final activeClock = find.byKey(Key(clock));
      final board = prefix == 'kq'
          ? find.byType(KqBoardView)
          : find.byType(ChessBoardView);
      await t.runAsync(() async {
        await t.pumpWidget(MaterialApp(home: entry(state)));
        for (var i = 0; i < 80 && preview.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 8));
          await t.pump(const Duration(milliseconds: 30));
        }
      });
      await t.pump();
      final frame = find.byType(GameSetupPreview);
      expect(t.widget<GameSetupPreview>(frame).art, isNull);
      expect(preview, findsOneWidget);
      expect(t.getSize(preview).shortestSide, greaterThan(140));
      expect(find.descendant(of: preview, matching: board), findsOneWidget);
      expect(
        find.ancestor(
          of: preview,
          matching: find.byWidgetPredicate(
            (w) => w is IgnorePointer && w.ignoring,
          ),
        ),
        findsWidgets,
      );
      expect(
        t.getRect(frame).bottom,
        lessThan(t.getRect(find.byKey(const Key('setup-level-trail'))).top),
      );
      expect(activeClock, findsNothing);
      if (prefix == 'cb') {
        final masked = t.widget<ChessBoardView>(board);
        expect(masked.masked, isTrue);
        expect(masked.sideDiscs, isTrue);
        expect(masked.pieces, isNotEmpty);
        expect(masked.onTapSquare, isNull);
        expect(
          find.descendant(of: preview, matching: find.byType(ChessPieceImage)),
          findsNothing,
        );
      }

      final stateBefore = state.snapshot();
      await t.tapAt(t.getCenter(preview));
      await t.pump(const Duration(seconds: 20));
      expect(preview, findsOneWidget);
      expect(activeClock, findsNothing);
      expect(state.snapshot(), stateBefore);
      expect(reports, isEmpty);

      if (prefix == 'fm') {
        final trail = find.byType(LevelSetupTrail);
        final current = t.widget<LevelSetupTrail>(trail);
        expect(current.current, 4);
        final signature = t
            .widget<ChessBoardView>(board)
            .pieces
            .entries
            .map((e) => '${e.key}:${e.value.type}:${e.value.white}')
            .toList();
        final rail = find.byKey(const Key('setup-level-trail'));
        await t.ensureVisible(rail);
        await t.pump();
        await t.drag(rail, const Offset(150, 0));
        await t.pumpAndSettle();
        final firstLevel = find.descendant(of: trail, matching: find.text('1'));
        await t.tap(firstLevel);
        await t.pump();
        expect(t.widget<LevelSetupTrail>(trail).current, 1);
        expect(
          t
              .widget<ChessBoardView>(board)
              .pieces
              .entries
              .map((e) => '${e.key}:${e.value.type}:${e.value.white}')
              .toList(),
          isNot(signature),
        );
        expect(state.snapshot(), stateBefore);
      }

      if (prefix == 'kq') {
        final tour = find.byKey(const Key('kq-mode-tour'));
        await t.ensureVisible(tour);
        await t.pump();
        await t.tap(tour);
        await t.pump();
        final knight = find.descendant(
          of: preview,
          matching: find.byWidgetPredicate(
            (w) => w is ChessPieceImage && w.type == 'N',
          ),
        );
        expect(knight, findsOneWidget);
        expect(t.widget<KqBoardView>(board).onTap, isNull);
        expect(activeClock, findsNothing);
      }
      expect(start.hitTestable(), findsOneWidget);
      await t.tap(start);
      await t.pump();
      await t.pump(const Duration(milliseconds: 20));
      expect(preview, findsNothing);
      expect(start, findsNothing);
      expect(board, findsOneWidget);
      expect(activeClock, findsOneWidget);
      if (prefix == 'cb') {
        expect(t.widget<ChessBoardView>(board).masked, isFalse);
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}
