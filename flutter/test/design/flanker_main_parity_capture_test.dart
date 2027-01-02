import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/choice_rt/model.dart';
import 'package:psygames_flutter/games/choice_rt/screen.dart';
import 'package:psygames_flutter/games/flanker/model.dart';
import 'package:psygames_flutter/games/flanker/screen.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';

import '../support/spatial_frame_capture.dart';

const _out = String.fromEnvironment('FLANKER_PARITY_CAPTURE_DIR');

class _LastDirection implements Random {
  @override
  double nextDouble() => .9;
  @override
  int nextInt(int max) => max - 1;
  @override
  bool nextBool() => true;
}

Finder _key(String id) => find.byKey(ValueKey(id));

Map<String, Object> _level(String id) => {
  'psygames_${id}_level___shared__': '5',
  'psygames_${id}_best___shared__': '5',
};

void main() {
  testWidgets(
    'Level 5: Flanker stays horizontal; Choice RT accepts up in block two',
    (t) async {
      final capture = SpatialFrameCapture(t, _out);
      await capture.prepare();
      t.view.physicalSize = const Size(312, 680);
      t.view.padding = const FakeViewPadding(top: 30, bottom: 17);
      addTearDown(LevelLadder.newScreen);

      LevelLadder.newScreen();
      await capture.open(
        '/games/flanker',
        Brightness.dark,
        autoStart: false,
        initialPrefs: _level('flanker'),
        create: (state) => FlankerScreen(state: state, rnd: Random(7)),
      );
      expect(LevelLadder.current!.level, 5);
      await t.tap(_key('game-start').hitTestable());
      await t.pump();
      await t.pump(const Duration(milliseconds: 1200));
      expect(FlankerDirection.values, [
        FlankerDirection.left,
        FlankerDirection.right,
      ]);
      final target = t.widget<Icon>(
        find.descendant(
          of: _key('flanker-stimulus'),
          matching: find.byType(Icon),
        ),
      );
      expect(target.icon, anyOf(Icons.arrow_back, Icons.arrow_forward));
      expect(_key('flanker-answer-up'), findsNothing);
      expect(_key('flanker-answer-down'), findsNothing);
      if (_out.isNotEmpty) {
        await capture.save('flanker-l5', pixelRatio: 1, settleArt: false);
      }
      final side = target.icon == Icons.arrow_back ? 'left' : 'right';
      await t.tap(_key('flanker-answer-$side').hitTestable());
      await t.pump();
      expect(_key('flanker-hit'), findsOneWidget);

      LevelLadder.newScreen();
      await capture.open(
        '/games/choice-rt',
        Brightness.dark,
        autoStart: false,
        initialPrefs: _level('choice_rt'),
        create: (state) => ChoiceRtScreen(state: state, rnd: _LastDirection()),
      );
      expect(LevelLadder.current!.level, 5);
      await t.tap(_key('game-start').hitTestable());
      await t.pump();
      expect(_key('choicert-answer-up'), findsNothing);
      var hitUp = false;
      for (var trial = 0; trial < 12; trial++) {
        ChoiceDirection? shown;
        for (var frame = 0; frame < 55 && shown == null; frame++) {
          await t.pump(const Duration(milliseconds: 50));
          shown = ChoiceDirection.values
              .where(
                (d) => _key('choicert-stim-${d.name}').evaluate().isNotEmpty,
              )
              .firstOrNull;
        }
        expect(shown, isNotNull);
        if (shown == ChoiceDirection.up && _out.isNotEmpty) {
          await capture.save(
            'choice-rt-l5-up',
            pixelRatio: 1,
            settleArt: false,
          );
        }
        await t.tap(_key('choicert-answer-${shown!.name}').hitTestable());
        await t.pump();
        expect(_key('choicert-hit'), findsOneWidget);
        if (shown == ChoiceDirection.up) {
          hitUp = true;
          break;
        }
        for (
          var frame = 0;
          frame < 20 &&
              _key('choicert-stim-${shown.name}').evaluate().isNotEmpty;
          frame++
        ) {
          await t.pump(const Duration(milliseconds: 50));
        }
      }
      expect(hitUp, isTrue);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}
