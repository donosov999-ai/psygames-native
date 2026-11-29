import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/counting_hub/groups.dart';
import 'package:psygames_flutter/games/counting_hub/screen.dart';
import 'package:psygames_flutter/shell/hub_screen.dart' show HubCardTap;
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => L.load('ru'));

  late SharedState state;
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
      'psygames_puzzles_mosaic_level_nzt48': '3',
      'psygames_puzzles_pattern_level_nzt48': '5',
      'psygames_puzzles_palisade_stars_nzt48': '{"1":3}',
    });
    state = await SharedState.open();
  });

  Future<Future<HubCardTap?> Function()> mount(WidgetTester t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(navigatorKey: nav, home: const Scaffold()));
    return () => nav.currentState!.push<HubCardTap>(
      MaterialPageRoute(builder: (_) => CountingHubScreen(state: state)),
    );
  }

  Future<void> load(WidgetTester t) async {
    await t.runAsync(() async {
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 12));
        await t.pump(const Duration(milliseconds: 32));
        if (find.byKey(const Key('hub-search')).evaluate().isNotEmpty) break;
      }
    });
    await t.pumpAndSettle();
  }

  testWidgets(
    '14 displayed cards; all four grouped entries keep their original addresses',
    (t) async {
      final launch = await mount(t);
      final before = state.snapshot();
      for (final group in countingModeGroups) {
        for (final route in group.routes) {
          final chosen = launch();
          await load(t);
          expect(
            find.byWidgetPredicate(
              (w) =>
                  w is InkWell &&
                  w.key is ValueKey<String> &&
                  (w.key as ValueKey<String>).value.startsWith('hub-card-'),
            ),
            findsNWidgets(14),
          );
          for (final other in [
            '/games/counter',
            '/games/number-run',
            '/games/puzzles?mode=Tents',
            '/games/puzzles?mode=Light%20Up',
            '/games/puzzles?mode=Magnets',
          ]) {
            expect(find.byKey(Key('hub-card-$other')), findsOneWidget);
          }
          final groupCard = find.byKey(Key('hub-card-${group.routes.first}'));
          await t.ensureVisible(groupCard);
          await t.pumpAndSettle();
          await t.tap(groupCard);
          await t.pumpAndSettle();
          final mode = find.byKey(Key('hub-mode-$route'));
          expect(mode, findsOneWidget, reason: route);
          await t.tap(mode);
          await t.pumpAndSettle();
          await t.tap(find.byKey(const Key('hub-mode-play')));
          await t.pumpAndSettle();
          final value = await chosen;
          expect(value?.route, route);
          expect(value?.groupedMode, isTrue);
        }
      }
      expect(
        state.snapshot(),
        before,
        reason: 'the grouping must not rewrite levels or stars',
      );
    },
  );

  testWidgets('a search finds the nested game and reads its own level', (
    t,
  ) async {
    final launch = await mount(t);
    final chosen = launch();
    await load(t);
    await t.enterText(
      find.byKey(const Key('hub-search')),
      'Японский кроссворд',
    );
    await t.pumpAndSettle();
    final group = find.byKey(const Key('hub-card-/games/puzzles?mode=Mosaic'));
    expect(group, findsOneWidget);
    await t.tap(group);
    await t.pumpAndSettle();
    final pattern = find.byKey(
      const Key('hub-mode-/games/puzzles?mode=Pattern'),
    );
    final mosaic = find.byKey(const Key('hub-mode-/games/puzzles?mode=Mosaic'));
    expect(t.widget<ListTile>(pattern).selected, isTrue);
    expect(
      find.descendant(of: pattern, matching: find.text('ур. 5')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: mosaic, matching: find.text('ур. 3')),
      findsOneWidget,
    );
    await t.tap(find.byKey(const Key('hub-mode-play')));
    await t.pumpAndSettle();
    expect((await chosen)?.route, '/games/puzzles?mode=Pattern');
  });
}
