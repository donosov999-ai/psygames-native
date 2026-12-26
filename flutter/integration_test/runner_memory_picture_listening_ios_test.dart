import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/picture_pairs/screen.dart'
    show PairCardView;
import 'package:psygames_flutter/games/runner/hearing_road.dart';
import 'package:psygames_flutter/games/runner/picture_pairs_road_hud.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';

import 'runner_followup_ios_test.dart' show drive, result, seek;
import 'runner_hearing_road_ios_test.dart' as audio;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Listening Span uses two genuine three-word audio sequences, then physical gates',
    (tester) async {
      final run = await audio.open<ListeningSpanRoad>(tester, 'listening-span');
      for (var r = 1; r <= 2; r++) {
        expect(run.round, r);
        expect(key('runner-pilot-lane-0'), findsNothing);
        expect(run.question!.choices.toSet(), {'—'});
        final row = run.road.nextRow;
        await audio.heard(tester, run);
        expect(run.spokenCount, 3);
        expect(run.road.nextRow, row);
        final words = run.lines.map((line) => line.text).toList();
        final picks = r == 1 ? [words.last] : words;
        for (final word in picks) {
          final lane = run.question!.choices.indexOf(word);
          expect(lane, isNonNegative);
          await drive(tester, run, lane, realtime: r == 1);
        }
        expect(run.lastRoundCorrect, r == 2);
        expect(key('runner-pilot-lane-0'), findsNothing);
        await seek(
          tester,
          run,
          () => run.round > r || run.phase != RunnerPhase.running,
        );
      }
      expect(run.score, 1);
      expect(run.errors, 1);
      await result(tester);
      expect(find.textContaining('Раунды: 1/2 · Ошибки: 1'), findsOneWidget);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  testWidgets(
    'Picture Pairs shows the authored pictures, then opens exactly one closed card per gate',
    (tester) async {
      await openPilot(tester, 'picture-pairs', waitForSteering: false);
      final hud = find.byType(PicturePairsRoadHud);
      await until(tester, hud);
      final run = tester.widget<PicturePairsRoadHud>(hud).run;
      PairCardView face(int i) =>
          tester.widget<PairCardView>(key('runner-pairs-slot-$i'));
      expect(run.cardCount, 4);
      expect(run.boardKey, 'pictures/2/1');
      final symbols = [
        for (var i = 0; i < run.cardCount; i++) face(i).card.symbol,
      ];
      expect(symbols.toSet().length, 2);
      expect(key('runner-pilot-lane-0'), findsNothing);
      await seek(tester, run, () => !run.previewing);
      for (var i = 0; i < run.cardCount; i++) {
        expect(face(i).faceUp, isFalse);
        expect(face(i).onTap, isNull);
      }
      var first = true;
      final other = symbols.indexWhere((symbol) => symbol != symbols.first);
      for (final i in [0, other]) {
        await drive(tester, run, i, realtime: first);
        first = false;
        expect(face(i).faceUp, isTrue);
      }
      expect(run.errors, 1);
      await seek(tester, run, () => !run.settling);
      expect(face(other).faceUp, isFalse);
      for (final symbol in symbols.toSet()) {
        final before = run.score;
        for (final (i, card) in symbols.indexed) {
          if (card == symbol) await drive(tester, run, i);
        }
        await seek(tester, run, () => run.score > before);
      }
      expect(run.score, 2);
      expect(run.moves, 3);
      await result(tester);
      expect(find.textContaining('Ходы: 3 · Ошибки: 1'), findsOneWidget);
    },
  );
}
