import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/sudoku/modes.dart';
import 'package:psygames_flutter/games/sudoku/screen.dart';
import 'package:psygames_flutter/games/sudoku/variant_boards.dart';
import 'package:psygames_flutter/games/sudoku/variant_modes.dart';

import '../support/spatial_frame_capture.dart';

/// Кадры вариантов «Судоку» отдельными режимами: вход, первый и последний уровень.
/// Кадры — с --dart-define=WORLD_CAPTURE_DIR=/абсолютный/путь
const _out = String.fromEnvironment('WORLD_CAPTURE_DIR');

void main() {
  // loadString хранит Future прошлой пробы, в следующей он уже не завершится.
  setUp(rootBundle.clear);
  for (final mode in sudokuVariantModes) {
    testWidgets('sudoku-variant-${mode.name}', (t) async {
      final shots = SpatialFrameCapture(t, _out);
      await shots.prepare();
      for (final (size, look, level, auto, name) in const [
        (Size(402, 874), Brightness.light, 1, false, '1-entry-light'),
        (Size(402, 874), Brightness.light, 1, true, '2-game-light'),
        (Size(312, 730), Brightness.dark, sudokuVariantLevels, true, '4-dense-dark'),
      ]) {
        t.view.physicalSize = size;
        await shots.open(
          sudokuVariantRoute(mode),
          look,
          autoStart: auto,
          settle: false, // данные досок читаются по-настоящему, до них крутится ожидание
          initialPrefs: {
            'language': 'ru',
            'psygames_sudoku_${mode.name}_level___shared__': '$level',
          },
        );
        for (var i = 0; i < 60 && find.byType(SudokuBoardView).evaluate().isEmpty; i++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
          await t.pump(const Duration(milliseconds: 50));
        }
        await t.pump(const Duration(seconds: 1));
        expect(find.byType(SudokuBoardView), findsWidgets, reason: '${mode.name} $name');
        expect(t.takeException(), isNull);
        if (_out.isNotEmpty) await shots.save('variant-${mode.name}-$name');
      }
    });
  }
}
