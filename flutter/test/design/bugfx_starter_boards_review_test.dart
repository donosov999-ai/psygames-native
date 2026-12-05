import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/board_surface.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/shell/game_colors.dart';

// Review-only. Does not replace or insert any level in the shipped ladder.
const _proposals = [
  (
    mode: 'Mosaic',
    title: 'Мозаика',
    starts: ['3x3h0', '4x4h0', '5x5'],
    child: '3x3h0',
  ),
  (
    mode: 'Magnets',
    title: 'Магниты',
    starts: ['4x3de', '4x4de', '6x5de'],
    child: '3x2de',
  ),
  (
    mode: 'Pattern',
    title: 'Японский кроссворд',
    starts: ['5x5', '7x7', '10x10'],
    child: '4x4',
  ),
];
const _dir = String.fromEnvironment('BUGFX_REVIEW_DIR');
const _font = String.fromEnvironment('BUGFX_REVIEW_FONT');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('render the existing engine presets and review-only starter boards', () async {
    final dir = Directory(_dir);
    dir.createSync(recursive: true);
    await (FontLoader('Review')..addFont(
          Future.value(ByteData.sublistView(File(_font).readAsBytesSync())),
        ))
        .load();
    await PuzzleModes.load();
    final engine = TathamEngine.open(
      'build/tatham/${TathamEngine.libraryName}',
    );
    for (final (mode: mode, title: _, starts: starts, child: child)
        in _proposals) {
      final index = engine.indexOf(mode);
      for (final params in {...starts, child}) {
        for (var seed = 61202; seed < 61214; seed++) {
          expect(
            engine.start(index, params, seed),
            isTrue,
            reason: '$mode $params seed $seed',
          );
          expect(engine.status, 0);
          expect(
            engine.solve(),
            isTrue,
            reason: '$mode $params must have a solution',
          );
          expect(engine.status, 1);
        }
      }
    }

    for (final dark in [false, true]) {
      final brightness = dark ? Brightness.dark : Brightness.light;
      // Same Tatham contrast rule as GamePlaySurface.paperOf: the engine
      // always draws dark ink, so the night surface is still light paper.
      final paper = dark
          ? Color.lerp(Colors.white, GameColors.auroraDark.link, .13)!
          : GameColors.crystalBoard(GameColors.auroraLight, brightness).cell;
      final background = dark
          ? const Color(0xFF0D1929)
          : const Color(0xFFF9F3E6);
      final ink = dark ? Colors.white : const Color(0xFF18283C);
      Future<void> sheet({required bool child}) async {
        final width = child ? 870 : 900;
        final height = child ? 345 : 1630;
        final picture = ui.PictureRecorder();
        final canvas = Canvas(picture);
        canvas.drawColor(background, BlendMode.src);

        void label(
          String text,
          double x,
          double y,
          double size, {
          bool bold = false,
        }) {
          final p = TextPainter(
            text: TextSpan(
              text: text,
              style: TextStyle(
                color: ink,
                fontFamily: 'Review',
                fontSize: size,
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            textDirection: TextDirection.ltr,
            maxLines: 1,
          )..layout();
          p.paint(canvas, Offset(x, y));
          p.dispose();
        }

        void board(
          String mode,
          String params,
          int seed,
          double x,
          double y,
          double extent,
        ) {
          final index = engine.indexOf(mode);
          expect(
            engine.start(index, params, seed),
            isTrue,
            reason: '$mode $params',
          );
          final frame = PuzzleFrame.parse(engine.draw());
          final compact = mode == 'Pattern';
          final painter = PuzzlePainter(
            frame: frame,
            palette: engine.colours,
            engineSize: engine.size,
            background: paper,
            surfaceColours: puzzleBoardSurface(mode, paper, brightness),
            fontFamily: 'Review',
            compactRowClues: compact,
            viewport: compact
                ? puzzleInkBounds(
                    frame,
                    engine.size,
                    compactRowClues: true,
                    fontFamily: 'Review',
                  )
                : null,
          );
          canvas.save();
          canvas.translate(x, y);
          canvas.clipRect(Offset.zero & Size.square(extent));
          painter.paint(canvas, Size.square(extent));
          canvas.restore();
        }

        label(
          child
              ? 'Примеры детского старта'
              : 'Первые три ступени: сейчас и предложение',
          24,
          16,
          29,
          bold: true,
        );
        label(
          'PsyGames · референс на согласование, не изменение игры',
          25,
          55,
          17,
        );
        for (var m = 0; m < _proposals.length; m++) {
          final p = _proposals[m];
          if (child) {
            final x = 25.0 + m * 283;
            label(
              '${p.title} · ${p.child.split(RegExp('[hd]')).first}',
              x,
              87,
              17,
              bold: true,
            );
            board(p.mode, p.child, 61202, x, 115, 214);
            continue;
          }
          final current = resolveSteps(
            PuzzleModes.all[p.mode]!,
            engine,
            engine.indexOf(p.mode),
          );
          final y = 93.0 + m * 507;
          label(p.title, 24, y, 24, bold: true);
          for (var alternative = 0; alternative < 2; alternative++) {
            final row = y + 34 + alternative * 224;
            label(
              alternative == 0 ? 'Сейчас' : 'Предложение',
              25,
              row + 88,
              18,
              bold: true,
            );
            for (var n = 0; n < 3; n++) {
              final params = alternative == 0 ? current[n].params : p.starts[n];
              final x = 170.0 + n * 239;
              label('${n + 1} · $params', x + 7, row, 17);
              board(p.mode, params, 61202 + n, x, row + 25, 190);
            }
          }
        }
        final icon = await picture.endRecording().toImage(width, height);
        final png = (await icon.toByteData(format: ui.ImageByteFormat.png))!;
        File(
          '$_dir/${child ? 'kids' : 'before-after'}-${dark ? 'dark' : 'light'}.png',
        ).writeAsBytesSync(png.buffer.asUint8List());
        icon.dispose();
      }

      await sheet(child: false);
      await sheet(child: true);
    }
  }, skip: _dir.isEmpty || _font.isEmpty);
}
