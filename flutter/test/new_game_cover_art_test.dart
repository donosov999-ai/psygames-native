import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/hub_art.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'every new cover route has a decodable square asset in both themes',
    () async {
      final manifest = await HubArt.load();
      const routes = <String, String>{
        '/games/arrow-clearance': 'arrow-clearance',
        '/games/falling-blocks': 'falling-blocks',
        '/games/falling-blocks?mode=sand': 'falling-sand',
        '/games/falling-blocks?mode=fruit': 'falling-fruit',
        '/games/number-chains': 'number-chains',
        '/games/number-chains?mode=easy': 'number-chains',
        '/games/number-chains?mode=hard': 'number-chains',
        '/games/number-slide': 'number-slide',
        '/games/number-slide?mode=easy': 'number-slide',
        '/games/number-slide?mode=hard': 'number-slide',
        '/games/dots-connect?mode=block-fill': 'dots-block-fill',
        '/games/dots-connect?mode=multi-fill': 'dots-multi-fill',
        '/games/submarines?duel=bot': 'submarines-duel',
        '/games/submarines?duel=friend': 'submarines-duel',
      };
      final checked = <String>{};
      for (final entry in routes.entries) {
        for (final theme in Brightness.values) {
          final path = HubArt.resolve(manifest, entry.key, theme);
          expect(path, 'assets/hub_art/${theme.name}/${entry.value}.webp');
          if (!checked.add(path!)) continue;
          final bytes = await rootBundle.load(path);
          final codec = await ui.instantiateImageCodec(
            bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
          );
          final image = (await codec.getNextFrame()).image;
          expect(image.width, 256, reason: path);
          expect(image.height, 256, reason: path);
          image.dispose();
          codec.dispose();
        }
      }
      expect(checked, hasLength(18));
    },
  );
}
