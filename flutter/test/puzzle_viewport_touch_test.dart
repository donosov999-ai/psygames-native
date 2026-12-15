import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final library = 'build/tatham/${TathamEngine.libraryName}';
  setUpAll(() async {
    await L.load('ru');
    if (File(library).existsSync()) return;
    final result = Process.runSync('bash', ['tool/build_tatham.sh']);
    expect(File(library).existsSync(), isTrue, reason: '${result.stderr}');
  });

  for (final mode in ['Pattern', 'Undead', 'Dominosa']) {
    testWidgets('$mode trims empty margins without shifting touch input', (
      t,
    ) async {
      t.view.physicalSize = const Size(360, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final board = find.byKey(const Key('board'));
      await t.runAsync(() async {
        await t.pumpWidget(
          MaterialApp(
            home: PuzzlesScreen(
              state: state,
              mode: mode,
              libraryPath: library,
              seed: 20261011,
            ),
          ),
        );
        for (var i = 0; i < 60 && board.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await t.pump(const Duration(milliseconds: 16));
        }
      });
      await t.pumpAndSettle();
      expect(board, findsOneWidget);
      PuzzlePainter painter() =>
          t
                  .widget<CustomPaint>(
                    find
                        .descendant(
                          of: board,
                          matching: find.byType(CustomPaint),
                        )
                        .first,
                  )
                  .painter!
              as PuzzlePainter;
      final before = painter();
      final viewport = before.viewport!;
      expect(viewport.height, lessThan(before.engineSize.h));
      final box = t.getRect(board);
      final fit = PuzzleViewport.fit(box.size, before.engineSize, viewport);
      final field = t.getSize(find.byKey(const Key('game-field')));
      final original = PuzzleViewport.fit(
        Size(field.width - 8, field.height - 8),
        before.engineSize,
      );
      expect(fit.scale, greaterThan(original.scale * 1.03));

      final engine = PuzzlesScreen.debugEngine!;
      final position = engine.statePos;
      Offset at(double x, double y) =>
          box.topLeft + fit.origin + Offset(x, y) * fit.scale;
      if (mode == 'Pattern') {
        final cell = before.frame.ops.whereType<OpRect>().firstWhere(
          (op) => op.colour == 4 && op.w > 4 && op.h > 4,
        );
        final x = cell.x + cell.w / 2;
        final y = cell.y + cell.h / 2;
        final p = at(x, y);
        final native = toEngine(
          p - box.topLeft,
          box.size,
          before.engineSize,
          viewport: viewport,
        );
        expect(native, (x: x.round(), y: y.round()));
        await t.tapAt(p);
        await t.pumpAndSettle();
      } else if (mode == 'Dominosa') {
        for (var r = 1; r <= 8 && engine.statePos == position; r++) {
          for (var c = 1; c <= 10 && engine.statePos == position; c++) {
            await t.tapAt(
              at(
                viewport.left + c * viewport.width / 11,
                viewport.top + r * viewport.height / 9,
              ),
            );
            await t.pumpAndSettle();
          }
        }
      } else {
        final outline = before.frame.ops
            .whereType<OpRect>()
            .where((op) => op.colour == 1)
            .reduce((a, b) => a.w * a.h > b.w * b.h ? a : b);
        for (var r = 0; r < 4 && engine.statePos == position; r++) {
          for (var c = 0; c < 4 && engine.statePos == position; c++) {
            await t.tapAt(
              at(
                outline.x + (c + .5) * outline.w / 4,
                outline.y + (r + .5) * outline.h / 4,
              ),
            );
            await t.pump();
            await t.tap(find.byKey(const Key('digit1')));
            await t.pumpAndSettle();
          }
        }
      }
      expect(
        engine.statePos,
        greaterThan(position),
        reason: 'the native board accepted a touch move',
      );
      expect(painter().viewport, viewport);
      expect(t.getRect(board), box);
      expect(t.takeException(), isNull);
    });
  }

  for (final mode in [
    'Map',
    'Inertia',
    'Flip',
    'Fifteen',
    'Net',
    'Slant',
    'Pearl',
    'Loopy',
    'Galaxies',
    'Slide',
    'Solo',
    'Keen',
  ]) {
    testWidgets('$mode fills the phone width with the actual board', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final board = find.byKey(const Key('board'));
      await t.runAsync(() async {
        await t.pumpWidget(
          MaterialApp(
            theme: appShellTheme(
              state,
              brightness: Brightness.light,
              templateOverride: UiTemplate.aurora,
            ),
            home: PuzzlesScreen(
              state: state,
              mode: mode,
              libraryPath: library,
              seed: 20261129,
            ),
          ),
        );
        for (var i = 0; i < 60 && board.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await t.pump(const Duration(milliseconds: 16));
        }
      });
      await t.pumpAndSettle();
      expect(board, findsOneWidget);
      PuzzlePainter painter() =>
          t
                  .widget<CustomPaint>(
                    find
                        .descendant(
                          of: board,
                          matching: find.byType(CustomPaint),
                        )
                        .first,
                  )
                  .painter!
              as PuzzlePainter;
      final viewport = painter().viewport!;
      expect(viewport.width, lessThan(painter().engineSize.w));

      for (final size in [const Size(390, 844), const Size(320, 640)]) {
        t.view.physicalSize = size;
        await t.pumpAndSettle();
        final paint = painter();
        final field = t.getRect(find.byKey(const Key('game-field')));
        final box = t.getRect(board);
        expect(paint.viewport, viewport);
        final fit = PuzzleViewport.fit(box.size, paint.engineSize, viewport);
        final old = PuzzleViewport.fit(
          Size(field.width - 8, field.height - 8),
          paint.engineSize,
        );
        expect(fit.scale, greaterThan(old.scale * 1.03));
        expect(box.width, closeTo(field.width - (mode == 'Slide' ? 4 : 8), 1));
        final ink = puzzleInkBounds(paint.frame, paint.engineSize, padding: 0)!;
        final left = box.left + fit.origin.dx + ink.left * fit.scale;
        final right = box.left + fit.origin.dx + ink.right * fit.scale;
        expect(left - field.left, lessThan(10));
        expect(field.right - right, lessThan(10));
        for (final spot in [
          Offset(
            viewport.center.dx.floorToDouble(),
            viewport.center.dy.floorToDouble(),
          ),
          Offset(
            viewport.left.ceilToDouble() + 2,
            viewport.top.ceilToDouble() + 2,
          ),
        ]) {
          final hit = toEngine(
            fit.origin + spot * fit.scale,
            box.size,
            paint.engineSize,
            viewport: viewport,
          );
          expect(hit, (x: spot.dx.round(), y: spot.dy.round()));
        }
      }
      expect(t.takeException(), isNull);
    });
  }
}
