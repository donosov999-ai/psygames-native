import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/conflict_new/model.dart';
import 'package:psygames_flutter/games/conflict_new/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const output = String.fromEnvironment('ATTENTION_CAPTURE_DIR');

void main() {
  testWidgets('capture the four game screens', (tester) async {
    if (output.isEmpty) return;
    await tester.runAsync(() async {
      final icons = await rootBundle.load('fonts/MaterialIcons-Regular.otf');
      await (FontLoader('MaterialIcons')..addFont(Future.value(icons))).load();
      final arial = File('/System/Library/Fonts/Supplemental/Arial.ttf');
      if (arial.existsSync()) {
        final data = arial.readAsBytesSync().buffer.asByteData();
        for (final family in ['Roboto', '.SF Pro Text', '.SF Pro Display']) {
          await (FontLoader(family)..addFont(Future.value(data))).load();
        }
      }
    });
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    await L.load('ru');
    addTearDown(() {
      tester.view.reset();
      LevelLadder.newScreen();
      GamePreset.clear();
    });
    for (final game in ConflictGame.values) {
      for (final level in [1, conflictLevelCounts[game]!]) {
        final store = SharedLevelStore(state);
        await store.writeInt('conflict_${game.name}.level', level);
        await store.writeInt('conflict_${game.name}.best', level);
        LevelLadder.newScreen();
        final key = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            home: RepaintBoundary(
              key: key,
              child: ConflictNewScreen(state: state, game: game, seed: 0),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('conflict-start')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          await File('$output/${game.name}_l$level.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
        });
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      }
    }
  });
}
