// Opt-in runtime inventory. Unlike a route-registration check, this mounts
// the native destination and records the actual first frame after boot.
// flutter test test/design/catalog_game_home_audit_test.dart \
//   --dart-define=PSYGAMES_HOME_AUDIT_OUTPUT=/absolute/path/coverage.json
// Add PSYGAMES_HOME_AUDIT_WRAPPERS=true for the real card -> home -> board
// handoff with the host engine. PSYGAMES_HOME_AUDIT_START and
// PSYGAMES_HOME_AUDIT_PLACEMENT opt into starting a round and choosing its set.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/hub_group.dart';
import 'package:psygames_flutter/games/counting_hub/groups.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/search_hub/groups.dart';
import 'package:psygames_flutter/games/spatial_hub/groups.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/catalog_screen.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/hub_mode_home.dart';
import 'package:psygames_flutter/shell/hub_mode_picker.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/standalone_game_homes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/sudoku_hub.dart';

const _output = String.fromEnvironment('PSYGAMES_HOME_AUDIT_OUTPUT');
const _filter = String.fromEnvironment('PSYGAMES_HOME_AUDIT_ROUTE');
const _exerciseStarts = bool.fromEnvironment('PSYGAMES_HOME_AUDIT_START');
const _wrapperAudit = bool.fromEnvironment('PSYGAMES_HOME_AUDIT_WRAPPERS');
const _completePlacement = bool.fromEnvironment(
  'PSYGAMES_HOME_AUDIT_PLACEMENT',
);
const _openNativeMode = 'hubModePicked';

Object? _json(String file) => jsonDecode(File(file).readAsStringSync());
bool _matches(String route) =>
    _filter.isEmpty ||
    _filter.split(',').any((needle) => route.contains(needle));
typedef _Entry = ({
  Set<String> origins,
  Set<String> groupedAt,
  Set<String> nativeModeAt,
});

Iterable<(String, HubModeGroup)> _groups() => [
  for (final g in countingModeGroups) ('/games/counting-hub', g),
  for (final g in searchModeGroups) ('/games/search-hub', g),
  for (final g in spatialModeGroups) ('/games/spatial-hub', g),
  ('/games/words-hub', anagramHubGroup('nzt48')),
];

({Map<String, _Entry> entries, Set<String> hubs}) _inventory() {
  final hubsData = _json('assets/hubs.json') as Map<String, dynamic>;
  final hubs = (hubsData['hubs'] as Map<String, dynamic>).keys.toSet();
  final entries = <String, _Entry>{};
  void add(
    String route,
    String origin, {
    bool grouped = false,
    bool nativeMode = false,
  }) {
    if (hubs.contains(route)) return;
    final normalized = Uri.parse(route).toString();
    final e = entries.putIfAbsent(
      normalized,
      () => (origins: {}, groupedAt: {}, nativeModeAt: {}),
    );
    e.origins.add(origin);
    if (grouped) e.groupedAt.add(origin);
    if (nativeMode) e.nativeModeAt.add(origin);
  }

  for (final row in (_json('assets/catalog.json') as Map)['games'] as List) {
    add(row['route'] as String, 'catalog');
  }
  for (final hub in (hubsData['hubs'] as Map).entries) {
    for (final card in hub.value as List) {
      add(card['route'] as String, hub.key as String);
    }
  }
  for (final layout in (hubsData['layouts'] as Map).values) {
    for (final hub in (layout as Map).entries) {
      for (final route in hub.value as List) {
        add(route as String, hub.key as String);
      }
    }
  }
  for (final suite
      in (_json('assets/game_suites.json') as Map)['suites'] as List) {
    for (final m in suite['modes'] as List) {
      add(m['route'] as String, suite['id'] as String, grouped: true);
    }
  }
  for (final group in _groups()) {
    final (hub, g) = group;
    for (final route in g.routes) {
      add(
        route,
        hub,
        grouped: true,
        nativeMode: g.nativeHomes || g.nativeHomeRoutes.contains(route),
      );
    }
  }
  for (final former
      in _json('test/fixtures/outcome-canonical-145.json') as List) {
    add(former['route'] as String, 'canon:${former['number']}');
  }
  return (entries: entries, hubs: hubs);
}

void main() {
  if (_output.isEmpty) {
    test('manual runtime game home inventory', () {}, skip: true);
    return;
  }

  final inventory = _inventory();
  final rows = <Map<String, Object?>>[];
  final lib = File('build/tatham/${TathamEngine.libraryName}').absolute;
  setUpAll(() => L.load('ru'));
  setUpAll(() {
    if (_wrapperAudit) {
      expect(lib.existsSync(), isTrue, reason: 'Build the host Tatham engine first');
    }
    if (lib.existsSync()) TathamEngine.debugLibraryPath = lib.path;
  });
  tearDownAll(() => TathamEngine.debugLibraryPath = null);
  tearDown(() {
    GamePreset.clear();
    SessionReport.sink = null;
  });
  tearDownAll(() {
    File(_output).writeAsStringSync(
      const JsonEncoder.withIndent('  ')
          .convert({
            'catalogHubs': inventory.hubs.toList()..sort(),
            // Report the complete universe independently of active filters,
            // so consuming tools can reject an accidentally sampled run.
            'catalogRoutes': inventory.entries.keys.toList()..sort(),
            'routes': rows,
          }),
    );
  });

  if (_wrapperAudit) {
    for (final route in inventory.entries.keys.toList()..sort()) {
      if (_matches(route) &&
          (StandaloneGameHomes.all.contains(route) ||
              StandaloneGameHomes.isTathamCard(route))) {
        testWidgets('catalogue card to live board: $route', (tester) async {
          await _auditWrapper(
            tester,
            route,
            inventory.entries[route]!,
            inventory.hubs,
            rows,
          );
        });
      }
    }
    return;
  }

  for (final route in inventory.entries.keys.toList()..sort()) {
    if (!_matches(route)) continue;
    testWidgets('first screen: $route', (tester) async {
      final entry = inventory.entries[route]!;
      final dispatch = HybridApp.routeOf(route);
      final build = HybridApp.native[dispatch];
      final row = <String, Object?>{
        'route': route,
        'dispatch': dispatch,
        'origins': entry.origins.toList()..sort(),
        'groupedAt': entry.groupedAt.toList()..sort(),
        'nativeModeAt': entry.nativeModeAt.toList()..sort(),
        'standaloneWrapper':
            StandaloneGameHomes.all.contains(route) ||
            StandaloneGameHomes.isTathamCard(route),
      };
      rows.add(row);
      if (build == null) {
        row['surface'] = HybridApp.shell.containsKey(dispatch)
            ? 'shell'
            : 'no-native-game';
        return;
      }

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        uiTemplateKey: 'aurora_v1',
        'language': 'ru',
      });
      final state = await SharedState.open();
      final before = state.snapshot();
      var reports = 0;
      SessionReport.sink = (_) async {
        reports++;
      };
      LevelLadder.newScreen();
      GamePreset.set({
        ...HybridApp.queryOf(route),
        if (entry.origins.any((o) => inventory.hubs.contains(o)))
          'hubLevelSetup': '1',
        if (entry.nativeModeAt.isNotEmpty ||
            entry.groupedAt.any((o) => o.startsWith('suite_')))
          _openNativeMode: '1',
      });
      final screen = build(state);
      row['screen'] = screen.runtimeType.toString();
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            theme: appShellTheme(state, brightness: Brightness.light),
            home: AuroraGameScope(route: dispatch!, child: screen),
          ),
        );
        // Let real asset/platform futures and fake frame timers advance.
        // A live game's perpetual animations cannot use pumpAndSettle.
        for (var i = 0; i < 65; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 12));
          await tester.pump(const Duration(milliseconds: 35));
          // Don't classify a still-loading entry as a missing home.
          if (i >= 7 &&
              find.byType(CircularProgressIndicator).evaluate().isEmpty) {
            break;
          }
        }
      });
      await tester.pump();
      if (_completePlacement && route == '/games/pseudoword-echo') {
        await tester.runAsync(() async {
          final notice = find.byKey(const Key('echo-voice-warning'));
          for (var i = 0; i < 245 && notice.evaluate().isEmpty; i++) {
            final enabled = tester
                .widgetList<GameShell>(find.byType(GameShell))
                .any((shell) => shell.startAction?.onTap != null);
            if (enabled) break;
            await Future<void>.delayed(const Duration(milliseconds: 12));
            await tester.pump(const Duration(milliseconds: 20));
          }
        });
      }
      final previews = tester
          .widgetList<GameSetupPreview>(find.byType(GameSetupPreview))
          .toList();
      final preview = previews.isEmpty ? null : previews.first;
      final shellStarts = tester
          .widgetList<GameShell>(find.byType(GameShell))
          .where((shell) => shell.startAction != null)
          .toList();
      final legacyStarts = tester
          .widgetList<SetupScroll>(find.byType(SetupScroll))
          .where((setup) => setup.onStart != null && !setup.shellOwnsStart)
          .toList();
      row.addAll({
        'surface': 'rendered-native',
        'preview': preview == null
            ? 'none'
            : preview.art != null
                ? 'cover'
                : preview.fallback is Icon
                    ? 'icon'
                    : 'widget',
        'shellStart': shellStarts.any((s) => s.startAction!.onTap != null),
        'legacySetupStart': legacyStarts.isNotEmpty,
        'visibleStartLabel': find
            .text(L.t('start'))
            .hitTestable()
            .evaluate()
            .isNotEmpty,
        'horizontalMap': find
            .byKey(const Key('setup-level-trail'))
            .evaluate()
            .isNotEmpty,
        'loader': find.byType(CircularProgressIndicator).evaluate().isNotEmpty,
        'resultOnEntry': find.byType(LevelResult).evaluate().isNotEmpty,
        'sessionReportsBeforeStart': reports,
        'loadedLadder': LevelLadder.current?.gameId,
        'changedProgressKeysBeforeStart': [
          for (final e in state.snapshot().entries)
            if (RegExp(r'(_level_|_best_|_stars_)').hasMatch(e.key) &&
                before[e.key] != e.value)
              e.key,
        ],
      });
      final fault = tester.takeException();
      if (fault != null) row['initialRenderError'] = '$fault';
      expect(reports, 0, reason: 'Opening a home cannot complete a session');
      expect(
        row['changedProgressKeysBeforeStart'],
        isEmpty,
        reason: 'Opening a home cannot award stars or move the personal level',
      );
      if (_exerciseStarts && fault == null && shellStarts.length == 1) {
        final action = shellStarts.single.startAction!;
        final control = find.byKey(action.key);
        if (action.onTap == null ||
            control.hitTestable().evaluate().length != 1) {
          row['startResponse'] = 'unavailable';
          final notice = find.byKey(const Key('echo-voice-warning'));
          if (notice.evaluate().isNotEmpty) {
            row['visibleBlocker'] = tester
                .widgetList<Text>(
                  find.descendant(of: notice, matching: find.byType(Text)),
                )
                .map((text) => text.data)
                .whereType<String>()
                .toList();
          }
        } else {
          await tester.tap(control);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 360));
          if (_completePlacement) {
            row['placementChoices'] = await _chooseFirstStudySet(
              tester,
              control,
            );
          }
          row['startResponse'] = control.evaluate().isEmpty
              ? 'left-setup'
              : 'setup-or-specialist-gate';
          final startFault = tester.takeException();
          if (startFault != null) row['startError'] = '$startFault';
          expect(startFault, isNull);
        }
      }
      await tester.pumpWidget(const SizedBox());
      // Some platforms probe for a voice with a bounded timeout. Drain the
      // probe after unmounting so it cannot hide another route's result.
      await tester.pump(const Duration(milliseconds: 2200));
      final disposal = tester.takeException();
      if (disposal != null) row['disposalError'] = '$disposal';
      expect(fault, isNull);
      expect(disposal, isNull);
    });
  }
}

Future<int> _chooseFirstStudySet(WidgetTester tester, Finder start) async {
  final first = find.byKey(const Key('learning-start-group-0'));
  var choices = 0;
  for (var index = 0; index < 3; index++) {
    // A real language pack or system voice probe may still be loading.
    await tester.runAsync(() async {
      for (
        var i = 0;
        i < 80 && start.evaluate().isNotEmpty && first.evaluate().isEmpty;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await tester.pump(const Duration(milliseconds: 40));
      }
    });
    if (first.evaluate().isEmpty) return choices;
    await tester.ensureVisible(first);
    await tester.pump(const Duration(milliseconds: 320));
    await tester.tap(first.hitTestable());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 330));
    choices++;
  }
  return choices;
}

Future<void> _auditWrapper(
  WidgetTester tester,
  String route,
  _Entry entry,
  Set<String> hubs,
  List<Map<String, Object?>> rows,
) async {
  final levelId = StandaloneGameHomes.levelKey(route);
  final levelKey = SharedState.levelKey(levelId, 'nzt48');
  final starsKey = 'psygames_${levelId}_stars_nzt48';
  final group = _groups().where((g) => g.$2.routes.contains(route)).firstOrNull;
  final origin = group?.$1 ?? entry.origins.where(hubs.contains).firstOrNull;
  final row = <String, Object?>{
    'route': route,
    'hub': origin,
    'levelId': levelId,
  };
  rows.add(row);
  SharedPreferences.setMockInitialValues({
    'psygames_active_profile': 'nzt48',
    'language': 'ru',
    uiTemplateKey: 'aurora_v1',
    levelKey: '2',
    starsKey: '{"1":2}',
  });
  final state = await SharedState.open();
  final before = state.snapshot();
  var reports = 0;
  SessionReport.sink = (_) async {
    reports++;
  };
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final navKey = GlobalKey<NavigatorState>();
  String? catalogOpened;
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: navKey,
      theme: appShellTheme(state, brightness: Brightness.light),
      home: origin == null
          ? CatalogScreen(
              state: state,
              initialQuery: route,
              standaloneGameHomes: true,
              onOpen: (r) => catalogOpened = r,
            )
          : const Scaffold(),
    ),
  );
  final nav = navKey.currentState!;
  final hubResult = origin == null
      ? null
      : nav.push<HubCardTap>(
          MaterialPageRoute(
            builder: (_) => HybridApp.native[HybridApp.routeOf(origin)]!(state),
          ),
        );
  final cardRoute = hubCardOf(group?.$2.routes.first ?? route);
  final card = origin == null
      ? find.byWidgetPredicate(
          (w) =>
              w.key == ValueKey('catalog-tile-$route') ||
              w.key == ValueKey('catalog-row-$route'),
        )
      : find.byKey(Key('hub-card-$cardRoute'));
  await _waitUntilVisible(tester, card);
  await tester.ensureVisible(card);
  await tester.pumpAndSettle();
  await tester.tap(card.hitTestable());
  await tester.pumpAndSettle();
  if (find.byType(HubModePicker).evaluate().isNotEmpty) {
    await showHubMode(tester, route);
    final gear = find.byKey(Key('hub-mode-settings-$route'));
    if (gear.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        gear,
        90,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(gear);
    await tester.pumpAndSettle();
    await tester.tap(gear.hitTestable());
    await tester.pumpAndSettle();
  }
  final home = find.byType(HubModeHome);
  await _waitUntilVisible(tester, home);
  final settings = tester.widget<HubModeHome>(home);
  expect(settings.mode.route, route);
  expect(settings.mode.levelKey, levelId);
  final isPuzzle = StandaloneGameHomes.isTathamCard(route);
  Finder boardPreview(int level) => isPuzzle
      ? find.byKey(const Key('puzzle-setup-board'))
      : find.byKey(ValueKey('hub-field-${Uri.parse(route).path}-$level'));
  await _waitUntilVisible(tester, boardPreview(2));
  row['setupPreview'] = isPuzzle ? 'native-tatham' : 'native-flutter';
  expect(reports, 0);
  final map = find.byType(LevelSetupTrail);
  await _waitUntilVisible(tester, map);
  expect(tester.widget<LevelSetupTrail>(map).stars, {1: 2});
  final selected = tester.widget<LevelSetupTrail>(map).current;
  row['savedLevelShown'] = selected;
  expect(
    selected,
    2,
    reason: 'the shared home reads reached progress, not the default level',
  );
  final replay = find.byKey(const Key('level-node-1'));
  await tester.ensureVisible(replay);
  await tester.pumpAndSettle();
  await tester.tap(replay.hitTestable());
  await tester.pumpAndSettle();
  expect(tester.widget<LevelSetupTrail>(map).current, 1);
  await _waitUntilVisible(tester, boardPreview(1));
  expect(
    state.snapshot(),
    before,
    reason: 'looking at the home and picking a level are read-only',
  );
  final start = find.byKey(const Key('hub-mode-home-start'));
  await tester.tap(start.hitTestable());
  await tester.pumpAndSettle();
  final tapped = await hubResult;
  final target = tapped?.route ?? catalogOpened;
  expect(target, isNotNull);
  final dispatch = HybridApp.routeOf(target!);
  expect(dispatch, HybridApp.routeOf(route));
  final query = {...HybridApp.queryOf(target), ...?tapped?.launchParams};
  expect(query['auto'], '1');
  expect(query['menuReplayLevel'], '1');
  if (group != null) {
    expect(
      tapped?.resumeMode,
      cardRoute,
      reason:
          'gear + Start must return to the mini-hub with its prior checkmark',
    );
    row['resumeMode'] = tapped?.resumeMode;
  }
  row['launch'] = {'dispatch': dispatch, 'query': query};
  GamePreset.set({
    ...query,
    if (tapped?.groupedMode ?? false) _openNativeMode: '1',
    if (origin != null) 'hubLevelSetup': '1',
  });
  LevelLadder.newScreen();
  nav.push<void>(
    MaterialPageRoute(
      builder: (_) => AuroraGameScope(
        route: dispatch!,
        child: HybridApp.native[dispatch]!(state),
      ),
    ),
  );
  final board = find.byKey(Key(isPuzzle ? 'board' : 'game-field'));
  await _waitUntilVisible(tester, board);
  expect(tester.getSize(board).shortestSide, greaterThan(0));
  if (isPuzzle) {
    expect(
      tester.widget<PuzzlesScreen>(find.byType(PuzzlesScreen)).mode,
      StandaloneGameHomes.puzzleMode(route),
    );
    expect(find.byType(CustomPaint), findsWidgets);
  }
  final ladder = LevelLadder.current;
  expect(ladder?.gameId, levelId);
  expect(
    ladder?.level,
    1,
    reason: 'the running game must receive the selected replay',
  );
  expect(tester.widget<GameShell>(find.byType(GameShell)).startAction, isNull);
  expect(
    find.byType(GameSetupPreview),
    findsNothing,
    reason: 'Start must not open another home',
  );
  expect(state.get(levelKey), '2');
  expect(state.get(starsKey), '{"1":2}');
  expect(reports, 0);
  row['liveBoard'] = true;
  nav.pop();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  GamePreset.clear();
  if (origin != null) {
    nav.push<void>(
      MaterialPageRoute(
        builder: (_) {
          final hub = HybridApp.native[HybridApp.routeOf(origin)]!(state);
          final resume = tapped?.resumeMode;
          return resume == null
              ? hub
              : HubModeResume(route: resume, child: hub);
        },
      ),
    );
  }
  if (group == null) {
    await _waitUntilVisible(tester, card);
    row['returnedTo'] = 'catalogue-card';
  } else {
    final checked = find.byKey(Key('hub-mode-$cardRoute'));
    await _waitUntilVisible(tester, checked);
    expect(tester.widget<ListTile>(checked).selected, isTrue);
    row['returnedTo'] = 'mini-hub-checked-mode';
  }
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
}

Future<void> _waitUntilVisible(WidgetTester tester, Finder finder) async {
  await tester.runAsync(() async {
    for (var i = 0; i < 80 && finder.evaluate().isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 12));
      await tester.pump(const Duration(milliseconds: 35));
    }
  });
  await tester.pump();
  expect(finder, findsOneWidget);
}
