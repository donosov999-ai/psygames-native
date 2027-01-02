import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/hub_group.dart';
import 'package:psygames_flutter/shell/hub_art.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'art map covers every real hub card and extra route in both themes',
    () async {
      final hubs =
          jsonDecode(File('assets/hubs.json').readAsStringSync()) as Map;
      final routes = <String>{
        for (final cards in (hubs['hubs'] as Map).values)
          for (final card in cards as List) card['route'] as String,
        ...(hubs['extra'] as Map).keys.cast<String>(),
        ...?((hubs['nestedGameOwners'] as Map?)?.keys.cast<String>()),
        // These real cards are added by native code, not by hubs.json.
        for (final language in ['en', 'ru'])
          for (final card in wordsHubCards(language)) card.route,
        '/games/sudoku-classic',
        '/games/anagrams?course=native',
        '/games/anagrams?course=foreign',
      };
      final art = await HubArt.load();
      final mapped = (art['byRoute'] as Map).keys.cast<String>().toSet();
      expect(mapped.difference(routes), isEmpty);
      final decoded = <String>{};
      for (final route in routes) {
        for (final theme in Brightness.values) {
          final standard = HubArt.themed(art, route, theme);
          final asset = standard ?? HubArt.resolve(art, route, theme);
          expect(asset, isNotNull, reason: '$route ${theme.name}');
          if (mapped.contains(route)) {
            expect(standard, startsWith('assets/hub_art/${theme.name}/'));
          }
          if (!decoded.add(asset!)) continue;
          final image = await ui.instantiateImageCodec(
            File(asset).readAsBytesSync(),
          );
          final frame = await image.getNextFrame();
          expect(frame.image.width, 256, reason: asset);
          expect(frame.image.height, 256, reason: asset);
          frame.image.dispose();
          image.dispose();
        }
      }
    },
  );

  test(
    'standalone Sudoku, anagram trails and solitaire resolve their covers',
    () async {
      final art = await HubArt.load();
      const expected = {
        '/games/sudoku-classic': 'tatham-solo.webp',
        '/games/anagrams?course=native': 'anagrams-trail-native.webp',
        '/games/anagrams?course=foreign': 'anagrams-trail-foreign.webp',
        '/games/card-solitaire': 'card-solitaire.webp',
        '/games/cake-place': 'cake-place.webp',
      };
      for (final entry in expected.entries) {
        for (final theme in Brightness.values) {
          expect(
            HubArt.resolve(art, entry.key, theme),
            'assets/hub_art/${theme.name}/${entry.value}',
            reason: '${entry.key} ${theme.name}',
          );
        }
      }
    },
  );

  test(
    'route query is preserved, no accidental mode alias or unknown default',
    () async {
      final art = await HubArt.load();
      final a = HubArt.resolve(
        art,
        '/games/spatial-lab?mode=net',
        Brightness.light,
      );
      final b = HubArt.resolve(
        art,
        '/games/spatial-lab?mode=twiddle',
        Brightness.light,
      );
      expect(a, isNotNull);
      expect(b, isNot(a));
      expect(HubArt.resolve(art, '/games/unmapped', Brightness.light), isNull);
      expect(
        HubArt.resolve({}, '/games/mental-rotation', Brightness.light),
        isNull,
      );
    },
  );

  test(
    'Mental Rotation uses accepted first drawing, never rejected v2 or v3',
    () async {
      final art = await HubArt.load();
      for (final theme in Brightness.values) {
        expect(
          HubArt.resolve(art, '/games/mental-rotation', theme),
          HubArt.mentalRotationPath(theme),
        );
      }
    },
  );
}
