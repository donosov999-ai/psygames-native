// Capture the real Flutter screens, not composed mockups.
// flutter test --no-pub test/design/directional_controls_capture_test.dart
//   --dart-define=DIRECTION_CAPTURE=/absolute/output/directory
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/choice_rt/model.dart';
import 'package:psygames_flutter/games/choice_rt/screen.dart';
import 'package:psygames_flutter/games/navigator/screen.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/spatial_lab/screen.dart';
import 'package:psygames_flutter/shell/app_look.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const output = String.fromEnvironment('DIRECTION_CAPTURE');

const puzzles = [
  ('Pegs', '04-pegs'),
  ('Signpost', '05-signposts'),
  ('Inertia', '06-inertia'),
  ('Rectangles', '07-rectangles'),
  ('Map', '08-map-colouring'),
  ('Sokoban', '09-sokoban'),
  ('Net', '10-pipes'),
  ('Netslide', '11-sliding-pipes'),
  ('Twiddle', '12-twiddle'),
  ('Cube', '13-rolling-cube'),
  ('Flip', '14-flip'),
  ('Sixteen', '15-sixteen'),
  ('Fifteen', '16-fifteen'),
  ('Untangle', '17-untangle'),
  ('Bridges', '18-bridges'),
  ('Train Tracks', '19-train-tracks'),
];

void main() {
  testWidgets('capture direction controls and defaults in the Aurora frame', (
    t,
  ) async {
    final libPath =
        '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}';
    expect(
      File(libPath).existsSync(),
      isTrue,
      reason: 'Build the local Tatham library first',
    );
    final boundary = GlobalKey();
    const dark = bool.fromEnvironment('DIRECTION_CAPTURE_DARK');
    const focus = bool.fromEnvironment('DIRECTION_CAPTURE_HUD_FOCUS');
    final textScale = ValueNotifier<double>(1);
    addTearDown(textScale.dispose);
    final locale = const String.fromEnvironment(
      'DIRECTION_CAPTURE_LOCALE',
      defaultValue: 'en',
    );
    t.view.physicalSize = const Size(1080, 1920);
    t.view.devicePixelRatio = 3;
    t.view.padding = const FakeViewPadding(top: 72, bottom: 33);
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({
      uiTemplateKey: 'aurora_v1',
      AppLook.overrideKey: dark ? 'dark' : 'light',
      'language': locale,
      'psygames_choice_rt_level_nzt48': '11',
    });
    final state = await SharedState.open();
    await t.runAsync(() async {
      await L.load(locale);
      await AppLook.load(state);
      final icons = await rootBundle.load('fonts/MaterialIcons-Regular.otf');
      await (FontLoader('MaterialIcons')..addFont(Future.value(icons))).load();
      if (Platform.isMacOS) {
        final file = File('/System/Library/Fonts/Supplemental/Arial.ttf');
        for (final family in ['Roboto', '.SF Pro Text']) {
          await (FontLoader(family)..addFont(
                Future.value(file.readAsBytesSync().buffer.asByteData()),
              ))
              .load();
        }
      }
      Directory(output).createSync(recursive: true);
    });

    Finder key(String id) => find.byKey(Key(id));
    bool shown(String id) => key(id).evaluate().isNotEmpty;
    Future<void> frame(String name) async {
      expect(t.takeException(), isNull, reason: name);
      await t.runAsync(() async {
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await render.toImage(pixelRatio: 3);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('$output/$name.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    Future<void> open(String route, Widget game, String ready) async {
      await t.pumpWidget(const SizedBox.shrink());
      await t.runAsync(() async {
        final aurora = appShellTheme(
          state,
          brightness: dark ? Brightness.dark : Brightness.light,
        );
        final field = auroraReadyRoutes.contains(route)
            ? aurora
            : classicShellTheme(aurora.brightness);
        await t.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: aurora,
              builder: (context, child) => ValueListenableBuilder<double>(
                valueListenable: textScale,
                builder: (context, scale, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                child: child,
              ),
              home: AuroraFrame(
                theme: aurora,
                child: Theme(
                  data: field.copyWith(
                    textTheme: field.textTheme.apply(fontFamily: 'Roboto'),
                  ),
                  child: game,
                ),
              ),
            ),
          ),
        );
        for (var i = 0; i < 60; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await t.pump(const Duration(milliseconds: 16));
          if (shown(ready) && i > 8) break;
        }
      });
      await t.pumpAndSettle();
      expect(key(ready), findsOneWidget);
    }

    Future<void> press(String id) async {
      await t.ensureVisible(key(id));
      await t.tap(key(id));
      await t.pumpAndSettle();
    }

    if (!focus) {
      await open(
        '/games/navigator',
        NavigatorScreen(state: state),
        'nav-start',
      );
      await press('nav-start');
      await press('nav-ready');
      expect(key('nav-choice-north').hitTestable(), findsOneWidget);
      await frame('01-navigator');
    }

    for (final (mode, file) in [
      ('sixteen', '02-number-slide'),
      ('netslide', '03-sliding-network'),
    ]) {
      await open(
        '/games/spatial-lab',
        SpatialLabScreen(state: state, seed: 42),
        'упражнение-$mode',
      );
      await press('упражнение-$mode');
      await press('начать-ступень');
      expect(key('shift-col-up').hitTestable(), findsOneWidget);
      await frame(file);
    }

    for (final (mode, file) in puzzles.where(
      (it) => !focus || it.$1 == 'Inertia',
    )) {
      final route = '/games/puzzles?mode=${Uri.encodeComponent(mode)}';
      await open(
        route,
        PuzzlesScreen(
          state: state,
          mode: mode,
          libraryPath: libPath,
          seed: 20261011,
        ),
        'board',
      );
      expect(
        key('cursor-up'),
        (mode == 'Sokoban' || mode == 'Inertia')
            ? findsOneWidget
            : findsNothing,
        reason: mode,
      );
      await frame(file);
      if (mode == 'Pegs') {
        await press('game-pause');
        await press('pause-game-settings');
        expect(
          t.widget<CheckboxListTile>(key('game-direction-controls')).value,
          isFalse,
        );
        await frame('21-pegs-settings');
        await press('game-direction-controls');
        await press('pause-resume');
        expect(key('cursor-up').hitTestable(), findsOneWidget);
        await frame('22-pegs-pad-enabled');
      }
      if (mode == 'Train Tracks') {
        final engine = PuzzlesScreen.debugEngine!;
        final box = t.getRect(key('board'));
        final start = engine.statePos;
        bool playerRail() => PuzzleFrame.parse(engine.draw()).ops.any(
          (op) => switch (op) {
            OpLine(:final colour) => colour == 5,
            OpRect(:final colour) => colour == 5,
            OpPoly(:final fill, :final outline) => fill == 5 || outline == 5,
            _ => false,
          },
        );
        for (final y in [.39, .52, .64]) {
          if (engine.statePos > start && playerRail()) break;
          await t.dragFrom(
            box.topLeft + Offset(box.width * .32, box.height * y),
            Offset(box.width * .32, 0),
          );
          await t.pumpAndSettle();
        }
        expect(engine.statePos, greaterThan(start));
        expect(playerRail(), isTrue);
        await t.pump(const Duration(milliseconds: 900));
        await t.pumpAndSettle();
        await frame('23-track-in-play');
      }
    }

    final directionalModes = puzzles.map((entry) => entry.$1).toSet();
    var otherIndex = 0;
    for (final mode in PuzzleModes.all.keys.where(
      (mode) =>
          !directionalModes.contains(mode) &&
          (!focus || ['Pattern', 'Dominosa'].contains(mode)),
    )) {
      final route = '/games/puzzles?mode=${Uri.encodeComponent(mode)}';
      await open(
        route,
        PuzzlesScreen(
          state: state,
          mode: mode,
          libraryPath: libPath,
          seed: 20261011,
        ),
        'board',
      );
      final id = '${++otherIndex}'.padLeft(2, '0');
      await frame(
        focus
            ? 'board-${mode.toLowerCase()}'
            : 'other-tatham/$id-${mode.toLowerCase().replaceAll(' ', '-')}',
      );
    }
    if (!focus) expect(otherIndex + puzzles.length, 42);

    var clock = 0;
    await open(
      '/games/choice-rt',
      ChoiceRtScreen(state: state, clock: () => clock, rnd: Random(9)),
      'game-pause',
    );
    await t.tap(find.text(L.t('start')));
    await t.pump();
    final dirs = ChoiceDirection.values;
    final pads = dirs.map((d) => 'choicert-answer-${d.name}').toList();
    final stimuli = dirs.map((d) => 'choicert-stim-${d.name}').toList();
    for (var trial = 0; trial < 20; trial++) {
      for (
        var k = 0;
        k < 40 && !shown('choicert-neutral') && !stimuli.any(shown);
        k++
      ) {
        await t.pump(const Duration(milliseconds: 50));
      }
      final idx = stimuli.indexWhere(shown);
      if (idx >= 0 && pads.every(shown)) {
        for (final pad in pads) {
          expect(key(pad).hitTestable(), findsOneWidget);
        }
        await frame('20-choice-rt-level-11');
        if (focus) {
          expect(key('game-hud-compact'), findsOneWidget);
          textScale.value = 1.8;
          await t.pump();
          expect(key('game-hud-more').hitTestable(), findsOneWidget);
          await frame('21-choice-rt-hud-overflow');
          await press('game-hud-more');
          expect(find.text(L.t('hudPanelTitle')), findsOneWidget);
          await frame('22-choice-rt-hud-details');
        }
        await t.pumpWidget(const SizedBox.shrink());
        return;
      }
      if (idx >= 0) {
        clock += 400;
        await t.tap(key(pads[idx]));
        await t.pump();
      } else {
        expect(key('choicert-neutral'), findsOneWidget);
        await t.pump(Duration(milliseconds: ChoiceRtLevel.of(11).windowMs));
      }
      await t.pump(const Duration(milliseconds: choiceRtFeedbackMs));
    }
    fail('No non-neutral Choice RT trial with all four buttons');
  }, skip: output.isEmpty);
}
