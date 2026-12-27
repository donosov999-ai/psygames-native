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
          {
            native: 7,
            tatham: 3,
            '/games/tower-product': 1,
            '/games/tower-minimax': 1,
          },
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

  for (final (card, old) in [
    ('/games/sudoku-classic', '/games/sudoku?mode=classic'),
    ('/games/sudoku-classic', '/games/puzzles?mode=Solo'),
    ('/games/sudoku?mode=junior', '/games/sudoku?mode=junior-size'),
    ('/games/cats', '/games/cats?mode=sizes'),
  ]) {
    testWidgets('$card has one map: $old is not a separate entry', (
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
      expect(find.byKey(ValueKey('hub-card-$old')), findsNothing);
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      final picker = find.byType(HubModePicker);
      if (picker.evaluate().isNotEmpty) {
        final menu = tester.widget<HubModePicker>(picker);
        expect(menu.initialRoute, card);
        expect(menu.options.map((mode) => mode.route), isNot(contains(old)));
        await tester.tap(find.byKey(const Key('hub-mode-play')));
        await tester.pumpAndSettle();
      }
      expect((await selected)?.route, card);
      // Прежний адрес жив: его держат закладки и сохранённые зарядки.
      expect(HybridApp.routeOf('$old&auto=1'), old);
    });
  }

  testWidgets('a returning player sees the map position on the card', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
      SharedState.levelKey('sudoku_junior', 'nzt48'): '8',
      SharedState.levelKey('cats', 'nzt48'): '9',
    });
    final state = await SharedState.open();
    tester.view.physicalSize = const Size(430, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: HybridApp.native['/games/sudoku-hub']!(state)),
    );
    final cats = find.byKey(const ValueKey('hub-card-/games/cats'));
    await tester.runAsync(() async {
      for (var i = 0; i < 80 && cats.evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 8));
        await tester.pump(const Duration(milliseconds: 30));
      }
    });
    await tester.pumpAndSettle();
    Finder level(Finder card, String n) =>
        find.descendant(of: card, matching: find.textContaining(n));
    expect(level(cats, '13'), findsOneWidget);
    expect(
      level(
        find.byKey(const ValueKey('hub-card-/games/sudoku?mode=junior')),
        '11',
      ),
      findsOneWidget,
    );
  });
}
