import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/flanker/model.dart';
import 'package:psygames_flutter/games/flanker/screen.dart';
import 'package:psygames_flutter/games/simon/model.dart' as simon;
import 'package:psygames_flutter/games/simon/screen.dart';

void main() {
  testWidgets('new target sizes fit in the same height and keep five arrows', (
    tester,
  ) async {
    for (final params in [
      FlankerLevel.of(15),
      for (var l = 1; l <= 3; l++) FlankerLevel.of(l, extended: true),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: FlankerRow(
                trial: flankerDemoTrials().last,
                gapPx: params.gapPx,
                targetSize: params.targetSize,
                centerColor: Colors.black,
              ),
            ),
          ),
        ),
      );
      final target = find.descendant(
        of: find.byKey(const Key('flanker-stimulus')),
        matching: find.byType(Icon),
      );
      expect(tester.widget<Icon>(target).size, params.targetSize);
      expect(find.byType(Icon), findsNWidgets(5));
      expect(tester.getSize(find.byType(FlankerRow)).height, 56);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Simon field stays fixed while the target shrinks', (
    tester,
  ) async {
    for (final size in [
      simon.SimonLevel.of(16).stimulusSize,
      for (var l = 1; l <= 3; l++)
        simon.SimonLevel.of(l, extended: true).stimulusSize,
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                child: SimonStimulus(
                  trial: simon.simonDemoTrials().last,
                  stimulusSize: size,
                ),
              ),
            ),
          ),
        ),
      );
      final target = find.byKey(const Key('simon-stimulus-right'));
      expect(tester.getSize(target), Size(size, size));
      expect(tester.getSize(find.byType(SimonStimulus)), const Size(320, 160));
      expect(tester.takeException(), isNull);
    }
  });
}
