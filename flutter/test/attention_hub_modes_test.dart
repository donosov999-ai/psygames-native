import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_mode_picker.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/profiles.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/suite_switch.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/sudoku_hub.dart';

const _hub = '/games/attention-conflict';
const _families = {
  'suite_stroop',
  'suite_arrows',
  'suite_stream',
  'suite_inhibition',
  'suite_decisions',
};

Finder _card(String route) => hubCard(route);
Finder _mode(String route) => find.byKey(ValueKey('hub-mode-$route'));
Finder _gear(String route) => find.byKey(ValueKey('hub-mode-settings-$route'));

Future<void> _hubReady(WidgetTester tester, Finder ready) async {
  await tester.runAsync(() async {
    for (var i = 0; i < 80 && ready.evaluate().isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 8));
      await tester.pump(const Duration(milliseconds: 30));
    }
  });
  await tester.pumpAndSettle();
  expect(ready, findsOneWidget);
}

Future<void> _tap(WidgetTester tester, Finder button) async {
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  expect(button.hitTestable(), findsOneWidget);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  late SharedState state;

  setUpAll(() => L.load('ru'));
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'kids',
      'psygames_prl_level_kids': '4',
      'psygames_prl_stars_kids': '{"1":2}',
      'psygames_bart_level_kids': '5',
      'psygames_bart_stars_kids': '{"1":3}',
    });
    state = await SharedState.open();
  });
  tearDown(GamePreset.clear);

  Future<NavigatorState> host(WidgetTester tester) async {
    final nav = GlobalKey<NavigatorState>();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(navigatorKey: nav, home: const Scaffold()),
    );
    return nav.currentState!;
  }

  Future<HubCardTap?> openHub(NavigatorState nav, {String? resume}) =>
      nav.push<HubCardTap>(
        MaterialPageRoute(
          builder: (_) {
            final hub = HybridApp.native[_hub]!(state);
            return resume == null
                ? hub
                : HubModeResume(route: resume, child: hub);
          },
        ),
      );

  Future<void> openGame(
    WidgetTester tester,
    NavigatorState nav,
    HubCardTap tap,
  ) async {
    final route = HybridApp.routeOf(tap.route)!;
    final page = HybridApp.native[route]!;
    GamePreset.set({
      ...HybridApp.queryOf(tap.route),
      ...tap.launchParams,
      'hubModePicked': '1',
      'hubLevelSetup': '1',
    });
    LevelLadder.newScreen();
    nav.push(MaterialPageRoute<void>(builder: (_) => page(state)));
    await tester.pumpAndSettle();
  }

  // 📍 793cf59e: карточки нет в общем списке раздела, есть только в двух раскладках.
  // Видно её или нет, решает экран, поэтому спрашиваем экран — у каждого профиля.
  testWidgets('🔴 «Рискни и сохрани» видна в разделе у каждого профиля', (tester) async {
    final profiles = (await tester.runAsync(Profiles.load))!.list;
    expect(profiles.length, greaterThan(10));
    final hidden = <String>[];
    for (final profile in profiles) {
      await state.set('psygames_active_profile', profile.id);
      final nav = await host(tester);
      final closed = openHub(nav);
      await _hubReady(tester, _card('/games/stroop'));
      await _tap(tester, _card('/games/roll-and-bank'));
      if (_mode('/games/roll-and-bank').evaluate().isEmpty) hidden.add(profile.id);
      nav.pop();
      await tester.pumpAndSettle();
      nav.pop();
      await tester.pumpAndSettle();
      await closed;
    }
    expect(hidden, isEmpty);
  });

  testWidgets(
    'четыре карточки; у всех 14 прежних режимов своя настройка и быстрый старт',
    (tester) async {
      final nav = await host(tester);
      final configured = HybridApp.native[_hub]!(state) as HubScreen;
      expect(configured.nativeModeSuites, _families);
      final suites = (await GameSuites.load())
          .where((s) => _families.contains(s.id))
          .toList();
      expect(suites.length, 5);
      expect(suites.expand((s) => s.modes).length, 14);
      final before = state.snapshot();
      for (final suite in suites) {
        final primary = suite.modes.first.route;
        for (final mode in suite.modes) {
          for (final quick in [false, true]) {
            final closed = openHub(nav);
            await _hubReady(tester, _card(primary));
            // «Долгий поток» лежит в «Стоп и запрет»: своей карточки у него больше нет.
            expect(
              find.text(L.t(suite.titleKey)),
              suite.id == 'suite_stream' ? findsNothing : findsOneWidget,
            );
            for (final sibling in suite.modes) {
              if (sibling.route == hubCardOf(primary)) continue;
              expect(
                find.byKey(ValueKey('hub-card-${sibling.route}')),
                findsNothing,
                reason: 'duplicate visible card',
              );
            }
            await _tap(tester, _card(primary));
            if (primary != hubCardOf(primary)) {
              await _tap(tester, _mode(primary));
            }
            expect(find.byType(HubModePicker), findsOneWidget);
            // Selecting a mode can leave the list scrolled below the preview.
            // Check what the player sees when returning to the top of the picker.
            final scroll = find.descendant(
              of: find.byKey(const Key('hub-family-setup-scroll')),
              matching: find.byType(Scrollable),
            ).first;
            tester.state<ScrollableState>(scroll).position.jumpTo(0);
            await tester.pumpAndSettle();
            expect(find.byKey(const Key('hub-mode-preview')), findsOneWidget,
                reason: '$primary ($mode)');
            expect(
              find.byKey(ValueKey('attention-family-example-$primary')),
              findsOneWidget,
            );
            expect(
              find.byKey(ValueKey('hub-family-trail-$primary')),
              findsOneWidget,
            );
            for (final sibling in suite.modes) {
              await tester.scrollUntilVisible(_mode(sibling.route), 100,
                  scrollable: scroll);
              expect(_mode(sibling.route), findsOneWidget);
              expect(_gear(sibling.route), findsOneWidget);
            }
            if (quick) {
              await _tap(tester, _mode(mode.route));
              await _tap(tester, find.byKey(const Key('hub-mode-play')));
            } else {
              await _tap(tester, _gear(mode.route));
            }
            final chosen = (await closed)!;
            expect(chosen.route, mode.route);
            expect(chosen.groupedMode, isTrue);
            expect(chosen.resumeMode, quick ? mode.route : primary);
            expect(chosen.launchParams, quick ? {'auto': '1'} : isEmpty);
            await openGame(tester, nav, chosen);
            expect(
              find.byType(GameSetupPreview),
              quick ? findsNothing : findsOneWidget,
            );
            expect(
              find.byType(LevelSetupTrail),
              quick ? findsNothing : findsOneWidget,
            );
            expect(
              find.byType(SuiteSwitch),
              findsNothing,
              reason: 'nested setup is for this mode, not a second picker',
            );
            if (!quick) {
              expect(
                find.byKey(const Key('game-start')).hitTestable(),
                findsOneWidget,
              );
            } else {
              expect(find.text(L.t('start')), findsNothing);
            }
            nav.pop();
            await tester.pumpAndSettle();
            GamePreset.clear();
          }
        }
      }
      expect(
        state.snapshot(),
        before,
        reason: 'visiting a home and starting a short round does not write progress',
      );
    },
  );

  testWidgets(
    'search can preselect a nested game; returning from settings restores that game row',
    (tester) async {
      final nav = await host(tester);
      const route = '/games/bart';
      final closed = openHub(nav);
      final search = find.byKey(const Key('hub-search'));
      await _hubReady(tester, search);
      await tester.enterText(search, 'BART');
      await tester.pumpAndSettle();
      expect(_card('/games/stroop'), findsNothing);
      await _tap(tester, _card('/games/prl'));
      expect(tester.widget<ListTile>(_mode(route)).selected, isTrue);
      await _tap(tester, _gear(route));
      final chosen = (await closed)!;
      await openGame(tester, nav, chosen);
      final trail = tester.widget<LevelSetupTrail>(
        find.byType(LevelSetupTrail),
      );
      expect(trail.current, 5);
      expect(trail.stars, {1: 3});

      nav.pop();
      await tester.pumpAndSettle();
      GamePreset.clear();
      final resumed = openHub(nav, resume: chosen.resumeMode);
      await _hubReady(tester, _mode(route));
      expect(tester.widget<ListTile>(_mode(route)).selected, isTrue);
      await _tap(tester, find.byTooltip(L.t('back')));
      expect(find.byType(HubModePicker), findsNothing);
      expect(_card('/games/prl'), findsOneWidget);
      nav.pop();
      await tester.pumpAndSettle();
      expect(await resumed, isNull);
    },
  );

  testWidgets(
    'mode map reads individual progress and replays without writing it',
    (tester) async {
      final nav = await host(tester);
      final closed = openHub(nav);
      const prl = '/games/prl', bart = '/games/bart';
      await _hubReady(tester, _card(prl));
      await _tap(tester, _card(prl));
      Finder trail(String route) =>
          find.byKey(ValueKey('hub-family-trail-$route'));
      expect(tester.widget<LevelSetupTrail>(trail(prl)).current, 4);
      await _tap(tester, _mode(bart));
      expect(trail(prl), findsNothing);
      final setup = tester.widget<LevelSetupTrail>(trail(bart));
      expect(setup.current, 5);
      expect(setup.stars, {1: 3});
      final before = state.snapshot();
      final node = find.descendant(of: trail(bart), matching: find.text('2'));
      await tester.ensureVisible(trail(bart));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        node,
        -100,
        scrollable: find.descendant(
          of: trail(bart),
          matching: find.byType(Scrollable),
        ),
      );
      await _tap(tester, node);
      expect(tester.widget<LevelSetupTrail>(trail(bart)).current, 2);
      await _tap(tester, find.byKey(const Key('hub-mode-play')));
      final tap = (await closed)!;
      expect(tap.route, bart);
      expect(tap.launchParams, {'auto': '1', 'menuReplayLevel': '2'});
      expect(state.snapshot(), before);
    },
  );
}
