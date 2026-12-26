import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/number_run/road_3d.dart';
import 'package:psygames_flutter/games/runner/road_theme.dart';
import 'package:psygames_flutter/games/runner/search_board_hud.dart';
import 'package:psygames_flutter/games/runner/search_board_roads.dart';

import 'runner_culinary_ios_test.dart' show tap;
import 'runner_followup_ios_test.dart' show drive, result, seek;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

Future<T> openSearch<T>(WidgetTester tester, String slug) async {
  await openPilot(tester, slug, waitForSteering: false);
  final hud = find.byType(SearchBoardHud);
  await until(tester, hud);
  final road = tester.widget<Road3d>(find.byType(Road3d));
  expect(road.theme?.avatar, RunnerRoadAvatar.scoutLens);
  return tester.widget<SearchBoardHud>(hud).run as T;
}

Future<void> visit(
  WidgetTester tester,
  SearchBoardRoad run,
  int id, {
  bool realtime = false,
}) async {
  final locations = [
    for (var row = 0; row < run.rowCount; row++)
      for (var col = 0; col < run.columnCount; col++)
        if (run.cellAt(row, col) == id) (row, col),
  ];
  final (row, col) = locations.single;
  final prefix = run is OddFindRoad ? 'odd' : 'diff';
  await tap(tester, 'runner-$prefix-row-$row');
  expect(run.question!.choices[col], run.cellName(row, col));
  await drive(tester, run, col, realtime: realtime);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Differences: paired source art and all six physical answers', (
    tester,
  ) async {
    final run = await openSearch<DifferencesRoad>(tester, 'find-differences');
    expect(key('runner-diff-stats'), findsOneWidget);
    final wrong = List.generate(
      run.original.length,
      (i) => i,
    ).firstWhere((i) => !run.differenceIds.contains(i));
    await visit(tester, run, wrong, realtime: true);
    expect(run.mistakes, 1);
    expect(run.found, isEmpty);
    for (var round = 0; round < run.possible; round++) {
      final all = run.differenceIds.toList();
      expect(all, hasLength(2));
      expect(run.comparison, hasLength(12));
      for (final difference in all) {
        await visit(tester, run, difference);
      }
      expect(run.lastRoundCleared, isTrue);
      expect(run.cleared, round + 1);
      await seek(tester, run, () => !run.reviewing);
    }
    await result(tester);
    expect(key('runner-diff-result'), findsOneWidget);
  });

  testWidgets('Odd One: first-level colours, one miss and five real grids', (
    tester,
  ) async {
    final run = await openSearch<OddFindRoad>(tester, 'kids-find');
    expect(key('runner-odd-stats'), findsOneWidget);
    expect(run.board.unique, isTrue);
    await visit(tester, run, (run.board.target + 1) % 9, realtime: true);
    expect(run.errors, 1);
    expect(run.score, 0);
    for (var board = 0; board < run.possible; board++) {
      expect(run.board.items, hasLength(9));
      await visit(tester, run, run.board.target);
      await seek(tester, run, () => !run.reviewing);
    }
    expect((run.score, run.errors), (5, 1));
    await result(tester);
    expect(key('runner-odd-result'), findsOneWidget);
  });
}
