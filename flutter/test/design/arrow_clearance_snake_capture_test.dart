import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/arrow_clearance/board.dart';
import 'package:psygames_flutter/games/arrow_clearance/levels.dart';
import 'package:psygames_flutter/games/arrow_clearance/screen.dart';
import 'package:psygames_flutter/shell/answer_feedback.dart';
import 'package:psygames_flutter/shell/game_hud.dart';
import 'package:psygames_flutter/shell/game_preset.dart';

import '../support/spatial_frame_capture.dart';

const _out = String.fromEnvironment('ARROW_EXIT_CAPTURE_DIR');
const _label = String.fromEnvironment(
  'ARROW_EXIT_CAPTURE_LABEL',
  defaultValue: 'after',
);

void main() {
  testWidgets('capture arrow exit on open, blocked, and dense boards', (
    t,
  ) async {
    final shots = SpatialFrameCapture(t, _out);
    await shots.prepare();
    final field = find.byKey(const Key('arrow-clearance-board'));
    Future<void> open(int level, Brightness brightness, Size size) async {
      t.view.physicalSize = size;
      await shots.open(
        arrowClearanceRoute,
        brightness,
        initialPrefs: {
          'psygames_arrow_clearance_level___shared__': '$level',
          if (_label == 'after') arrowClearanceLookKey: 'snakes',
        },
      );
      expect(field.hitTestable(), findsOneWidget);
      final hud = t.widget<GameHud>(find.byType(GameHud));
      expect(hud.items.first.value, '$level/100');
    }

    Offset center(ClearanceBoard board, int cell) {
      final (x, y) = board.position(cell);
      final rect = t.getRect(field);
      final unit = rect.width / board.width;
      return rect.topLeft + Offset((x + .5) * unit, (y + .5) * unit);
    }

    const phone = Size(402, 874);
    final board = clearanceLevels.first;
    await open(1, Brightness.light, phone);
    await shots.save('$_label-start');
    final occupancy = board.occupiedBy(board.all);
    final blocked = board.all.firstWhere(
      (id) => board.blocker(id, occupancy) != null,
    );
    final blocker = board.blocker(blocked, occupancy)!;
    await t.tapAt(center(board, board.ribbons[blocked].first));
    await t.pumpAndSettle();
    expect(t.widget<GameHud>(find.byType(GameHud)).items[1].value, '3');
    await t.pump(AnswerFeedback.hold);
    await t.pumpAndSettle();
    await shots.save('$_label-blocked');
    await t.tapAt(center(board, board.ribbons[blocker].first));
    await t.pump();
    await t.pump(const Duration(milliseconds: 210));
    if (_label == 'after') {
      await shots.save('$_label-exiting', settleArt: false);
    }
    await t.pumpAndSettle();
    expect(t.widget<GameHud>(find.byType(GameHud)).items[1].value, '2');

    for (final (name, theme) in [
      ('dense-light', Brightness.light),
      ('dense-dark', Brightness.dark),
    ]) {
      await open(100, theme, const Size(312, 690));
      expect(
        t.widget<GameHud>(find.byType(GameHud)).items[1].value,
        '${clearanceLevels.last.ribbons.length}',
      );
      await shots.save('$_label-$name');
    }
    if (_label == 'after') {
      await open(1, Brightness.light, phone);
      await shots.tap('game-pause');
      await shots.tap('pause-game-settings');
      final arrows = find.byKey(const Key('arrow-clearance-look-arrows'));
      await Scrollable.ensureVisible(t.element(arrows), alignment: .5);
      await t.pumpAndSettle();
      expect(arrows.hitTestable(), findsOneWidget);
      await shots.save('settings');
      await t.tap(arrows.hitTestable());
      await t.pumpAndSettle();
      await shots.tap('pause-resume');
      await shots.save('after-arrows-option');
      t.view.physicalSize = const Size(312, 690);
      await shots.open(
        arrowClearanceRoute,
        Brightness.dark,
        create: (state) {
          GamePreset.clear();
          return ArrowClearanceScreen(state: state);
        },
      );
      expect(field, findsNothing);
      final setupChoice = find.byKey(const Key('arrow-clearance-look-arrows'));
      await Scrollable.ensureVisible(
        t.element(setupChoice),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      await t.pumpAndSettle();
      expect(t.widget<ChoiceChip>(setupChoice).selected, isTrue);
      expect(setupChoice.hitTestable(), findsOneWidget);
      await shots.save('settings-before-start-dark-312');
    }
  }, skip: _out.isEmpty);
}
