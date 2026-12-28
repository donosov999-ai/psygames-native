import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_hub_tile.dart';
import 'package:psygames_flutter/shell/catalog.dart';
import 'package:psygames_flutter/shell/catalog_options.dart';
import 'package:psygames_flutter/shell/catalog_screen.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_tile.dart';
import 'package:psygames_flutter/shell/game_search_aliases.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/playlist_fields.dart';
import 'package:psygames_flutter/shell/profile_catalog_playlist.dart';
import 'package:psygames_flutter/shell/profiles.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 🔴 КАТАЛОГ «ИГРЫ»: ПОИСК И ФИЛЬТР ШИРЕ РАЗВИЛОК (задачи f5025027, 9bd1b15d).
///
/// Приёмка карточки: на 390×844 и 360×640, en-US и ru; поиск находит игру по английскому и
/// русскому названию; фильтр даёт плоский список; проба экрана + мутация. Решение Дениса:
/// поиск и фильтр — по ВСЕМ играм, без отсева по профилю; разделы без поиска — список профиля.
/// Данные — настоящие ассеты (`catalog.json`, `hubs.json`, словари), не выдуманные.
Map<String, dynamic> _asset(String p) => jsonDecode(File(p).readAsStringSync()) as Map<String, dynamic>;
Map<String, String> _dict(String lang) => _asset('assets/l10n/$lang.json').cast<String, String>();

Catalog _catalog() {
  final names = <String, List<String>>{};
  final base = Catalog.fromJson(_asset('assets/catalog.json'), _asset('assets/hubs.json'));
  for (final lang in ['en', 'ru']) {
    final d = _dict(lang);
    for (final e in base.entries) {
      final v = d[e.nameKey];
      if (v != null) (names[e.nameKey] ??= []).add(v);
    }
  }
  return Catalog(categories: base.categories, games: base.games, entries: base.entries, names: names, hubMembership: base.hubMembership);
}

Future<void> _open(WidgetTester t, Widget screen, {Size size = const Size(390, 844), ThemeData? theme}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.runAsync(() async {
    await t.pumpWidget(MaterialApp(
      theme: theme,
      home: Navigator(onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => screen)),
    ));
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 50));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (find.byType(ListTile).evaluate().isNotEmpty ||
          find.byType(GameTile).evaluate().isNotEmpty ||
          find.byType(AuroraHubTile).evaluate().isNotEmpty) {
        break;
      }
    }
  });
  await t.pump();
}

Future<void> _type(WidgetTester t, Key field, String text) async {
  await t.enterText(find.byKey(field), text);
  await t.pump();
}

Future<void> _chooseList(WidgetTester t) async {
  await t.tap(find.byKey(const ValueKey('catalog-view')));
  await t.pumpAndSettle();
  await t.tap(find.text(L.t('catalogListView')));
  await t.pumpAndSettle();
}

void main() {
  test('global search lists the original names of the three cube modes', () {
    final catalog = _catalog();
    const names = {
      'Куб по полю': '/games/puzzles?mode=Cube',
      'Путь кубика': '/games/cube-marked-route',
      'Путь кубика II': '/games/cube-face-route',
    };
    for (final entry in names.entries) {
      expect(catalog.find(entry.key, null).first.route, entry.value);
    }
    for (final route in names.values.skip(1)) {
      expect(catalog.games.map((entry) => entry.route), isNot(contains(route)));
      expect(catalog.hubMembership['/games/spatial-hub'], isNot(contains(route)));
    }
  });

  test('mode addresses support escaped spaces and puzzle aliases', () {
    final catalog = _catalog();
    const route = '/games/puzzles?mode=Same%20Game';
    expect(catalog.find(route, null).map((entry) => entry.route), contains(route));
    expect(
      gameSearchRank(
        route: route,
        name: 'Same Game',
        query: '/games/puzzles?mode=Same%ZZ',
      ),
      isNull,
    );
    final aliases = _asset('assets/game-search-aliases.json');
    const pearl = '/games/puzzles?mode=Pearl';
    for (final query in ['Масю', 'Мася', 'Masyu']) {
      expect(
        gameSearchRank(
          route: pearl,
          name: 'Жемчужная петля',
          query: query,
          aliases: (aliases[pearl] as List).cast<String>(),
        ),
        1,
      );
    }
  });
  test('Shikaku and Шикаку identify the existing Rectangles card', () {
    final aliases = _asset('assets/game-search-aliases.json');
    const route = '/games/puzzles?mode=Rectangles';
    for (final query in ['Shikaku', 'Шикаку']) {
      expect(
        gameSearchRank(
          route: route,
          name: 'Прямоугольники',
          query: query,
          aliases: (aliases[route] as List).cast<String>(),
        ),
        1,
      );
    }
  });
  late SharedState state;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = await SharedState.open();
    L.useForTest('en', _dict('en'));
  });

  group('модель', () {
    test('both age playlists resolve the agreed native catalogue routes', () async {
      final profiles = Profiles.parse(File('assets/profiles.json').readAsStringSync());
      Profiles.useForTest(profiles);
      final catalog = _catalog();
      expect(profiles.byId('kids')!.games, isNull);
      expect(profiles.byId('preschool')!.games, isNull);
      for (final (profile, startCount, nextCount) in [('preschool', 4, 2), ('kids', 6, 4)]) {
        await state.set(Profiles.activeKey, profile);
        final list = ProfileCatalogPlaylist.read(state, catalog)!;
        expect(list.start, hasLength(startCount));
        expect(list.next, hasLength(nextCount));
        final primary = '/games/picture-pairs?pairsMode=${profile == 'kids' ? 'levels' : 'kids'}';
        expect(list.start, contains(primary));
        expect(list.launchFor('/games/picture-pairs'), primary);
        expect(CatalogOptions.profileOnly(state), isTrue);
        expect(ProfileSelection(state, catalog).includes('/games/n-back'), isFalse);
      }
      await state.set(PlaylistFields.storageKey, jsonEncode({
        PlaylistFields.profiles: {'kids': {PlaylistFields.catalog: {
          PlaylistFields.start: ['/games/does-not-exist'],
        }}},
      }));
      expect(ProfileCatalogPlaylist.read(state, catalog)!.start, hasLength(6));
    });

    testWidgets('preschool tabs use the exact playlist mode and keep full catalogue a tap away', (t) async {
      Profiles.useForTest(Profiles.parse(File('assets/profiles.json').readAsStringSync()));
      L.useForTest('ru', _dict('ru'));
      await state.set(Profiles.activeKey, 'preschool');
      final opened = <String>[];
      await _open(t, CatalogScreen(state: state, catalog: _catalog(), onOpen: opened.add, embedded: true),
        size: const Size(320, 800));
      await _chooseList(t);
      final start = find.byKey(const ValueKey('catalog-playlist-start'));
      final next = find.byKey(const ValueKey('catalog-playlist-next'));
      expect(find.descendant(of: start, matching: find.byType(ListTile)), findsNWidgets(4));
      expect(find.descendant(of: next, matching: find.byType(ListTile)), findsNWidgets(2));
      final pairs = find.byKey(const ValueKey('catalog-list-item-/games/picture-pairs?pairsMode=kids'));
      await t.ensureVisible(pairs);
      await t.pumpAndSettle();
      await t.tap(pairs);
      expect(opened, ['/games/picture-pairs?pairsMode=kids']);
      t.widget<ListView>(find.byKey(const ValueKey('catalog-list'))).controller!.jumpTo(0);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('catalog-filter')));
      await t.pumpAndSettle();
      await t.tap(find.text('Все игры').last);
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('catalog-profile-playlist')), findsNothing);
      expect(find.byKey(const ValueKey('catalog-sections')), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('profile playlist opens as the NZT-style grid by default', (t) async {
      Profiles.useForTest(Profiles.parse(File('assets/profiles.json').readAsStringSync()));
      await state.set(Profiles.activeKey, 'kids');
      await _open(t, CatalogScreen(state: state, catalog: _catalog(), onOpen: (_) {}, embedded: true));
      expect(find.byKey(const ValueKey('catalog-profile-playlist')), findsOneWidget);
      expect(find.byKey(const ValueKey('catalog-playlist-item-/games/corsi')), findsOneWidget);
      expect(find.byKey(const ValueKey('catalog-list-item-/games/corsi')), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('saved composition changes the playlist without restarting the catalog', (t) async {
      Profiles.useForTest(Profiles.parse(File('assets/profiles.json').readAsStringSync()));
      await state.set(Profiles.activeKey, 'kids');
      final opened = <String>[];
      await _open(t, CatalogScreen(state: state, catalog: _catalog(), onOpen: opened.add, embedded: true));
      await _chooseList(t);
      expect(find.byKey(const ValueKey('catalog-list-item-/games/picture-pairs?pairsMode=levels')), findsOneWidget);
      await state.set(PlaylistFields.storageKey, jsonEncode({
        PlaylistFields.profiles: {'kids': {PlaylistFields.catalog: {
          PlaylistFields.start: ['/games/kids-find'],
          PlaylistFields.next: <String>[],
        }}},
      }));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('catalog-playlist-next')), findsNothing);
      final game = find.byKey(const ValueKey('catalog-list-item-/games/kids-find'));
      expect(game, findsOneWidget);
      await t.tap(game);
      expect(opened, ['/games/kids-find']);
      expect(t.takeException(), isNull);
    });

    testWidgets('история под поиском берётся из партий, а не из открытий и рекомендаций', (t) async {
      final routes = <String>[];
      final id = state.activeProfile;
      await state.set('psygames_sessions', jsonEncode([
        {'profile_id': id, 'game_type': 'math_sprint', 'timestamp': '2026-11-30T11:00:00Z'},
        {'profile_id': id, 'game_type': 'puzzles', 'mode': 'Bridges', 'timestamp': '2026-12-01T11:00:00Z'},
        {'profile_id': id, 'game_type': 'anagrams_square', 'timestamp': '2026-11-29T11:00:00Z'},
        {'profile_id': id, 'game_type': 'sudoku', 'timestamp': '2026-12-02T11:00:00Z', 'details': {'lesson': true}},
        {'profile_id': 'chess', 'game_type': 'corsi', 'timestamp': '2026-12-02T12:00:00Z'},
      ]));
      await state.set('psygames_play_affinity_v1_$id', '[["/games/sudoku",1796130000000]]');
      await _open(t, CatalogScreen(state: state, catalog: _catalog(), onOpen: routes.add, embedded: true));
      final search = find.byKey(const ValueKey('catalog-search'));
      final bridge = find.byKey(const ValueKey('recent-/games/puzzles?mode=Bridges'));
      final math = find.byKey(const ValueKey('recent-/games/math-sprint'));
      expect(t.getTopLeft(search).dy, lessThan(t.getTopLeft(bridge).dy));
      final filter = find.byKey(const ValueKey('catalog-filter'));
      expect(t.getBottomLeft(bridge).dy, lessThan(t.getTopLeft(filter).dy));
      expect(math, findsOneWidget);
      final anagram = find.byKey(const ValueKey('recent-/games/anagrams?mode=square'));
      expect(anagram, findsOneWidget);
      final tiles = [bridge, math, anagram];
      expect(find.byKey(const ValueKey('home-most-played')), findsNothing);
      final positions = tiles.map(t.getTopLeft).toList();
      expect(positions.map((p) => p.dy).toSet(), hasLength(1));
      expect(positions[0].dx, lessThan(positions[1].dx));
      expect(positions[1].dx, lessThan(positions[2].dx));
      final image = t.widget<Image>(find.descendant(of: bridge, matching: find.byType(Image)));
      expect((image.image as AssetImage).assetName, 'assets/game_icons/puzzle_bridges.webp');
      expect(find.byKey(const ValueKey('recent-/games/sudoku')), findsNothing);
      expect(find.byKey(const ValueKey('recent-/games/corsi')), findsNothing);
      await t.tap(bridge);
      expect(routes, ['/games/puzzles?mode=Bridges']);
      await _type(t, const ValueKey('catalog-search'), 'Sudoku');
      expect(bridge, findsNothing);
      await t.tap(find.byKey(const ValueKey('catalog-search-clear')));
      await t.pump();
      expect(bridge, findsOneWidget);
      await state.set('psygames_active_profile', 'chess');
      await t.pump();
      expect(bridge, findsNothing);
      expect(find.byKey(const ValueKey('recent-/games/corsi')), findsOneWidget);
      await state.set(CatalogOptions.key(state, 'scope'), 'all');
      await t.pumpAndSettle();
      final searchY = t.getTopLeft(search).dy;
      await t.drag(find.byKey(const ValueKey('catalog-list')), const Offset(0, -350));
      await t.pumpAndSettle();
      expect(t.getTopLeft(search).dy, searchY);
      final list = t.widget<ListView>(find.byKey(const ValueKey('catalog-list')));
      expect(list.controller!.offset, greaterThan(0));
      await _type(t, const ValueKey('catalog-search'), '/games/word-pairs');
      expect(list.controller!.offset, 0);
      expect(find.byKey(const ValueKey('catalog-row-/games/word-pairs')).hitTestable(), findsOneWidget);
    });

    testWidgets('one toolbar: scope, recency and list preserve the hubs', (t) async {
      L.useForTest('ru', _dict('ru'));
      await state.set('psygames_active_profile', 'free');
      final routes = <String>[];
      final catalog = _catalog();
      await state.set('psygames_sessions', jsonEncode([
        {'profile_id': 'free', 'game_type': 'stroop', 'timestamp': '2026-12-02T08:00:00Z'},
        {'profile_id': 'free', 'game_type': 'stroop', 'timestamp': '2026-12-03T08:00:00Z'},
        {'profile_id': 'free', 'game_type': 'math_sprint', 'timestamp': '2026-12-04T08:00:00Z'},
      ]));
      await _open(t, CatalogScreen(state: state, catalog: catalog, onOpen: routes.add, embedded: true),
        size: const Size(320, 800));
      Finder key(String key) => find.byKey(ValueKey(key));
      final controls = ['catalog-filter', 'catalog-sort', 'catalog-view'].map(key).toList();
      expect(controls.map((f) => t.getTopLeft(f).dy).toSet(), hasLength(1));
      expect(find.text('Недавно'), findsOneWidget);
      final countHub = key('catalog-tile-/games/counting-hub');
      final conflictHub = key('catalog-tile-/games/attention-conflict');
      final a = t.getTopLeft(countHub);
      final b = t.getTopLeft(conflictHub);
      expect(a.dy < b.dy || a.dy == b.dy && a.dx < b.dx, isTrue);
      expect(key('catalog-tile-/games/math-sprint'), findsNothing);
      await t.tap(key('catalog-view'));
      await t.pumpAndSettle();
      await t.tap(find.text('Список'));
      await t.pumpAndSettle();
      final countRow = key('catalog-row-/games/counting-hub');
      final conflictRow = key('catalog-row-/games/attention-conflict');
      expect(t.getTopLeft(countRow).dy, lessThan(t.getTopLeft(conflictRow).dy));
      expect(key('catalog-flat'), findsNothing);
      expect(state.get(CatalogOptions.key(state, 'view')), 'list');
      await t.tap(key('catalog-sort'));
      await t.pumpAndSettle();
      await t.tap(find.text('Чаще играли'));
      await t.pumpAndSettle();
      expect(t.getTopLeft(conflictRow).dy, lessThan(t.getTopLeft(countRow).dy));
      await t.tap(key('catalog-sort'));
      await t.pumpAndSettle();
      await t.tap(find.text('Недавно играли'));
      await t.pumpAndSettle();
      await t.tap(key('catalog-filter'));
      await t.pumpAndSettle();
      await t.tap(find.text('По профилю'));
      await t.pumpAndSettle();
      expect(state.get(CatalogOptions.key(state, 'scope')), 'profile');
      await t.ensureVisible(countRow);
      await t.tap(countRow);
      final opened = Uri.parse(routes.single);
      expect(opened.path, '/games/counting-hub');
      expect(opened.queryParameters, {'catalogOrder': 'recent', 'catalogProfile': '1'});
    });
    for (final (profile, route) in [
      ('chess', '/games/chess-hub'),
      ('vasilyeva', '/games/search-hub'),
      ('polyglot', '/games/languages-hub'),
    ]) {
      testWidgets('$profile: relevant hub goes first, all 13 stay visible', (t) async {
        await state.set('psygames_active_profile', profile);
        await _open(t, CatalogScreen(state: state, catalog: _catalog()));
        final tiles = find.byWidgetPredicate((w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('catalog-tile-'));
        expect(tiles.evaluate().first.widget.key, ValueKey('catalog-tile-$route'));
        await t.pumpWidget(const SizedBox.shrink());
        await _open(t, CatalogScreen(
          key: const ValueKey('filtered-hubs'), state: state, catalog: _catalog(),
          initialFilter: const CatalogFilter.hubs(),
        ));
        final rows = find.byType(ListTile);
        expect(rows, findsNWidgets(13));
        expect(rows.evaluate().first.widget.key, ValueKey('catalog-row-$route'));
      });
    }
    testWidgets('home query opens catalog already filtered and can be cleared', (t) async {
      await _open(t, CatalogScreen(state: state, catalog: _catalog(), initialQuery: '  Bridges  '));
      expect(find.byKey(const ValueKey('catalog-flat')), findsOneWidget);
      final field = t.widget<TextField>(find.byKey(const ValueKey('catalog-search')));
      expect(field.controller!.text, 'Bridges');
      expect(find.byType(ListTile), findsWidgets);
      await t.tap(find.byKey(const ValueKey('catalog-search-clear')));
      await t.pump();
      expect(find.byKey(const ValueKey('catalog-sections')), findsOneWidget);
      expect(t.takeException(), isNull);
    });
    test('🔴 поиск видит ВСЕ игры: записи GAMES и каждую карточку за развилками', () {
      final c = _catalog();
      final hubs = _asset('assets/hubs.json')['hubs'] as Map<String, dynamic>;
      final routes = {
        for (final g in c.games) g.route,
        for (final l in hubs.values) for (final x in l as List) (x as Map)['route'] as String,
      };
      expect(c.entries.map((e) => e.route).toSet(), containsAll(routes));
      expect(c.entries.length, greaterThanOrEqualTo(routes.length));
      expect(routes.length, greaterThan(c.games.length), reason: 'за развилками есть игры, которых нет в GAMES');
    });

    test('🔴 полный доступ не выносит игры из живых развилок отдельными плитками', () {
      final c = _catalog();
      final sections = c.sectionGames(null).map((game) => game.route).toSet();
      for (final route in [
        '/games/word-pairs',
        '/games/vocab-srs',
        '/games/semantic-sort',
        '/games/pseudoword-echo',
        '/games/phoneme-pairs',
      ]) {
        expect(sections, isNot(contains(route)), reason: '$route уже доступна внутри развилки');
        expect(c.find(route, null).map((game) => game.route), contains(route), reason: 'поиск сохраняет прямой вход');
      }
      expect(sections, containsAll(['/games/mnemonics-hub', '/games/languages-hub']));
      expect(sections.length, lessThan(c.games.length));
    });

    test('🔴 карточка без своей записи берёт раздел и навык у развилки', () {
      final c = _catalog();
      final bridges = c.entries.firstWhere((e) => e.route == '/games/puzzles?mode=Bridges');
      // 07.10.2026: развилка «Головоломки» распущена (решение Дениса 18.09, ca6f3e00) — «Мосты» стоят в «Пространстве».
      final hub = c.games.firstWhere((g) => g.route == '/games/spatial-hub');
      expect([bridges.category, bridges.skillKey], [hub.category, hub.skillKey]);
      final stroop = c.entries.where((e) => e.route == '/games/stroop').toList();
      expect(stroop, hasLength(1), reason: 'повторов нет: игра GAMES и карточка развилки — одна строка');
      expect(stroop.single.id, 'stroop', reason: 'своя запись главнее: у неё свой навык');
    });

    test('🔴 английский экран находит игру и по-английски, и по-русски, и по адресу', () {
      final c = _catalog();
      for (final q in ['bridges', 'Мосты', 'мост', 'mode=bridges']) {
        expect(c.find(q, null).map((e) => e.route), contains('/games/puzzles?mode=Bridges'), reason: '«$q»');
      }
      expect(c.find('zzzqqq', null), isEmpty);
    });

    test('🔴 фильтр шире развилок: разделы + навыки больше 13', () {
      final c = _catalog();
      expect(c.categories.length + c.skills.length, greaterThan(13));
      final logic = c.find('', const CatalogFilter.section('logic'));
      expect(logic.every((e) => e.category == 'logic'), isTrue);
      expect(logic.map((e) => e.route), contains('/games/puzzles?mode=Bridges'), reason: 'фильтр тоже по ВСЕМ играм');
      final insp = c.find('', const CatalogFilter.skill('skillInhibition'));
      expect(insp.map((e) => e.route), contains('/games/stroop'));
      expect(insp.every((e) => e.skillKey == 'skillInhibition'), isTrue);
    });

    test('🔴 подпись навыка — целиком, как на карточке: есть на всех двенадцати языках', () {
      final c = _catalog();
      for (final lang in ['en', 'ru', 'de', 'es', 'fr', 'it', 'pt', 'ar', 'hi', 'zh', 'ja', 'ko']) {
        L.useForTest(lang, _dict(lang));
        for (final k in c.skills) {
          expect(skillTitle(k), isNot(k), reason: '$lang: нет строки навыка $k');
          expect(skillTitle(k), L.t(k), reason: '$lang/$k: срезанная подпись в ru стоит в винительном падеже');
        }
      }
      L.useForTest('ru', _dict('ru'));
      expect(skillTitle('skillInhibition'), startsWith('Тренируем'));
    });
  });

  group('экран «Игры»', () {
    testWidgets('Аврора: старые квадратные иллюстрированные хабы в двух колонках', (t) async {
      L.useForTest('ru', _dict('ru'));
      await _open(
        t,
        CatalogScreen(state: state, catalog: _catalog()),
        size: const Size(430, 932),
        theme: applyUiTemplate(classicShellTheme(Brightness.light), UiTemplate.aurora),
      );
      final tiles = find.byWidgetPredicate((w) => w is AuroraHubTile && w.asset != null);
      final first = t.getRect(tiles.at(0));
      final second = t.getRect(tiles.at(1));
      final third = t.getRect(tiles.at(2));
      expect(first.width, closeTo(first.height, 0.5));
      expect(second.top, closeTo(first.top, 0.5));
      expect(second.left, greaterThan(first.right));
      expect(third.top, greaterThan(first.bottom));
      expect(find.text('Все развилки'), findsOneWidget);
      expect(find.byKey(const Key('catalog-chip-categories')), findsNothing);
      expect(t.takeException(), isNull);
    });

    for (final size in const [Size(390, 844), Size(360, 640)]) {
      testWidgets('🔴 ${size.width.toInt()}×${size.height.toInt()}: разделы → поиск → плоский список → нажатие отдаёт маршрут',
          (t) async {
        await _open(t, CatalogScreen(state: state), size: size);
        expect(find.byKey(const ValueKey('catalog-sections')), findsOneWidget);
        expect(find.byKey(const ValueKey('catalog-section-memory')), findsOneWidget);

        await _type(t, const ValueKey('catalog-search'), 'Мосты');
        expect(find.byKey(const ValueKey('catalog-flat')), findsOneWidget);
        expect(find.byKey(const ValueKey('catalog-row-/games/puzzles?mode=Bridges')), findsOneWidget);

        await _type(t, const ValueKey('catalog-search'), 'zzzqqq');
        expect(find.byKey(const ValueKey('catalog-nothing')), findsOneWidget);
        expect(find.text('No games match your search'), findsOneWidget);
        expect(t.takeException(), isNull, reason: 'нет переполнений');
      });
    }

    testWidgets('🔴 фильтр по навыку из выпадающего списка — плоский список этого навыка', (t) async {
      await _open(t, CatalogScreen(state: state));
      await t.tap(find.byKey(const ValueKey('catalog-filter')));
      await t.pumpAndSettle();
      expect(find.text('SKILLS'), findsWidgets, reason: 'группа навыков в списке');
      final label = skillTitle('skillInhibition');
      // Список фильтра длинный (6 разделов + 29 навыков) и строит только видимые строки. Ищем
      // ТОЛЬКО в меню: та же подпись навыка стоит и на плитках под ним.
      final menu = find.byType(Scrollable).last;
      final item = find.descendant(of: menu, matching: find.text(label));
      await t.scrollUntilVisible(item, 200, scrollable: menu);
      await t.tap(item.last);
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('catalog-flat')), findsOneWidget);
      // Выдача — в той же прокрутке, что поиск и фильтр (99628ecf: «всё в том же окне»).
      final flat = find.descendant(of: find.byKey(const ValueKey('catalog-list')), matching: find.byType(Scrollable)).first;
      await t.scrollUntilVisible(find.byKey(const ValueKey('catalog-row-/games/stroop')), 300, scrollable: flat);
      expect(find.byKey(const ValueKey('catalog-row-/games/stroop')), findsOneWidget);
      // Шульте — навык «внимание»: в списке «торможения» её нет нигде, даже ниже.
      await t.scrollUntilVisible(find.byKey(const ValueKey('catalog-row-/games/stroop')), -300, scrollable: flat);
      expect(find.byKey(const ValueKey('catalog-row-/games/schulte')), findsNothing);
    });

    testWidgets('🔴 нажатие на строку возвращает маршрут оболочке', (t) async {
      Object? got;
      t.view.physicalSize = const Size(780, 1688);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.runAsync(() async {
        await t.pumpWidget(MaterialApp(
          home: Builder(
            builder: (ctx) => TextButton(
              onPressed: () async => got = await Navigator.of(ctx)
                  .push<Object?>(MaterialPageRoute<Object?>(builder: (_) => CatalogScreen(state: state))),
              child: const Text('go'),
            ),
          ),
        ));
      });
      await t.tap(find.text('go'));
      await t.runAsync(() async {
        for (var i = 0; i < 60; i++) {
          await t.pump(const Duration(milliseconds: 50));
          await Future<void>.delayed(const Duration(milliseconds: 50));
          if (find.byType(ListTile).evaluate().isNotEmpty || find.byType(GameTile).evaluate().isNotEmpty) break;
        }
      });
      await _type(t, const ValueKey('catalog-search'), 'bridges');
      await t.tap(find.byKey(const ValueKey('catalog-row-/games/puzzles?mode=Bridges')));
      await t.pumpAndSettle();
      expect(got, isA<HubCardTap>());
      expect((got! as HubCardTap).route, '/games/puzzles?mode=Bridges');
    });

    testWidgets('🔴 разделы — список ПРОФИЛЯ от веба; поиск — по всем играм', (t) async {
      Profiles.allProfilesAllGames = false;
      addTearDown(() => Profiles.allProfilesAllGames = true);
      await state.set(HubScreen.visibleKey,
          jsonEncode({'profile': state.activeProfile, 'hubs': {}, 'catalog': ['schulte_table', 'puzzles_hub']}));
      await _open(t, CatalogScreen(state: state));
      expect(find.byKey(const ValueKey('catalog-tile-/games/schulte')), findsOneWidget);
      expect(find.byKey(const ValueKey('catalog-tile-/games/stroop')), findsNothing, reason: 'профиль её не открывает');
      await _type(t, const ValueKey('catalog-search'), 'stroop');
      expect(find.byKey(const ValueKey('catalog-row-/games/stroop')), findsOneWidget,
          reason: 'решение Дениса: поиск не режется профилем');
    });

    testWidgets('список посчитан для ДРУГОГО профиля — не применяется', (t) async {
      await state.set(HubScreen.visibleKey, jsonEncode({'profile': 'kids', 'hubs': {}, 'catalog': ['schulte_table']}));
      await _open(t, CatalogScreen(state: state));
      // Первая плитка раздела «Память» — развилка «Объём памяти»: чужой список её бы спрятал.
      expect(find.byKey(const ValueKey('catalog-tile-/games/span')), findsOneWidget);
    });

    testWidgets('🔴 по умолчанию — ПЛИТКИ веба, не строки; строки — только при поиске; очистка возвращает плитки', (t) async {
      await _open(t, CatalogScreen(state: state, embedded: true));
      expect(find.byKey(const ValueKey('catalog-sections')), findsOneWidget);
      expect(find.byType(GameTile), findsWidgets);
      expect(find.byType(ListTile), findsNothing, reason: 'правило 4e679f41: плитки→список без согласования нельзя');
      expect(find.byType(AppBar), findsNothing, reason: 'вкладка оболочки: своей панели нет, нижние вкладки на месте');
      await _type(t, const ValueKey('catalog-search'), 'bridges');
      expect(find.byType(GameTile), findsNothing);
      expect(find.byKey(const ValueKey('catalog-row-/games/puzzles?mode=Bridges')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('catalog-search-clear')));
      await t.pump();
      expect(find.byType(GameTile), findsWidgets);
    });

    testWidgets('🔴 плитка развилки — счётчик игр; звёзды уровней — из общей памяти, как у веба', (t) async {
      Profiles.allProfilesAllGames = false;
      addTearDown(() => Profiles.allProfilesAllGames = true);
      await state.set(HubScreen.visibleKey, jsonEncode({
        'profile': state.activeProfile,
        'hubs': {'/games/span': ['/games/digit-span', '/games/corsi']},
        'catalog': ['span_group', 'schulte_table'],
      }));
      await state.set('psygames_schulte_table_stars___shared__', jsonEncode({'1': 3, '2': 1, '3': 0}));
      await _open(t, CatalogScreen(state: state, embedded: true));
      final span = find.byKey(const ValueKey('catalog-tile-/games/span'));
      expect(find.descendant(of: span, matching: find.byKey(const ValueKey('tile-hubcount'))), findsOneWidget);
      final count = t.widget<Text>(find.descendant(
        of: find.descendant(of: span, matching: find.byKey(const ValueKey('tile-hubcount'))),
        matching: find.byType(Text),
      ).first).data;
      expect(int.tryParse(count ?? ''), greaterThanOrEqualTo(2), reason: 'число — полный состав развилки');
      final schulte = find.byKey(const ValueKey('catalog-tile-/games/schulte'));
      expect(find.descendant(of: schulte, matching: find.text('⭐ 2/15')), findsOneWidget,
          reason: 'useAllLevelStars: уровни со звёздами > 0');
      expect(find.descendant(of: schulte, matching: find.byKey(const ValueKey('tile-hubcount'))), findsNothing);
    });

    testWidgets('🔴 во вкладке игру открывает оболочка — экран не снимается', (t) async {
      String? opened;
      await _open(t, CatalogScreen(state: state, embedded: true, onOpen: (r) => opened = r));
      await t.tap(find.byKey(const ValueKey('catalog-tile-/games/span')));
      await t.pump();
      expect(Uri.parse(opened!).path, '/games/span');
      expect(Uri.parse(opened!).queryParameters['catalogOrder'], 'recent');
      expect(find.byType(CatalogScreen), findsOneWidget);
    });

    testWidgets('русский экран: подписи по-русски, поиск по английскому имени работает', (t) async {
      L.useForTest('ru', _dict('ru'));
      await _open(t, CatalogScreen(state: state));
      expect(find.text('Найти игру'), findsOneWidget);
      await _type(t, const ValueKey('catalog-search'), 'Bridges');
      expect(find.text('Мосты'), findsOneWidget);
    });
  });

  group('развилка', () {
    // 07.10.2026: развилка «Головоломки» распущена (решение Дениса 18.09, ca6f3e00): «Чёрный ящик» теперь в «Пространстве»; навыков там несколько,
    // поэтому проверка «фильтра нет» ушла вместе с развилкой — поиск проверяется здесь.
    testWidgets('🔴 «Пространство»: поиск по-русски сужает развилку', (t) async {
      await _open(
          t,
          HubScreen(
              state: state, hubRoute: '/games/spatial-hub', icon: Icons.extension, gradient: const [Colors.blue, Colors.indigo]));
      final before = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('hub-card-')).evaluate().length;
      expect(before, greaterThan(1));
      // Решение Дениса 04.10 (99628ecf, п. 4): видимый поиск НАД карточками, не значком в панели.
      expect(find.byKey(const ValueKey('hub-search')), findsOneWidget);
      expect(find.byKey(const ValueKey('hub-search-toggle')), findsNothing);
      // Состав развилки зависит от раскладки профиля (режимы Тэтхэма разнесены по тематическим):
      // у профиля по умолчанию здесь «Чёрный ящик», и в адресе у него пробел (`Black%20Box`).
      await _type(t, const ValueKey('hub-search'), 'чёрный');
      expect(find.byKey(const ValueKey('hub-card-/games/puzzles?mode=Black%20Box')), findsOneWidget);
      expect(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('hub-card-')), findsOneWidget);
      await _type(t, const ValueKey('hub-search'), 'zzzqqq');
      expect(find.byKey(const ValueKey('hub-nothing')), findsOneWidget);
    });

    testWidgets('🔴 «Конфликт внимания»: навыков несколько — фильтр есть и отбирает', (t) async {
      await _open(
          t,
          HubScreen(
              state: state,
              hubRoute: '/games/attention-conflict',
              icon: Icons.bolt,
              gradient: const [Colors.red, Colors.orange]));
      expect(find.byKey(const ValueKey('hub-filter')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('hub-filter')));
      await t.pumpAndSettle();
      await t.tap(find.text(skillTitle('skillInhibition')).last);
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('hub-card-/games/stroop')), findsOneWidget);
      final shown = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('hub-card-')).evaluate().length;
      expect(shown, lessThan(8), reason: 'фильтр отбирает, а не показывает все 8 (Корректура уехала в «Поиск глазами»)');
    });
  });
}
