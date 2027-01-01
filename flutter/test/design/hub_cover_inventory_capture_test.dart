import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/native_tabs.dart';

import '../support/spatial_frame_capture.dart';

const directory = String.fromEnvironment('HUB_COVER_CAPTURE_DIR');
const stage = String.fromEnvironment(
  'HUB_COVER_CAPTURE_STAGE',
  defaultValue: 'before',
);

Finder starts(String prefix) => find.byWidgetPredicate(
  (w) =>
      w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.startsWith(prefix),
);

void main() {
  setUpAll(() {
    NativeTabs.use(
      (jsonDecode(File('assets/tabs.json').readAsStringSync()) as Map)
          .cast<String, dynamic>(),
    );
  });
  final catalog =
      jsonDecode(File('assets/hubs.json').readAsStringSync()) as Map;
  final hubs = (catalog['hubs'] as Map).keys.cast<String>();
  for (final hub in hubs) {
    for (final tone
        in stage == 'before' ? [Brightness.light] : Brightness.values) {
      final id = hub.split('/').last;
      for (final language
          in hub == '/games/words-hub' ? ['en', 'ru'] : ['en']) {
        testWidgets('$id ${tone.name} $language', (tester) async {
          final shot = SpatialFrameCapture(tester, '$directory/$stage');
          await shot.prepare();
          await L.load(language);
          tester.view.physicalSize = tone == Brightness.light
              ? const Size(390, 844)
              : const Size(320, 730);
          await shot.open(
            hub,
            tone,
            autoStart: false,
            settle: false,
            initialPrefs: {
              'language': language,
              'psygames_active_profile': 'nzt48',
            },
          );
          final material = starts('hub-card-');
          await tester.runAsync(() async {
            for (var i = 0; i < 80 && material.evaluate().isEmpty; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 15));
              await tester.pump(const Duration(milliseconds: 25));
            }
          });
          expect(material, findsWidgets);
          final inventory = <String, String>{};
          for (final tile in tester.widgetList<KeyedSubtree>(
            starts('hub-icon-'),
          )) {
            const prefix = 'hub-icon-';
            final route = (tile.key! as ValueKey<String>).value.substring(
              prefix.length,
            );
            final img = find.descendant(
              of: find.byKey(tile.key!),
              matching: find.byType(Image),
            );
            final image = tester.widgetList<Image>(img).lastOrNull?.image;
            inventory[route] = switch (image) {
              AssetImage(:final assetName) => assetName,
              ExactAssetImage(:final assetName) => assetName,
              _ => 'Material fallback',
            };
          }
          if (stage == 'after') {
            expect(
              inventory.entries.where(
                (entry) =>
                    entry.value == 'Material fallback' ||
                    entry.value.startsWith('assets/game_icons/'),
              ),
              isEmpty,
              reason: '$hub ${tone.name} $language has a card without a cover',
            );
          }
          final name = '$id-${tone.name}-$language';
          Directory('$directory/$stage').createSync(recursive: true);
          File('$directory/$stage/$name.json').writeAsStringSync(
            const JsonEncoder.withIndent('  ').convert(inventory),
          );
          if ([
            'words-hub',
            'counting-hub',
            'search-hub',
            'sudoku-hub',
            'sorting-hub',
          ].contains(id)) {
            await shot.save(name);
            if (id == 'words-hub') {
              final card = find.byKey(
                const ValueKey('hub-card-/games/common-letters'),
              );
              expect(card, findsOneWidget);
              await tester.ensureVisible(card);
              await tester.pump();
              await shot.save('$name-cards');
            } else if (id == 'sudoku-hub') {
              final card = find.byKey(
                const ValueKey('hub-card-/games/sudoku-linked'),
              );
              if (card.evaluate().isNotEmpty) {
                await tester.ensureVisible(card);
                await tester.pump();
                await shot.save('$name-cards');
              }
            }
          }
        }, skip: directory.isEmpty);
      }
    }
  }
}
