import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/fixed_task.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/puzzles/sprite_atlas.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final lib = File('build/tatham/${TathamEngine.libraryName}').absolute.path;

  test(
    'all Slide levels accept the artwork and keep the native board',
    () async {
      final engine = TathamEngine.open(lib);
      final index = engine.indexOf('Slide');
      final rows = jsonDecode(
        File('assets/levels/spatial-trail.json').readAsStringSync(),
      ) as List;
      final tasks = rows.cast<Map<String, dynamic>>().where(
        (row) => row['track'] == 'Slide',
      );
      expect(tasks, hasLength(21));
      for (final task in tasks) {
        expect(
          engine.start(index, task['params'] as String, task['seed'] as int),
          isTrue,
        );
        final frame = PuzzleFrame.parse(engine.draw());
        expect(
          SlideArt.parse(frame, engine.size),
          isNotNull,
          reason: task['id'] as String,
        );
      }
    },
  );

  testWidgets(
    'warehouse board fills a narrow viewport and a drag can be undone',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(312, 700);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final board = find.byKey(const Key('board'));
      final painters = find.descendant(
        of: board,
        matching: find.byType(CustomPaint),
      );
      PuzzlePainter painter() => tester
          .widgetList<CustomPaint>(painters)
          .map((widget) => widget.painter)
          .whereType<PuzzlePainter>()
          .single;

      await tester.runAsync(() async {
        await L.load('ru');
        await tester.pumpWidget(
          MaterialApp(
            home: PuzzlesScreen(
              state: state,
              mode: 'Slide',
              libraryPath: lib,
              fixedTask: const FixedPuzzleTask(
                id: 'tatham/Slide/7x6m5#1',
                mode: 'Slide',
                params: '7x6m5',
                seed: 1,
                level: 1,
              ),
            ),
          ),
        );
        for (var i = 0; i < 100; i++) {
          await tester.pump(const Duration(milliseconds: 20));
          if (painters.evaluate().isNotEmpty &&
              painter().sprites.containsKey(PuzzlePiece.slideWood)) {
            break;
          }
          await Future<void>.delayed(const Duration(milliseconds: 15));
        }
      });
      await tester.pump();
      final initial = painter();
      expect(initial.slideArt, isNotNull);
      expect(initial.sprites[PuzzlePiece.slideWood], isNotNull);
      final rect = tester.getRect(board);
      void expectSideInsets(double screenWidth) {
        final bounds = tester.getRect(board);
        expect(bounds.left, closeTo(2, .01));
        expect(screenWidth - bounds.right, closeTo(2, .01));
        final art = painter().slideArt!;
        expect(
          bounds.width / bounds.height,
          closeTo(art.viewport.width / art.viewport.height, .001),
        );
      }

      expectSideInsets(312);
      final engine = PuzzlesScreen.debugEngine!;
      final before = engine.draw();
      final initialStatus = engine.statusText;
      List<Object> layout(SlideArt art) => [
        for (final cell in art.cells)
          (
            cell.rect,
            cell.wall,
            cell.target,
            cell.gate,
            cell.role == null,
            (cell.role ?? -1) >= 6,
            (cell.joins[0], cell.joins[1], cell.joins[2], cell.joins[3]),
          ),
      ];
      final initialPos = engine.statePos;
      final tile = initial.slideArt!.tile;
      final view = PuzzleViewport.fit(rect.size, engine.size, initial.viewport);
      Offset cell(int index) =>
          rect.topLeft +
          view.origin +
          Offset((index % 7 + 1) * tile, (index ~/ 7 + 1) * tile) * view.scale;
      await tester.dragFrom(cell(10), cell(12) - cell(10), touchSlopX: 0);
      await tester.pump();
      expect(engine.statePos, greaterThan(initialPos));
      expect(engine.draw(), isNot(equals(before)));
      await tester.tap(find.byIcon(Icons.undo).first);
      await tester.pump();
      expect(engine.statePos, initialPos);
      expect(engine.statusText, initialStatus);
      expect(layout(painter().slideArt!), layout(initial.slideArt!));

      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      expectSideInsets(390);

      final png = Platform.environment['KLOTSKI_PREVIEW'];
      if (png != null) {
        await tester.runAsync(() async {
          final image = await renderFrame(painter(), const Size(620, 540));
          try {
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            File(png).writeAsBytesSync(bytes!.buffer.asUint8List());
          } finally {
            image.dispose();
          }
        });
      }
    },
  );
}
