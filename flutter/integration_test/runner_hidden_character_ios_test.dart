import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/hidden_character/screen.dart'
    show FacePainter;
import 'package:psygames_flutter/games/number_run/road_3d.dart';
import 'package:psygames_flutter/games/runner/hidden_character_road_hud.dart';

import 'runner_culinary_ios_test.dart' show tap;
import 'runner_followup_ios_test.dart' show drive, result;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Hidden: source faces, real question gates, final suspect', (
    tester,
  ) async {
    await openPilot(tester, 'hidden-character', waitForSteering: false);
    final hud = find.byType(HiddenCharacterRoadHud);
    await until(tester, hud);
    final run = tester.widget<HiddenCharacterRoadHud>(hud).run;
    final scene = find.byType(Road3d);
    expect(scene, findsOneWidget);
    final cameraScene = tester.state(scene);
    for (var i = 0; i < run.possible; i++) {
      final portrait = find.descendant(
        of: key('runner-hidden-suspect-$i'),
        matching: find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is FacePainter,
        ),
      );
      expect(
        (tester.widget<CustomPaint>(portrait).painter! as FacePainter).mask,
        run.deal.suspects[i],
      );
    }
    for (var i = 0; i < 3; i++) {
      await drive(tester, run, i, realtime: true);
      expect(run.deal.remaining.length, 8 >> (i + 1));
      expect(run.deal.asked, hasLength(i + 1));
      expect(key('runner-hidden-answer'), findsOneWidget);
      expect(tester.state(scene), same(cameraScene));
    }
    final target = run.deal.remaining.single;
    expect(run.picked, isNull);
    await drive(tester, run, target % 4, realtime: true);
    await result(tester);
    expect(run.picked, target);
    expect(run.stars, 3);
    expect(key('runner-hidden-result'), findsOneWidget);
  });

  testWidgets(
    'Hidden: the wrong guess ends immediately without extra chances',
    (tester) async {
      await openPilot(tester, 'hidden-character', waitForSteering: false);
      final hud = find.byType(HiddenCharacterRoadHud);
      await until(tester, hud);
      final run = tester.widget<HiddenCharacterRoadHud>(hud).run;
      final wrong = (run.deal.target + 1) % run.possible;
      await tap(tester, 'runner-hidden-row-${wrong ~/ 4}');
      expect(run.picked, isNull);
      await drive(tester, run, wrong % 4, realtime: true);
      await result(tester, win: false);
      expect(run.picked, wrong);
      expect(run.deal.asked, isEmpty);
      expect(run.stars, 0);
    },
  );
}
