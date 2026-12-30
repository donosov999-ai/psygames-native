import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/world_loops/boards.dart';
import 'package:psygames_flutter/games/world_loops/catalogue.dart';
import 'package:psygames_flutter/games/world_loops/screen.dart';
import 'package:psygames_flutter/shell/aux_action.dart';

import '../support/spatial_frame_capture.dart';
import '../support/world_wrong.dart';

/// Съёмка чемпионатных режимов: вход, ход, ошибка, победа.
///
/// flutter test test/design/world_modes_capture_test.dart \
///   --dart-define=WORLD_CAPTURE_DIR=/абсолютный/путь
/// Часть списка: --dart-define=WORLD_CAPTURE_PART=0/3
const _out = String.fromEnvironment('WORLD_CAPTURE_DIR');
const _part = String.fromEnvironment('WORLD_CAPTURE_PART', defaultValue: '0/1');

/// Кнопка служебного ряда: под «Авророй» вместо значка стоит картинка.
Finder _service(IconData icon) =>
    find.byWidgetPredicate((w) => w is AuxAction && w.icon == icon);

void main() {
  final [part, of] = _part.split('/').map(int.parse).toList();
  for (final (i, mode) in worldModes.indexed) {
    if (i % of != part) continue;
    testWidgets('${mode.ww} ${mode.slug}', (t) async {
      final shots = SpatialFrameCapture(t, _out);
      await shots.prepare();
      Future<WorldLoopScreenState> open(
        Size size,
        Brightness look, {
        bool start = true,
        int level = 1,
      }) async {
        t.view.physicalSize = size;
        await shots.open(
          mode.route,
          look,
          autoStart: start,
          initialPrefs: {'psygames_${mode.gameId}_level___shared__': '$level'},
        );
        return t.state<WorldLoopScreenState>(find.byType(WorldLoopScreen));
      }

      Future<void> hint(WorldLoopScreenState s, int times) async {
        for (var k = 0; k < times && !s.won; k++) {
          await t.tap(_service(Icons.lightbulb_outline));
          await t.pump(const Duration(milliseconds: 20));
        }
        await t.pumpAndSettle();
      }

      const wide = Size(402, 874), narrow = Size(312, 730);
      final name = '${mode.ww.toLowerCase()}-${mode.slug}';
      await open(wide, Brightness.light, start: false);
      await shots.save('$name-1-entry-light');
      await t.tap(find.byKey(const Key('game-help-menu')).hitTestable());
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('game-lesson')).hitTestable());
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('lesson-next')));
      await t.pumpAndSettle();
      await shots.save('$name-6-lesson-light');
      var s = await open(wide, Brightness.light);
      final steps = mode.steps(s.board).length;
      await hint(s, steps ~/ 2);
      await shots.save('$name-2-move-light');
      await hint(s, steps);
      expect(s.won, isTrue);
      await shots.save('$name-3-victory-light');

      // Самая плотная доска на узком экране и видимая ошибка.
      s = await open(narrow, Brightness.dark, level: worldLevels(mode));
      await hint(s, mode.steps(s.board).length ~/ 2);
      await shots.save('$name-4-dense-dark');
      s = await open(narrow, Brightness.dark);
      final wrong = worldWrong(mode, s.board);
      if (wrong == null) return;
      unawaited(s.place(wrong)); // Ответ ждёт кадров, а кадры — пробу.
      await t.pumpAndSettle();
      expect(s.won, isFalse);
      await shots.save('$name-5-error-dark');
    }, skip: _out.isEmpty);
  }
}
