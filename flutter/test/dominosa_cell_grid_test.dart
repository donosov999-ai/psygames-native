import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/board_surface.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_play_surface.dart';

import 'support/real_fonts.dart';

/// 🔴 «ДОМИНО»: ВИДНО, ГДЕ ЧЬЯ КЛЕТКА (отчёт 3a9402ab, 01.01.2027: «плохо выделяются клетки»).
/// Движок рисует числа на сплошной бумаге. Рамку получает каждая пустая клетка, а координаты
/// движка не меняются — по ним идут нажатия.
void main() {
  const frames = String.fromEnvironment('OUT');
  final library = '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}';
  final ready = File(library).existsSync();
  setUpAll(loadRoboto);

  PuzzleFrame fresh(TathamEngine engine) {
    expect(engine.start(engine.indexOf('Dominosa'), '3', 7), isTrue);
    return PuzzleFrame.parse(engine.draw());
  }

  test('рамка у каждой пустой клетки, поле и нажатия прежние', () {
    final engine = TathamEngine.openPlatform(path: library);
    final plain = fresh(engine);
    final styled = styleDominosaFrame(plain);
    final grid = styled.ops.whereType<OpPoly>().where((p) => p.fill == -1 && p.points.length == 8).toList();
    expect({for (final g in grid) '${g.points[0]},${g.points[1]}'}, hasLength(5 * 4), reason: 'набор 0–3 — поле 5×4');
    expect(styled.ops.where((op) => !grid.contains(op)).toList(), plain.ops, reason: 'остальной рисунок движка цел');
  }, skip: ready ? false : 'нет движка: tool/build_tatham.sh');

  for (final b in Brightness.values) {
    testWidgets('рамку видно на бумаге, ${b.name}', (tester) async {
      late Color paper;
      late Map<int, Color> colours;
      await tester.pumpWidget(MaterialApp(
        theme: applyUiTemplate(classicShellTheme(b), UiTemplate.aurora),
        home: AuroraGameScope(route: '/games/puzzles', child: Builder(builder: (context) {
          paper = GamePlaySurface.paperOf(context);
          colours = puzzleSurfaceColours(context, 'Dominosa');
          return const SizedBox();
        })),
      ));
      final line = colours.entries.singleWhere((e) => e.key != 0).value;
      double l(Color c) => c.computeLuminance() + .05;
      final ratio = l(line) > l(paper) ? l(line) / l(paper) : l(paper) / l(line);
      expect(ratio, greaterThan(1.35), reason: 'сетка должна читаться, но не спорить с числами');
      if (frames.isEmpty || !ready) return;
      tester.view..devicePixelRatio = 1..physicalSize = const Size(390, 330);
      addTearDown(tester.view.reset);
      final engine = TathamEngine.openPlatform(path: library);
      final plain = fresh(engine);
      for (final (name, frame) in [('bylo', plain), ('stalo', styleDominosaFrame(plain))]) {
        final key = GlobalKey();
        await tester.pumpWidget(RepaintBoundary(key: key, child: ColoredBox(color: paper, child: CustomPaint(
          size: const Size(390, 330),
          painter: PuzzlePainter(frame: frame, palette: engine.colours, engineSize: engine.size, background: paper, surfaceColours: colours, fontFamily: 'Roboto'),
        ))));
        await tester.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
          await File('$frames/$name-domino-${b.name}.png').writeAsBytes((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        });
      }
    });
  }
}
