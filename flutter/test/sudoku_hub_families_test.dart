import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/authored_trails/existing_cards.dart';
import 'package:psygames_flutter/games/authored_trails/registry.dart';
import 'package:psygames_flutter/games/sudoku/hub_families.dart';
import 'package:psygames_flutter/games/world_loops/boards.dart';
import 'package:psygames_flutter/games/world_loops/catalogue.dart';
import 'package:psygames_flutter/games/world_loops/screen.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/hub_playlist.dart';
import 'package:psygames_flutter/shell/trail/hub_roster.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Решение Дениса 01.01.2027: в хабе «Судоку» 8 входов вместо 37. Всё судоку лежит в одной
/// карточке, головоломки — в пяти, и ни одна игра при этом не теряется.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final placed = [
    for (final sections in sudokuHubSections.values)
      for (final section in sections) ...section.routes,
  ];

  setUpAll(() async {
    await L.load('ru');
    LevelTransition.resolve = (url) =>
        HybridApp.native[HybridApp.routeOf(url)];
  });
  tearDownAll(() => LevelTransition.resolve = (_) => null);

  Future<SharedState> open() async {
    SharedPreferences.setMockInitialValues({
      'language': 'ru',
      'psygames_active_profile': 'free',
    });
    return SharedState.open();
  }

  test('каждая игра раздела лежит в одной карточке ровно один раз', () async {
    final state = await open();
    final roster = await HubTrailRoster.forHub(
      state: state,
      hubRoute: '/games/sudoku-hub',
      trailRoute: sudokuTrailCard.route,
      additional: [classicalSudokuCard, ...sudokuHubExtraCards],
      modeGroups: sudokuHubSources,
    );
    // Новый режим, забытый при раскладке, остался бы в тропе и пропал из хаба.
    // «Судоку Тэтхэма» входит в карту классики (#609).
    // Три чемпионатных судоку играются только отдельно: в тропы они не входят.
    final hubs = (await HubCardRoster.loadCatalog())['hubs'] as Map;
    final standalone = {
      for (final card in hubs['/games/sudoku-hub'] as List)
        if ((card as Map)['standaloneOnly'] == true) card['route'] as String,
    };
    expect(standalone, hasLength(3));
    final expected = {...roster.routes, ...standalone}.difference({
      '/games/puzzles?mode=Solo',
      '/games/sudoku-fractal-deep',
    });
    expect(placed.toSet().length, placed.length, reason: 'игра дважды');
    expect(expected.difference(placed.toSet()), isEmpty, reason: 'потеряны');
    expect(placed.toSet().difference(expected), isEmpty, reason: 'лишние');
    for (final route in placed) {
      expect(HybridApp.native[route], isNotNull, reason: route);
    }
  });

  test('всё, что зовётся судоку, лежит в «Судоку»', () {
    final elsewhere = {
      for (final MapEntry(key: family, value: sections)
          in sudokuHubSections.entries)
        if (family != 'sudoku')
          for (final section in sections) ...section.routes,
    };
    expect([
      for (final route in elsewhere)
        if (route.contains('sudoku')) route,
    ], isEmpty);
    final main = sudokuHubSections['sudoku']!.first.routes;
    expect(main, containsAll(['/games/sudoku-samurai', '/games/sudoku-fractal', '/games/sudoku?mode=towers']));
  });

  test('«Тропа пазлов» — все головоломки и все их уровни', () async {
    final state = await open();
    final trail = HubTrailKind.puzzles.build(state);
    final steps = await trail.load();
    final playlist = await HubPlaylist.load();
    final levels = <String, Set<int>>{};
    for (final step in steps) {
      (levels[step.rosterRoute!] ??= {}).add(step.level!);
      expect(LevelTransition.resolve(step.preview!.route), isNotNull);
    }
    expect(puzzleTrailRoutes.difference(levels.keys.toSet()), isEmpty, reason: 'нет в тропе');
    expect(levels.keys.toSet().difference(puzzleTrailRoutes), isEmpty, reason: 'лишние в тропе');
    for (final route in puzzleTrailRoutes) {
      expect(levels[route], playlist.levelsOf(route).toSet(), reason: route);
    }
    expect(steps.map((s) => s.id).toSet(), hasLength(steps.length));
    expect(steps.every((s) => !s.label.startsWith('/')), isTrue);
    // Новичка встречают маленькие поля, а кроссворд 10×10 ждёт в конце разминки (решение Дениса 01.01.2027).
    final order = {for (final step in steps) step.rosterRoute!}.toList();
    expect(order.take(3), ['/games/world-sheep-and-wolf', '/games/world-suguru', '/games/world-yin-yang']);
    expect(order.indexOf('/games/puzzles?mode=Pattern'), greaterThan(order.indexOf('/games/puzzles?mode=Tents')));
    for (final (route, side) in [(order[0], 4), (order[1], 5), (order[2], 5)]) {
      final mode = worldModes.singleWhere((mode) => mode.route == route);
      final board = worldBoards(mode).first;
      expect((board.grid.w, board.grid.h), (side, side), reason: route);
    }
  });

  testWidgets('тропа открывается, и первый уровень — «Овцы и волки» 4×4', (t) async {
    final state = await open();
    t.view.physicalSize = const Size(402, 874);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: HybridApp.native[HubTrailKind.puzzles.route]!(state)));
    for (var i = 0; i < 80 && find.byKey(const Key('authored-trail-start')).evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.byKey(const Key('authored-trail-start')), findsOneWidget);
    expect(find.text('Тропа пазлов'), findsWidgets);
    await t.tap(find.byKey(const Key('authored-trail-start')));
    final game = find.byType(WorldLoopScreen);
    for (var i = 0; i < 80 && game.evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(t.widget<WorldLoopScreen>(game).rule.route, '/games/world-sheep-and-wolf');
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
  });

  Future<void> hub(WidgetTester t, {double height = 1400}) async {
    final state = await open();
    t.view.physicalSize = Size(402, height);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: HybridApp.native['/games/sudoku-hub']!(state)));
    await t.pumpAndSettle();
  }

  List<String> cards() => [
    for (final e in find
        .byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('hub-card-'))
        .evaluate())
      (e.widget.key! as ValueKey<String>).value.substring(9),
  ];

  testWidgets('в хабе две тропы, забеги и шесть карточек в постоянном порядке', (t) async {
    await hub(t);
    expect(cards(), [
      sudokuTrailCard.route,
      HubTrailKind.puzzles.route,
      '/games/sudoku-hub-3d',
      for (final sections in sudokuHubSections.values) sections.first.routes.first,
    ]);
    expect(find.text('204'), findsOneWidget);
  });

  testWidgets('раздел отбирает игры, поиск видит всю карточку', (t) async {
    await hub(t);
    await t.tap(find.byKey(const ValueKey('hub-card-/games/sudoku-classic')));
    await t.pumpAndSettle();
    final samurai = find.byKey(const ValueKey('hub-mode-/games/sudoku-samurai'));
    final toroidal = find.byKey(const ValueKey('hub-mode-/games/world-sudoku-toroidal'));
    expect(samurai, findsOneWidget);
    await t.tap(find.byKey(const ValueKey('hub-mode-section-1')));
    await t.pumpAndSettle();
    expect(samurai, findsNothing);
    expect(toroidal, findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('hub-mode-search')), 'Самурай');
    await t.pumpAndSettle();
    expect(samurai, findsOneWidget);
    expect(toroidal, findsNothing);
  });

  testWidgets('двести режимов не строятся разом, но до последнего можно долистать', (t) async {
    await hub(t);
    await t.tap(find.byKey(const ValueKey('hub-card-/games/sudoku-classic')));
    await t.pumpAndSettle();
    int rows() => find.byType(ListTile).evaluate().length;
    expect(rows(), lessThan(60));
    final extra = find.byKey(const ValueKey('hub-mode-section-4'));
    await t.ensureVisible(extra);
    await t.pumpAndSettle();
    await t.tap(extra);
    await t.pumpAndSettle();
    expect(rows(), lessThan(60));
    final last = sudokuHubSections['sudoku']!.last.routes.last;
    final end = find.byKey(ValueKey('hub-mode-$last'));
    expect(end, findsNothing);
    await t.scrollUntilVisible(
      end,
      900,
      scrollable: find
          .descendant(of: find.byKey(const Key('hub-family-setup-scroll')), matching: find.byType(Scrollable))
          .first,
    );
    expect(end, findsOneWidget);
  });
}
