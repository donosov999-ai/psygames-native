import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/sudoku/levels.dart';
import 'package:psygames_flutter/games/sudoku/screen.dart';
import 'package:psygames_flutter/games/sudoku/trail_profile.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const profile = 'nzt48';
  const free = '/games/sudoku?mode=free';
  const junior = '/games/sudoku?mode=junior';
  late SudokuLevels legacy;
  setUpAll(() async {
    await L.load('ru');
    legacy = await SudokuLevels.load();
  });

  testWidgets(
    'the Sudoku editor changes only the route after the reached board',
    (t) async {
      final resolve = LevelTransition.resolve;
      addTearDown(() => LevelTransition.resolve = resolve);
      LevelTransition.resolve = (url) => HybridApp.native[HybridApp.routeOf(url)];
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': profile,
        SharedState.levelKey('sudoku', profile): '91',
      });
      final state = await SharedState.open();
      final store = TrailProfileScheduleStore(state, hub: '/games/sudoku');
      final before = (await t.runAsync(() => openSudokuTrail(state, legacy)))!;
      expect(
        before.roster!.routes,
        containsAll([
          free,
          junior,
          '/games/sudoku-classic',
          '/games/sudoku-fractal',
          '/games/sudoku-samurai',
          '/games/abc-second',
          '/games/nurikabe',
        ]),
      );
      expect(before.roster!.defaultGames, contains('/games/puzzles?mode=Tents'));
      expect(before.roster!.routes, isNot(contains('/games/sudoku')));
      await store.save(
        profile,
        TrailProfileScheduleState(selectedGames: [free, junior]),
      );
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          home: SudokuScreen(
            state: state,
            showLevelSetup: true,
            useAuthoredTrail: true,
          ),
        ),
      );
      final settings = find.byKey(const Key('hub-trail-settings'));
      Future<void> ready(Finder finder) async {
        await t.runAsync(() async {
          for (var i = 0; i < 70 && finder.evaluate().isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 12));
            await t.pump(const Duration(milliseconds: 36));
          }
        });
        expect(finder, findsOneWidget);
      }

      await ready(settings);
      expect(
        t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
        91,
      );
      await t.tap(settings);
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('trail-settings-cadence')), '2');
      final item = find.byKey(const ValueKey('trail-settings-game-$junior'));
      final list = find
          .descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(Scrollable),
          )
          .first;
      await t.scrollUntilVisible(item, 160, scrollable: list);
      await t.tap(item);
      await t.tap(find.byKey(const Key('trail-settings-apply')));
      await t.pumpAndSettle();
      await ready(settings);
      final after = (await t.runAsync(() => openSudokuTrail(state, legacy)))!;
      expect(after.settings!.selectedGames, {free});
      expect(after.settings!.levelsPerGame, 2);
      for (var position = 1; position <= 91; position++) {
        expect(
          after.levels.transitRow(position),
          before.levels.transitRow(position),
        );
      }
      expect(after.levels.transitRow(92)!['game'], free);
      expect(after.levels.transitRow(93)!['game'], free);
      expect(state.get(SharedState.levelKey('sudoku', profile)), '91');
    },
  );
}
