import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/world_loops/catalogue.dart';
import 'package:psygames_flutter/games/world_loops/screen.dart';

import '../support/spatial_frame_capture.dart';

// No app chrome, answers, or AI-imagined clues: these are actual new-game boards.
// flutter test test/design/world_cover_capture_test.dart
//   --dart-define=WORLD_ART_DIR=/absolute/path/to/raw
const _out = String.fromEnvironment('WORLD_ART_DIR');

void main() {
  testWidgets(
    'capture real first boards for mode thumbnails',
    (t) async {
      final shots = SpatialFrameCapture(t, _out);
      await shots.prepare();
      t.view
        ..physicalSize = const Size.square(128)
        ..padding = const FakeViewPadding();
      for (final theme in Brightness.values) {
        for (final mode in worldModes) {
          final id = mode.slug;
          await shots.open(
            mode.route,
            theme,
            create: (_) => ColoredBox(
              color: theme == Brightness.dark
                  ? const Color(0xff272c3b)
                  : const Color(0xffedf3fa),
              child: DefaultTextStyle.merge(
                // A bare preview is not a Scaffold; choose the real font that
                // SpatialFrameCapture loads instead of the tester's square font.
                style: const TextStyle(fontFamily: 'Roboto'),
                child: IgnorePointer(child: WorldLoopPreview(mode)),
              ),
            ),
          );
          await shots.save('${theme.name}-$id', settleArt: false);
        }
      }
      await t.runAsync(() async {
        await File('$_out/modes.json').writeAsString(
          jsonEncode([
            for (final mode in worldModes)
              {
                'id': mode.ww,
                'slug': mode.slug,
                'route': mode.route,
                'nameKey': mode.titleKey,
              },
          ]),
        );
      });
    },
    skip: _out.isEmpty,
    timeout: const Timeout(Duration(minutes: 12)),
  );
}
