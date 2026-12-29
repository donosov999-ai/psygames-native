import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/spatial_cuts/grid_cuts.dart';
import 'package:psygames_flutter/games/spatial_cuts/screen.dart';
import 'package:psygames_flutter/games/spatial_lamps/screen.dart';
import 'package:psygames_flutter/games/spatial_loop_editor/screen.dart';
import 'package:psygames_flutter/shell/app_haptics.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _out = String.fromEnvironment('SPATIAL_PILOT_CAPTURE_DIR');
const _snake = [0, 1, 2, 3, 8, 9, 14, 19, 24, 23, 22, 17, 16, 11, 10, 5];
const _assignment = [2, 0, 3, 1];

Future<SharedState> _open(
  WidgetTester t,
  String route, {
  required Brightness brightness,
  bool haptics = true,
  GlobalKey? frame,
}) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump();
  SharedPreferences.setMockInitialValues({hapticKey: '$haptics'});
  final state = await SharedState.open();
  GamePreset.set({'auto': '1'});
  await t.pumpWidget(
    RepaintBoundary(
      key: frame,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: appShellTheme(
          state,
          brightness: brightness,
          templateOverride: UiTemplate.aurora,
        ),
        home: AuroraGameScope(
          route: route,
          child: switch (route) {
            sectionSnakeRoute => LoopEditorScreen(
              state: state,
              mode: LoopEditorMode.sections,
            ),
            fourLampsRoute => FourLampsScreen(state: state),
            _ => GridCutScreen(state: state, mode: GridCutMode.fewest),
          },
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  return state;
}

Future<void> _tap(WidgetTester t, String key) async {
  final target = find.byKey(ValueKey(key)).hitTestable().last;
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<void> _assign(WidgetTester t, int row, int source) async {
  await _tap(t, 'lamps-match-$row');
  await t.tap(find.text('${source + 1}').last);
  await t.pumpAndSettle();
}

Future<void> _inspect(WidgetTester t, {bool prepared = false}) async {
  for (final step in [
    if (!prepared) ...['switch-0', 'wait'],
    'switch-1',
    'wait',
    'switch-0',
    'wait',
    'switch-2',
    'inspect',
  ]) {
    await _tap(t, 'lamps-$step');
  }
}

void main() {
  for (final enabled in [true, false]) {
    testWidgets(
      'three pilot games use exactly one shared win haptic ($enabled)',
      (t) async {
        L.useForTest('en', {});
        addTearDown(GamePreset.clear);
        final events = <String>[];
        final messenger = t.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (
          call,
        ) async {
          if (call.method == 'HapticFeedback.vibrate') {
            events.add('${call.arguments}');
          }
          return null;
        });
        addTearDown(
          () =>
              messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        for (final route in [
          sectionSnakeRoute,
          fourLampsRoute,
          fewestCutsRoute,
        ]) {
          await _open(t, route, brightness: Brightness.light, haptics: enabled);
          switch (route) {
            case sectionSnakeRoute:
              for (final cell in _snake) {
                await _tap(t, 'loop-editor-cell-$cell');
              }
            case fourLampsRoute:
              await _inspect(t);
              for (final (i, source) in _assignment.take(3).indexed) {
                await _assign(t, i, source);
              }
            case fewestCutsRoute:
              events.clear();
              await _tap(t, 'spatial-cut-13');
              expect(
                events,
                isEmpty,
                reason: 'Selecting one square is not a cut',
              );
          }
          events.clear();
          switch (route) {
            case sectionSnakeRoute:
              await _tap(t, 'loop-editor-cell-0');
            case fourLampsRoute:
              await _assign(t, 3, _assignment.last);
            case fewestCutsRoute:
              await _tap(t, 'spatial-cut-18');
          }
          expect(
            events,
            enabled ? ['HapticFeedbackType.mediumImpact'] : isEmpty,
            reason: route,
          );
          expect(t.takeException(), isNull);
        }
      },
    );
  }

  testWidgets('capture all three Spatial pilot fields', (t) async {
    await t.runAsync(() async {
      final material = await rootBundle.load('fonts/MaterialIcons-Regular.otf');
      await (FontLoader(
        'MaterialIcons',
      )..addFont(Future.value(material))).load();
      final arial = File('/System/Library/Fonts/Supplemental/Arial.ttf');
      if (!arial.existsSync()) return;
      final data = arial.readAsBytesSync().buffer.asByteData();
      for (final font in [
        'Ahem',
        'Roboto',
        '.SF Pro Text',
        '.SF Pro Display',
      ]) {
        await (FontLoader(font)..addFont(Future.value(data))).load();
      }
    });
    await L.load('ru');
    t.view
      ..physicalSize = const Size(402, 874)
      ..devicePixelRatio = 1
      ..padding = const FakeViewPadding(top: 60, bottom: 34);
    addTearDown(t.view.reset);
    addTearDown(GamePreset.clear);
    final frame = GlobalKey();
    Future<void> capture(String name) async {
      await t.runAsync(
        () => Future.wait([
          for (final e in find.byType(Image).evaluate())
            if ((e.widget as Image).image is AssetImage ||
                (e.widget as Image).image is ExactAssetImage)
              precacheImage((e.widget as Image).image, e),
        ]),
      );
      await t.pump(const Duration(milliseconds: 310));
      expect(t.takeException(), isNull, reason: name);
      await t.runAsync(() async {
        final boundary =
            frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final pixels = await boundary.toImage(pixelRatio: 3);
        try {
          final bytes = (await pixels.toByteData(
            format: ui.ImageByteFormat.png,
          ))!;
          Directory(_out).createSync(recursive: true);
          await File('$_out/$name.png')
              .writeAsBytes(bytes.buffer.asUint8List());
        } finally {
          pixels.dispose();
        }
      });
    }

    for (final brightness in Brightness.values) {
      final dark = brightness == Brightness.dark;
      final suffix = dark ? '-dark' : '';
      await _open(t, sectionSnakeRoute, brightness: brightness, frame: frame);
      for (final cell in _snake.take(7)) {
        await _tap(t, 'loop-editor-cell-$cell');
        if (!dark && cell == _snake.first) await capture('snake-after');
      }
      await capture('snake-path$suffix');
      if (!dark) {
        for (final cell in [..._snake.skip(7), _snake.first]) {
          await _tap(t, 'loop-editor-cell-$cell');
        }
        await capture('snake-win');
      }
      await _open(t, fourLampsRoute, brightness: brightness, frame: frame);
      await _tap(t, 'lamps-switch-0');
      await _tap(t, 'lamps-wait');
      if (!dark) await capture('lamps-after');
      await _inspect(t, prepared: true);
      for (final (i, source) in _assignment.take(3).indexed) {
        await _assign(t, i, source);
      }
      await capture('lamps-observed$suffix');
      if (!dark) {
        await _assign(t, 3, _assignment.last);
        await capture('lamps-win');
      }
      await _open(t, fewestCutsRoute, brightness: brightness, frame: frame);
      if (!dark) await capture('cuts-after');
      await _tap(t, 'spatial-cut-8');
      await _tap(t, 'spatial-cut-13');
      await capture('cuts-in-progress$suffix');
      if (!dark) {
        await t.tap(find.text(L.t('btn_undo')));
        await t.pumpAndSettle();
        await _tap(t, 'spatial-cut-13');
        await _tap(t, 'spatial-cut-18');
        await capture('cuts-win');
      }
    }
  }, skip: _out.isEmpty);
}
