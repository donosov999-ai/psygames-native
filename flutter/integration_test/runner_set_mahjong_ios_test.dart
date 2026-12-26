import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/mahjong/model.dart' as mj;
import 'package:psygames_flutter/games/number_run/road_3d.dart';
import 'package:psygames_flutter/games/runner/mahjong_search_hud.dart';
import 'package:psygames_flutter/games/runner/road_theme.dart';
import 'package:psygames_flutter/games/runner/search_board_hud.dart';
import 'package:psygames_flutter/games/runner/set_search_road.dart';
import 'package:psygames_flutter/games/set_game/model.dart' as match;

import '../test/runner_set_mahjong_test.dart' show badSet;
import 'runner_culinary_ios_test.dart' show tap;
import 'runner_followup_ios_test.dart' show drive, result, seek;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('SET: real source deck, return a card, score all six tables', (
    tester,
  ) async {
    await openPilot(tester, 'set-game', waitForSteering: false);
    final hud = find.byType(SearchBoardHud);
    await until(tester, hud);
    final run = tester.widget<SearchBoardHud>(hud).run as SetSearchRoad;
    Future<void> visit(int id, {bool realtime = false}) async {
      await tap(tester, 'runner-set-row-${id ~/ run.columnCount}');
      await drive(tester, run, id % run.columnCount, realtime: realtime);
    }

    expect(key('runner-set-card-11'), findsOneWidget);
    final first = badSet(run.table);
    await visit(first.first, realtime: true);
    expect(run.picked, [first.first]);
    await visit(first.first);
    expect(run.picked, isEmpty);
    for (var table = 0; table < run.possible; table++) {
      final picks = table == 0 ? first : match.findAnySet(run.table)!;
      for (final id in picks) {
        await visit(id);
      }
      expect(run.reviewing, isTrue);
      expect(run.lastRight, table > 0);
      await seek(tester, run, () => !run.reviewing);
    }
    expect((run.hits, run.errors), (5, 1));
    await result(tester);
    expect(key('runner-set-result'), findsOneWidget);
  });

  testWidgets('Mahjong: real layers, blocked gate, undo and all 10 pairs', (
    tester,
  ) async {
    await openPilot(tester, 'mahjong', waitForSteering: false);
    final hud = find.byType(MahjongSearchHud);
    await until(tester, hud);
    final run = tester.widget<MahjongSearchHud>(hud).run;
    final road = find.byType(Road3d);
    expect(
      tester.widget<Road3d>(road).theme?.avatar,
      RunnerRoadAvatar.mahjongToken,
    );
    final [first, second] = run.deal.peelOrder.first;
    final foil = List.generate(
      run.tiles.length,
      (id) => id,
    ).firstWhere((id) => !mj.isFree(run.tiles, run.alive, id));

    Future<void> visit(int id, {bool realtime = false}) async {
      final page = id ~/ 5;
      if (page != run.page) await tap(tester, 'runner-mahjong-page-$page');
      await drive(tester, run, id % 5, realtime: realtime);
    }

    await tap(tester, 'плитка$first');
    expect(run.source, first);
    expect(
      tester.widget<Road3d>(road).avatarLabel,
      MahjongSearchHud.cargoFace(run),
    );
    await visit(foil, realtime: true);
    expect(run.blockers, isNotEmpty);
    expect(run.blockedAttempts, 1);
    expect(run.score, 0);
    await visit(second);
    expect(run.score, 1);
    await tap(tester, 'runner-mahjong-undo');
    expect(run.score, 0);
    for (final [a, b] in run.deal.peelOrder) {
      expect(mj.isFree(run.tiles, run.alive, a), isTrue);
      await tap(tester, 'плитка$a');
      expect(run.source, a);
      await visit(b);
    }
    expect(run.score, 10);
    await result(tester);
    expect(key('runner-mahjong-result'), findsOneWidget);
  });
}
