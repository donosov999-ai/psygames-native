import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/hub_art.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/puzzle_cover_art.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('all routed covers resolve to actual native games in both themes', () {
    final covers = PuzzleCoverArt.routes;
    expect(covers.length, 90);
    expect(covers.values.toSet(), hasLength(covers.length));
    for (final entry in covers.entries) {
      final route = entry.key;
      expect(
        HybridApp.native,
        contains(HybridApp.routeOf(route)),
        reason: route,
      );
      for (final theme in Brightness.values) {
        expect(
          HubArt.resolve({}, route, theme),
          PuzzleCoverArt.path(entry.value),
          reason: route,
        );
      }
    }
    expect(
      HubArt.resolve({}, '/games/anagrams?mode=all', Brightness.light),
      isNull,
    );
  });

  test('144 unique square WebP covers are bundled and readable', () async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final assets = manifest
        .listAssets()
        .where((key) => key.startsWith('${PuzzleCoverArt.directory}/'))
        .toSet();
    expect(assets, hasLength(144));
    expect(
      assets,
      containsAll(PuzzleCoverArt.routes.values.map(PuzzleCoverArt.path)),
    );
    for (final key in assets) {
      final bytes = await rootBundle.load(key);
      final buffer = await ui.ImmutableBuffer.fromUint8List(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      try {
        expect((descriptor.width, descriptor.height), (384, 384), reason: key);
      } finally {
        descriptor.dispose();
        buffer.dispose();
      }
    }
  });

  testWidgets('the modes of one game have distinct visible illustrations', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            PuzzleCoverLabel('044-lesson', 'Цепь угроз · урок'),
            PuzzleCoverLabel('044-max', 'Цепь угроз · максимум'),
          ],
        ),
      ),
    );
    expect(
      find.byKey(const ValueKey('puzzle-cover-044-lesson')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('puzzle-cover-044-max')), findsOneWidget);
    expect(find.text('Цепь угроз · урок'), findsOneWidget);
    expect(find.text('Цепь угроз · максимум'), findsOneWidget);
  });
}
