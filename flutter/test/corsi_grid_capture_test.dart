import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/corsi/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/real_fonts.dart';

void main() {
  setUpAll(() async {
    await loadRoboto();
    await L.load('ru');
    final icons = await rootBundle.load('fonts/MaterialIcons-Regular.otf');
    await (FontLoader('MaterialIcons')..addFont(Future.value(icons))).load();
  });
  tearDown(() => gameWallMs = () => DateTime.now().millisecondsSinceEpoch);
  for (final width in [312, 390]) {
    for (final layout in CorsiLayout.values) {
      testWidgets('level 1 ${layout.name} renders on $width', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(
          width.toDouble(),
          width == 390 ? 844 : 740,
        );
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({
          if (layout == CorsiLayout.classic)
            SharedState.gamePreferenceKey('corsi_layout_v2'): 'classic',
          'psygames_sound_enabled': 'false',
        });
        final state = await SharedState.open();
        gameWallMs = () => tester.binding.clock.now().millisecondsSinceEpoch;
        await tester.pumpWidget(
          MaterialApp(
            theme: appShellTheme(
              state,
              brightness: Brightness.light,
              templateOverride: UiTemplate.aurora,
            ),
            home: RepaintBoundary(
              key: const Key('capture'),
              child: AuroraGameScope(
                route: '/games/corsi',
                child: CorsiScreen(state: state),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
        final selector = find.byKey(const Key('corsi-layout-selector'));
        final row = find.byKey(ValueKey('hub-mode-${layout.name}'));
        if (row.hitTestable().evaluate().isEmpty) {
          await tester.ensureVisible(row);
          await tester.pump();
        }
        expect(selector, findsOneWidget);
        expect(tester.widget<ListTile>(row).selected, isTrue);
        expect(tester.takeException(), isNull);
        Future<void> capture(String name) async {
          final dir = Platform.environment['CORSI_CAPTURE_DIR'];
          if (dir == null) return;
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(const Key('capture')),
          );
          await tester.runAsync(() async {
            final image = await boundary.toImage(pixelRatio: 2);
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            File('$dir/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
            image.dispose();
          });
        }

        await capture('settings-${layout.name}-$width');
        await tester.tap(find.byKey(const Key('game-start')));
        await tester.pump();
        for (var i = 0; i < 160; i++) {
          final first = find.byKey(const Key('corsi-block-0'));
          if (first.evaluate().isNotEmpty &&
              tester.widget<InkWell>(first).onTap != null) {
            break;
          }
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(
          tester.widget<CorsiBoardView>(find.byType(CorsiBoardView)).layout,
          layout,
        );
        for (var i = 0; i < 9; i++) {
          final block = find.byKey(Key('corsi-block-$i'));
          expect(block.hitTestable(), findsOneWidget);
          expect(tester.getRect(block).width, greaterThan(0));
          expect(find.byKey(Key('corsi-order-$i')), findsNothing);
        }
        expect(tester.takeException(), isNull);
        await capture('${layout.name}-$width');
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
