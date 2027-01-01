import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/hub_mode_picker.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/sudoku_hub.dart';

/// SDK-03 (21.12.2026): на выборе «Небоскрёбы» и
/// «Неравенства» у каждого варианта — 1–2 строки, чем он отличается (наборы
/// досок / размер / лесенка / управление — правила внутри семьи одни и те же),
/// и видимый предпросмотр тем же механизмом `art`, что у остальных режимов.
/// У «Небоскрёбов» — короткий ВИЗУАЛЬНЫЙ пример правила: ряд 1→3→2, смотрим
/// от края, видны 1 и 3, двойку закрыла тройка.
void main() {
  setUpAll(() => L.load('ru'));

  Future<SharedState> openHub(
    WidgetTester tester,
    GlobalKey<NavigatorState> nav,
  ) async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'kids',
      'psygames_sudoku_towers_growth_step___shared__': '4',
      'psygames_puzzles_towers_level___shared__': '3',
      'psygames_sudoku_unequal_step___shared__': '5',
      'psygames_puzzles_unequal_level___shared__': '2',
    });
    final state = await SharedState.open();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: nav, home: const Scaffold()),
    );
    nav.currentState!.push<HubCardTap>(
      MaterialPageRoute(
        builder: (_) => HybridApp.native['/games/sudoku-hub']!(state),
      ),
    );
    return state;
  }

  Future<void> waitForTile(WidgetTester tester, Finder tile) async {
    await tester.runAsync(() async {
      for (var i = 0; i < 80 && tile.evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 8));
        await tester.pump(const Duration(milliseconds: 30));
      }
    });
    await tester.pumpAndSettle();
  }

  Future<HubModePicker> openPicker(
    WidgetTester tester,
    GlobalKey<NavigatorState> nav,
    String card,
  ) async {
    await openHub(tester, nav);
    final tile = find.byKey(ValueKey('hub-card-${sudokuHubCard(card)}'));
    await waitForTile(tester, tile);
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    final mode = find.byKey(ValueKey('hub-mode-$card'));
    await showHubMode(tester, card);
    await Scrollable.ensureVisible(tester.element(mode), alignment: .4);
    await tester.pumpAndSettle();
    await tester.tap(mode);
    await tester.pumpAndSettle();
    // Пример правила стоит над списком.
    await tester.drag(
      find.byKey(const Key('hub-family-setup-scroll')),
      const Offset(0, 4000),
    );
    await tester.pumpAndSettle();
    return tester.widget<HubModePicker>(find.byType(HubModePicker));
  }

  void expectDetailShown(WidgetTester tester, String route, HubModePicker picker) {
    final option = picker.options.singleWhere((mode) => mode.route == route);
    final detail = picker.details[route];
    expect(detail, isNotNull, reason: '$route без строки отличия');
    expect(detail, isNotEmpty, reason: '$route без строки отличия');
    expect(option.art, isNotNull, reason: '$route без предпросмотра');
    expect(find.text(detail!), findsOneWidget);
  }

  for (final (card, variants) in [
    (
      '/games/sudoku?mode=towers',
      {
        '/games/sudoku?mode=towers': 'sudokuHubDiffTowersNative',
        '/games/puzzles?mode=Towers': 'sudokuHubDiffTowersTatham',
      },
    ),
    (
      '/games/sudoku?mode=unequal',
      {
        '/games/sudoku?mode=unequal': 'sudokuHubDiffUnequalNative',
        '/games/puzzles?mode=Unequal': 'sudokuHubDiffUnequalTatham',
      },
    ),
  ]) {
    testWidgets('$card: every variant shows its difference and a preview', (
      tester,
    ) async {
      final nav = GlobalKey<NavigatorState>();
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final picker = await openPicker(tester, nav, card);
      expect(picker.options.map((mode) => mode.route),
          containsAll(variants.keys));
      for (final entry in variants.entries) {
        await showHubMode(tester, entry.key);
        expectDetailShown(tester, entry.key, picker);
        // Подпись — конкретная проверенная строка, а не любой текст:
        // отличия только про наборы досок, размер, лесенку и управление.
        expect(picker.details[entry.key], L.t(entry.value));
        expect(find.text(L.t(entry.value)), findsOneWidget);
        expect(L.t(entry.value), isNot(entry.value),
            reason: '${entry.value} не заведён в словаре');
      }
    });
  }

  testWidgets('Towers picker shows the visual 1→3→2 rule example', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final nav = GlobalKey<NavigatorState>();
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await openPicker(tester, nav, '/games/sudoku?mode=towers');

    const example = Key('towers-rule-example');
    expect(find.byKey(example), findsOneWidget);
    final node = tester.getSemantics(find.byKey(example));
    expect(node.label, L.t('sudokuTowersExampleA11y'));
    expect(node.label, isNot('sudokuTowersExampleA11y'),
        reason: 'строка не заведена в словаре — экран прочитает сам ключ');

    // Ряд 1→3→2: высота столбика равна его цифре.
    double barHeight(int index) =>
        tester.getSize(find.byKey(Key('towers-example-bar-$index'))).height;
    expect(barHeight(1), greaterThan(barHeight(2)));
    expect(barHeight(2), greaterThan(barHeight(0)));

    // Подсказка у края: видно две башни.
    expect(
      find.descendant(
        of: find.byKey(const Key('towers-example-clue')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );
    // Видимы 1 и 3, двойку закрыла тройка — помечена скрытой.
    expect(find.byKey(const Key('towers-example-hidden-2')), findsOneWidget);
    expect(find.byKey(const Key('towers-example-hidden-1')), findsNothing);
    expect(find.byKey(const Key('towers-example-hidden-3')), findsNothing);
    semantics.dispose();
  });

  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets('Towers picker fits a narrow screen ($brightness)', (
      tester,
    ) async {
      final nav = GlobalKey<NavigatorState>();
      tester.view.physicalSize = const Size(312, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'kids',
      });
      final state = await SharedState.open();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: nav,
          theme: ThemeData(
            brightness: brightness,
            colorScheme: ColorScheme.fromSeed(
              seedColor: Colors.indigo,
              brightness: brightness,
            ),
          ),
          home: const Scaffold(),
        ),
      );
      nav.currentState!.push<HubCardTap>(
        MaterialPageRoute(
          builder: (_) => HybridApp.native['/games/sudoku-hub']!(state),
        ),
      );
      final tile = find.byKey(
        ValueKey('hub-card-${sudokuHubCard('/games/sudoku?mode=towers')}'),
      );
      await waitForTile(tester, tile);
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.byType(HubModePicker), findsOneWidget);
      final mode = find.byKey(const ValueKey('hub-mode-/games/sudoku?mode=towers'));
      await Scrollable.ensureVisible(tester.element(mode), alignment: .4);
      await tester.pumpAndSettle();
      await tester.tap(mode);
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const Key('hub-family-setup-scroll')),
        const Offset(0, 4000),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('towers-rule-example')), findsOneWidget);
      expect(find.byType(HubModePicker), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
