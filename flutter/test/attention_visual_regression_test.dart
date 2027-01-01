import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/cpt/model.dart';
import 'package:psygames_flutter/games/cpt/screen.dart';
import 'package:psygames_flutter/games/flanker/model.dart';
import 'package:psygames_flutter/games/flanker/screen.dart';
import 'package:psygames_flutter/shell/answer_feedback.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/game_colors.dart';

void main() {
  testWidgets('all five Flanker signals fit in a 312 px round', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(312, 730);
    addTearDown(tester.view.reset);
    const fieldKey = Key('flanker-test-field');
    const stimulusKey = Key('flanker-stimulus');
    final trial = flankerDemoTrials().firstWhere(
      (trial) => trial.kind == FlankerKind.incongruent,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              key: fieldKey,
              width: 264,
              height: 110,
              child: FlankerRow(
                trial: trial,
                gapPx: FlankerLevel.of(1).gapPx,
                centerColor: Colors.black,
              ),
            ),
          ),
        ),
      ),
    );
    final bounds = tester.getRect(find.byKey(fieldKey));
    final row = find.byKey(const Key('flanker-row'));
    final icons = find.descendant(of: row, matching: find.byType(Icon));
    expect(icons, findsNWidgets(5));
    for (final icon in icons.evaluate()) {
      final rect = tester.getRect(find.byWidget(icon.widget));
      expect(rect.left, greaterThanOrEqualTo(bounds.left - .01));
      expect(rect.right, lessThanOrEqualTo(bounds.right + .01));
    }
    expect(
      tester.getCenter(find.byKey(stimulusKey)).dx,
      closeTo(bounds.center.dx, .01),
    );
    expect(tester.getSize(find.byKey(stimulusKey)).width, 56);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'CPT neutral ink is readable; colour signal keeps its exact hue',
    (tester) async {
      final theme = classicShellTheme(Brightness.dark);
      late Color ink;
      late Color red;
      late Color surface;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) {
              ink = cptStimulusInk(context, StimColor.ink);
              red = cptStimulusInk(context, StimColor.red);
              surface = GameColors.of(context).cell;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(
        (ink.computeLuminance() + .05) / (surface.computeLuminance() + .05),
        greaterThan(4.5),
      );
      expect(red, const Color(0xFFE11D48));
    },
  );

  test('inline risk feedback keeps sound, haptics and standard hold', () {
    final delivery = const InlineAnswerFeedbackAdapter(keepInputHold: true)
        .adapt((picked: 'chance', correct: null, right: false));
    expect(delivery.center, isNull);
    expect(delivery.choice, isNull);
    expect(delivery.haptic, isTrue);
    expect(delivery.sound, isTrue);
    expect(delivery.blockInput, isTrue);
    expect(delivery.hold, AnswerFeedback.hold);
  });
}
