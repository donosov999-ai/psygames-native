import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/sudoku/symbols.dart';
import 'package:psygames_flutter/shell/app_look.dart';
import 'package:psygames_flutter/shell/collection_model.dart';
import 'package:psygames_flutter/shell/home_inputs.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/pet_cat.dart';
import 'package:psygames_flutter/shell/profiles.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/shop_actions.dart';
import 'package:psygames_flutter/shell/shop_model.dart';
import 'package:psygames_flutter/shell/training_history.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 🔴 КУПЛЕННОЕ ОБЯЗАНО ЧТО-ТО МЕНЯТЬ (задача psygames-shop-map-themes-20270102-899).
///
/// До 2.75.29 магазин продавал 12 тем карты уровней по 2400 монет: покупка записывалась, «Надеть»
/// нажималось, а карта их не спрашивала. Проба покупает и надевает каждый товар через [ShopActions]
/// и смотрит глазами того места, которое его показывает. Новый тип товара без показа — красное.
const profile = 'free';
final day = DateTime(2027);

/// ⚠️ ДОЛГ, а не образец: звуковые наборы магазин продаёт, а звуки приложения их не спрашивают.
/// Список только уменьшается; пункт уходит, когда набор начинает звучать.
const knownDebts = {'sound'};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ShopData data;
  late SharedState state;

  Future<void> open({String active = profile}) async {
    SharedPreferences.setMockInitialValues({
      'language': 'ru',
      'psygames_active_profile': active,
      ShopActions.tokensKey: '{"$active":1000000}',
    });
    await L.load('ru');
    state = await SharedState.open();
    data = await ShopData.load();
  }

  Map<String, Object?> obj(String name) => (jsonDecode(File('assets/$name.json').readAsStringSync()) as Map).cast<String, Object?>();
  final homeData = HomeInputsData.fromJson(
    catalog: obj('catalog'),
    inputs: obj('home_inputs'),
    home: obj('home'),
    profilesJson: obj('profiles'),
    rules: StatsRules.fromJson(obj('stats_rules')),
    figures: CollectionData.fromJson(obj('collection')),
  );
  final profiles = Profiles.parse(File('assets/profiles.json').readAsStringSync());

  /// Шапка Главной: титул, аватар, значок и рамка.
  Map<String, Object?> header() => homeInputsFrom(state, homeData,
      profiles: profiles, now: 1798862400000, wall: (ms) => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
      language: 'ru', colors: const {}, winW: 390);

  setUpAll(() {
    AppLook.useForTest((jsonDecode(File('assets/look.json').readAsStringSync()) as Map).cast<String, dynamic>());
  });

  List<String> owned() => [...jsonDecode(state.get('psygames_cosmetics_unlocked_$profile') ?? '[]') as List];

  /// Что видит человек там, где товар показан.
  Object? shown(String type) => switch (type) {
        'accent' => AppLook.accentOf(state),
        'theme' => AppLook.mapThemeOf(state),
        'coat' => PetCat.coat(state),
        'pet' => PetCat.wear(state),
        'background' => (header()['images']! as Map)['profileBg'],
        'frame' => header()['frameColor'],
        'title' => header()['titleLabel'],
        'avatar' || 'badge' => jsonEncode((header()['images']! as Map)['chip']),
        'digits' => [for (final style in digitStyles) styleOwned(style, profile, owned())].join(),
        _ => null,
      };

  Future<void> wear(Map<String, Object?> item, {String active = profile}) async {
    final shop = ShopActions(state, data);
    final id = item['id']! as String;
    await shop.perform('buy', id: id, profile: active, today: day);
    await shop.perform('toggle', id: id, profile: active, today: day);
  }

  test('каждый товар, купленный и надетый, меняет то, что видит человек', () async {
    await open();
    final dead = <String>[];
    for (final item in data.cosmetics) {
      final type = item['type']! as String;
      if (knownDebts.contains(type)) continue;
      await open();
      if (item['value'] == profile || item['value'] == data.digitDefault(profile)) {
        if (type != 'theme') continue; // своё и так надето и не продаётся
      }
      final before = shown(type);
      await wear(item);
      if (shown(type) == before) dead.add('${item['id']}');
    }
    expect(dead, isEmpty, reason: 'монеты уходят, вид не меняется');
  });

  test('долги — только те, что есть в магазине', () async {
    await open();
    expect({for (final item in data.cosmetics) item['type']}, containsAll(knownDebts));
  });

  test('все 12 тем карты продаются в каждом профиле, своя тоже', () async {
    for (final active in const ['free', 'chess', 'nzt48', 'aurora']) {
      await open(active: active);
      final themes = data.cosmetics.where((c) => c['type'] == 'theme').toList();
      expect(themes, hasLength(12));
      for (final item in themes) {
        await wear(item, active: active);
        expect(AppLook.mapThemeOf(state), item['value'], reason: active);
      }
    }
  });

  test('картинка каждой темы лежит в приложении и равна исходной', () async {
    await open();
    for (final item in data.cosmetics.where((c) => c['type'] == 'theme')) {
      final here = File('assets/map-themes/${item['value']}.webp');
      final source = File('../frontend/assets/images/level-map-themes/${item['value']}.webp');
      expect(here.existsSync(), isTrue, reason: '${item['value']}');
      expect(here.readAsBytesSync(), source.readAsBytesSync(), reason: '${item['value']}');
    }
  });

  testWidgets('надетая тема видна за картой уровней, снятая пропадает', (tester) async {
    await open();
    addTearDown(() => AppLook.mapTheme.value = null);
    Future<Set<String>> pictures() async {
      AppLook.refresh(state);
      final nav = GlobalKey<NavigatorState>();
      await tester.pumpWidget(MaterialApp(key: UniqueKey(), navigatorKey: nav, home: const SizedBox()));
      showLevelMap(nav.currentContext!, current: 3, best: 3, last: 20, stars: const {});
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      return {
        for (final box in tester.widgetList<DecoratedBox>(find.byType(DecoratedBox)))
          if (box.decoration case BoxDecoration(image: DecorationImage(image: AssetImage(:final assetName))))
            if (assetName.startsWith('assets/map-themes/')) assetName,
      };
    }

    expect(await pictures(), isEmpty, reason: 'без покупки карта прежняя');
    final chess = data.cosmetics.firstWhere((c) => c['id'] == 'theme_chess');
    await wear(chess);
    expect(await pictures(), {'assets/map-themes/chess.webp'});
    await ShopActions(state, data).perform('toggle', id: 'theme_chess', profile: profile, today: day);
    expect(await pictures(), isEmpty, reason: '«Снять» возвращает прежнюю карту');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });
}
