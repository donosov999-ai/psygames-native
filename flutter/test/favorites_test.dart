import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/asset_json.dart';
import 'package:psygames_flutter/shell/favorites.dart';
import 'package:psygames_flutter/shell/home_model.dart';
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
}
