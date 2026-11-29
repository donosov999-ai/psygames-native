import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/counting_hub/groups.dart';
import 'package:psygames_flutter/games/counting_hub/screen.dart';
import 'package:psygames_flutter/games/counter/screen.dart';
import 'package:psygames_flutter/games/number_bonds/screen.dart';
import 'package:psygames_flutter/games/number_run/screen.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/puzzles/sprite_atlas.dart';
import 'package:psygames_flutter/games/spatial_hub/groups.dart';
import 'package:psygames_flutter/games/spatial_hub/screen.dart';
import 'package:psygames_flutter/games/spatial_lab/screen.dart';
import 'package:psygames_flutter/games/sum_mixed/route.dart';
import 'package:psygames_flutter/games/sum_mixed/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_pet.dart';
import 'package:psygames_flutter/shell/game_shell.dart' show GameExit;
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/native_tabs.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _output = String.fromEnvironment('SPATIAL_GROUP_REVIEW_OUTPUT');
const _dark = bool.fromEnvironment('SPATIAL_GROUP_REVIEW_DARK');

class _LocalImages extends HttpOverrides {}

void main() {
  if (_output.isEmpty) {
    test('manual grouped hub and board capture', () {}, skip: true);
    return;
  }

  AssetServer? server;
  HttpClient? images;
  setUpAll(() async {
    await L.load('ru');
    await NativeTabs.load();
    final material = await rootBundle.load('fonts/MaterialIcons-Regular.otf');
    await (FontLoader('MaterialIcons')..addFont(Future.value(material))).load();
    final arial = File('/System/Library/Fonts/Supplemental/Arial.ttf');
    if (arial.existsSync()) {
      final font = arial.readAsBytesSync().buffer.asByteData();
      for (final family in ['Roboto', '.SF Pro Text']) {
        await (FontLoader(family)..addFont(Future.value(font))).load();
      }
    }
    Directory(_output).createSync(recursive: true);
  });
  tearDownAll(() async {
    debugNetworkImageHttpClientProvider = null;
    images?.close(force: true);
    await server?.stop();
  });
  tearDown(GamePreset.clear);

  void closeCaptureHost() {
    debugNetworkImageHttpClientProvider = null;
  }

  Future<GlobalKey> mount(
    WidgetTester tester,
    String route,
    Widget Function(SharedState) build,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 135, bottom: 102);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      uiTemplateKey: 'aurora_v1',
      'language': 'ru',
      'psygames_active_profile': 'nzt48',
      'psygames_spatial_lab_net_level_nzt48': '3',
      'psygames_spatial_lab_netslide_level_nzt48': '2',
    });
    final state = await SharedState.open();
    final key = GlobalKey();
    addTearDown(() {
      PetHost.unbind(key);
      GameExit.feedback = null;
    });
    await tester.runAsync(() async {
      final host = server ??= await AssetServer.start();
      images ??= HttpOverrides.runWithHttpOverrides(
        () => HttpClient(),
        _LocalImages(),
      );
      debugNetworkImageHttpClientProvider = () => images!;
      PetHost.bind(key, state, host.origin, host.assetRevision);
      GameExit.feedback = () {};
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: appShellTheme(
              state,
              brightness: _dark ? Brightness.dark : Brightness.light,
            ),
            home: AuroraGameScope(route: route, child: build(state)),
          ),
        ),
      );
      for (var i = 0; i < 25; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 24));
      }
    });
    return key;
  }

  Future<void> frame(WidgetTester tester, GlobalKey key, String name) async {
    await tester.runAsync(() async {
      final render =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await render.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$_output/$name.png').writeAsBytes(data!.buffer.asUint8List());
      image.dispose();
    });
    expect(tester.takeException(), isNull, reason: name);
  }

  testWidgets('spatial hub, four mode choices and two settings screens', (
    tester,
  ) async {
    final hub = await mount(
      tester,
      '/games/spatial-hub',
      (s) => SpatialHubScreen(state: s),
    );
    await frame(tester, hub, 'spatial-hub');
    for (final (index, group) in spatialModeGroups.indexed) {
      final card = find.byKey(Key('hub-card-${group.routes.first}'));
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      await tester.tap(card);
      await tester.runAsync(() async {
        for (var i = 0; i < 8; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 12));
          await tester.pump(const Duration(milliseconds: 80));
        }
      });
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('hub-mode-synapse')), findsOneWidget);
      expect(find.byKey(const Key('game-feedback')), findsOneWidget);
      await frame(
        tester,
        hub,
        'modes-${['pipes', 'numbers', 'loops', 'exit'][index]}',
      );
      await tester.tap(find.byTooltip(L.t('back')).hitTestable().first);
      await tester.pumpAndSettle();
    }
    for (final mode in ['net', 'twiddle']) {
      GamePreset.set({'mode': mode, 'hubModePicked': '1'});
      final key = await mount(
        tester,
        '/games/spatial-lab',
        (s) => SpatialLabScreen(state: s),
      );
      expect(find.byKey(const Key('проще')), findsOneWidget);
      expect(find.byKey(Key('упражнение-$mode')), findsNothing);
      await frame(tester, key, 'settings-$mode');
    }
    closeCaptureHost();
  });

  testWidgets('sum and native puzzle pieces on playable Flutter boards', (
    tester,
  ) async {
    for (final (route, build) in <(String, Widget Function(SharedState))>[
      ('counter', (s) => CounterScreen(state: s, rnd: Random(12).nextDouble)),
      (
        'number-bonds',
        (s) => NumberBondsScreen(state: s, rnd: Random(12).nextDouble),
      ),
    ]) {
      final key = await mount(tester, '/games/$route', build);
      await frame(tester, key, route);
    }
    for (final mode in ['Tents', 'Undead']) {
      final key = await mount(
        tester,
        '/games/puzzles',
        (s) => PuzzlesScreen(
          state: s,
          mode: mode,
          seed: 20261129,
          libraryPath:
              '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}',
        ),
      );
      final paint = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is PuzzlePainter,
      );
      PuzzlePainter painter() =>
          tester.widget<CustomPaint>(paint.first).painter! as PuzzlePainter;
      expect(painter().sprites.length, mode == 'Tents' ? 2 : 3);
      if (mode == 'Tents' || mode == 'Undead') {
        final solution = find
            .bySemanticsLabel(L.t('puzzleShowSolution'))
            .hitTestable();
        await tester.tap(solution.first);
        await tester.pumpAndSettle();
        final stamps = painter().spriteStamps.values;
        if (mode == 'Tents') {
          expect(stamps.any((s) => s.piece == PuzzlePiece.tent), isTrue);
        } else {
          // The three counter sprites and the monsters on the solved board
          // must be stamped, not merely present in the asset bundle.
          expect(stamps.length, greaterThan(3));
        }
      }
      await frame(tester, key, mode.toLowerCase());
    }
    await tester.pumpWidget(const SizedBox());
    closeCaptureHost();
  });

  testWidgets('capture nested counting modes', (tester) async {
    final composition = await mount(
      tester,
      '/games/number-bonds',
      (s) => NumberBondsScreen(state: s, rnd: Random(12).nextDouble),
    );
    expect(find.byType(BondsField), findsOneWidget);
    await frame(tester, composition, 'number-bonds');

    final mixed = await mount(
      tester,
      sumMixedRoute,
      (s) => SumMixedScreen(state: s, rnd: Random(12).nextDouble),
    );
    final field = find.byWidgetPredicate(
      (w) => w is CounterField || w is BondsField,
    );
    await tester.runAsync(() async {
      for (var i = 0; i < 25 && field.evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 75));
        await tester.pump(const Duration(milliseconds: 75));
      }
    });
    expect(field, findsOneWidget);
    await frame(tester, mixed, 'sum-mixed');

    final run = await mount(
      tester,
      '/games/number-run',
      (s) => NumberRunScreen(state: s, seed: 20261129),
    );
    final modes = find.byKey(const Key('nr-mode'));
    expect(modes, findsOneWidget);
    await frame(tester, run, 'number-run-settings');
    await tester.tap(
      find.descendant(of: modes, matching: find.text(L.t('sudokuModeFree'))),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('nr-start')));
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.byKey(const Key('nr-start')), findsNothing);
    await frame(tester, run, 'number-run-free');
    await tester.pumpWidget(const SizedBox());
    closeCaptureHost();
  });

  testWidgets('capture approved counting mode pickers', (tester) async {
    final hub = await mount(
      tester,
      '/games/counting-hub',
      (s) => CountingHubScreen(state: s),
    );
    for (final (index, group) in countingModeGroups.indexed) {
      final card = find.byKey(Key('hub-card-${group.routes.first}'));
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      await tester.tap(card);
      await tester.runAsync(() async {
        for (var i = 0; i < 8; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 18));
          await tester.pump(const Duration(milliseconds: 60));
        }
      });
      await tester.pumpAndSettle();
      for (final route in group.routes) {
        expect(find.byKey(Key('hub-mode-$route')), findsOneWidget);
      }
      expect(find.byKey(const Key('native-tab-bar')), findsOneWidget);
      expect(find.byType(GamePet), findsWidgets);
      expect(find.byKey(const Key('game-feedback')), findsOneWidget);
      await frame(
        tester,
        hub,
        index == 0 ? 'picker-shade' : 'picker-partition',
      );
      await tester.tap(find.byTooltip(L.t('back')).hitTestable().first);
      await tester.pumpAndSettle();
    }
    await tester.pumpWidget(const SizedBox());
    closeCaptureHost();
  });
}
