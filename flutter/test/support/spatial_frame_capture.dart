import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Captures the actual Flutter route, with the same phone geometry as the
/// earlier Spatial comparisons. PNG files are output only on explicit runs.
class SpatialFrameCapture {
  SpatialFrameCapture(this.tester, this.directory);

  final WidgetTester tester;
  final String directory;
  final _frame = GlobalKey();

  /// Рамка снимка для пробы, которая собирает экран сама.
  GlobalKey get frame => _frame;

  Future<void> prepare() async {
    await tester.runAsync(() async {
      final flutterRoot = Platform.environment['FLUTTER_ROOT'];
      final iconFile = flutterRoot == null
          ? null
          : File(
              '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
            );
      // Parallel host runs can refresh the unit-test bundle during capture.
      final icons = iconFile?.existsSync() == true
          ? (await iconFile!.readAsBytes()).buffer.asByteData()
          : await rootBundle.load('fonts/MaterialIcons-Regular.otf');
      await (FontLoader('MaterialIcons')..addFont(Future.value(icons))).load();
      // Без настоящего шрифта (Linux в CI) буквы — квадраты Ahem, и проверка
      // «текст помещается» меряет не то. Там берём Roboto из самого Flutter.
      final font = [
        File('/System/Library/Fonts/Supplemental/Arial.ttf'),
        if (flutterRoot != null)
          File(
            '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
          ),
      ].where((file) => file.existsSync()).firstOrNull;
      if (font == null) return;
      final data = font.readAsBytesSync().buffer.asByteData();
      for (final family in [
        'Ahem',
        'Roboto',
        '.SF Pro Text',
        '.SF Pro Display',
      ]) {
        await (FontLoader(family)..addFont(Future.value(data))).load();
      }
    });
    await L.load('ru');
    tester.view
      ..physicalSize = const Size(402, 874)
      ..devicePixelRatio = 1
      ..padding = const FakeViewPadding(top: 60, bottom: 34);
    addTearDown(tester.view.reset);
    addTearDown(GamePreset.clear);
  }

  Future<SharedState> open(
    String route,
    Brightness brightness, {
    Widget Function(SharedState)? create,
    Map<String, Object> initialPrefs = const {},
    bool autoStart = true,
    bool settle = true,
  }) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    SharedPreferences.setMockInitialValues(initialPrefs);
    final state = await SharedState.open();
    if (autoStart) {
      GamePreset.set({'auto': '1'});
    } else {
      GamePreset.clear();
    }
    await tester.pumpWidget(
      RepaintBoundary(
        key: _frame,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appShellTheme(
            state,
            brightness: brightness,
            templateOverride: UiTemplate.aurora,
          ),
          home: AuroraGameScope(
            route: route,
            child: create?.call(state) ?? HybridApp.native[route]!(state),
          ),
        ),
      ),
    );
    if (settle) await tester.pumpAndSettle();
    return state;
  }

  Future<void> tap(String id) async {
    final target = find.byKey(ValueKey(id));
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  /// Capture the result before its countdown can open a new playable field.
  Future<void> winAfter(String id, String name, {Offset? position}) async {
    if (position == null) {
      final target = find.byKey(ValueKey(id));
      await tester.ensureVisible(target);
      await tester.tap(target);
    } else {
      await tester.tapAt(position);
    }
    final result = find.byType(LevelResult);
    for (var i = 0; i < 30 && result.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 35));
    }
    expect(result, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 160));
    await save(name, settleArt: false);
  }

  Future<void> save(
    String name, {
    bool settleArt = true,
    double pixelRatio = 3,
  }) async {
    await tester.runAsync(
      () => Future.wait([
        for (final element in find.byType(Image).evaluate())
          if ((element.widget as Image).image is AssetImage ||
              (element.widget as Image).image is ExactAssetImage)
            precacheImage((element.widget as Image).image, element),
        for (final element in find.byType(DecoratedBox).evaluate())
          if ((element.widget as DecoratedBox).decoration case BoxDecoration(
            image: final image?,
          ))
            precacheImage(image.image, element),
      ]),
    );
    await tester.pump(settleArt ? const Duration(milliseconds: 300) : null);
    expect(tester.takeException(), isNull, reason: name);
    await tester.runAsync(() async {
      final boundary =
          _frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: pixelRatio);
      try {
        final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
        Directory(directory).createSync(recursive: true);
        await File('$directory/$name.png')
            .writeAsBytes(png.buffer.asUint8List());
      } finally {
        image.dispose();
      }
    });
  }
}
