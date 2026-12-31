import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/domino_square/screen.dart';
import 'package:psygames_flutter/games/logical_fleet/model.dart'
    show fleetShapesRoute;
import 'package:psygames_flutter/games/logical_fleet/retrograde.dart'
    show fleetRetrogradeRoute;
import 'package:psygames_flutter/games/open_pairs/deals.dart';
import 'package:psygames_flutter/games/open_pairs/screen.dart';
import 'package:psygames_flutter/games/rectangle_count/deals.dart';
import 'package:psygames_flutter/games/rectangle_count/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final (route, id) in [
    (dominoSquareRoute, dominoSquareGameId),
    (dominoConstructionRoute, dominoConstructionGameId),
    (openPairsRoute, 'open_pairs'),
    (rectangleCountRoute, 'rectangle_count'),
    (fleetShapesRoute, 'logical_fleet_WW-246'),
    (fleetRetrogradeRoute, 'logical_fleet_WW-234'),
  ]) {
    testWidgets('exact level 10 in a trail preserves the personal $id draft', (
      t,
    ) async {
      SharedPreferences.setMockInitialValues({});
      addTearDown(GamePreset.clear);
      addTearDown(() => LevelLadder.onOutcome = null);
      final state = await SharedState.open();
      final store = SharedLevelStore(state);
      await store.writeStars(id, {1: 1});
      final resume = ResumeStore(state, id, 1);
      await resume.save({'level': 1, 'keep': true});
      final before = resume.peek();
      final fleetDraftKey =
          'psygames_logical_fleet_v1_${SharedState.progressProfile(state.activeProfile)}_${id.replaceFirst('logical_fleet_', '')}';
      const fleetDraft = '{"level":0,"cells":[1],"completed":[]}';
      if (route == fleetShapesRoute || route == fleetRetrogradeRoute) {
        await state.set(fleetDraftKey, fleetDraft);
      }
      final outcomes = <bool>[];
      LevelLadder.onOutcome = (won, lesson) => outcomes.add(won && !lesson);
      GamePreset.set({'lvl': '10', 'ladderGame': 'search'});
      await t.pumpWidget(MaterialApp(home: HybridApp.native[route]!(state)));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('game-start')), findsNothing);

      Future<void> tap(String key) async {
        await t.tap(find.byKey(ValueKey(key)).hitTestable());
        await t.pumpAndSettle();
      }

      if (route == dominoConstructionRoute) {
        for (final (a, b, x, y) in [
          (0, 6, 3, 1),
          (1, 2, 3, 3),
          (4, 5, 4, 4),
          (8, 9, 3, 4),
          (10, 16, 4, 1),
          (14, 20, 3, 2),
          (17, 23, 1, 1),
          (22, 28, 1, 2),
          (26, 27, 2, 2),
          (31, 32, 4, 2),
        ]) {
          await tap(
            x <= y
                ? 'domino-construction-stock-$x-$y'
                : 'domino-construction-stock-$y-$x',
          );
          if (x > y) await tap('domino-construction-flip');
          await tap('domino-construction-cell-$a');
          await tap('domino-construction-cell-$b');
        }
      } else if (route == dominoSquareRoute) {
        for (final (a, b, x, y) in [
          (6, 7, 2, 1),
          (15, 20, 4, 1),
          (0, 5, 3, 5),
          (4, 9, 5, 4),
          (18, 19, 5, 1),
          (23, 24, 4, 2),
          (12, 17, 5, 2),
          (11, 16, 4, 3),
        ]) {
          await tap(
            x < y ? 'domino-square-stock-$x-$y' : 'domino-square-stock-$y-$x',
          );
          if (x > y) await tap('domino-square-flip');
          await tap('domino-square-cell-$a');
          await tap('domino-square-cell-$b');
        }
      } else if (route == rectangleCountRoute) {
        for (final digit in '${rectangleCountCourse.last.answer}'.split('')) {
          await tap('rectangle-count-digit-$digit');
        }
      } else if (route == fleetShapesRoute) {
        for (final (row, col) in [
          (1, 0),
          (2, 0),
          (3, 0),
          (3, 1),
          (0, 3),
          (1, 2),
          (1, 3),
          (2, 3),
          (3, 5),
        ]) {
          await tap('fleet-$row-$col');
        }
        expect(state.get(fleetDraftKey), fleetDraft);
      } else if (route == fleetRetrogradeRoute) {
        for (final col in [0, 1, 2]) {
          await tap('fleet-4-$col');
        }
        expect(state.get(fleetDraftKey), fleetDraft);
      } else {
        final board = openPairsCourse.last;
        for (var i = 0; i < board.pictures.length; i++) {
          for (var j = i + 1; j < board.pictures.length; j++) {
            if (board.matches(i, j)) {
              await tap('open-pairs-card-$i');
              await tap('open-pairs-card-$j');
            }
          }
        }
      }
      expect(outcomes, [true]);
      expect(await store.readStars(id), {1: 1});
      expect(resume.peek(), before);
    });
  }
}
