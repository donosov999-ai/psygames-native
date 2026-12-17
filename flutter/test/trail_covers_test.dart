import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/authored_trails/existing_cards.dart';
import 'package:psygames_flutter/games/authored_trails/registry.dart';
import 'package:psygames_flutter/shell/asset_json.dart';
import 'package:psygames_flutter/shell/home_model.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'trail cover manifest matches existing entries and 512px WebP files',
    () async {
      final rows = (jsonDecode(
        File('assets/trail_covers/manifest.json').readAsStringSync(),
      ) as List).cast<Map<String, dynamic>>();
      expect(rows, hasLength(14));
      for (final row in rows) {
        final route = row['trailRoute'] as String;
        expect(
          HybridApp.native,
          contains(route),
          reason: '${row['title']}: маршрут должен уже существовать',
        );
        final file = 'assets/${row['file']}'.replaceAll(
          'assets/covers/',
          'assets/trail_covers/',
        );
        final codec = await ui.instantiateImageCodec(
          File(file).readAsBytesSync(),
        );
        final frame = await codec.getNextFrame();
        expect(frame.image.width, 512, reason: file);
        expect(frame.image.height, 512, reason: file);
        frame.image.dispose();
        codec.dispose();
      }
      expect(
        rows.singleWhere((row) => row['title'] == 'Мультитропа')['trailRoute'],
        '/games/unified-trail',
      );
    },
  );

  test('every hub keeps its trail card in every active profile', () async {
    final rows = (jsonDecode(
      File('assets/trail_covers/manifest.json').readAsStringSync(),
    ) as List).cast<Map<String, dynamic>>();
    final profiles =
        (jsonDecode(File('assets/profiles.json').readAsStringSync())['profiles']
                as List)
            .cast<Map<String, dynamic>>();
    final bundle = await HubCardRoster.loadCatalog();
    for (final row in rows.where((row) => row['hubRoute'] != null)) {
      final route = row['trailRoute'] as String;
      final pinned = switch (route) {
        '/games/span-trail' => spanTrailCard,
        '/games/sudoku' => sudokuTrailCard,
        '/games/spatial-trail' => spatialTrailCard,
        '/games/attention-trail' => attentionTrailCard,
        '/games/words-trail' => wordsTrailCard,
        _ =>
          HubTrailKind.values
              .singleWhere((kind) => kind.route == route)
              .previewCard,
      };
      expect(pinned, isNotNull, reason: row['title'] as String);
      for (final profile in profiles) {
        final id = profile['id'] as String;
        SharedPreferences.setMockInitialValues({'psygames_active_profile': id});
        final state = await SharedState.open();
        final cards = HubCardRoster(
          state,
          row['hubRoute'] as String,
        ).resolve(bundle, pinned: pinned).cards;
        expect(
          cards.map((card) => card.route),
          contains(route),
          reason: '${row['title']}: $id',
        );
        expect(
          cards.firstWhere((card) => card.route == route).coverAsset,
          isNotNull,
          reason: '${row['title']}: обложка $id',
        );
      }
    }
  });

  testWidgets('pinned trail card renders its manifest cover', (tester) async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'aurora',
    });
    final state = await SharedState.open();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 930);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: HubScreen(
          state: state,
          hubRoute: '/games/search-hub',
          icon: Icons.search,
          gradient: const [Colors.blue, Colors.indigo],
          pinnedTrail: HubTrailKind.search.previewCard,
        ),
      ),
    );
    final marker = find.byKey(const ValueKey('hub-icon-/games/search-trail'));
    await tester.runAsync(() async {
      for (var i = 0; i < 100 && marker.evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
        await tester.pump(const Duration(milliseconds: 35));
      }
    });
    final finder = find.descendant(of: marker, matching: find.byType(Image));
    expect(finder, findsOneWidget);
    final image = tester.widget<Image>(finder);
    expect(
      (image.image as AssetImage).assetName,
      'assets/trail_covers/05-search-final.webp',
    );
  });

  test('home Multitrail card points to the supplied square cover', () async {
    await L.load('ru');
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final data = HomeData.fromJson(
      await loadJsonAsset('assets/catalog.json'),
      await loadJsonAsset('assets/home.json'),
    );
    final input = (jsonDecode(
      File('test/fixtures/home_builder_input_live.json').readAsStringSync(),
    ) as Map).cast<String, Object?>();
    final model = buildHomeModel(input, data, state: state);
    final blocks = (model['blocks']! as List).cast<Map>();
    final practices = blocks.singleWhere(
      (block) => block['kind'] == 'practices',
    );
    final card = (practices['cards'] as List).cast<Map>().singleWhere(
      (card) => card['id'] == 'unified-trail',
    );
    expect(
      (card['icon'] as Map)['asset'],
      'assets/trail_covers/14-multis-final.webp',
    );
  });
}
