import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/hub_art.dart';

/// Игры, которым обложка ещё не нарисована: вошли 31.12.2026 вместе со слиянием
/// пакетов. Пока плитка показывает значок. Список можно только сокращать: новую
/// игру без обложки сюда не добавлять, вид обложек утверждает Денис.
const _awaitingCover = {
  '/games/arithmetic-square',
  '/games/balanced-parity',
  '/games/darts',
  '/games/dice-poker',
  '/games/domino-construction',
  '/games/domino-hitori',
  '/games/domino-square',
  '/games/invisible-mathrax',
  '/games/kakurasu',
  '/games/kakuro',
  '/games/largest-number',
  '/games/linesweeper',
  '/games/linesweeper-pair',
  '/games/long-division',
  '/games/mine-field',
  '/games/number-pyramid',
  '/games/poker-divider',
  '/games/products',
  '/games/sudoku-hex-flower',
  '/games/sudoku-linked',
  '/games/sudoku-parity-polyomino',
  '/games/suguru-dice',
  '/games/summon',
  '/games/tomtom',
  '/games/fish-ships',
  '/games/pyramid-climbers',
  '/games/pointing-crowd',
  '/games/open-pairs',
  '/games/rectangle-count',
  '/games/logical-fleet?mode=quad',
  '/games/logical-fleet?mode=retrograde',
  '/games/logical-fleet?mode=shapes',
  '/games/logical-fleet?mode=garland',
  '/games/logical-fleet?mode=lighthouse',
  '/games/logical-fleet?mode=minesweeper',
};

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
        '/games/sudoku-classic',
        '/games/anagrams?course=native',
        '/games/anagrams?course=foreign',
      };
      final art = await HubArt.load();
      final mapped = (art['byRoute'] as Map).keys.cast<String>().toSet();
      expect(mapped.difference(routes), isEmpty);
      expect(routes.difference(mapped).difference(_awaitingCover), isEmpty);
      expect(
        _awaitingCover.intersection(mapped),
        isEmpty,
        reason: 'обложка появилась: убери адрес из списка ожидания',
      );
      final decoded = <String>{};
      for (final route in routes.difference(_awaitingCover)) {
        for (final theme in Brightness.values) {
          final asset = HubArt.themed(art, route, theme);
          expect(asset, isNotNull, reason: '$route ${theme.name}');
          expect(asset, startsWith('assets/hub_art/${theme.name}/'));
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
