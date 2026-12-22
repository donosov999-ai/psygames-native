import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/size_ladder.dart';
import 'package:psygames_flutter/games/schulte/trail_table.dart';
import 'package:psygames_flutter/games/unified_trail/trail.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/standalone_game_homes.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _output = String.fromEnvironment('PSY_FULL_TRAIL_AUDIT_DIR');

String _canonicalAddress(String route) {
  final uri = Uri.parse(route);
  if (!uri.hasQuery) return uri.path;
  final query = Map.fromEntries(
    uri.queryParameters.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key)),
  );
  return '${uri.path}?${query.entries.map((e) => '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}').join('&')}';
}

/// Measures real loader/routing and the arguments passed through the real
/// Navigator. Guest bodies are probes, so this is not a game-completion test.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('inventory resolved Tatham levels, size tracks and Schulte source', () async {
    final lib = File('build/tatham/${TathamEngine.libraryName}').absolute;
    expect(lib.existsSync(), isTrue, reason: 'run tool/build_tatham.sh');
    final engine = TathamEngine.open(lib.path);
    await L.load('ru');
    await PuzzleModes.load();
    final rows = <Map<String, Object?>>[];
    for (final config in PuzzleModes.all.values) {
      final mode = config.engineName;
      final index = engine.indexOf(mode);
      expect(index, isNonNegative, reason: mode);
      for (final (kind, steps) in [
        (
          config.steps.isEmpty ? 'engine-presets' : 'bundled-ladder',
          resolveSteps(config, engine, index),
        ),
        ('size-ladder', puzzleSizeLadder(mode)),
        ('sudoku-counting-ladder', sudokuCountingTrailSteps(mode)),
      ]) {
        for (final (i, step) in steps.indexed) {
          rows.add({
            'route': '/games/puzzles?mode=${Uri.encodeComponent(mode)}',
            'kind': kind,
            'level': i + 1,
            'sourceId': step.templateKey,
            'params': step.params,
            'seed': step.seed,
          });
        }
      }
    }
    final schulte = [
      for (final row in SchulteTrailTable.all)
        {
          'route': SchulteTrailTable.route,
          'kind': 'authored-schulte-table',
          'level': row.level,
          'sourceId': row.id,
          'params': row.rules,
        },
    ];
    if (_output.isNotEmpty) {
      File('$_output/resolved-level-sources.json').writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert([...rows, ...schulte]),
      );
    }
    debugPrint(
      'LEVEL SOURCES: ${rows.length} Tatham rows (three distinct tracks); ${schulte.length} Schulte tables',
    );
  }, skip: _output.isEmpty);
  testWidgets('inventory actual unified trail entries and transition arguments', (
    t,
  ) async {
    final oldResolve = LevelTransition.resolve;
    final oldPreset = GamePreset.params;
    final oldRoute = GameRules.currentRoute;
    addTearDown(() {
      LevelTransition.resolve = oldResolve;
      GamePreset.set(oldPreset);
      GameRules.currentRoute = oldRoute;
    });
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
    });
    final state = await SharedState.open();
    final store = SharedLevelStore(state);
    final bundle = await HubCardRoster.loadCatalog();
    final cardsByRoute = <String, HubCard>{};
    final origins = <String, List<String>>{};
    void add(Map<String, dynamic> raw, String source) {
      final card = HubCard.fromJson(raw);
      cardsByRoute[card.route] = card;
      (origins[card.route] ??= []).add(source);
    }

    for (final entry in (bundle['hubs'] as Map).entries) {
      for (final row in entry.value as List) {
        add(row as Map<String, dynamic>, entry.key as String);
      }
    }
    for (final entry in (bundle['extra'] as Map).entries) {
      add(entry.value as Map<String, dynamic>, 'extra:${entry.key}');
    }
    final catalog =
        jsonDecode(File('assets/catalog.json').readAsStringSync()) as Map;
    final puzzleModes =
        jsonDecode(File('assets/puzzles/modes.json').readAsStringSync()) as Map;
    final native = HybridApp.native;
    final routerLookups = <String, String?>{};
    final guests = <String, Map<String, String>>{};
    late BuildContext host;
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            host = context;
            return const Scaffold(body: Text('Audit host'));
          },
        ),
      ),
    );
    LevelTransition.resolve = (address) {
      final nativeKey = HybridApp.routeOf(address);
      routerLookups[address] = nativeKey;
      if (nativeKey == null || !native.containsKey(nativeKey)) return null;
      return (_) {
        guests[address] = Map.of(GamePreset.params);
        return const Scaffold(body: Text('Audit guest'));
      };
    };
    final ladder = LevelLadder(gameId: 'unified_trail', store: store);
    Future<List<Map<String, Object?>>> probe() async {
      final steps = await loadUnifiedTrail(state);
      final records = <Map<String, Object?>>[];
      for (final (position, step) in steps.indexed) {
        final address = step.preview!.route;
        final card = cardsByRoute[address]!;
        final levelKey = card.levelKey ?? StandaloneGameHomes.levelKey(address);
        final outcome = step.play(host, state, ladder);
        await t.pumpAndSettle();
        final didPush = find.text('Audit guest').evaluate().isNotEmpty;
        final params = guests.remove(address);
        if (didPush) {
          Navigator.of(host).pop();
          await t.pumpAndSettle();
        }
        final result = await outcome;
        expect(
          result,
          didPush ? TransitOutcome.left : TransitOutcome.unavailable,
        );
        if (didPush) {
          expect(params?['trailTask'], step.id);
          expect(params?['auto'], '1');
        }
        records.add({
          'position': position + 1,
          'id': step.id,
          'route': address,
          'canonicalAddress': _canonicalAddress(address),
          'nameKey': card.nameKey,
          'sources': origins[address],
          'levelKey': levelKey,
          'nativeRoute': routerLookups[address],
          'selectorFallback':
              routerLookups[address] != null &&
              Uri.parse(address).hasQuery &&
              _canonicalAddress(routerLookups[address]!) !=
                  _canonicalAddress(address),
          'navigatorReachedProbe': didPush,
          'transitParams': params,
          'outcome': result.name,
        });
      }
      return records;
    }

    final initial = await probe();
    final ids = initial.map((r) => r['id']).toList();
    expect(ids, isNotEmpty);
    expect(
      ids.toSet(),
      hasLength(ids.length),
      reason: 'duplicate trail task IDs',
    );
    for (final row in initial.where(
      (r) => r['navigatorReachedProbe'] == true,
    )) {
      expect((row['transitParams'] as Map)['lvl'], '1');
    }
    for (final key in initial.map((r) => r['levelKey'] as String).toSet()) {
      await store.writeInt('$key.level', 7);
    }
    // Independent side-mode progress; these are synthetic local values.
    await state.set('psygames_sudoku_towers_step___shared__', '3');
    await state.set('psygames_sudoku_unequal_step___shared__', '4');
    final returning = await probe();
    expect(
      returning.map((r) => r['id']),
      ids,
      reason: 'same queue even with a changed personal level',
    );
    for (final row in returning.where(
      (r) => r['navigatorReachedProbe'] == true,
    )) {
      final level = switch (row['route']) {
        '/games/sudoku?mode=towers' => '3',
        '/games/sudoku?mode=unequal' => '4',
        '/games/sudoku?mode=killer' || '/games/sudoku?mode=free' => '1',
        _ => '7',
      };
      expect(
        (row['transitParams'] as Map)['lvl'],
        level,
        reason: '${row['route']}',
      );
    }
    final excluded = cardsByRoute.keys
        .where((route) => !routerLookups.containsKey(route))
        .toList();
    final data = {
      'hubs': (bundle['hubs'] as Map).length,
      'rawCards': origins.values.fold<int>(0, (n, v) => n + v.length),
      'uniqueCardRoutes': cardsByRoute.length,
      'rawRouteDuplicates': origins.entries
          .where((e) => e.value.length > 1)
          .map((e) => {'route': e.key, 'sources': e.value})
          .toList(),
      'excludedCardRoutes': excluded,
      'catalogCards': [
        for (final raw in catalog['games'] as List)
          {
            'id': raw['id'],
            'route': raw['route'],
            'nameKey': raw['nameKey'],
            'canonicalAddress': _canonicalAddress(raw['route'] as String),
            'nativeRoute': HybridApp.routeOf(raw['route'] as String),
            'sandbox': raw['sandbox'] == true,
            'mergedInto': raw['mergedInto'],
          },
      ],
      'puzzleModes': [
        for (final e in puzzleModes.entries)
          {
            'mode': e.key,
            'route':
                '/games/puzzles?mode=${Uri.encodeComponent(e.key as String)}',
            'parameterPresets': (e.value['steps'] as List?)?.length ?? 0,
          },
      ],
      'nativeKeys': native.keys.toList(),
      'initial': initial,
      'returning': returning,
      'returningSideModeSavedSteps': {
        '/games/sudoku?mode=towers': 3,
        '/games/sudoku?mode=unequal': 4,
      },
    };
    if (_output.isNotEmpty) {
      File('$_output/unified-runtime.json')
          .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(data));
    }
    final reached = initial
        .where((r) => r['navigatorReachedProbe'] == true)
        .length;
    debugPrint(
      'FULL TRAIL AUDIT: ${initial.length} exact entries; $reached native guest transitions; ${initial.length - reached} unavailable',
    );
  });
}
