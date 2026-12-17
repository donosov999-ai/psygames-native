import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/hub_mode_picker.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => L.load('ru'));

  testWidgets(
    'Towers family has one hub card and preserves both progress tracks',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'kids',
        'psygames_sudoku_towers_step___shared__': '7',
        'psygames_puzzles_towers_level___shared__': '3',
      });
      final state = await SharedState.open();
      final saved = state.snapshot();
      final nav = GlobalKey<NavigatorState>();
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(navigatorKey: nav, home: const Scaffold()),
      );

      const native = '/games/sudoku?mode=towers';
      const tatham = '/games/puzzles?mode=Towers';
      for (final route in [native, tatham]) {
        final result = nav.currentState!.push<HubCardTap>(
          MaterialPageRoute(
            builder: (_) => HybridApp.native['/games/sudoku-hub']!(state),
          ),
        );
        final tile = find.byKey(const ValueKey('hub-card-$native'));
        await tester.runAsync(() async {
          for (var i = 0; i < 80 && tile.evaluate().isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 8));
            await tester.pump(const Duration(milliseconds: 30));
          }
        });
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('hub-card-$tatham')), findsNothing);
        expect(
          find.byKey(const ValueKey('hub-card-/games/puzzles?mode=Keen')),
          findsOneWidget,
        );
        await tester.ensureVisible(tile);
        await tester.tap(tile);
        await tester.pumpAndSettle();
        final picker = tester.widget<HubModePicker>(find.byType(HubModePicker));
        expect(
          {for (final mode in picker.options) mode.route: mode.level},
          {native: 7, tatham: 3},
        );
        await tester.tap(find.byKey(ValueKey('hub-mode-$route')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('hub-mode-play')));
        await tester.pumpAndSettle();
        final tap = (await result)!;
        expect(tap.route, route);
        expect(tap.groupedMode, isTrue);
        expect(HybridApp.native[HybridApp.routeOf(tap.route)], isNotNull);
      }
      expect(state.snapshot(), saved);
    },
  );

  for (final (card, intro) in [
    ('/games/sudoku-classic', '/games/sudoku?mode=classic'),
    ('/games/sudoku?mode=junior', '/games/sudoku?mode=junior-size'),
    ('/games/cats', '/games/cats?mode=sizes'),
  ]) {
    testWidgets('a new player is offered the size ladder from $card', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'kids',
      });
      final state = await SharedState.open();
      final nav = GlobalKey<NavigatorState>();
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(navigatorKey: nav, home: const Scaffold()),
      );
      final selected = nav.currentState!.push<HubCardTap>(
        MaterialPageRoute(
          builder: (_) => HybridApp.native['/games/sudoku-hub']!(state),
        ),
      );
      final tile = find.byKey(ValueKey('hub-card-$card'));
      await tester.runAsync(() async {
        for (var i = 0; i < 80 && tile.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 8));
          await tester.pump(const Duration(milliseconds: 30));
        }
      });
      await tester.pumpAndSettle();
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      final picker = tester.widget<HubModePicker>(find.byType(HubModePicker));
      expect(picker.initialRoute, intro);
      expect(
        picker.options.map((mode) => mode.route),
        containsAll([card, intro]),
      );
      await tester.tap(find.byKey(const Key('hub-mode-play')));
      await tester.pumpAndSettle();
      expect((await selected)?.route, intro);
      expect(HybridApp.routeOf('$intro&auto=1'), intro);
    });
  }
}
