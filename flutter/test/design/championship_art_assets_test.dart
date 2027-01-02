import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/language_championship/rounds.dart';
import 'package:psygames_flutter/games/order_recall/model.dart';
import 'package:psygames_flutter/shell/hub_art.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('championship art is attached to real routes in both themes', () async {
    final bundled = jsonDecode(
      await rootBundle.loadString(HubArt.championshipManifest),
    ) as Map<String, dynamic>;
    final covers = (bundled['byRoute'] as Map).cast<String, String>();
    expect(covers, isNotEmpty);
    expect(covers.values.toSet(), hasLength(covers.length));
    final art = await HubArt.load();
    for (final MapEntry(:key, :value) in covers.entries) {
      expect(HybridApp.native, contains(key));
      for (final theme in Brightness.values) {
        // Prefer an existing approved illustration if one already exists.
        final actual = HubArt.resolve(art, key, theme);
        expect(actual, isNotNull, reason: '$key ${theme.name}');
        expect(
          (await rootBundle.load(actual!)).lengthInBytes,
          greaterThan(100),
        );
      }
      expect((await rootBundle.load(value)).lengthInBytes, greaterThan(100));
    }
  });

  test('all four inline practice icons are bundled', () async {
    for (final name in ['events', 'household', 'written', 'chunked']) {
      final bytes = await rootBundle.load(
        '${HubArt.championshipDirectory}practice-$name.webp',
      );
      expect(bytes.lengthInBytes, greaterThan(1000));
    }
  });

  test('all order recall stimulus IDs have independent bundled artwork', () async {
    expect(pictureAssets, hasLength(pictures.length));
    expect(pictureAssets.toSet(), hasLength(pictures.length));
    for (final name in pictureAssets) {
      final bytes = await rootBundle.load(
        '${HubArt.championshipDirectory}recall-$name.webp',
      );
      expect(bytes.lengthInBytes, greaterThan(1000));
    }
  });

  test(
    'all twelve authored listening choices have bundled independent artwork',
    () async {
      expect(Scene.values, hasLength(12));
      final data = <String>{};
      for (final scene in Scene.values) {
        final bytes = await rootBundle.load(
          '${HubArt.championshipDirectory}scene-${scene.name}.webp',
        );
        expect(bytes.lengthInBytes, greaterThan(1000));
        final buffer = bytes.buffer.asUint8List(
          bytes.offsetInBytes,
          bytes.lengthInBytes,
        );
        expect(buffer.take(4), [82, 73, 70, 70]); // RIFF / WebP container
        expect(data.add(base64Encode(buffer)), isTrue, reason: scene.name);
      }
    },
  );
}
