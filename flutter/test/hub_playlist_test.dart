import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/authored_trails/existing_cards.dart';
import 'package:psygames_flutter/games/attention_trail/inventory.dart';
import 'package:psygames_flutter/games/anagrams/hub_group.dart';
import 'package:psygames_flutter/games/counting_hub/groups.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/spatial_hub/groups.dart';
import 'package:psygames_flutter/games/spatial_hub/screen.dart'
    show spatialDiogenGames;
import 'package:psygames_flutter/games/spatial_lab/board.dart';
import 'package:psygames_flutter/games/sorting_hub/course_groups.dart';
import 'package:psygames_flutter/games/spatial_lab/deal.dart';
import 'package:psygames_flutter/games/spatial_lab/screen.dart';
import 'package:psygames_flutter/games/spatial_lab/twiddle.dart';
import 'package:psygames_flutter/games/object_tracker/screen.dart';
import 'package:psygames_flutter/games/order_recall/screen.dart';
import 'package:psygames_flutter/games/targets/screen.dart';
import 'package:psygames_flutter/games/sudoku/junior.dart';
import 'package:psygames_flutter/games/sudoku/levels.dart';
import 'package:psygames_flutter/games/sudoku/modes.dart';
import 'package:psygames_flutter/games/sudoku/rectangle_modes.dart';
import 'package:psygames_flutter/games/sudoku/trail_profile.dart';
import 'package:psygames_flutter/games/sudoku/variant_boards.dart';
import 'package:psygames_flutter/games/sudoku/variant_modes.dart';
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
import 'package:psygames_flutter/shell/trail/profile_schedule_store.dart';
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
      additional: switch (hub) {
        '/games/spatial-hub' => spatialDiogenGames,
        '/games/sudoku-hub' => const [classicalSudokuCard],
        '/games/words-hub' => wordsHubCards(state.wordLanguage),
        _ => const [],
      },
      suiteIds: switch (hub) {
        '/games/attention-conflict' => attentionHubModeSuites,
        '/games/span' => const {'suite_positions'},
        _ => const {},
      },
      modeGroups: switch (hub) {
        '/games/spatial-hub' => spatialModeGroups,
        '/games/counting-hub' => countingTrailModeGroups,
        '/games/sudoku-hub' => sudokuModeGroups,
        '/games/words-hub' => [
          anagramHubGroup(state.activeProfile, language: state.language),
          semanticSortHubGroup(state.language),
        ],
        '/games/sorting-hub' => sortingCourseGroups,
        _ => const <HubModeGroup>[],
      },
    )).routes;

const trailOfHub = {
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

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    rootBundle.clear();
  });

  testWidgets('плейлист совпадает с играми, режимами и уровнями хабов', (
    tester,
  ) async {
    final state = (await tester.runAsync(_state))!;
    final catalog = (await tester.runAsync(HubCardRoster.loadCatalog))!;
    final hubs = (catalog['hubs'] as Map).keys.cast<String>();
    final engine = File(_library).existsSync();
    final libraryBefore = TathamEngine.debugLibraryPath;
    if (engine) TathamEngine.debugLibraryPath = _library;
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
      for (final mode in sudokuVariantModes)
        sudokuVariantRoute(mode): sudokuVariantLevels,
    };
    final measured = <String, int?>{};
    final silent = <String>[], unmeasured = <String>[];
    final reportError = FlutterError.onError;
    addTearDown(() {
      FlutterError.onError = reportError;
      LevelLadder.onLoad = null;
      GamePreset.set(const {});
      TathamEngine.debugLibraryPath = libraryBefore;
    });
    for (final hub in hubs) {
      // The level catalogue also measures standalone games; only the runtime
      // trail roster decides whether to schedule any of these routes.
      final routes = {
        ...(await tester.runAsync(() => _hubRoutes(state, hub)))!,
        if (hub == '/games/sorting-hub')
          for (final group in [...sortingPilotGroups, sortingWorkshopGroup])
            for (final card in group.extras) card.route,
        // Measure the additional games and modes on the real hub screen.
        // Its live trail may deliberately use another settings roster.
        if (HybridApp.native[hub]?.call(state) case final HubScreen screen) ...{
          for (final card in screen.additionalCards)
            if (HybridApp.native.containsKey(card.route) &&
                !card.route.endsWith('-trail') &&
                !card.route.endsWith('-hub'))
              card.route,
          for (final group in screen.modeGroups)
            for (final card in group.extras)
              if (HybridApp.native.containsKey(card.route)) card.route,
        },
        for (final card in HubCardRoster(state, hub).resolve(catalog).cards)
          if (card.standaloneOnly) card.route,
      };
      for (final route in routes) {
        if (measured.containsKey(route)) continue;
        if (sideLevels[route] case final last?) {
          measured[route] = last;
          continue;
        }
        final uri = Uri.parse(route);
        final puzzle =
            uri.path == '/games/puzzles' &&
            !uri.queryParameters.containsKey('variant');
        if ((puzzle || route == squareGardensRoute) && !engine) {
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
    final saved = ((jsonDecode(file.readAsStringSync()) as Map)['games'] as Map)
        .cast<String, int?>();
    expect(saved.keys.toSet(), {
      ...measured.keys,
      ...unmeasured,
    }, reason: 'WRITE=1 flutter test test/hub_playlist_test.dart');
    expect(
      {for (final route in measured.keys) route: saved[route]},
      measured,
      reason: 'WRITE=1 flutter test test/hub_playlist_test.dart',
    );
  }, timeout: const Timeout(Duration(minutes: 5)));

  group('в хаб добавили игру — его тропа берёт её сама', () {
    const trails = trailOfHub;
    // Игра чужого раздела: ни в одной из этих троп заданий для неё нет.
    String guestOf(String hub) =>
        hub == '/games/sudoku-hub' || hub == '/games/spatial-hub'
        ? '/games/hanoi'
        : '/games/one-line';

    void addToHub(WidgetTester tester, String hub, {bool unplayable = false}) {
      final data =
          jsonDecode(File('assets/hubs.json').readAsStringSync()) as Map;
      final hubs = data['hubs'] as Map;
      final card = hubs.values
          .expand((cards) => cards as List)
          .firstWhere((card) => (card as Map)['route'] == guestOf(hub));
      (hubs[hub] as List).add(
        unplayable
            ? {...(card as Map), 'route': '/games/catalogue-draft-no-ladder'}
            : card,
      );
      final patched = utf8.encode(jsonEncode(data));
      tester.binding.defaultBinaryMessenger.setMockMessageHandler(
        'flutter/assets',
        (message) async {
          final key = utf8.decode(message!.buffer.asUint8List());
          final file = File(
            key == 'assets/hubs.json' ? '' : 'build/unit_test_assets/$key',
          );
          // The platform returns null for optional assets not in the bundle.
          if (key != 'assets/hubs.json' && !file.existsSync()) {
            return null;
          }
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
        expect(
          setup.onTrailSettings,
          isNotNull,
          reason: 'настройки отключились',
        );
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
        profile.roster.games.map((game) => game.id),
        contains(guestOf('/games/sudoku-hub')),
      );
      expect(profile.roster.routes, contains(squareGardensRoute));
    });

    for (final (hub, route) in [
      ('/games/span', '/games/span-trail'),
      ('/games/attention-conflict', '/games/attention-trail'),
      ('/games/spatial-hub', '/games/spatial-trail'),
    ]) {
      testWidgets('$hub: one missing guest cannot disable the live trail', (
        t,
      ) async {
        final resolver = LevelTransition.resolve;
        LevelTransition.resolve = (url) =>
            HybridApp.native[HybridApp.routeOf(url)];
        addTearDown(() => LevelTransition.resolve = resolver);
        addToHub(t, hub, unplayable: true);
        final state = (await t.runAsync(_state))!;
        await t.pumpWidget(MaterialApp(home: HybridApp.native[route]!(state)));
        for (
          var i = 0;
          i < 100 && find.byType(HubTrailSetup).evaluate().isEmpty;
          i++
        ) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 15)),
          );
          await t.pump();
        }
        final setup = t.widget<HubTrailSetup>(find.byType(HubTrailSetup));
        expect(
          setup.onTrailSettings,
          isNull,
          reason: 'editor coverage is incomplete',
        );
        expect(
          setup.skipAction,
          isNotNull,
          reason: 'the live trail still supports skipping',
        );
        expect(
          setup.previewAt!(1)?.route,
          isNot('/games/catalogue-draft-no-ladder'),
        );
      });
    }

    testWidgets(
      'Sudoku retains its live roster when one catalogue draft is absent',
      (t) async {
        final resolver = LevelTransition.resolve;
        LevelTransition.resolve = (url) =>
            HybridApp.native[HybridApp.routeOf(url)];
        addTearDown(() => LevelTransition.resolve = resolver);
        addToHub(t, '/games/sudoku-hub', unplayable: true);
        final state = (await t.runAsync(_state))!;
        final profile = (await t.runAsync(
          () async => openSudokuTrail(state, await SudokuLevels.load()),
        ))!;
        expect(profile.canConfigure, isFalse);
        expect(profile.roster.routes, contains(classicalSudokuCard.route));
        expect(
          profile.roster.routes,
          isNot(contains('/games/catalogue-draft-no-ladder')),
        );
        expect(profile.enabledGames, contains(classicalSudokuCard.route));
        expect(profile.levels.lastStep, greaterThan(90));
      },
    );
  });

  // Жалоба Дениса 25.12.2026: «всё ещё вручную это всё». Новая игра приходила сама, а новый
  // уровень игры, которая в тропе уже есть, — нет.
  group('у игры прибавился уровень — тропа берёт его сама', () {
    final saved =
        (jsonDecode(File(HubPlaylist.asset).readAsStringSync()) as Map)['games']
            as Map;
    final grown = {
      for (final MapEntry(:key, :value) in saved.entries)
        // Запас в три уровня: у «Карты» подобранных заданий на два больше, чем ступеней.
        key as String: value == null ? null : (value as int) + 3,
    };

    void grow(WidgetTester tester) {
      final patched = utf8.encode(jsonEncode({'version': 1, 'games': grown}));
      tester.binding.defaultBinaryMessenger.setMockMessageHandler(
        'flutter/assets',
        (message) async {
          final key = utf8.decode(message!.buffer.asUint8List());
          if (key == HubPlaylist.asset) {
            return ByteData.sublistView(Uint8List.fromList(patched));
          }
          // Optional preview art can be absent. Match the platform asset
          // channel so GameSetupPreview can render the bundled fallback.
          final asset = File('build/unit_test_assets/$key');
          return asset.existsSync() ? ByteData.sublistView(asset.readAsBytesSync()) : null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMessageHandler(
          'flutter/assets',
          null,
        ),
      );
    }

    // Игры, включённые в «Словах» только по выбору игрока, в карту по умолчанию не входят.
    const optional = {
      '/games/words-hub': {'/games/story-recall'},
    };

    for (final MapEntry(key: hub, value: trail) in trailOfHub.entries) {
      testWidgets(hub, (tester) async {
        LevelTransition.resolve = (url) =>
            HybridApp.native[HybridApp.routeOf(url)];
        grow(tester);
        final state = (await tester.runAsync(_state))!;
        final routes = (await tester.runAsync(() => _hubRoutes(state, hub)))!;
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
        expect(
          setup.onTrailSettings,
          isNotNull,
          reason: 'настройки отключились',
        );
        final ids = [
          for (var n = 1; n <= setup.last; n++) setup.previewAt!(n)!.taskId,
        ];
        expect(ids.toSet(), hasLength(ids.length));
        for (final route in routes.difference(optional[hub] ?? const {})) {
          final last = grown[route];
          if (last == null) continue;
          expect(
            ids.where(
              (id) =>
                  id.contains(route) &&
                  (id.endsWith('/$last') || id.endsWith('|$last')),
            ),
            isNotEmpty,
            reason: '$route: уровень $last не дошёл до тропы',
          );
        }
      });
    }

    testWidgets('/games/sudoku-hub', (tester) async {
      LevelTransition.resolve = (url) =>
          HybridApp.native[HybridApp.routeOf(url)];
      grow(tester);
      final state = (await tester.runAsync(_state))!;
      final order = (await tester.runAsync(() async {
        final legacy = await SudokuLevels.load();
        final first = (await openSudokuTrail(state, legacy))!;
        // По умолчанию головоломки в этой тропе выключены — игрок включает все.
        await first.updateSettings(
          state,
          TrailProfileScheduleState(
            selectedGames: first.roster.games.map((game) => game.id).toSet(),
          ),
        );
        final all = (await openSudokuTrail(state, legacy))!;
        await all.remember(state);
        return jsonDecode(state.get(sudokuTrailOrderKey(all.profile))!) as List;
      }))!;
      final routes = (await tester.runAsync(
        () => _hubRoutes(state, '/games/sudoku-hub'),
      ))!..remove('/games/sudoku');
      for (final route in routes) {
        final last = grown[route];
        if (last == null) continue;
        expect(
          order.where(
            (row) => (row as Map)['game'] == route && row['gameLevel'] == last,
          ),
          hasLength(1),
          reason: '$route: уровень $last не дошёл до тропы',
        );
      }
    });
  });

  // Решение Дениса 25.12.2026: добавить в тропы уровни «Пространства» и «Мишеней».
  // Новое идёт после пройденного: у играющего ни шаги, ни звёзды, ни место не меняются.
  for (final (:hub, :added, :seed) in [
    (
      hub: '/games/spatial-hub',
      added: 160,
      seed: (List<String> ids) => {
        SharedState.gamePreferenceKey('spatial_trail'): jsonEncode({
          'done': ids,
          'stars': {for (final id in ids) id: 3},
        }),
      },
    ),
    (
      hub: '/games/span',
      // 58 уровней «Целей», первые 20 «Трекера» и две новые лестницы по 9.
      added: 96,
      seed: (List<String> ids) => {
        'psygames_span_grid_trail_level___shared__': '${ids.length + 1}',
        'psygames_span_grid_trail_stars___shared__': jsonEncode({
          for (var n = 1; n <= ids.length; n++) '$n': 3,
        }),
      },
    ),
  ]) {
    testWidgets('$hub: новые уровни в тропе, пройденное на месте', (
      tester,
    ) async {
      LevelTransition.resolve = (url) =>
          HybridApp.native[HybridApp.routeOf(url)];
      Future<HubTrailSetup> open() async {
        final state = (await tester.runAsync(_state))!;
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            home: HybridApp.native[trailOfHub[hub]]!(state),
          ),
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
        return tester.widget<HubTrailSetup>(find.byType(HubTrailSetup));
      }

      List<String> idsOf(HubTrailSetup setup) => [
        for (var n = 1; n <= setup.last; n++) setup.previewAt!(n)!.taskId,
      ];
      final fresh = idsOf(await open());
      final isNew = fresh
          .where((id) => id.startsWith('playlist/'))
          .where(
            (id) =>
                hub != '/games/spatial-hub' ||
                id.startsWith('playlist/v1/games/spatial-lab?'),
          )
          .toList();
      expect(isNew, hasLength(added));
      if (hub == '/games/span') {
        for (final mode in ['picture-order', 'card-order']) {
          expect(
            isNew.where((id) => id.startsWith('playlist/v1/games/$mode/')),
            hasLength(9),
          );
        }
      }

      // Прошлая версия знала только подобранные задания; пройдены первые сорок.
      final list = jsonDecode(
        File(
          hub == '/games/span'
              ? 'assets/levels/span-trail.json'
              : 'assets/levels/spatial-trail.json',
        ).readAsStringSync(),
      );
      final old = [
        for (final row in ((list is Map ? list['steps'] : list) as List).take(
          40,
        ))
          (row as Map)['id'] as String,
      ];
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        ...seed(old),
      });
      final setup = await open();
      final ids = idsOf(setup);
      expect(ids.take(40), old);
      expect(setup.stars, {for (var n = 1; n <= 40; n++) n: 3});
      expect(setup.current, 41);
      expect(ids.toSet(), fresh.toSet());

      // Настоящий вход в первый и в последний из новых уровней: открылся он сам,
      // а не первая ступень и не чужой режим.
      for (final id in [isNew.first, isNew.last]) {
        final before = fresh.take(fresh.indexOf(id)).toList();
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': 'nzt48',
          'psygames_sound_enabled': 'false',
          ...seed(before),
        });
        await tester.runAsync(
          () async => TrailProfileScheduleStore(
            await _state(),
            hub: hub == '/games/span'
                ? 'span_grid_trail'
                : 'spatial_rotation_trail',
          ).save('nzt48', TrailProfileScheduleState(protectedPrefix: before)),
        );
        final setup = await open();
        expect(idsOf(setup)[setup.current! - 1], id);
        setup.onStart(setup.current!);
        final level = int.parse(id.split('/').last);
        final screen = find.byType(
          id.contains('/object-tracker/') ? ObjectTrackerScreen
              : id.contains('/picture-order/') || id.contains('/card-order/') ? OrderRecallScreen
              : hub == '/games/span' ? TargetsScreen : SpatialLabScreen,
        );
        for (var i = 0; i < 100 && screen.evaluate().isEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 20));
        }
        expect(screen, findsOneWidget);
        expect(GamePreset.num('lvl', 0), level);
        final mode = GamePreset.str('mode');
        expect(id, mode.isEmpty ? isNot(contains('mode=')) : contains('mode=$mode/'));
        await tester.pumpWidget(const SizedBox());
        GamePreset.set(const {});
      }
    });
  }

  testWidgets('каждый новый уровень «Пространства» решается и не повторяется', (
    tester,
  ) async {
    LevelTransition.resolve = (url) => HybridApp.native[HybridApp.routeOf(url)];
    List<BankEntry> bank(String name) => BankEntry.parse(
      jsonDecode(File('assets/spatial/$name-bank.json').readAsStringSync())
          as List,
    );
    final banks = LabBanks(twiddle: bank('twiddle'), sixteen: bank('sixteen'));
    final state = (await tester.runAsync(_state))!;
    await tester.pumpWidget(
      MaterialApp(home: HybridApp.native['/games/spatial-trail']!(state)),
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
    final boards = <String>{};
    var added = 0;
    for (var n = 1; n <= setup.last; n++) {
      final step = setup.previewAt!(n)!;
      final isNew = step.taskId.startsWith('playlist/');
      final uri = Uri.parse(step.route);
      if (uri.path != '/games/spatial-lab') continue;
      final query = uri.queryParameters;
      final mode = LabMode.values.byName(query['mode']!);
      final level = int.parse(query['level']!);
      expect(step.taskId, endsWith('/$level'));
      final task = createDeal(
        mode,
        int.parse(query['seed']!),
        level: level,
        banks: banks,
      ).task!;
      expect(labWon(mode, task.initial), isFalse, reason: step.taskId);
      expect(
        labWon(mode, replay(task.initial, task.solution)),
        isTrue,
        reason: step.taskId,
      );
      if (isNew) added++;
      final fresh = boards.add(
        // 14-я ступень «Поворота чисел» — поле 13-й, но уже без цветной подсветки.
        '${mode.name}:${mode == LabMode.twiddle && twiddleLevels[level - 1].liveColour}:'
        '${task.initial.cells.map((c) => '${c.id}.${c.turns}.${c.mask}').join('|')}',
      );
      expect(
        fresh || !isNew,
        isTrue,
        reason: '${step.taskId}: поле уже встречалось',
      );
    }
    expect(added, 160);
  });

  test('недостающий уровень приходит в каждый играемый режим игры', () {
    LevelTransition.resolve = (_) =>
        (_) => const SizedBox();
    HubCard card(String route) => HubCard(
      route: route,
      icon: 'apps',
      nameKey: route,
      descKey: '',
      type: null,
    );
    final roster = HubTrailRoster([
      card('/games/a'),
      card('/games/open'),
      card('/games/new'),
    ], trailRoute: '');
    final playlist = HubPlaylist.decode(
      jsonEncode({
        'version': 1,
        'games': {'/games/a': 3, '/games/open': null, '/games/new': 2},
      }),
    );
    final missing = playlist.missingFrom(roster, const [
      (game: '/games/a', route: '/games/a?mode=x', level: 1),
      (game: '/games/a', route: '/games/a?mode=y', level: 2),
      (game: '/games/open', route: '/games/open', level: 1),
    ]);
    expect(missing.map((step) => step.id), [
      'playlist/v1/games/a?mode=x/3',
      'playlist/v1/games/a?mode=y/3',
      'playlist/v1/games/new/1',
      'playlist/v1/games/new/2',
    ]);
    expect(missing.first.game, '/games/a');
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
      for (
        var i = 0;
        i < 100 && find.byType(HubTrailSetup).evaluate().isEmpty;
        i++
      ) {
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
      LevelTransition.resolve = (url) =>
          HybridApp.native[HybridApp.routeOf(url)];
      final state = (await tester.runAsync(_state))!;
      const added = {'/games/find-move', '/games/puzzles?mode=Pegs'};
      final setup = await open(tester, state, added);
      final ids = [
        for (var n = 1; n <= setup.last; n++) setup.previewAt!(n)?.taskId,
      ];
      final playlist = (await tester.runAsync(HubPlaylist.load))!;
      for (final route in added) {
        expect(
          ids
              .whereType<String>()
              .where((id) => id.startsWith('playlist/v1$route/'))
              .length,
          playlist.levelsOf(route).length,
          reason: route,
        );
      }
      expect(setup.onTrailSettings, isNotNull);
      expect(setup.skipAction, isNotNull);
    });

    testWidgets('пройденное и текущее место не двигаются', (tester) async {
      LevelTransition.resolve = (url) =>
          HybridApp.native[HybridApp.routeOf(url)];
      final state = (await tester.runAsync(_state))!;
      final routes = (await tester.runAsync(() => _hubRoutes(state, hub)))!
          .toList();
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

    test(
      'новый уровень прибавляет шаг, новая игра видна без записи в файле',
      () {
        HubPlaylist of(int last) => HubPlaylist.decode(
          jsonEncode({
            'version': 1,
            'games': {'/games/a': last},
          }),
        );
        expect(of(5).levelsOf('/games/a'), [1, 2, 3, 4, 5]);
        expect(of(6).levelsOf('/games/a').last, 6);
        expect(of(5).levelsOf('/games/new'), hasLength(HubPlaylist.openLevels));
      },
    );
  });
}
