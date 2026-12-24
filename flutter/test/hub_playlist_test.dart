import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/attention_trail/inventory.dart';
import 'package:psygames_flutter/games/counting_hub/groups.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/spatial_hub/groups.dart';
import 'package:psygames_flutter/games/sudoku/junior.dart';
import 'package:psygames_flutter/games/sudoku/levels.dart';
import 'package:psygames_flutter/games/sudoku/modes.dart';
import 'package:psygames_flutter/games/sudoku/trail_profile.dart';
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hub_trail_setup.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/hub_playlist.dart';
import 'package:psygames_flutter/shell/trail/hub_roster.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 🔴 ПЛЕЙЛИСТ ХАБОВ СНИМАЕТСЯ С ЭКРАНОВ, А НЕ ВЕДЁТСЯ РУКАМИ.
///
/// Обновить после новой игры, режима или уровней (нужен собранный движок головоломок):
///   WRITE=1 flutter test test/hub_playlist_test.dart
const _write = 'WRITE';

/// Потолок лестницы «без конца» (`LevelLadder.maxLevel` по умолчанию 999, у Шульте 981).
const _open = 900;

String get _library =>
    '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}';

Future<SharedState> _state() async =>
    SharedState(await SharedPreferences.getInstance());

Future<Set<String>> _hubRoutes(SharedState state, String hub) async =>
    (await HubTrailRoster.forHub(
      state: state,
      hubRoute: hub,
      trailRoute: '',
      suiteIds: switch (hub) {
        '/games/attention-conflict' => attentionHubModeSuites,
        '/games/span' => const {'suite_positions'},
        _ => const {},
      },
      modeGroups: switch (hub) {
        '/games/spatial-hub' => spatialModeGroups,
        '/games/counting-hub' => countingModeGroups,
        _ => const <HubModeGroup>[],
      },
    )).routes;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    rootBundle.clear();
  });

  testWidgets('плейлист совпадает с играми, режимами и уровнями хабов', (
    tester,
  ) async {
    final state = (await tester.runAsync(_state))!;
    final hubs =
        ((jsonDecode(File('assets/hubs.json').readAsStringSync())
                    as Map)['hubs']
                as Map)
            .keys
            .cast<String>();
    final engine = File(_library).existsSync();
    // Боковые режимы Судоку при переходе открывают главную лестницу, а их
    // ступени лежат в их же данных.
    final side = (await tester.runAsync(SideModes.load))!;
    final kids = (await tester.runAsync(KidsBoards.load))!;
    final sideLevels = {
      '/games/sudoku?mode=towers': side.authoredSteps(SideMode.towers),
      '/games/sudoku?mode=unequal': side.authoredSteps(SideMode.unequal),
      '/games/sudoku?mode=killer': side.authoredSteps(SideMode.killer),
      '/games/sudoku?mode=free': side.authoredSteps(SideMode.free),
      '/games/sudoku?mode=junior': kids.steps.length,
    };
    final measured = <String, int?>{};
    final silent = <String>[], unmeasured = <String>[];
    final reportError = FlutterError.onError;
    addTearDown(() {
      FlutterError.onError = reportError;
      LevelLadder.onLoad = null;
      GamePreset.set(const {});
    });
    for (final hub in hubs) {
      final routes = (await tester.runAsync(() => _hubRoutes(state, hub)))!;
      for (final route in routes) {
        if (measured.containsKey(route)) continue;
        if (sideLevels[route] case final last?) {
          measured[route] = last;
          continue;
        }
        final uri = Uri.parse(route);
        final puzzle = uri.path == '/games/puzzles';
        if (puzzle && !engine) {
          unmeasured.add(route);
          continue;
        }
        final build = HybridApp.native[HybridApp.routeOf(route)];
        expect(build, isNotNull, reason: '$route: нет экрана');
        LevelLadder? ladder;
        LevelLadder.onLoad = (opened) => ladder ??= opened;
        // Экран открыт ради лестницы; ошибки вёрстки ловят пробы самой игры.
        FlutterError.onError = (_) {};
        GamePreset.set({
          ...uri.queryParameters,
          'auto': '1',
          'lvl': '1',
          'ladderGame': 'hub_playlist',
          'ladderLevel': '1',
        });
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            home: puzzle
                ? PuzzlesScreen(
                    state: state,
                    mode: uri.queryParameters['mode']!,
                    libraryPath: _library,
                  )
                : build!(state),
          ),
        );
        for (var i = 0; i < 100 && ladder == null; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 20));
        }
        if (ladder == null) {
          silent.add(route);
        } else {
          expect(
            route.startsWith('/games/sudoku?') && ladder!.gameId == 'sudoku',
            isFalse,
            reason: '$route: снята чужая лестница',
          );
          final last = ladder!.lastLevel ?? ladder!.maxLevel;
          measured[route] = last >= _open ? null : last;
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
        while (tester.takeException() != null) {}
        FlutterError.onError = reportError;
      }
    }
    expect(silent, isEmpty, reason: 'экран не открыл лестницу');

    final file = File(HubPlaylist.asset);
    if (Platform.environment[_write] == '1') {
      expect(unmeasured, isEmpty, reason: 'нет движка: $_library');
      file.writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert({
          'version': 1,
          'games': {for (final route in measured.keys.toList()..sort()) route: measured[route]},
        })}\n',
      );
    }
    final saved =
        ((jsonDecode(file.readAsStringSync()) as Map)['games'] as Map)
            .cast<String, int?>();
    expect(
      saved.keys.toSet(),
      {...measured.keys, ...unmeasured},
      reason: 'WRITE=1 flutter test test/hub_playlist_test.dart',
    );
    expect(
      {for (final route in measured.keys) route: saved[route]},
      measured,
      reason: 'WRITE=1 flutter test test/hub_playlist_test.dart',
    );
  }, timeout: const Timeout(Duration(minutes: 5)));

  group('в хаб добавили игру — его тропа берёт её сама', () {
    const trails = {
      '/games/counting-hub': '/games/counting-trail',
      '/games/search-hub': '/games/search-trail',
      '/games/chess-hub': '/games/chess-trail',
      '/games/sorting-hub': '/games/sorting-trail',
      '/games/attention-conflict': '/games/attention-trail',
      '/games/span': '/games/span-trail',
      '/games/spatial-hub': '/games/spatial-trail',
      '/games/words-hub': '/games/words-trail',
      '/games/mnemonics-hub': '/games/mnemonics-trail',
      '/games/hearing-hub': '/games/hearing-trail',
      '/games/relaxation-hub': '/games/relaxation-trail',
      '/games/languages-hub': '/games/languages-trail',
    };
    // Игра чужого раздела: ни в одной из этих троп заданий для неё нет.
    String guestOf(String hub) =>
        hub == '/games/sudoku-hub' || hub == '/games/spatial-hub'
        ? '/games/hanoi'
        : '/games/one-line';

    void addToHub(WidgetTester tester, String hub) {
      final data =
          jsonDecode(File('assets/hubs.json').readAsStringSync()) as Map;
      final hubs = data['hubs'] as Map;
      final card = hubs.values
          .expand((cards) => cards as List)
          .firstWhere((card) => (card as Map)['route'] == guestOf(hub));
      (hubs[hub] as List).add(card);
      final patched = utf8.encode(jsonEncode(data));
      tester.binding.defaultBinaryMessenger.setMockMessageHandler(
        'flutter/assets',
        (message) async {
          final key = utf8.decode(message!.buffer.asUint8List());
          final file = File(key == 'assets/hubs.json' ? '' : 'build/unit_test_assets/$key');
          return ByteData.sublistView(
            key == 'assets/hubs.json'
                ? Uint8List.fromList(patched)
                : file.readAsBytesSync(),
          );
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMessageHandler(
          'flutter/assets',
          null,
        ),
      );
    }

    test('проверены все хабы приложения', () {
      final hubs =
          (jsonDecode(File('assets/hubs.json').readAsStringSync())
                  as Map)['hubs']
              as Map;
      expect({...trails.keys, '/games/sudoku-hub'}, hubs.keys.toSet());
    });

    for (final MapEntry(key: hub, value: trail) in trails.entries) {
      testWidgets(hub, (tester) async {
        LevelTransition.resolve = (url) =>
            HybridApp.native[HybridApp.routeOf(url)];
        addToHub(tester, hub);
        final state = (await tester.runAsync(_state))!;
        await tester.pumpWidget(
          MaterialApp(home: HybridApp.native[trail]!(state)),
        );
        for (
          var i = 0;
          i < 200 && find.byType(HubTrailSetup).evaluate().isEmpty;
          i++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }
        final setup = tester.widget<HubTrailSetup>(find.byType(HubTrailSetup));
        expect(setup.onTrailSettings, isNotNull, reason: 'настройки отключились');
        final guests = [
          for (var n = 1; n <= setup.last; n++)
            if (Uri.parse(setup.previewAt!(n)!.route).path == guestOf(hub)) n,
        ];
        final playlist = (await tester.runAsync(HubPlaylist.load))!;
        expect(guests, hasLength(playlist.levelsOf(guestOf(hub)).length));
      });
    }

    testWidgets('/games/sudoku-hub', (tester) async {
      LevelTransition.resolve = (url) =>
          HybridApp.native[HybridApp.routeOf(url)];
      addToHub(tester, '/games/sudoku-hub');
      final state = (await tester.runAsync(_state))!;
      final profile = (await tester.runAsync(
        () async => openSudokuTrail(state, await SudokuLevels.load()),
      ))!;
      expect(profile.canConfigure, isTrue, reason: 'настройки отключились');
      expect(
        profile.roster!.games.map((game) => game.id),
        contains(guestOf('/games/sudoku-hub')),
      );
    });
  });

  group('тропа сама принимает новое из хаба', () {
    const trail = '/games/chess-trail', hub = '/games/chess-hub';

    AuthoredTrailStep old(String route, int n) => AuthoredTrailStep(
      'old-$route-$n',
      route,
      (_, _, _, {skipAction}) async => TransitOutcome.left,
      rosterRoute: route,
    );

    Future<HubTrailSetup> open(
      WidgetTester tester,
      SharedState state,
      Set<String> without,
    ) async {
      final routes = (await tester.runAsync(() => _hubRoutes(state, hub)))!;
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: AuthoredHubTrail(
            state: state,
            host: 'playlist_test',
            title: 'Тропа',
            adaptive: true,
            composition: const AuthoredTrailComposition(
              hubRoute: hub,
              trailRoute: trail,
            ),
            load: () async => [
              for (final route in routes)
                if (!without.contains(route))
                  for (var n = 1; n <= 3; n++) old(route, n),
            ],
          ),
        ),
      );
      for (var i = 0; i < 100 && find.byType(HubTrailSetup).evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      return tester.widget<HubTrailSetup>(find.byType(HubTrailSetup));
    }

    testWidgets('игра и режим без заданий получают шаги, настройки работают', (
      tester,
    ) async {
      LevelTransition.resolve = (url) => HybridApp.native[HybridApp.routeOf(url)];
      final state = (await tester.runAsync(_state))!;
      const added = {'/games/find-move', '/games/puzzles?mode=Pegs'};
      final setup = await open(tester, state, added);
      final ids = [
        for (var n = 1; n <= setup.last; n++) setup.previewAt!(n)?.taskId,
      ];
      final playlist = (await tester.runAsync(HubPlaylist.load))!;
      for (final route in added) {
        expect(
          ids.whereType<String>().where((id) => id.startsWith('playlist/v1$route/')).length,
          playlist.levelsOf(route).length,
          reason: route,
        );
      }
      expect(setup.onTrailSettings, isNotNull);
      expect(setup.skipAction, isNotNull);
    });

    testWidgets('пройденное и текущее место не двигаются', (tester) async {
      LevelTransition.resolve = (url) => HybridApp.native[HybridApp.routeOf(url)];
      final state = (await tester.runAsync(_state))!;
      final routes = (await tester.runAsync(() => _hubRoutes(state, hub)))!.toList();
      // Игрок прошёл две первые ступени прежней тропы.
      await tester.runAsync(
        () => state.set(
          AuthoredTrailProgress.key(state.activeProfile, 'playlist_test'),
          jsonEncode({'old-${routes[0]}-1': 3, 'old-${routes[0]}-2': 2}),
        ),
      );
      final setup = await open(tester, state, {routes.last});
      expect(setup.stars, {1: 3, 2: 2});
      expect(setup.current, 3);
    });

    test('новый уровень прибавляет шаг, новая игра видна без записи в файле', () {
      HubPlaylist of(int last) => HubPlaylist.decode(
        jsonEncode({'version': 1, 'games': {'/games/a': last}}),
      );
      expect(of(5).levelsOf('/games/a'), [1, 2, 3, 4, 5]);
      expect(of(6).levelsOf('/games/a').last, 6);
      expect(of(5).levelsOf('/games/new'), hasLength(HubPlaylist.openLevels));
    });
  });
}
