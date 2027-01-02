import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/authored_trails/registry.dart';
import 'package:psygames_flutter/games/schulte/trail_table.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/trail_settings.dart';
import 'support/game_clock_fake.dart';

void main() {
  for (final cadence in [1, 2]) {
    testWidgets(
      'Search launches Schulte first and rotates after $cadence level(s)',
      (t) async {
        useFakeGameClock(t);
        await L.load('ru');
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(390, 844);
        addTearDown(t.view.reset);
        final effects = LevelResult.effects;
        final resolve = LevelTransition.resolve;
        LevelTransition.resolve = (url) => HybridApp.native[HybridApp.routeOf(url)];
        LevelResult.effects = false;
        addTearDown(() {
          LevelResult.effects = effects;
          LevelTransition.resolve = resolve;
          GamePreset.clear();
        });
        SharedPreferences.setMockInitialValues({});
        final state = await SharedState.open();
        const kind = HubTrailKind.search;
        await t.pumpWidget(MaterialApp(home: kind.screen(state)));
        Future<void> ready(Finder target) async {
          await t.runAsync(() async {
            for (var i = 0; i < 60 && target.evaluate().isEmpty; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 10));
              await t.pump(const Duration(milliseconds: 25));
            }
          });
          expect(target, findsOneWidget);
        }

        final gear = find.byKey(const Key('hub-trail-settings'));
        await ready(gear);
        await t.pumpAndSettle();
        final table = SchulteTrailTable.all.first;
        expect(
          find.byKey(ValueKey('hub-trail-preview-task-${table.id}')),
          findsOneWidget,
        );
        await t.tap(gear);
        await t.pumpAndSettle();
        final cadenceField = find.byKey(const Key('trail-settings-cadence'));
        final games = await trailSettingsGames(t);
        // Все игры раздела, кроме забега «Поиск на ходу».
        expect(games, hasLength(42));
        expect(games.every((game) => game.value == true), isTrue);
        final keys = games.map((game) => game.key);
        expect(keys, containsAll(const [
          ValueKey('trail-settings-game-/games/visual-search?mode=hidden-scenes'),
          ValueKey('trail-settings-game-/games/visual-search?mode=pose-match'),
          ValueKey('trail-settings-game-/games/visual-search?mode=prime-addresses'),
        ]));
        expect(
          keys,
          contains(const ValueKey('trail-settings-game-/games/schulte')),
        );
        expect(
          keys,
          isNot(
            contains(
              const ValueKey('trail-settings-game-/games/search-runner'),
            ),
          ),
        );
        if (cadence == 2) {
          await t.enterText(cadenceField, '2');
          await t.pumpAndSettle();
        }
        await t.tap(find.byKey(const Key('trail-settings-apply')));
        await t.pumpAndSettle();
        expect(GamePreset.str('trailTask'), isEmpty);
        final saved = TrailProfileScheduleStore(
          state,
          hub: kind.host,
        ).read(state.activeProfile)!;
        expect(saved.levelsPerGame, cadence == 2 ? 2 : null);
        expect(saved.selectedGames, isNull);

        await t.tap(find.byKey(const Key('authored-trail-start')));
        await ready(find.byKey(const Key('клетка0')));
        await t.pump(const Duration(milliseconds: 400));
        expect(GamePreset.str('trailTask'), table.id);
        final board = table.deal();
        for (var n = 1; n <= 9; n++) {
          await t.tap(find.byKey(ValueKey('клетка${board.items.indexOf(n)}')));
          await t.pump();
        }
        final expected = cadence == 1
            ? 'visual-search/intro-one'
            : 'schulte/intro-4';
        for (
          var frame = 0;
          frame < 60 && GamePreset.str('trailTask') != expected;
          frame++
        ) {
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(GamePreset.str('trailTask'), expected);
        await ready(find.byKey(Key(cadence == 1 ? 'board' : 'клетка15')));
      },
    );
  }
}
