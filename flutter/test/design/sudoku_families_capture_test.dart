import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/sudoku/rectangle_modes.dart';
import 'package:psygames_flutter/games/world_loops/families.dart';
import 'package:psygames_flutter/games/world_loops/mode.dart';
import 'package:psygames_flutter/games/world_loops/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/spatial_frame_capture.dart';

/// Семьи хаба «Судоку» в окне выбора; «Классика», крупный шрифт, арабский.
/// Кадры — с --dart-define=WORLD_CAPTURE_DIR=/абсолютный/путь
const _out = String.fromEnvironment('WORLD_CAPTURE_DIR');

void main() {
  for (final group in sudokuModeGroups) {
    testWidgets('семья ${group.titleKey} открывается из хаба', (t) async {
      final shots = SpatialFrameCapture(t, _out);
      await shots.prepare();
      for (final (size, look, name) in const [
        (Size(402, 874), Brightness.light, 'light'),
        (Size(312, 730), Brightness.dark, 'dark'),
      ]) {
        t.view.physicalSize = size;
        await shots.open('/games/sudoku-hub', look, autoStart: false);
        final card = find.byKey(ValueKey('hub-card-${group.routes.first}'));
        await t.scrollUntilVisible(
          card,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await t.pumpAndSettle();
        if (_out.isNotEmpty) await shots.save('hub-${group.titleKey}-$name');
        await t.tap(card.hitTestable());
        await t.pumpAndSettle();
        expect(find.text(L.t(group.titleKey)), findsWidgets);
        if (_out.isNotEmpty) await shots.save('family-${group.titleKey}-$name');
      }
    });
  }

  for (final rule in <WorldMode>{
    ...worldSudokuFamily,
    ...worldFieldFamily,
    ...worldShadeFamily,
    ...worldDigitFamily,
    ...worldRegionLogicFamily,
    ...worldLineLogicFamily,
    ...worldRectangleFamily,
  }) {
    testWidgets('${rule.slug}: «Классика», арабский, шрифт 1,5×', (t) async {
      final shots = SpatialFrameCapture(t, _out);
      await shots.prepare();
      await L.load('ar');
      addTearDown(() => L.load('ru'));
      t.view.physicalSize = const Size(312, 730);
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      GamePreset.set({'auto': '1'});
      await t.pumpWidget(
        RepaintBoundary(
          key: shots.frame,
          child: MaterialApp(
            theme: appShellTheme(
              state,
              brightness: Brightness.light,
              templateOverride: UiTemplate.classic,
            ),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery.withClampedTextScaling(
                minScaleFactor: 1.5,
                maxScaleFactor: 1.5,
                child: WorldLoopScreen(state: state, rule: rule),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final field = t.getRect(find.byKey(const ValueKey('world-loop-touch')));
      final s = t.state<WorldLoopScreenState>(find.byType(WorldLoopScreen));
      expect(
        field.width / worldExtent(rule, s.board).$1,
        greaterThanOrEqualTo(28),
      );
      // Кадр каждого экрана: числа и подписи смотрит глаз, а не проба.
      if (_out.isNotEmpty) await shots.save('classic-ar-${rule.slug}');
      expect(t.takeException(), isNull);
    });
  }
}
