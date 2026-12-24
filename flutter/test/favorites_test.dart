import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/asset_json.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/favorites.dart';
import 'package:psygames_flutter/shell/game_pet.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/home_model.dart';
import 'package:psygames_flutter/shell/hub_mode_home.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('избранное сохраняет маршрут и параметры режима и переживает reopen', () async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final store = FavoritesStore(state);
    const route = '/games/math-sprint';
    const params = {'duration': '60', 'auto': '1'};
    expect(store.contains(route, params), isFalse);
    await store.toggle(route, params);
    expect(store.contains(route, params), isTrue);
    final saved = store.load().single;
    expect(saved.route, route);
    expect(saved.params, params);

    final reopened = FavoritesStore(await SharedState.open());
    expect(reopened.contains(route, params), isTrue);
    await reopened.toggle(route, params);
    expect(reopened.contains(route, params), isFalse);
  });

  test('старая закладка «Полегче» ведёт на общую карту и не двоится', () async {
    Map<String, Object> row(String route, Map<String, String> params, int at) =>
        {'route': route, 'params': params, 'addedAt': at};
    SharedPreferences.setMockInitialValues({
      FavoritesStore.key: jsonEncode([
        row('/games/sudoku', {'mode': 'classic'}, 6),
        row('/games/sudoku', {'mode': 'junior-size', 'lvl': '3'}, 5),
        row('/games/cats', {'mode': 'sizes'}, 4),
        row('/games/cats', {}, 3),
        row('/games/sudoku', {'mode': 'killer', 'lvl': '7'}, 2),
        row('/games/anagrams', {'mode': 'classic'}, 1),
        row('/games/puzzles', {'mode': 'Solo', 'lvl': '4'}, 0),
        row('/games/puzzles', {'mode': 'Towers', 'lvl': '4'}, 0),
      ]),
    });
    final store = FavoritesStore(await SharedState.open());
    expect([for (final g in store.load()) (g.route, '${g.params}')], [
      ('/games/sudoku-classic', '{}'),
      ('/games/sudoku', '{mode: junior}'),
      ('/games/cats', '{}'),
      ('/games/sudoku', '{mode: killer, lvl: 7}'),
      ('/games/anagrams', '{mode: classic}'),
      ('/games/puzzles', '{mode: Towers, lvl: 4}'),
    ]);
    final entry = favoriteEntry('/games/cats?mode=sizes', const {})!;
    expect((entry.route, '${entry.params}'), ('/games/cats', '{}'));
  });

  test('блок избранного появляется на главной и ведёт на сохранённый режим', () async {
    await L.load('ru');
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    await FavoritesStore(state).toggle('/games/math-sprint', {'duration': '60'});
    final data = HomeData.fromJson(
      (await loadJsonAsset('assets/catalog.json')),
      (await loadJsonAsset('assets/home.json')),
    );
    final input = (jsonDecode(File('test/fixtures/home_builder_input_live.json').readAsStringSync()) as Map).cast<String, Object?>();
    final model = buildHomeModel(input, data, state: state);
    final block = (model['blocks']! as List).cast<Map>().firstWhere(
      (b) => b['kind'] == 'favouriteGames',
    );
    final card = (block['cards'] as List).cast<Map>().single;
    expect(card['href'], '/games/math-sprint?duration=60');
    expect(card['title'], 'Математический спринт');
    expect(card['label'], 'Математический спринт');
  });

  for (final template in [UiTemplate.classic, UiTemplate.aurora]) {
    testWidgets('кнопка избранного на предстартовом каркасе: ${template.name}', (
      tester,
    ) async {
      await L.load('ru');
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final owner = Object();
      PetHost.bind(
        owner,
        state,
        'http://127.0.0.1:1',
        const AlwaysStoppedAnimation<int>(0),
      );
      GameRules.currentRoute = '/games/vocab-srs?targetLang=en';
      GamePreset.set({'lang2': 'es', 'bilingual': '1'});
      addTearDown(() {
        PetHost.unbind(owner);
        GameRules.currentRoute = null;
        GamePreset.clear();
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: applyUiTemplate(classicShellTheme(Brightness.light), template),
          home: AuroraGameScope(
            route: '/games/vocab-srs',
            child: GameShell(
              title: 'Словарь SRS',
              startAction: GameStartAction(onTap: () {}),
              field: (_, _) => const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pump();
      final button = find.byKey(const Key('game-favorite'));
      expect(button, findsOneWidget);
      await tester.tap(button);
      await tester.pumpAndSettle();
      final saved = FavoritesStore(state).load().single;
      expect(saved.route, '/games/vocab-srs');
      expect(saved.params, {
        'targetLang': 'en',
        'lang2': 'es',
        'bilingual': '1',
      });
      expect(find.byIcon(Icons.star_rounded), findsOneWidget);
    });
  }

  testWidgets('дом режима не дублирует звезду и не сохраняет весь хаб', (
    tester,
  ) async {
    await L.load('ru');
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final owner = Object();
    PetHost.bind(
      owner,
      state,
      'http://127.0.0.1:1',
      const AlwaysStoppedAnimation<int>(0),
    );
    GameRules.currentRoute = '/games/sorting-hub';
    addTearDown(() {
      PetHost.unbind(owner);
      GameRules.currentRoute = null;
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: applyUiTemplate(
          classicShellTheme(Brightness.light),
          UiTemplate.aurora,
        ),
        home: HubModeHome(
          state: state,
          mode: const (
            route: '/games/kids-sort',
            name: 'Сортировка',
            description: '',
            art: null,
            icon: Icons.sort,
            level: null,
            levelKey: null,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('hub-mode-favorite')), findsOneWidget);
    expect(find.byKey(const Key('game-favorite')), findsNothing);
  });
}
