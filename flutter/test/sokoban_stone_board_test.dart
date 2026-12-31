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
  final library = File('build/tatham/${TathamEngine.libraryName}')
      .absolute
      .path;
  test('stone art reads every fixed Sokoban board in the spatial trail', () {
    final engine = TathamEngine.open(library);
    final index = engine.indexOf('Sokoban');
    final tasks =
        (jsonDecode(File('assets/levels/spatial-trail.json').readAsStringSync())
                as List)
            .cast<Map<String, dynamic>>()
            .where((task) => task['track'] == 'Sokoban');
    expect(tasks, hasLength(21));
    for (final task in tasks) {
      final id = task['id'] as String;
      expect(
        engine.start(index, task['params'] as String, task['seed'] as int),
        isTrue,
        reason: id,
      );
      final art = SokobanArt.parse(
        PuzzleFrame.parse(engine.draw()),
        engine.size,
      );
      expect(art, isNotNull, reason: id);
      expect(
        art!.tiles.where((cell) => cell.marks.contains(SokobanMark.worker)),
        hasLength(1),
      );
    }
  });

  for (final (width, height, brightness) in [
    (312.0, 730.0, Brightness.light),
    (390.0, 844.0, Brightness.dark),
    (844.0, 500.0, Brightness.light),
  ]) {
    testWidgets(
      'stone board at ${width.toInt()} px shows a push onto a goal and undo',
      (tester) async {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = Size(width, height);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        SharedPreferences.setMockInitialValues({});
        final state = await SharedState.open();
        final board = find.byKey(const Key('board'));
        final paints = find.descendant(
          of: board,
          matching: find.byType(CustomPaint),
        );
        PuzzlePainter? painter() => tester
            .widgetList<CustomPaint>(paints)
            .map((paint) => paint.painter)
            .whereType<PuzzlePainter>()
            .singleOrNull;

        await tester.runAsync(() async {
          await L.load('ru');
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(brightness: brightness),
              home: PuzzlesScreen(
                state: state,
                mode: 'Sokoban',
                libraryPath: library,
                fixedTask: const FixedPuzzleTask(
                  id: 'tatham/Sokoban/10x8#2',
                  mode: 'Sokoban',
                  params: '10x8',
                  seed: 2,
                  level: 1,
                ),
              ),
            ),
          );
          for (var i = 0; i < 100; i++) {
            await tester.pump(const Duration(milliseconds: 20));
            if (painter()?.sprites.containsKey(PuzzlePiece.sokobanStone) ??
                false) {
              break;
            }
            await Future<void>.delayed(const Duration(milliseconds: 15));
          }
        });
        await tester.pump();
        final initial = painter()!;
        expect(initial.sokobanArt, isNotNull);
        expect(initial.sprites[PuzzlePiece.sokobanStone], isNotNull);
        final bounds = tester.getRect(board);
        final portrait = width < height;
        expect(initial.sokobanPortrait, portrait);
        expect(find.text(portrait ? '8×10' : '10×8'), findsOneWidget);
        expect(
          bounds.width / bounds.height,
          closeTo(portrait ? 8 / 10 : 10 / 8, .001),
        );
        if (portrait) expect(bounds.width / 8, greaterThan((width - 4) / 10));
        int onGoal(SokobanArt art) => art.tiles
            .where(
              (cell) => cell.marks.containsAll([
                SokobanMark.crate,
                SokobanMark.target,
              ]),
            )
            .length;
        final initialCount = onGoal(initial.sokobanArt!);
        await tester.tap(
          find.byKey(Key(portrait ? 'cursor-left' : 'cursor-down')),
        );
        await tester.pump();
        expect(onGoal(painter()!.sokobanArt!), initialCount + 1);
        await tester.tap(find.byIcon(Icons.undo).first);
        await tester.pump();
        expect(onGoal(painter()!.sokobanArt!), initialCount);

        if (portrait) {
          final art = initial.sokobanArt!;
          final worker = art.tiles
              .singleWhere((cell) => cell.marks.contains(SokobanMark.worker))
              .rect
              .center;
          final view = PuzzleViewport.fit(
            bounds.size,
            initial.engineSize,
            initial.viewport,
          );
          final goal = Offset(
            art.viewport.left + art.viewport.bottom - worker.dy - 2 * art.tile,
            art.viewport.top + worker.dx - art.viewport.left,
          );
          await tester.tapAt(bounds.topLeft + view.origin + goal * view.scale);
          await tester.pump();
          expect(onGoal(painter()!.sokobanArt!), initialCount + 1);
          await tester.tap(find.byIcon(Icons.undo).first);
          await tester.pump();
          expect(onGoal(painter()!.sokobanArt!), initialCount);
        }

        final path = Platform.environment['SOKOBAN_STONE_PREVIEW'];
        if (path != null && width == 390) {
          await tester.runAsync(() async {
            final image = await renderFrame(painter()!, const Size(480, 600));
            try {
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
            } finally {
              image.dispose();
            }
          });
        }
      },
    );
  }
}
