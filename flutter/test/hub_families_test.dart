import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/attention_trail/families.dart';
import 'package:psygames_flutter/games/chess_hub/families.dart';
import 'package:psygames_flutter/games/conflict_new/screen.dart'
    show conflictGameRoutes;
import 'package:psygames_flutter/games/counting_hub/families.dart';
import 'package:psygames_flutter/games/runner/catalogue.dart';
import 'package:psygames_flutter/games/search_hub/families.dart';
import 'package:psygames_flutter/games/sorting_hub/families.dart';
import 'package:psygames_flutter/games/span_hub/families.dart';
import 'package:psygames_flutter/games/spatial_hub/families.dart';
import 'package:psygames_flutter/games/words_hub/families.dart';
import 'package:psygames_flutter/shell/hub_family.dart';
import 'package:psygames_flutter/shell/hub_mode_picker.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Состав восьми разделов утвердил Денис 01.01.2027: 122 карточки собраны в 38 семей. Числа —
/// игры в каждой семье по его списку; разошлось число — игра потеряна или добавлена без него.
final _hubs = <String, (List<HubFamily>, List<int>)>{
  'spatial-hub': (spatialFamilies, [2, 79, 38, 25, 30, 8]),
  'sorting-hub': (sortingFamilies, [21, 11, 19, 3, 2, 13]),
  'words-hub': (wordsFamilies, [16, 14, 9, 6, 9]),
  'search-hub': (searchFamilies, [1, 14, 2, 1, 11, 13]),
  'counting-hub': (countingFamilies, [20, 21, 14, 8]),
  'attention-conflict': (attentionDisplayFamilies, [3, 7, 6, 5]),
  'span': (spanFamilies, [10, 4, 1]),
  'chess-hub': (chessFamilies, [6, 1, 4, 4]),
};

const _languages = [
  'ru', 'en', 'es', 'de', 'zh', 'hi', 'pt', 'fr', 'it', 'ja', 'ko', 'ar', //
  'tr', 'zh-Hant', 'vi', 'id', 'pl', 'th',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final profiles = [
    for (final profile
        in (jsonDecode(File('assets/profiles.json').readAsStringSync())
                as Map)['profiles']
            as List)
      (profile as Map)['id'] as String,
  ];

  Future<void> open(
    WidgetTester t,
    String hub, {
    String profile = 'free',
    String language = 'ru',
  }) async {
    SharedPreferences.setMockInitialValues({
      'language': language,
      'psygames_active_profile': profile,
      'word_game_lang': language,
    });
    await L.load(language);
    final state = await SharedState.open();
    t.view.physicalSize = const Size(402, 2600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(MaterialApp(home: HybridApp.native['/games/$hub']!(state)));
    await t.pumpAndSettle();
  }

  // Тропа и 3D-забеги стоят первыми, семьи — после них.
  List<String> cards() => [
    for (final e in find
        .byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('hub-card-'),
        )
        .evaluate())
      (e.widget.key! as ValueKey<String>).value.substring(9),
  ];

  test('игра лежит в одной семье, числа — по списку Дениса', () {
    final seen = <String>{};
    for (final MapEntry(key: hub, value: (families, counts)) in _hubs.entries) {
      expect([for (final f in families) f.routes.length], counts, reason: hub);
      for (final route in families.expand((f) => f.routes)) {
        expect(seen.add(route), isTrue, reason: '$route дважды');
        expect(HybridApp.native[HybridApp.routeOf(route)], isNotNull, reason: route);
      }
    }
    expect(seen, hasLength(461));
    expect(seen, isNot(contains(numberRunRoute)));
  });

  for (final MapEntry(key: hub, value: (families, _)) in _hubs.entries) {
    final leads = [for (final f in families) f.routes.first];

    testWidgets('$hub: во всех профилях те же карточки в том же порядке', (t) async {
      expect(profiles.length, greaterThanOrEqualTo(13));
      for (final profile in profiles) {
        await open(t, hub, profile: profile);
        final shown = cards();
        if (hub == 'attention-conflict') {
          expect(shown.skip(2).take(leads.length), leads, reason: profile);
          expect(
            shown.skip(2 + leads.length),
            unorderedEquals(conflictGameRoutes.values),
            reason: profile,
          );
        } else {
          expect(shown.skip(2), leads, reason: profile);
        }
        expect(shown[1], '/games/$hub-3d', reason: profile);
      }
    });

    testWidgets('$hub: внутри каждой семьи — ровно её игры, у каждой своё имя', (t) async {
      for (final family in families.where((f) => f.routes.length > 1)) {
        await open(t, hub);
        await t.tap(find.byKey(ValueKey('hub-card-${family.routes.first}')));
        await t.pumpAndSettle();
        final picker = t.widget<HubModePicker>(find.byType(HubModePicker));
        expect([for (final mode in picker.options) mode.route], family.routes, reason: family.titleKey);
        final names = [for (final mode in picker.options) mode.name];
        expect(names.toSet(), hasLength(names.length), reason: '$names');
        for (final name in names) {
          expect(
            ['Классика', 'Средне', 'Легко', 'Сложно', 'Уровни', 'На скорость', 'Вперемешку'],
            isNot(contains(name)),
            reason: family.titleKey,
          );
          expect(name, isNot(startsWith('/')), reason: family.titleKey);
        }
      }
    });
  }

  // Последняя игра семьи дальше всех от карточки: её ищут поиском раздела, запускают и
  // возвращаются из неё.
  for (final MapEntry(key: hub, value: (families, _)) in _hubs.entries) {
    testWidgets('$hub: поиск, запуск и возврат ведут к той же игре', (t) async {
      final nav = GlobalKey<NavigatorState>();
      SharedPreferences.setMockInitialValues({
        'language': 'ru',
        'psygames_active_profile': 'free',
      });
      await L.load('ru');
      final state = await SharedState.open();
      t.view.physicalSize = const Size(402, 2600);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(navigatorKey: nav, home: const Scaffold()));
      Future<HubCardTap?> enter({String? back}) {
        final page = HybridApp.native['/games/$hub']!(state);
        return nav.currentState!.push<HubCardTap>(
          MaterialPageRoute(
            builder: (_) =>
                back == null ? page : HubModeResume(route: back, child: page),
          ),
        );
      }

      HubModeOption checked() {
        final list = t.widget<GameModeList>(find.byType(GameModeList));
        return list.options.singleWhere((m) => m.route == list.selectedRoute);
      }

      for (final family in families.where((f) => f.routes.length > 1)) {
        final route = family.routes.last;
        final tap = enter();
        await t.pumpAndSettle();
        final hubCard = find.byKey(ValueKey('hub-card-${family.routes.first}'));
        await t.tap(hubCard);
        await t.pumpAndSettle();
        final name = t
            .widget<HubModePicker>(find.byType(HubModePicker))
            .options
            .last
            .name;
        nav.currentState!.pop();
        await t.pumpAndSettle();
        await t.enterText(find.byKey(const Key('hub-search')), name);
        await t.pumpAndSettle();
        expect(hubCard, findsOneWidget, reason: name);
        await t.tap(hubCard);
        await t.pumpAndSettle();
        expect(checked().route, route, reason: 'поиск: $name');
        await t.tap(find.byKey(const Key('hub-mode-play')));
        await t.pumpAndSettle();
        final start = find.byKey(const Key('hub-mode-home-start'));
        if (start.evaluate().isNotEmpty) {
          await t.tap(start);
          await t.pumpAndSettle();
        }
        final launched = (await tap)!;
        expect(launched.route, route);
        final again = enter(back: launched.resumeMode ?? route);
        await t.pumpAndSettle();
        expect(checked().route, route, reason: 'возврат: $name');
        nav.currentState!.pop();
        await t.pumpAndSettle();
        nav.currentState!.pop();
        await t.pumpAndSettle();
        expect(await again, isNull);
      }
    });
  }

  test('у игр с прежними одинаковыми именами свои имена на каждом языке', () {
    const pairs = [
      ('numberSlide', 'spatialSixteen'),
      ('spatialFourWinds', 'worldKnotFourWinds'),
      ('worldSudokuSequences', 'worldLoopAdjacentWalk'),
      ('segmentMultiplication', 'worldSudokuProducts'),
      ('puzzlesUnruly', 'sudokuVariant_evenodd'),
      ('worldSudokuCoded', 'sudokuVariant_cipher'),
      ('diogenExactDiff', 'worldSudokuDifferences'),
      ('sudokuVariant_regionsum', 'worldSudokuSameSum'),
      ('worldLoopRailPool', 'puzzlesTracks'),
      ('puzzlesRange', 'worldLoopLineOfSight'),
      ('worldSudokuExtraZone', 'sudokuVariant_hyper'),
      ('worldMixBars', 'diogenRibbons'),
      ('worldCellSlashPack', 'puzzlesSlant'),
      (
        'diogenUiPuzzlesMineVariantsHexMineLoopScreenMineSearch',
        'puzzlesMines',
      ),
    ];
    const pentomino = [
      'pentomino', 'wwBlokus', 'wwKissingPolyominoes', 'wwPentasight', //
      'wwTetrasight', 'wwGarlandPair', 'wwShapeFiller', 'wwPentoPaint',
      'wwNeptune', 'wwVenus', 'wwPentonuri', 'wwDoubleStatuePark',
      'wwQuadStatuePark',
    ];
    final titles = {
      for (final (families, _) in _hubs.values)
        for (final family in families) family.titleKey,
    };
    for (final language in _languages) {
      final words =
          jsonDecode(File('assets/l10n/$language.json').readAsStringSync())
              as Map;
      for (final (a, b) in pairs) {
        expect(words[a], isNotNull, reason: '$language $a');
        expect(words[a], isNot(words[b]), reason: '$language $a');
      }
      final names = [for (final key in pentomino) words[key]];
      expect(names, isNot(contains(null)), reason: language);
      expect(names.toSet(), hasLength(names.length), reason: language);
      expect(names.join(' ').toLowerCase(), isNot(contains('blokus')));
      for (final key in titles) {
        expect(words[key], isNotNull, reason: '$language $key');
      }
    }
  });

  for (final language in _languages) {
    testWidgets('«Слова», $language: видны только семьи и игры этого языка', (t) async {
      await open(t, 'words-hub', language: language);
      final shown = cards().skip(2).toList();
      expect(shown, isNotEmpty);
      final all = wordsFamilies.expand((f) => f.routes).toSet();
      expect(shown.where((route) => !all.contains(route)), isEmpty, reason: 'карточка вне семьи');
      expect(shown.length, lessThanOrEqualTo(wordsFamilies.length));
      // Порядок семей прежний, даже если первой игры семьи на этом языке нет.
      final order = [
        for (final route in shown)
          wordsFamilies.indexWhere((f) => f.routes.contains(route)),
      ];
      expect(order, [...order]..sort());
      expect(order.toSet(), hasLength(order.length));
    });
  }
}
