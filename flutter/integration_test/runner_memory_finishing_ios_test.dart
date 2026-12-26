import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/number_run/road_3d.dart';
import 'package:psygames_flutter/games/runner/memory_finishing_hud.dart';
import 'package:psygames_flutter/games/runner/memory_finishing_roads.dart';
import 'package:psygames_flutter/games/runner/road.dart';

import 'runner_followup_ios_test.dart' show drive, result, seek;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

Future<MemoryFinishingHud> open(WidgetTester tester, String slug) async {
  await openPilot(tester, slug, waitForSteering: false);
  final hud = find.byType(MemoryFinishingHud);
  await until(tester, hud);
  return tester.widget<MemoryFinishingHud>(hud);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Targets plays all ten timed fields via coloured gates and the centre tunnel',
    (tester) async {
      final run = (await open(tester, 'targets')).targets!;
      var bypasses = 0, doubles = 0, idle = false, first = true;
      for (var r = 0; r < 10; r++) {
        await seek(tester, run, () => run.showing);
        final field = run.stimulus!;
        expect(key('runner-targets-window'), findsOneWidget);
        final road = tester.widget<Road3d>(find.byType(Road3d));
        expect(road.avatarNumber, run.avatarSymbol);
        expect(road.avatarTint, TargetsRoad.rgbOf(field.roadMatchColor));
        expect(
          road.course.rows[run.road.nextRow].options[1],
          roadUnderpassAnswer,
        );
        final left = field.squares.first == field.roadMatchColor;
        final right = field.squares.last == field.roadMatchColor;
        if (left && right) doubles++;
        if (!left && !right && !idle) {
          final before = run.road.nextRow;
          await seek(tester, run, () => !run.showing);
          expect(
            run.road.nextRow,
            before,
            reason: 'idling never synthesizes a crossing',
          );
          idle = true;
        } else {
          final lane = right
              ? 2
              : left
              ? 0
              : 1;
          if (lane == 1) {
            expect(find.text('Тоннель'), findsOneWidget);
            bypasses++;
          }
          await drive(tester, run, lane, realtime: first);
          first = false;
        }
        expect(run.roundsCompleted, r + 1);
      }
      expect(idle, isTrue);
      expect(doubles, isPositive);
      expect(bypasses, isPositive);
      expect(run.bypasses, bypasses);
      expect(
        run.balance,
        9,
        reason: 'only deliberate routes give the arcade bonus',
      );
      expect(run.remainingLives, 4);
      await result(tester);
      expect(key('runner-targets-result'), findsOneWidget);
    },
  );

  testWidgets(
    'Mnemonics hides the authored row after departure and accepts five words in order',
    (tester) async {
      final run = (await open(tester, 'mnemonics')).mnemo!;
      final words = tester
          .widget<Text>(key('runner-mnemo-row'))
          .data!
          .split('  ·  ');
      expect(words, hasLength(5));
      expect(find.text('Вспомнить ряд'), findsOneWidget);
      await drive(tester, run, 1, realtime: true);
      expect(key('runner-mnemo-row'), findsNothing);
      expect(run.studiedWords, isEmpty);
      for (final word in words) {
        expect(key('runner-mnemo-accepted'), findsOneWidget);
        final lane = run.gates.indexOf(word);
        expect(lane, isNonNegative);
        await drive(tester, run, lane);
        expect(run.accepted.last, word);
      }
      expect(run.score, 5);
      expect(run.errors, 0);
      await result(tester);
      expect(find.textContaining('штраф 0 с'), findsOneWidget);
    },
  );
}
