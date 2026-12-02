// Opt-in runtime inventory. Unlike a route-registration check, this mounts
// the native destination and records the actual first frame after boot.
// flutter test test/design/catalog_game_home_audit_test.dart \
//   --dart-define=PSYGAMES_HOME_AUDIT_OUTPUT=/absolute/path/coverage.json
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/hub_group.dart';
import 'package:psygames_flutter/games/counting_hub/groups.dart';
import 'package:psygames_flutter/games/search_hub/groups.dart';
import 'package:psygames_flutter/games/spatial_hub/groups.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/standalone_game_homes.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _output = String.fromEnvironment('PSYGAMES_HOME_AUDIT_OUTPUT');
const _filter = String.fromEnvironment('PSYGAMES_HOME_AUDIT_ROUTE');
const _exerciseStarts = bool.fromEnvironment('PSYGAMES_HOME_AUDIT_START');
const _openNativeMode = 'hubModePicked';

Object? _json(String file) => jsonDecode(File(file).readAsStringSync());
typedef _Entry = ({
  Set<String> origins,
  Set<String> groupedAt,
  Set<String> nativeModeAt,
});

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
  for (final group in [
    for (final g in countingModeGroups) ('/games/counting-hub', g),
    for (final g in searchModeGroups) ('/games/search-hub', g),
    for (final g in spatialModeGroups) ('/games/spatial-hub', g),
    ('/games/words-hub', anagramHubGroup('nzt48')),
  ]) {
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
  setUpAll(() => L.load('ru'));
  tearDown(() {
    GamePreset.clear();
    SessionReport.sink = null;
  });
  tearDownAll(() {
    File(_output).writeAsStringSync(
      const JsonEncoder.withIndent('  ')
          .convert({'catalogHubs': inventory.hubs.toList(), 'routes': rows}),
    );
  });

  for (final route in inventory.entries.keys.toList()..sort()) {
    if (!route.contains(_filter)) continue;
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
            : (preview.art == null ? 'widget' : 'cover'),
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
        } else {
          await tester.tap(control);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 360));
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
