// 🔴 ГЕЙТ «ДОМ И УЧЕБКА У КАЖДОЙ ИГРЫ» — решение Дениса 06.12.2026: стандарт един,
// у каждой игры каталога три экрана — игра, учебка, настройки с тропой. Нет любого —
// дефект; режим «сразу блокирует», без списка исключений.
//
// Для каждого игрового маршрута каталога две пробы:
//   home   — экран ровно тот, что открывает карточка каталога: у игр
//            StandaloneGameHomes это HubModeHome (тропа + hub-mode-home-start),
//            у остальных — экран игры без пресета auto с кнопкой «Начать»;
//   lesson — на экране ИГРЫ (пресет auto=1) в шапке есть Key('game-lesson')
//            напрямую или в меню шапочки Key('game-help-menu').
//
// Три ложные тревоги, на которых 06.12 обожглась съёмка, здесь закрыты:
//   1) дом монтируется путём каталога (HubModeHome), а не полем игры;
//   2) урок ищется на экране игры, не на экране настроек;
//   3) дом Тэтхэма получает движок (debugLibraryPath), иначе тропа из одного узла.
// Список маршрутов — тот же, что у галереи coordinator-chat/qa-gallery-tool (152 на 06.12).
// Задача: psygames-gate-home-lesson-20261206-354.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/hub_group.dart';
import 'package:psygames_flutter/games/counting_hub/groups.dart';
import 'package:psygames_flutter/games/diogen/modal_catalog.dart';
import 'package:psygames_flutter/games/phoneme_pairs/screen.dart';
import 'package:psygames_flutter/games/pseudoword_echo/screen.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/rhythm_pitch/screen.dart';
import 'package:psygames_flutter/games/rhythm_pitch/tones.dart';
import 'package:psygames_flutter/games/search_hub/groups.dart';
import 'package:psygames_flutter/games/sorting_hub/course_groups.dart'
    show placementVariantCards;
import 'package:psygames_flutter/games/spatial_hub/groups.dart';
import 'package:psygames_flutter/games/spatial_hub/screen.dart' show spatialDiogenGames;
import 'package:psygames_flutter/shell/app_look.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_pet.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/game_screen_mode.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/hub_mode_home.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/lesson_player.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/noise.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/standalone_game_homes.dart';
import 'package:psygames_flutter/shell/voice.dart';
import 'package:shared_preferences/shared_preferences.dart';

Iterable<(String, HubModeGroup)> _groups() => [
  for (final g in countingTrailModeGroups) ('/games/counting-hub', g),
  for (final g in searchModeGroups) ('/games/search-hub', g),
  for (final g in spatialModeGroups) ('/games/spatial-hub', g),
  ('/games/words-hub', anagramHubGroup('nzt48')),
];

class _LocalHttp extends HttpOverrides {}

class _Voice extends VoiceBackend {
  @override
  Future<bool> hasSystemVoice(String bcp47) async => true;
  @override
  Future<bool> speakSystem(String text, String bcp47, double rate) async =>
      true;
  @override
  Future<bool> playUrl(String url, double rate) async => false;
  @override
  Future<void> cancel() async {}
}

class _Tones implements RpToneBackend {
  @override
  Future<void> load(Uint8List wav, double volume) async {}
  @override
  Future<void> start() async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

class _Noise implements NoiseBackend {
  @override
  Future<void> start(double gain) async {}
  @override
  Future<void> stop() async {}
}

/// Игровые маршруты каталога — тот же обход, что у галереи: хабы, их режимы,
/// дополнительные карточки раскладок, игры вне хабов и режимы наборов.
List<({String route, String? nameKey, bool grouped})> catalogueRoutes() {
  final raw = jsonDecode(File('assets/hubs.json').readAsStringSync()) as Map;
  final hubs = (raw['hubs'] as Map).cast<String, List>();
  final extra = (raw['extra'] as Map).cast<String, Map>();
  final layouts = (raw['layouts'] as Map).values.cast<Map>();
  final grouped = <String, Map<String, String>>{};
  for (final (hub, group) in _groups()) {
    final destinations = grouped.putIfAbsent(hub, () => {});
    for (final route in group.routes) {
      destinations[route] = group.modeLabels[route] ?? '';
    }
    for (final card in group.extras) {
      destinations[card.route] = card.nameKey;
    }
  }
  final spatial = grouped.putIfAbsent('/games/spatial-hub', () => {});
  for (final card in spatialDiogenGames) {
    spatial.putIfAbsent(card.route, () => card.nameKey);
  }
  final inHubs = {
    for (final modes in grouped.values) ...modes.keys,
    for (final cards in hubs.values)
      for (final card in cards.cast<Map>()) card['route'],
    for (final layout in layouts)
      for (final routes in layout.values.whereType<List>()) ...routes,
  };
  final catalog =
      jsonDecode(File('assets/catalog.json').readAsStringSync()) as Map;
  final games = (catalog['games'] as List).cast<Map>();
  final known = <String, Map>{
    for (final card in games) card['route'] as String: card,
    ...extra,
    for (final cards in hubs.values)
      for (final card in cards.cast<Map>()) card['route'] as String: card,
  };
  final suites =
      jsonDecode(File('assets/game_suites.json').readAsStringSync()) as Map;
  final otherModes = <String, Map>{
    for (final suite in (suites['suites'] as List).cast<Map>())
      for (final mode in (suite['modes'] as List).cast<Map>())
        mode['route'] as String:
            known[mode['route']] ??
            {'route': mode['route'], 'nameKey': mode['labelKey']},
  };
  const standalone = '/games/standalone';
  final ordered = [...hubs.keys, standalone];
  final seen = <String>{};
  final out = <({String route, String? nameKey, bool grouped})>[];
  for (final hub in ordered) {
    final additional = <String>{
      for (final layout in layouts)
        for (final route in (layout[hub] as List? ?? const []).cast<String>())
          if (extra.containsKey(route)) route,
    };
    final cards = hub == standalone
        ? <Map>[
            ...games.where((c) => !inHubs.contains(c['route'])),
            for (final mode in otherModes.entries)
              if (!inHubs.contains(mode.key) && !known.containsKey(mode.key))
                mode.value,
          ]
        : <Map>[
            ...hubs[hub]!.cast<Map>(),
            for (final route in additional) extra[route]!,
            for (final mode in (grouped[hub] ?? {}).entries)
              if (!additional.contains(mode.key) &&
                  !hubs[hub]!.cast<Map>().any((c) => c['route'] == mode.key))
                {'route': mode.key, 'nameKey': mode.value},
          ];
    for (final card in cards) {
      final route = card['route'] as String;
      final uri = Uri.parse(route);
      if (hubs.containsKey(route) ||
          !route.startsWith('/games/') ||
          !seen.add(uri.toString())) {
        continue;
      }
      out.add((
        route: route,
        nameKey: card['nameKey'] as String?,
        grouped: grouped.values.any((m) => m.containsKey(route)),
      ));
    }
  }
  for (final card in placementVariantCards) {
    if (seen.add(card.route)) {
      out.add((route: card.route, nameKey: card.nameKey, grouped: true));
    }
  }
  for (final mode in diogenModalModes) {
    if (seen.add(mode.route)) {
      out.add((route: mode.route, nameKey: mode.nameKey, grouped: true));
    }
  }
  return out;
}

bool _wrappedHome(String route) =>
    StandaloneGameHomes.all.contains(route) ||
    StandaloneGameHomes.isTathamCard(route);

/// Старые разборы, где часть ходов доска показывает молча. Новых сюда не дописывать.
final _silentLessons = {
  ...(jsonDecode(File('test/design/silent_lessons_baseline.json').readAsStringSync()) as List)
      .cast<String>(),
};

/// Объяснение — хотя бы два слова, не считая счётчика «Шаг 1 из 3».
bool lessonSpeaks(String text) => RegExp(r'\p{L}{3,}', unicode: true)
        .allMatches(text.replaceAll(RegExp(r'Шаг \d+ из \d+'), ''))
        .length >=
    2;

void main() {
  final routes = catalogueRoutes();
  final lib = File('build/tatham/${TathamEngine.libraryName}').absolute;

  // Как в приложении: картинки и данные игр отдаёт локальный сервер бандла.
  // Без него часть игр (судоку, пары картинок…) не догружается до шапки.
  AssetServer? server;
  HttpClient? images;
  setUpAll(() async {
    await L.load('ru');
    await GameRules.load();
    if (lib.existsSync()) TathamEngine.debugLibraryPath = lib.path;
  });
  tearDownAll(() async {
    TathamEngine.debugLibraryPath = null;
    debugNetworkImageHttpClientProvider = null;
    images?.close(force: true);
    await server?.stop();
  });

  test('каталог не пуст и движок Тэтхэма собран', () {
    // Без движка дом Тэтхэма и его поле не строятся — гейт обязан упасть, а не
    // молча пропустить 43 маршрута.
    expect(routes.length, greaterThan(100));
    expect(
      lib.existsSync(),
      isTrue,
      reason: 'соберите движок: PUZZLES_SRC=… tool/build_tatham.sh',
    );
  });

  Future<SharedState> boot(WidgetTester t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    t.view.padding = const FakeViewPadding(top: 135, bottom: 102);
    addTearDown(t.view.reset);
    const voice = MethodChannel('flutter_tts');
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      voice,
      (call) async => switch (call.method) {
        'isLanguageAvailable' || 'isLanguageInstalled' => true,
        'getLanguages' => ['ru-RU', 'en-US'],
        'getVoices' => [
          {'name': 'QA voice', 'locale': 'ru-RU'},
        ],
        _ => 1,
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        voice,
        null,
      ),
    );
    SharedPreferences.setMockInitialValues({
      uiTemplateKey: 'aurora_v1',
      'language': 'ru',
      'psygames_active_profile': 'nzt48',
    });
    GameExit.feedback = () {};
    GameExit.home = () {};
    final owner = Object();
    addTearDown(() {
      PetHost.unbind(owner);
      GameExit.feedback = null;
      GameExit.home = null;
      GameRules.currentRoute = null;
      GamePreset.clear();
    });
    final state = await SharedState.open();
    await t.runAsync(() async {
      final host = server ??= await AssetServer.start();
      images ??= HttpOverrides.runWithHttpOverrides(
        () => HttpClient()
          ..findProxy = (url) {
            if (url.host != '127.0.0.1' &&
                url.host != 'localhost' &&
                url.host != '::1') {
              throw StateError('Only bundled local images are allowed');
            }
            return 'DIRECT';
          },
        _LocalHttp(),
      );
      PetHost.bind(owner, state, host.origin, host.assetRevision);
      await AppLook.load(state);
    });
    debugNetworkImageHttpClientProvider = () => images!;
    return state;
  }

  Widget gameScreen(SharedState state, String route) {
    final uri = Uri.parse(route);
    final mode = uri.path == '/games/puzzles' &&
            !uri.queryParameters.containsKey('variant')
        ? (uri.queryParameters['mode'] ?? 'Unruly')
        : null;
    if (mode != null) {
      return PuzzlesScreen(
        state: state,
        mode: mode,
        seed: 20261129,
        libraryPath: lib.path,
      );
    }
    return switch (uri.path) {
      '/games/phoneme-pairs' => PhonemePairsScreen(
        state: state,
        voice: VoiceLayer(backend: _Voice(), soundOn: () => true),
        noise: NoiseLayer(backend: _Noise(), soundOn: () => true),
      ),
      '/games/pseudoword-echo' => PseudowordEchoScreen(
        state: state,
        voice: VoiceLayer(backend: _Voice(), soundOn: () => true),
      ),
      '/games/rhythm-pitch' => RhythmPitchScreen(
        state: state,
        backend: _Tones(),
      ),
      _ => (HybridApp.native[route] ?? HybridApp.native[uri.path])!(state),
    };
  }

  // pumpWidget — в настоящем времени, как у инструмента съёмки: иначе
  // асинхронная загрузка из initState (файлы, ассеты) застревает в поддельном
  // времени теста, и экран остаётся пустым — ложное «нет дома/урока».
  Future<void> mount(WidgetTester t, Widget app) async {
    await t.runAsync(() async {
      await t.pumpWidget(app);
      for (var j = 0; j < 16; j++) {
        await Future<void>.delayed(const Duration(milliseconds: 13));
        await t.pump(const Duration(milliseconds: 20));
      }
    });
  }

  Finder start() => find.byWidgetPredicate((w) {
    // Канон «Аврора»: «Начать» в нижней панели каркаса (GameShell.startAction),
    // как бы ни называлась кнопка у игры (spatial-span: Key('показать-ряд')).
    if (w is GameShell && w.startAction != null) return true;
    final key = w.key;
    if (key is ValueKey<String>) {
      final k = key.value;
      if (k == 'начать' ||
          k == 'начать-ступень' ||
          RegExp(r'(?:^|-)(?:start|ready|begin)$').hasMatch(k)) {
        return true;
      }
    }
    return w is FilledButton &&
        w.child is Text &&
        {
          L.t('start'),
          L.t('startGame'),
          L.t('play'),
          'Понятно',
        }.contains((w.child as Text).data);
  });

  for (final entry in routes) {
    final route = entry.route;
    final uri = Uri.parse(route);
    final native = HybridApp.native[route] ?? HybridApp.native[uri.path];
    final buildable = native != null || uri.path == '/games/puzzles';

    testWidgets('дом (тропа + «Начать»): $route', (t) async {
      expect(buildable, isTrue, reason: '$route: нет нативного экрана');
      final state = await boot(t);
      if (_wrappedHome(route)) {
        // Так карточку открывает каталог (catalog_screen.dart, hub_screen.dart).
        await mount(
          t,
          MaterialApp(
            theme: appShellTheme(state),
            home: HubModeHome(
              state: state,
              mode: (
                route: route,
                name: route,
                description: '',
                art: null,
                icon: Icons.extension_outlined,
                level: null,
                levelKey: StandaloneGameHomes.levelKey(route),
              ),
            ),
          ),
        );
        expect(
          find.byKey(const Key('hub-mode-home-start')),
          findsOneWidget,
          reason: '$route: на доме нет «Начать»',
        );
        expect(
          find.byType(LevelSetupTrail),
          findsOneWidget,
          reason: '$route: на доме нет тропы уровней',
        );
      } else {
        GamePreset.set({
          ...uri.queryParameters,
          if (entry.grouped) 'hubModePicked': '1',
        });
        await mount(
          t,
          MaterialApp(
            theme: appShellTheme(state),
            home: AuroraGameScope(
              route: route,
              child: gameScreen(state, route),
            ),
          ),
        );
        expect(
          start(),
          findsWidgets,
          reason: '$route: до старта нет экрана настроек с «Начать»',
        );
      }
      await t.pumpWidget(const SizedBox.shrink());
      // HttpClient картинок держит простаивающее соединение 15 с
      // (idleTimeout) — в поддельном времени теста его надо прокрутить.
      await t.pump(const Duration(seconds: 16));
      // Проверка инвариантов идёт ДО addTearDown — сбрасываем тут.
      debugNetworkImageHttpClientProvider = null;
    });

    testWidgets('учебка (шапочка → урок): $route', (t) async {
      expect(buildable, isTrue, reason: '$route: нет нативного экрана');
      final state = await boot(t);
      if (route == '/games/breathing') {
        // The lesson still opens and renders normally. The widget runner has
        // no native audio engine to dispose during just_audio initialization.
        const audio = MethodChannel('com.ryanheise.just_audio.methods');
        final messenger = t.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(audio, (call) async {
          if (call.method == 'disposeAllPlayers') return <String, Object>{};
          throw MissingPluginException('Unexpected audio call: ${call.method}');
        });
        addTearDown(() => messenger.setMockMethodCallHandler(audio, null));
      }
      // Адрес игры не выставляем: с ним всплывает первое знакомство и закрывает шапку.
      // Без адреса каркас берёт режим, объявленный игрой (полный экран у раннера).
      GameScreenMode.debugReset();
      // Урок живёт в шапке ИГРЫ, поэтому открываем сразу поле (auto=1).
      GamePreset.set({
        ...uri.queryParameters,
        if (entry.grouped) 'hubModePicked': '1',
        'auto': '1',
      });
      await mount(
        t,
        MaterialApp(
          theme: appShellTheme(state),
          home: AuroraGameScope(route: route, child: gameScreen(state, route)),
        ),
      );
      // Полный экран (решение Дениса 06.12): шапки нет — урок живёт в меню паузы.
      final fullscreenPause = find
          .byKey(const Key('field-only-pause'))
          .hitTestable();
      if (find.byKey(const Key('game-lesson')).evaluate().isEmpty &&
          fullscreenPause.evaluate().isNotEmpty) {
        await t.tap(fullscreenPause.first);
        for (var j = 0; j < 10; j++) {
          await t.pump(const Duration(milliseconds: 60));
        }
      }
      final help = find.byKey(const Key('game-help-menu')).hitTestable();
      if (help.evaluate().isNotEmpty) {
        await t.tap(help.first);
        // Меню шапочки выезжает ~300 мс: без ожидания пункт ещё не виден.
        for (var j = 0; j < 10; j++) {
          await t.pump(const Duration(milliseconds: 60));
        }
      }
      expect(
        find.byKey(const Key('game-lesson')),
        findsWidgets,
        reason:
            '$route: шапочка не ведёт в урок (нет Key(game-lesson); '
            'без onLesson оболочка рисует шапочку «Правила»)',
      );
      // 🔴 УРОК НАЧИНАЕТСЯ С ПРАВИЛА (отзыв efaf5286, 25.12.2026): кнопка была у всех, а что делать в игре,
      // урок не говорил у 60 адресов. Адрес ставим только сейчас — с ним на входе открылось бы окно правила.
      GameRules.currentRoute = route;
      // Своё окно правила уровня («Маджонг», «Очередь зверей») закрываем, как человек.
      final card = find.byKey(const Key('level-rule-ok')).hitTestable();
      if (card.evaluate().isNotEmpty) {
        await t.tap(card);
        for (var j = 0; j < 8; j++) {
          await t.pump(const Duration(milliseconds: 60));
        }
        final cap = find.byKey(const Key('game-help-menu')).hitTestable();
        if (cap.evaluate().isNotEmpty) await t.tap(cap.first);
        for (var j = 0; j < 8; j++) {
          await t.pump(const Duration(milliseconds: 60));
        }
      }
      await t.tap(find.byKey(const Key('game-lesson')).hitTestable().first);
      // Часть игр сначала спрашивает «разбор или проба», часть готовит разбор в настоящем времени.
      final player = find.byType(LessonPlayerScreen);
      for (var j = 0; j < 25 && player.evaluate().isEmpty; j++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await t.pump(const Duration(milliseconds: 60));
        final demo = find.byWidgetPredicate((w) =>
            w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.endsWith('-demo-option')).hitTestable();
        if (demo.evaluate().isNotEmpty) await t.tap(demo.first);
      }
      expect(player, findsOneWidget, reason: '$route: урок не открылся');
      final lesson = t.widget<LessonPlayerScreen>(player);
      final first = t.widget<Text>(find.byKey(const Key('lesson-text'))).data!;
      final rule = lesson.rule ?? GameRules.introFor(route);
      expect(rule, isNotNull, reason: '$route: у игры нет правила');
      expect(rule!.length, greaterThan(40), reason: '$route: вместо правила подпись «$rule»');
      expect(first.contains(rule) || rule.contains(first) && first.length > 80, isTrue,
          reason: '$route: урок открывается не правилом, а «$first»');
      final raw = [
        for (final step in lesson.steps)
          if (step.text case final text?)
            if (RegExp(r'^[a-z]+[A-Z][A-Za-z0-9_]*$').hasMatch(text)) text
            else if (RegExp(r'\b(?:teach|face)[A-Z]\w+').firstMatch(text) case final m?) m[0]!
          else if (step.techniqueKey case final key? when !L.has(key)) key,
      ];
      expect(raw, isEmpty, reason: '$route: в уроке служебные ключи вместо текста');
      // 🔴 УРОК ОБЪЯСНЯЕТ СЛОВАМИ (решение Дениса 27.12.2026): у 45 игр «Пространства» подписи шагов
      // были «↑ · →» и «1 + 1 = 2», и гейт был зелёным. Подпись из одних знаков нельзя никому.
      // Шаг совсем без подписи — ход, который показывает сама доска: так сделаны старые разборы
      // из списка. Новой игре нужны слова в каждом шаге; список только уменьшается.
      final said = [
        for (final step in lesson.steps)
          (step.text ?? (step.techniqueKey == null ? '' : L.t(step.techniqueKey!))).trim(),
      ];
      expect(
        [for (final text in said) if (text.isNotEmpty && !lessonSpeaks(text)) text],
        isEmpty,
        reason: '$route: в подписи шага нет объяснения словами',
      );
      expect(
        said.any((text) => text.isEmpty),
        _silentLessons.contains(route),
        reason: _silentLessons.contains(route)
            ? '$route: все шаги теперь со словами — убери игру из silent_lessons_baseline.json'
            : '$route: в уроке есть шаги без объяснения',
      );
      GameRules.currentRoute = null;
      await t.pumpWidget(const SizedBox.shrink());
      // HttpClient картинок держит простаивающее соединение 15 с
      // (idleTimeout) — в поддельном времени теста его надо прокрутить.
      await t.pump(const Duration(seconds: 16));
      // Проверка инвариантов идёт ДО addTearDown — сбрасываем тут.
      debugNetworkImageHttpClientProvider = null;
    });
  }
}
