import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/attention_controls.dart';
import 'package:psygames_flutter/shell/design_template.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + .05;
  final y = b.computeLuminance() + .05;
  return x > y ? x / y : y / x;
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('answer keys stay readable at 312 px (${brightness.name})', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(312, 730);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const signal = Color(0xFFEAB308);
      const left = Key('left'), right = Key('right');
      var picks = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: applyUiTemplate(
            classicShellTheme(brightness),
            UiTemplate.aurora,
          ),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: AttentionActionRow(
                physicalOrder: true,
                children: [
                  AttentionAction(
                    buttonKey: left,
                    label: 'Long answer label',
                    icon: Icons.arrow_back,
                    signal: signal,
                    onPressed: () => picks++,
                  ),
                  const AttentionAction(
                    buttonKey: right,
                    label: 'Save',
                    onPressed: null,
                    icon: Icons.savings_outlined,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final a = find.byKey(left), b = find.byKey(right);
      expect(tester.getCenter(a).dx, lessThan(tester.getCenter(b).dx));
      expect(tester.getSize(a).height, 56);
      expect(tester.getSize(b).height, 56);
      final style = tester.widget<FilledButton>(a).style!;
      expect(style.backgroundColor!.resolve({}), signal);
      expect(style.side!.resolve({}), BorderSide.none);
      expect(style.side!.resolve({WidgetState.focused})!.width, 2);
      expect(
        _contrast(style.foregroundColor!.resolve({})!, signal),
        greaterThanOrEqualTo(4.5),
      );
      final neutral = attentionControlTone(tester.element(b));
      expect(_contrast(neutral.ink, neutral.face), greaterThanOrEqualTo(4.5));
      final context = tester.element(a);
      BoxDecoration bevel(ButtonStyle buttonStyle, Set<WidgetState> states) =>
          (buttonStyle.backgroundBuilder!(
                context,
                states,
                const SizedBox(),
              ) as Ink).decoration!
              as BoxDecoration;
      final ready = bevel(style, {});
      final pressed = bevel(style, {WidgetState.pressed});
      expect(ready.gradient, isNot(pressed.gradient));
      expect(ready.border, isNotNull);
      for (final face in (ready.gradient! as LinearGradient).colors) {
        expect(
          _contrast(face, style.foregroundColor!.resolve({})!),
          greaterThanOrEqualTo(4.5),
        );
      }
      final neutralStyle = attentionControlStyle(context);
      final neutralGradient =
          bevel(neutralStyle, {}).gradient! as LinearGradient;
      expect(neutralGradient.colors.toSet().length, greaterThanOrEqualTo(3));
      for (final face in neutralGradient.colors) {
        expect(
          _contrast(face, neutralStyle.foregroundColor!.resolve({})!),
          greaterThanOrEqualTo(4.5),
        );
        if (brightness == Brightness.light) {
          expect(face.computeLuminance(), greaterThan(.60));
        }
      }
      expect(tester.widget<FilledButton>(b).onPressed, isNull);
      await tester.tap(a);
      expect(picks, 1);
      expect(tester.takeException(), isNull);
    });
  }
}
