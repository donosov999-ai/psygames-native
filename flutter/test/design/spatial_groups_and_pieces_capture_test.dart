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
import 'package:psygames_flutter/games/corsi/screen.dart';
import 'package:psygames_flutter/games/mahjong/screen.dart';
import 'package:psygames_flutter/games/n_back/screen.dart' show NbGrid;
import 'package:psygames_flutter/games/navigator/screen.dart';
import 'package:psygames_flutter/games/number_bonds/screen.dart';
import 'package:psygames_flutter/games/number_run/screen.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/puzzles/sprite_atlas.dart';
import 'package:psygames_flutter/games/search_hub/groups.dart';
import 'package:psygames_flutter/games/search_hub/screen.dart';
import 'package:psygames_flutter/games/spatial_hub/groups.dart';
import 'package:psygames_flutter/games/spatial_hub/screen.dart';
import 'package:psygames_flutter/games/spatial_lab/screen.dart';
import 'package:psygames_flutter/games/sum_mixed/route.dart';
import 'package:psygames_flutter/games/sum_mixed/screen.dart';
import 'package:psygames_flutter/games/trail_making/screen.dart';
import 'package:psygames_flutter/shell/pet_cat.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_hud.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_pet.dart';
import 'package:psygames_flutter/shell/game_shell.dart' show GameExit;
import 'package:psygames_flutter/shell/game_time_strip.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/hub_mode_home.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart' show LevelAwardStars;
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/native_tabs.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/ui_kit/outcome_plate.dart'
    show OutcomePlate;
import 'package:psygames_flutter/shell/warmup_progress.dart';
import 'package:psygames_flutter/shell/warmup_step_bridge.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _output = String.fromEnvironment('SPATIAL_GROUP_REVIEW_OUTPUT');
const _dark = bool.fromEnvironment('SPATIAL_GROUP_REVIEW_DARK');
const _captureVictorySparks = bool.fromEnvironment(
  'PSYGAMES_CAPTURE_VICTORY_SPARKS',
);
const _captureEmoji = bool.fromEnvironment('PSYGAMES_CAPTURE_SYSTEM_EMOJI');

class _LocalImages extends HttpOverrides {}

void main() {
  if (_output.isEmpty) {
    test('manual grouped hub and board capture', () {}, skip: true);
    return;
  }

  AssetServer? server;
  HttpClient? images;
  final captureFallbacks = <String>[];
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
    if (_captureEmoji) {
      for (final (family, file) in [
        ('Capture Emoji', 'Apple Color Emoji.ttc'),
        ('Capture Symbols', 'Apple Symbols.ttf'),
        ('Capture Dingbats', 'ZapfDingbats.ttf'),
      ]) {
        final font = File('/System/Library/Fonts/$file');
        if (!font.existsSync()) continue;
        final bytes = await font.readAsBytes();
        await (FontLoader(
          family,
        )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
        captureFallbacks.add(family);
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
    Widget Function(SharedState) build, {
    Map<String, Object> saves = const {},
    Brightness? brightness,
  }) async {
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
      for (final k in [
        'layers2',
        'layers3',
        'layers4',
        'layers5',
        'hidden',
        'timelimit',
      ])
        LevelRules.seenKey('mahjong', k): '1',
      ...saves,
    });
    final state = await SharedState.open();
    var theme = appShellTheme(
      state,
      brightness: brightness ?? (_dark ? Brightness.dark : Brightness.light),
    );
    if (captureFallbacks.isNotEmpty) {
      theme = theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamilyFallback: captureFallbacks),
      );
    }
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
            theme: theme,
            home: route.endsWith('-hub')
                ? build(state)
                : AuroraGameScope(route: route, child: build(state)),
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

  testWidgets('capture Navigator and Trail Making setup boards', (
    tester,
  ) async {
    for (final (slug, gameId, level, label, prefix) in [
      ('navigator', 'navigator', 1, 'route', 'nav'),
      ('navigator', 'navigator', 2, 'turns', 'nav'),
      ('navigator', 'navigator', 3, 'home-direction', 'nav'),
      ('trail-making', 'trail_making', 1, 'numbers', 'trail'),
      ('trail-making', 'trail_making', 8, 'numbers-and-letters', 'trail'),
    ]) {
      GamePreset.clear();
      LevelLadder.newScreen();
      final route = '/games/$slug';
      final key = await mount(
        tester,
        route,
        HybridApp.native[route]!,
        saves: {'psygames_${gameId}_level_nzt48': '$level'},
      );
      expect(find.byKey(Key('$prefix-setup-field')), findsOneWidget);
      expect(find.byKey(Key('$prefix-start')).hitTestable(), findsOneWidget);
      await frame(tester, key, 'setup-$slug-$label');
    }
    closeCaptureHost();
  });

  testWidgets('capture four anagram mode setup fields', (tester) async {
    for (final mode in ['classic', 'all', 'cross', 'square']) {
      LevelLadder.newScreen();
      final route = mode == 'classic'
          ? '/games/anagrams'
          : '/games/anagrams?mode=$mode';
      GamePreset.set({...HybridApp.queryOf(route), 'hubModePicked': '1'});
      final gameId = mode == 'classic' ? 'anagrams' : 'anagrams_$mode';
      final key = await mount(
        tester,
        route,
        HybridApp.native[HybridApp.routeOf(route)]!,
        saves: {
          'psygames_${gameId}_level_nzt48': '3',
          'psygames_${gameId}_stars_nzt48': '{"2":3}',
        },
      );
      final sample = find.byKey(Key('anagram-example-$mode-ru-3'));
      expect(sample, findsOneWidget, reason: mode);
      expect(find.byKey(const Key('game-start')).hitTestable(), findsOneWidget);
      await frame(tester, key, 'setup-anagrams-$mode');
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.runAsync(() async {
        for (var i = 0; i < 25; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 16));
          await tester.pump(const Duration(milliseconds: 24));
        }
      });
      expect(find.byKey(const Key('game-start')), findsNothing, reason: mode);
      await frame(tester, key, 'play-anagrams-$mode');
      await tester.pumpWidget(const SizedBox());
    }
    closeCaptureHost();
  });

  testWidgets('capture native hearing setup options', (tester) async {
    for (final (slug, level, field, start) in [
      ('phoneme-pairs', 2, 'ph-setup-field-en', 'ph-start'),
      ('chinese-tones', 2, 'ct-setup-field', 'ct-start'),
      ('chinese-tones', 11, 'ct-setup-field', 'ct-start'),
      ('pseudoword-echo', 2, 'echo-setup-field-en', 'echo-start'),
      ('rhythm-pitch', 1, 'rp-setup-field', 'rp-start'),
      ('rhythm-pitch', 2, 'rp-setup-field', 'rp-start'),
      ('rhythm-pitch', 4, 'rp-setup-field', 'rp-start'),
    ]) {
      LevelLadder.newScreen();
      GamePreset.clear();
      final route = '/games/$slug';
      final id = slug.replaceAll('-', '_');
      final key = await mount(
        tester,
        route,
        HybridApp.native[route]!,
        saves: {'psygames_${id}_level_nzt48': '$level'},
      );
      expect(find.byKey(Key('$field-$level')), findsOneWidget);
      expect(find.byKey(Key(start)).hitTestable(), findsOneWidget);
      await frame(tester, key, 'setup-$slug-$level');
      await tester.pumpWidget(const SizedBox());
    }
    closeCaptureHost();
  });

  testWidgets('capture native memory setup fields', (tester) async {
    for (final (slug, level, field, start) in [
      ('faces-names', 3, 'faces-names-setup-field-3', 'fn-start'),
      ('memory-palace', 3, 'memory-palace-setup-field-3', 'mp-start'),
      ('mnemonics', 3, 'mnemonics-setup-field-words-3', 'mnemonics-start'),
      ('picture-pairs', 3, 'picture-pairs-setup-field', 'pp-start'),
      ('story-recall', 3, 'story-recall-setup-field-ru-3', 'story-start'),
    ]) {
      LevelLadder.newScreen();
      GamePreset.clear();
      final route = '/games/$slug';
      final id = slug.replaceAll('-', '_');
      final key = await mount(
        tester,
        route,
        HybridApp.native[route]!,
        saves: {'psygames_${id}_level_nzt48': '$level'},
      );
      expect(find.byKey(Key(field)), findsOneWidget, reason: slug);
      expect(find.byKey(Key(start)).hitTestable(), findsOneWidget);
      await frame(tester, key, 'setup-$slug-$level');
      await tester.pumpWidget(const SizedBox());
    }
    closeCaptureHost();
  });

  testWidgets('capture the final five native setup fields', (tester) async {
    for (final (slug, start) in [
      ('listening-span', 'lspan-start'),
      ('reading-span', 'rspan-start'),
      ('ospan', 'ospan-start'),
      ('phonemic-fluency', 'pf-start'),
      ('rmet', 'rmet-start'),
    ]) {
      LevelLadder.newScreen();
      GamePreset.clear();
      final route = '/games/$slug';
      final id = slug.replaceAll('-', '_');
      final key = await mount(
        tester,
        route,
        HybridApp.native[route]!,
        saves: {'psygames_${id}_level_nzt48': '3'},
      );
      final startButton = find.byKey(Key(start));
      expect(startButton.hitTestable(), findsOneWidget, reason: route);
      await frame(tester, key, 'setup-$slug');
      await tester.pumpWidget(const SizedBox());
    }
    closeCaptureHost();
  });

  testWidgets('capture native word setup fields', (tester) async {
    for (final (slug, setup, label, params) in [
      ('cloze', 'cloze-setup-field', 'cloze', <String, String>{}),
      ('dictation', 'dict-setup-field', 'dictation', <String, String>{}),
      ('lexical-decision', 'ld-setup-field', 'lexical', <String, String>{}),
      (
        'lexical-decision',
        'ld-setup-field',
        'lexical-norm',
        {'ldMode': 'norm'},
      ),
      (
        'semantic-sort',
        'semantic-setup-baskets',
        'baskets',
        <String, String>{},
      ),
      ('semantic-sort', 'semantic-setup-single', 'single', {'mode': 'single'}),
      (
        'proofreading',
        'proof-setup-letters',
        'proofreading',
        <String, String>{},
      ),
      (
        'proofreading',
        'proof-setup-fillwords',
        'fillwords',
        {'taskMode': 'fillwords'},
      ),
    ]) {
      LevelLadder.newScreen();
      GamePreset.set(params);
      final route = '/games/$slug';
      final key = await mount(
        tester,
        route,
        HybridApp.native[route]!,
        saves: {
          if (setup == 'semantic-setup-single')
            SharedState.gamePreferenceKey('semantic_sort_mode'): 'single',
        },
      );
      expect(find.byKey(Key(setup)), findsOneWidget, reason: label);
      await frame(tester, key, 'setup-$label');
      await tester.pumpWidget(const SizedBox());
    }
    closeCaptureHost();
  });

  testWidgets('capture chess game setup boards', (tester) async {
    for (final (slug, prefix) in [
      ('chess-blind', 'cb'),
      ('find-move', 'fm'),
      ('knights-queens', 'kq'),
      ('scholars-mate', 'sm'),
      ('solitaire-chess', 'sol'),
    ]) {
      GamePreset.clear();
      LevelLadder.newScreen();
      final route = '/games/$slug';
      final key = await mount(tester, route, HybridApp.native[route]!);
      expect(find.byKey(Key('$prefix-setup-field')), findsOneWidget);
      expect(find.byKey(Key('$prefix-start')).hitTestable(), findsOneWidget);
      await frame(tester, key, 'setup-$slug');
    }
    closeCaptureHost();
  });

  testWidgets('capture six Sudoku native setup fields', (tester) async {
    for (final (label, query) in [
      ('classic', ''),
      ('towers', '?mode=towers'),
      ('unequal', '?mode=unequal'),
      ('killer', '?mode=killer'),
      ('junior', '?mode=junior'),
      ('free', '?mode=free'),
    ]) {
      final route = '/games/sudoku$query';
      GamePreset.set(HybridApp.queryOf(route));
      final key = await mount(
        tester,
        route,
        HybridApp.native[HybridApp.routeOf(route)]!,
        saves: {'psygames_sudoku_level_nzt48': '5'},
      );
      final preview = find.byKey(const Key('sudoku-sample-preview'));
      expect(preview, findsOneWidget, reason: label);
      expect(
        tester.getSize(preview).shortestSide,
        greaterThan(180),
        reason: label,
      );
      expect(find.byKey(const Key('game-start')).hitTestable(), findsOneWidget);
      await frame(tester, key, 'setup-sudoku-$label');
    }
    closeCaptureHost();
  });

  testWidgets('capture thirteen attention game previews', (tester) async {
    LevelRules.debugSetTable({});
    addTearDown(() => LevelRules.debugSetTable(null));
    for (final slug in [
      'ant',
      'choice-rt',
      'cpt',
      'flanker',
      'go-no-go',
      'inhibition',
      'posner',
      'simon',
      'stop-signal',
      'stroop',
      'stroop-emotional',
      'switching-task',
      'targets',
    ]) {
      final route = '/games/$slug';
      GamePreset.set({'hubModePicked': '1'});
      final home = await mount(tester, route, HybridApp.native[route]!);
      expect(find.byKey(Key('attention-preview-$slug')), findsOneWidget);
      expect(find.byKey(const Key('game-start')).hitTestable(), findsOneWidget);
      await frame(tester, home, 'setup-$slug');
      await tester.pumpWidget(const SizedBox());
    }
    closeCaptureHost();
  });

  testWidgets('capture decision, SDMT and tracker game previews', (
    tester,
  ) async {
    for (final (slug, field, saves) in [
      ('bart', 'attention-preview-bart', const <String, Object>{}),
      ('iowa', 'attention-preview-iowa', const <String, Object>{}),
      ('prl', 'attention-preview-prl', const <String, Object>{}),
      (
        'roll-and-bank',
        'attention-preview-roll-and-bank',
        {'psygames_roll_and_bank_level_nzt48': '10'},
      ),
      ('wcst', 'attention-preview-wcst', const <String, Object>{}),
      ('sdmt', 'sdmt-setup-field', {'psygames_sdmt_level_nzt48': '8'}),
      (
        'object-tracker',
        'tracker-setup-field',
        {'psygames_object_tracker_level_nzt48': '9'},
      ),
    ]) {
      final route = '/games/$slug';
      GamePreset.set({'hubModePicked': '1'});
      final home = await mount(
        tester,
        route,
        HybridApp.native[route]!,
        saves: saves,
      );
      expect(find.byKey(Key(field)), findsOneWidget);
      final start = slug == 'sdmt' ? 'начать' : 'game-start';
      expect(find.byKey(Key(start)).hitTestable(), findsOneWidget);
      await frame(tester, home, 'setup-$slug');
      await tester.pumpWidget(const SizedBox());
    }
    closeCaptureHost();
  });

  testWidgets('capture four separate Sudoku family fields', (tester) async {
    for (final (label, proof) in [
      ('cats', 'cats-setup-field'),
      ('sudoku-samurai', 'samurai-setup-sample'),
      ('sudoku-fractal', 'fractal-setup-sample'),
      ('sudoku-fractal-deep', 'deep-setup-sample'),
    ]) {
      final route = '/games/$label';
      GamePreset.clear();
      final key = await mount(tester, route, HybridApp.native[route]!);
      final preview = find.byKey(Key(proof));
      expect(preview, findsOneWidget, reason: label);
      expect(
        tester.getSize(preview).shortestSide,
        greaterThan(180),
        reason: label,
      );
      await frame(tester, key, 'setup-$label');
    }
    closeCaptureHost();
  });

  testWidgets('spatial hub and settings for all six groups', (tester) async {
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
    for (final (mode, level) in [
      ('net', 3),
      ('netslide', 2),
      ('twiddle', 4),
      ('sixteen', 3),
    ]) {
      GamePreset.set({
        'mode': mode,
        'hubModePicked': '1',
        'hubLevelSetup': '1',
      });
      final key = await mount(
        tester,
        '/games/spatial-lab?mode=$mode',
        (s) => SpatialLabScreen(state: s),
        saves: {
          'psygames_spatial_lab_${mode}_level_nzt48': '$level',
          'psygames_spatial_lab_${mode}_stars_nzt48': '{"${level - 1}":3}',
        },
      );
      expect(find.byKey(const Key('проще')), findsOneWidget);
      expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
      expect(find.byKey(Key('lab-preview-$mode-$level')), findsOneWidget);
      expect(find.byKey(const Key('клетка0')), findsNothing);
      expect(find.byKey(Key('упражнение-$mode')), findsNothing);
      expect(find.byType(GamePet), findsWidgets);
      expect(find.byKey(const Key('game-feedback')), findsOneWidget);
      final start = find.byKey(const Key('начать-ступень'));
      expect(start.hitTestable(), findsOneWidget);
      await frame(tester, key, 'settings-$mode');
      await tester.tap(start);
      await tester.pump();
      expect(find.byKey(const Key('клетка0')), findsOneWidget);
    }
    GamePreset.set({'hubLevelSetup': '1'});
    final chain = await mount(
      tester,
      '/games/trail-making',
      (s) => TrailMakingScreen(state: s),
      saves: {
        'psygames_trail_making_level_nzt48': '8',
        'psygames_trail_making_stars_nzt48': '{"5":2,"6":3,"7":3}',
      },
    );
    expect(find.byKey(const Key('trail-setup-mode-a')), findsOneWidget);
    expect(find.byKey(const Key('trail-setup-mode-b')), findsOneWidget);
    expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
    expect(find.byKey(const Key('game-feedback')), findsOneWidget);
    await frame(tester, chain, 'modes-chain');

    final nav = await mount(
      tester,
      '/games/navigator',
      (s) => NavigatorScreen(state: s),
      saves: {
        'psygames_navigator_level_nzt48': '7',
        'psygames_navigator_stars_nzt48': '{"4":2,"5":3,"6":3}',
      },
    );
    expect(
      find.byKey(const Key('nav-setup-mode-route-recall')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('nav-setup-mode-turn-sequence')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('nav-setup-mode-home-direction')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
    expect(find.byKey(const Key('game-feedback')), findsOneWidget);
    await frame(tester, nav, 'modes-navigator');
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
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump();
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

  testWidgets('capture the remaining spatial game homes', (tester) async {
    for (final (slug, gameId, level, preview, startId, running) in const [
      (
        'mental-rotation',
        'mental_rotation',
        1,
        'rotation-preview-1-rotation',
        'начать',
        'вариант0',
      ),
      (
        'one-line',
        'one_line',
        3,
        'one-line-preview-3',
        'game-start',
        'one-line-board',
      ),
      (
        'traffic-jam',
        'traffic_jam',
        3,
        'traffic-jam-preview-3',
        'game-start',
        'tj-board',
      ),
    ]) {
      final route = '/games/$slug';
      final key = await mount(
        tester,
        route,
        HybridApp.native[route]!,
        saves: {
          'psygames_${gameId}_level_nzt48': '$level',
          if (level > 1) 'psygames_${gameId}_stars_nzt48': '{"1":3,"2":2}',
        },
      );
      final start = find.byKey(Key(startId)).hitTestable();
      expect(start, findsOneWidget);
      expect(find.byKey(Key(preview)), findsOneWidget);
      expect(find.byKey(Key(running)), findsNothing);
      expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
      expect(find.byType(GamePet), findsWidgets);
      expect(find.byKey(const Key('game-feedback')), findsOneWidget);
      await frame(tester, key, '$slug-home');
      await tester.tap(start);
      await tester.pump();
      expect(find.byKey(Key(preview)), findsNothing);
      expect(find.byKey(Key(running)), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
    closeCaptureHost();
  });

  testWidgets('capture native estimation homes', (tester) async {
    for (final (slug, id, keyName, level, picture) in [
      ('math-slider', 'math_slider', 'game-start', 2, 'setup-math-slider'),
      (
        'math-slider',
        'math_slider',
        'game-start',
        55,
        'setup-math-slider-area',
      ),
      ('math-sprint', 'math_sprint', 'начать', 2, 'setup-math-sprint'),
      ('pattern', 'pattern', 'game-start', 35, 'setup-pattern'),
      ('quick-count', 'quick_count', 'начать', 20, 'setup-quick-count'),
    ]) {
      final route = '/games/$slug';
      GamePreset.set({'hubModePicked': '1'});
      final key = await mount(
        tester,
        route,
        HybridApp.native[route]!,
        saves: {
          'psygames_${id}_level_nzt48': '$level',
          'psygames_${id}_stars_nzt48': '{"${level - 1}":3}',
        },
      );
      expect(find.byKey(Key(keyName)).hitTestable(), findsOneWidget);
      expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
      expect(find.byKey(const Key('клавиатура')), findsNothing);
      expect(find.byKey(const Key('шкала')), findsNothing);
      if (id == 'math_slider') {
        expect(
          find.byKey(const Key('math-slider-preview-scale')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('math-slider-preview-graph')),
          level == 55 ? findsOneWidget : findsNothing,
        );
      }
      if (id == 'pattern') {
        expect(find.byKey(Key('pattern-preview-$level')), findsOneWidget);
      }
      if (id == 'quick_count') {
        expect(find.byKey(Key('quick-count-preview-$level')), findsOneWidget);
      }
      await frame(tester, key, picture);
      await tester.pumpWidget(const SizedBox());
    }
    await tester.pumpWidget(const SizedBox());
    closeCaptureHost();
  });

  testWidgets('capture native memory and attention field previews', (
    tester,
  ) async {
    for (final (slug, levelSave, level, preview, start) in [
      (
        'memory-matrix',
        'memory_matrix',
        5,
        'mm-setup-preview-5-static',
        'mm-start',
      ),
      ('n-back', 'n_back', 2, 'nb-setup-preview-2', 'game-start'),
      ('corsi', 'corsi', 4, 'corsi-setup-4', 'game-start'),
      (
        'spatial-span',
        'spatial_span',
        3,
        'spatial-span-setup-3',
        'показать-ряд',
      ),
      ('digit-span', 'digit_span_all', 7, 'digit-span-setup-7-all', 'ds-start'),
      ('schulte', 'schulte_table', 19, 'schulte-setup-19', 'game-start'),
      ('word-pairs', 'word_pairs', 4, 'wp-setup-4-random-en', 'wp-start'),
    ]) {
      final route = '/games/$slug';
      GamePreset.set({'hubModePicked': '1'});
      final key = await mount(
        tester,
        route,
        HybridApp.native[route]!,
        saves: {
          'psygames_${levelSave}_level_nzt48': '$level',
          'psygames_${levelSave}_stars_nzt48': '{"${level - 1}":3}',
          for (final rule in ['grid6', 'fast', 'two_series', 'decoys'])
            LevelRules.seenKey('memory_matrix', rule): '1',
          LevelRules.seenKey('schulte_table', 'timelimit'): '1',
          LevelRules.seenKey('word_pairs', 'faster'): '1',
        },
      );
      final field = find.byKey(Key(preview));
      final trail = find.byKey(const Key('setup-level-trail'));
      expect(field, findsOneWidget);
      expect(tester.getRect(field).bottom, lessThan(tester.getRect(trail).top));
      expect(find.byKey(Key(start)).hitTestable(), findsOneWidget);
      await frame(tester, key, 'setup-$slug');
      await tester.pumpWidget(const SizedBox());
    }
    closeCaptureHost();
  });

  testWidgets('capture the same N-back depth frame in game and workout', (
    tester,
  ) async {
    const route = '/games/n-back';
    for (final warmup in [false, true]) {
      LevelLadder.newScreen();
      GamePreset.set({
        if (warmup) ...{'wu': '1', 'progress': '1', 'mode': '1-back'},
      });
      final key = await mount(
        tester,
        route,
        (state) {
          final game = HybridApp.native[route]!(state);
          return warmup ? WarmupSkipScope(onSkip: () {}, child: game) : game;
        },
        saves: {
          'psygames_n_back_level_nzt48': '3',
          'psygames_n_back_warmup_level_nzt48': '3',
        },
      );
      final depth = find.byKey(const Key('nb-steps-back'));
      final grid = find.byType(NbGrid);
      await tester.runAsync(() async {
        if (!warmup) {
          await tester.tap(find.byKey(const Key('game-start')));
          await tester.pump();
        }
        for (
          var i = 0;
          i < 80 && tester.widget<NbGrid>(grid).lit == null;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump(const Duration(milliseconds: 20));
        }
      });
      expect(
        tester.widget<Text>(depth).textSpan!.toPlainText(),
        'Шагов назад: 3',
      );
      expect(depth.hitTestable(), findsOneWidget);
      expect(tester.widget<NbGrid>(grid).lit, isNotNull);
      await frame(
        tester,
        key,
        'n-back-${warmup ? 'warmup' : 'personal'}-depth-3',
      );
      await tester.pumpWidget(const SizedBox());
    }
    closeCaptureHost();
  });

  testWidgets('capture the Math Sprint timer strip in both themes', (
    tester,
  ) async {
    const route = '/games/math-sprint';
    final strip = find.byKey(const Key('game-time-strip'));
    void expectPlacement() {
      expect(
        tester.getRect(strip).top,
        tester.getRect(find.byType(GameHud)).bottom,
      );
      expect(
        tester.getRect(strip).bottom,
        tester.getRect(find.byKey(const Key('game-field'))).top,
      );
    }

    for (final brightness in Brightness.values) {
      final key = await mount(
        tester,
        route,
        HybridApp.native[route]!,
        brightness: brightness,
      );
      expect(find.byKey(const Key('sprint-preview-1')), findsOneWidget);
      expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
      expect(find.byKey(const Key('game-time-strip')), findsNothing);
      await frame(tester, key, 'sprint-setup-${brightness.name}');
      await tester.tap(find.byKey(const Key('начать')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 32));
      expect(strip, findsOneWidget);
      expectPlacement();
      expect(find.text('28 ${L.t('secShort')}'), findsOneWidget);
      expect(find.text('0/12'), findsOneWidget);
      expect(find.byType(GamePet), findsWidgets);
      expect(find.byKey(const Key('game-feedback')), findsOneWidget);
      expect(find.byKey(const Key('клавиатура')), findsOneWidget);
      final pauseImage = find.descendant(
        of: find.byKey(const Key('game-pause')),
        matching: find.byType(Image),
      );
      await tester.runAsync(
        () => precacheImage(
          tester.widget<Image>(pauseImage).image,
          tester.element(pauseImage),
        ),
      );
      await tester.pump();
      await frame(tester, key, 'sprint-time-${brightness.name}');
      await tester.pumpWidget(const SizedBox());

      GamePreset.set({'wu': '1', 'duration': '45'});
      final workoutKey = await mount(
        tester,
        route,
        (state) => WarmupSkipScope(
          onSkip: () {},
          child: HybridApp.native[route]!(state),
        ),
        brightness: brightness,
      );
      expect(find.byKey(const Key('начать')), findsNothing);
      expect(find.byKey(const Key('warmup-skip-step')), findsOneWidget);
      expect(tester.widget<GameTimeStrip>(strip).progress.totalMs, 45000);
      expectPlacement();
      await frame(tester, workoutKey, 'sprint-time-workout-${brightness.name}');
      await tester.pumpWidget(const SizedBox());
      GamePreset.clear();
    }
    closeCaptureHost();
  });

  testWidgets('capture workout step progress in both themes', (tester) async {
    GamePreset.set({'wu': '1', 'mode': 'forward'});
    for (final brightness in Brightness.values) {
      final info = ValueNotifier<WarmupStepInfo?>(
        WarmupStepInfo.fromJson({
          'active': true,
          'idx': 2,
          'total': 5,
          'title': 'Корси',
          'playedSteps': [0],
        }),
      );
      addTearDown(info.dispose);
      final key = await mount(
        tester,
        '/games/corsi',
        (state) => WarmupStepFrame(
          info: info,
          onSkip: () => true,
          child: CorsiScreen(state: state),
        ),
        brightness: brightness,
      );
      final strip = find.byType(WarmupProgressStrip);
      expect(
        tester.getRect(strip).top,
        tester.getRect(find.byType(GameHud)).bottom,
      );
      expect(
        tester.getRect(strip).bottom,
        tester.getRect(find.byKey(const Key('game-field'))).top,
      );
      expect(find.byType(GameTimeStrip), findsNothing);
      expect(find.byKey(const Key('warmup-skip-step')), findsOneWidget);
      await frame(tester, key, 'workout-progress-${brightness.name}');
      closeCaptureHost();
    }
  });

  testWidgets('capture the route above fullscreen workout fields', (
    tester,
  ) async {
    for (final (slug, field, brightness) in [
      ('number-run', 'nr-road', Brightness.light),
      ('eye-gym', 'pause-eye', Brightness.dark),
    ]) {
      GamePreset.set({'wu': '1'});
      final route = '/games/$slug';
      final info = ValueNotifier<WarmupStepInfo?>(
        WarmupStepInfo.fromJson({
          'active': true,
          'idx': 2,
          'total': 5,
          'title': slug,
          'playedSteps': [0],
        }),
      );
      addTearDown(info.dispose);
      final key = await mount(
        tester,
        route,
        (state) => WarmupStepFrame(
          info: info,
          onSkip: () => true,
          child: HybridApp.native[route]!(state),
        ),
        brightness: brightness,
      );
      final rail = find.byType(WarmupProgressStrip);
      expect(
        tester.getRect(rail).bottom,
        tester.getRect(find.byKey(const Key('game-field'))).top,
      );
      expect(find.byKey(Key(field)), findsOneWidget);
      expect(
        find.byKey(const Key('warmup-skip-step')).hitTestable(),
        findsOneWidget,
      );
      await frame(tester, key, 'workout-progress-$slug');
      await tester.pumpWidget(const SizedBox());
    }
    closeCaptureHost();
  });

  testWidgets('capture the Positions mini-hub', (tester) async {
    const route = '/games/span';
    const allModes = [
      '/games/memory-matrix',
      '/games/corsi',
      '/games/spatial-span',
    ];
    final key = await mount(
      tester,
      route,
      HybridApp.native[route]!,
      saves: {
        'psygames_memory_matrix_level_nzt48': '3',
        'psygames_corsi_level_nzt48': '4',
        'psygames_spatial_span_level_nzt48': '2',
      },
    );
    final card = find.byKey(Key('hub-card-${allModes.first}'));
    await tester.ensureVisible(card);
    await tester.tap(card);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 24));
      }
    });
    for (final mode in allModes) {
      expect(find.byKey(Key('hub-mode-settings-$mode')), findsOneWidget);
    }
    expect(find.byKey(const Key('hub-mode-synapse')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('hub-mode-synapse')),
        matching: find.byType(GamePet),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('hub-mode-play')), findsOneWidget);
    await frame(tester, key, 'positions-mode-picker');
    await tester.pumpWidget(const SizedBox());
    // The local test HTTP connection can retain a keepalive timer for the pet.
    await tester.pump(const Duration(seconds: 16));
    closeCaptureHost();
  });

  testWidgets('capture the three practice homes', (tester) async {
    for (final (slug, id) in const [
      ('pause', 'pause'),
      ('breathing', 'breathing'),
      ('eye-gym', 'eye_gym'),
    ]) {
      final route = '/games/$slug';
      final key = await mount(
        tester,
        route,
        HybridApp.native[route]!,
        saves: {
          'psygames_${id}_level_nzt48': '4',
          'psygames_${id}_stars_nzt48': '{"2":2,"3":3}',
        },
      );
      expect(find.byKey(const Key('practice-native-preview')), findsOneWidget);
      expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
      expect(find.byKey(const Key('setup-level-stars-3')), findsOneWidget);
      expect(
        find.byKey(const Key('pause-start')).hitTestable(),
        findsOneWidget,
      );
      await frame(tester, key, 'setup-$slug');
      await tester.pumpWidget(const SizedBox());
    }
    closeCaptureHost();
  });

  testWidgets('capture native pattern and quick count homes', (tester) async {
    for (final (route, id, keyName, level, stars) in [
      ('/games/pattern', 'pattern', 'game-start', '4', '{"1":3,"2":3,"3":2}'),
      ('/games/quick-count', 'quick_count', 'начать', '42', '{"40":3,"41":2}'),
    ]) {
      final key = await mount(
        tester,
        route,
        HybridApp.native[HybridApp.routeOf(route)]!,
        saves: {
          'psygames_${id}_level_nzt48': level,
          'psygames_${id}_stars_nzt48': stars,
          LevelRules.seenKey('quick_count', 'decoys'): '1',
        },
      );
      expect(find.byKey(Key(keyName)).hitTestable(), findsOneWidget);
      expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
      expect(find.byType(GamePet), findsWidgets);
      expect(find.byKey(const Key('game-feedback')), findsOneWidget);
      expect(find.byKey(const Key('ряд')), findsNothing);
      expect(find.byKey(const Key('точка0')), findsNothing);
      await frame(tester, key, 'setup-$id');
    }
    await tester.pumpWidget(const SizedBox());
    closeCaptureHost();
  });

  testWidgets('capture native sum mode homes', (tester) async {
    final hub = await mount(
      tester,
      '/games/counting-hub',
      (s) => CountingHubScreen(state: s),
    );
    final card = find.byKey(const Key('hub-card-/games/counter'));
    await tester.ensureVisible(card);
    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hub-mode-play')), findsOneWidget);
    await tester.runAsync(() async {
      for (var i = 0; i < 12; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 16));
      }
    });
    await frame(tester, hub, 'sum-picker');
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    for (final (route, id, label) in [
      ('/games/counter', 'counter', 'suiteModeSpeed'),
      ('/games/number-bonds', 'number_bonds', 'suiteModeComposition'),
      (sumMixedRoute, 'sum_mixed', 'suiteModeMixed'),
    ]) {
      GamePreset.set({...HybridApp.queryOf(route), 'hubModePicked': '1'});
      final key = await mount(
        tester,
        route,
        HybridApp.native[HybridApp.routeOf(route)]!,
        saves: {
          'psygames_${id}_level_nzt48': '4',
          'psygames_${id}_stars_nzt48': '{"1":3,"2":3,"3":2}',
        },
      );
      expect(find.text(L.t(label)), findsOneWidget);
      expect(find.byKey(const Key('game-start')).hitTestable(), findsOneWidget);
      expect(
        find.byKey(ValueKey('${id.replaceAll('_', '-')}-preview-4')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('game-time-strip')), findsNothing);
      await frame(tester, key, 'setup-$id');
      await tester.pumpWidget(const SizedBox());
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
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump();
    expect(find.byType(BondsField), findsOneWidget);
    await frame(tester, composition, 'number-bonds');

    final mixed = await mount(
      tester,
      sumMixedRoute,
      (s) => SumMixedScreen(state: s, rnd: Random(12).nextDouble),
    );
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump();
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
      saves: {
        'psygames_math_sprint_level_nzt48': '2',
        'psygames_math_sprint_stars_nzt48': '{"1":3}',
      },
    );
    await frame(tester, hub, 'counting-hub');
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
        [
          'picker-sum',
          'picker-number-run',
          'picker-estimate',
          'picker-shade',
          'picker-partition',
          'picker-placement',
        ][index],
      );
      await tester.tap(find.byTooltip(L.t('back')).hitTestable().first);
      await tester.pumpAndSettle();
    }
    await tester.pumpWidget(const SizedBox());
    closeCaptureHost();
  });

  testWidgets('capture Number Run native mode homes', (tester) async {
    for (final (route, name, ranked) in [
      ('/games/number-run', 'number-run-levels-home', true),
      (numberRunFreeRoute, 'number-run-free-home', false),
    ]) {
      GamePreset.set({...HybridApp.queryOf(route), 'hubModePicked': '1'});
      final home = await mount(
        tester,
        route,
        (s) => NumberRunScreen(state: s, seed: 1),
        saves: {
          'psygames_number_run_level_nzt48': '3',
          'psygames_number_run_stars_nzt48': '{"1":3,"2":2}',
        },
      );
      expect(
        find.byKey(const Key('setup-level-trail')),
        ranked ? findsOneWidget : findsNothing,
      );
      expect(find.byKey(const Key('nr-setup-course')), findsOneWidget);
      expect(find.byKey(const Key('nr-start')).hitTestable(), findsOneWidget);
      expect(find.byKey(const Key('nr-road')), findsNothing);
      expect(find.byType(GamePet), findsWidgets);
      expect(find.byKey(const Key('game-feedback')), findsOneWidget);
      await frame(tester, home, name);
      await tester.pumpWidget(const SizedBox());
    }
    closeCaptureHost();
  });

  testWidgets('capture Mahjong game home fields', (tester) async {
    GamePreset.clear();
    for (final level in [1, 29]) {
      final route = '/games/mahjong';
      final home = await mount(
        tester,
        route,
        (s) => MahjongScreen(state: s, rnd: Random(7)),
        saves: {'psygames_mahjong_level_nzt48': '$level'},
      );
      final field = find.byKey(const Key('mahjong-setup-sample'));
      expect(field, findsOneWidget);
      expect(
        find.byKey(const Key('mahjong-start')).hitTestable(),
        findsOneWidget,
      );
      await frame(tester, home, 'mahjong-$level-home');
      await tester.pumpWidget(const SizedBox());
    }
    closeCaptureHost();
  });

  testWidgets('capture native Schulte and Find Differences homes', (
    tester,
  ) async {
    const fd = '/games/find-differences';
    const schulte = '/games/schulte';
    final findDiff = await mount(
      tester,
      fd,
      HybridApp.native[fd]!,
      saves: {
        'psygames_find_differences_level_nzt48': '3',
        'psygames_find_differences_stars_nzt48': '{"1":3,"2":3}',
      },
    );
    expect(find.byKey(const Key('game-start')).hitTestable(), findsOneWidget);
    expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
    expect(find.byKey(const Key('fd-setup-scenes')), findsOneWidget);
    expect(find.byKey(const Key('сцена-право')), findsNothing);
    expect(find.byType(GamePet), findsWidgets);
    expect(find.byKey(const Key('game-feedback')), findsOneWidget);
    await frame(tester, findDiff, 'find-differences-home');
    final table = await mount(
      tester,
      schulte,
      HybridApp.native[schulte]!,
      saves: {
        'psygames_schulte_table_level_nzt48': '3',
        'psygames_schulte_table_stars_nzt48': '{"1":3,"2":2}',
      },
    );
    expect(find.byKey(const Key('game-start')).hitTestable(), findsOneWidget);
    expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
    expect(find.byKey(const Key('клетка0')), findsNothing);
    expect(find.byType(GamePet), findsWidgets);
    expect(find.byKey(const Key('game-feedback')), findsOneWidget);
    await frame(tester, table, 'schulte-levels-home');
    final free = find.byKey(const Key('hub-mode-free'));
    await tester.ensureVisible(free);
    await tester.pumpAndSettle();
    await tester.tap(free);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('setup-level-trail')), findsNothing);
    expect(find.byKey(const Key('schulte-content-letters')), findsOneWidget);
    expect(find.byKey(const Key('game-start')).hitTestable(), findsOneWidget);
    await frame(tester, table, 'schulte-free-home');
    await tester.pumpWidget(const SizedBox());
    closeCaptureHost();
  });

  testWidgets('capture native SET and Hidden Character homes', (tester) async {
    for (final (slug, gameId, boardKey, previewKey) in const [
      ('set-game', 'set_game', 'карта0', 'set-setup-card-0'),
      (
        'hidden-character',
        'hidden_character',
        'hc-suspect-0',
        'hc-setup-suspect-0',
      ),
    ]) {
      final route = '/games/$slug';
      final key = await mount(
        tester,
        route,
        HybridApp.native[route]!,
        saves: {
          'psygames_${gameId}_level_nzt48': '3',
          'psygames_${gameId}_stars_nzt48': '{"1":3,"2":2}',
        },
      );
      final start = find.byKey(const Key('game-start')).hitTestable();
      expect(start, findsOneWidget);
      expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
      expect(find.byKey(Key(boardKey)), findsNothing);
      expect(find.byKey(Key(previewKey)), findsOneWidget);
      expect(find.byKey(Key(previewKey)).hitTestable(), findsNothing);
      expect(find.byType(GamePet), findsWidgets);
      expect(find.byKey(const Key('game-feedback')), findsOneWidget);
      await frame(tester, key, '$slug-home');
      await tester.tap(start);
      await tester.pump();
      expect(find.byKey(Key(boardKey)), findsOneWidget);
    }
    await tester.pumpWidget(const SizedBox());
    closeCaptureHost();
  });

  testWidgets('capture passive level previews in the shared game home', (
    tester,
  ) async {
    for (final (slug, levelKey, title, hub, level) in [
      ('dots-connect', 'dots_connect', 'dotsConnect', 'spatial', 7),
      ('submarines', 'submarines', 'submarines', 'search', 7),
      ('water-sort', 'water_sort', 'waterSort', 'sorting', 16),
      ('ball-sort', 'ball_sort', 'ballSort', 'sorting', 16),
      ('nut-sort', 'nut_sort', 'nutSort', 'sorting', 16),
      ('cake-sort', 'cake_sort', 'cakeSort', 'sorting', 42),
      ('pizza-sort', 'pizza_sort', 'pizzaSort', 'sorting', 42),
      ('hanoi', 'hanoi', 'hanoi', 'sorting', 10),
      ('tower-london', 'tower_london', 'towerLondon', 'sorting', 8),
      ('animal-queue', 'animal_queue', 'animalQueue', 'sorting', 8),
      ('kids-sort', 'kids_sort', 'kidsSort', 'sorting', 5),
      ('visual-search', 'visual_search', 'visualSearch', 'search', 16),
      ('goods-sort', 'goods_sort', 'goodsSort', 'sorting', 12),
    ]) {
      final route = '/games/$slug';
      final key = await mount(
        tester,
        '/games/$hub-hub',
        (state) => HubModeHome(
          mode: (
            route: route,
            name: L.t(title),
            description: L.t('${title}Desc'),
            art: null,
            icon: Icons.extension,
            level: level,
            levelKey: levelKey,
          ),
          state: state,
        ),
        saves: {
          'psygames_${levelKey}_level_nzt48': '$level',
          'psygames_${levelKey}_stars_nzt48':
              '{"${level - 2}":2,"${level - 1}":3}',
        },
      );
      final preview = find.byKey(ValueKey('hub-field-$route-$level'));
      expect(preview, findsOneWidget);
      expect(
        find.byKey(const Key('hub-mode-home-start')).hitTestable(),
        findsOneWidget,
      );
      await frame(tester, key, '$slug-first-home');
      await tester.pumpWidget(const SizedBox());
    }
    closeCaptureHost();
  });

  testWidgets('capture passive Tatham level previews', (tester) async {
    final previous = TathamEngine.debugLibraryPath;
    TathamEngine.debugLibraryPath =
        '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}';
    addTearDown(() => TathamEngine.debugLibraryPath = previous);
    for (final (mode, title, id) in [
      ('Twiddle', 'puzzlesTwiddle', 'twiddle'),
      ('Tents', 'puzzlesTents', 'tents'),
      ('Undead', 'puzzlesUndead', 'undead'),
    ]) {
      final route = '/games/puzzles?mode=$mode';
      final key = await mount(
        tester,
        route,
        (state) => HubModeHome(
          mode: (
            route: route,
            name: L.t(title),
            description: '',
            art: null,
            icon: Icons.extension,
            level: 2,
            levelKey: 'puzzles_$id',
          ),
          state: state,
        ),
        saves: {
          'psygames_puzzles_${id}_level_nzt48': '2',
          'psygames_puzzles_${id}_stars_nzt48': '{"1":2}',
        },
      );
      final preview = find.byKey(const Key('puzzle-setup-board'));
      expect(preview, findsOneWidget);
      expect(preview.hitTestable(), findsNothing);
      expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
      expect(find.byKey(const Key('setup-level-stars-1')), findsOneWidget);
      expect(find.byType(PuzzlesScreen), findsNothing);
      await frame(tester, key, '$id-setup-preview');
      closeCaptureHost();
    }
  });

  testWidgets('capture passive Kids Find level preview', (tester) async {
    const route = '/games/kids-find';
    final key = await mount(
      tester,
      route,
      HybridApp.native[route]!,
      saves: {
        'psygames_kids_find_level_nzt48': '3',
        'psygames_kids_find_stars_nzt48': '{"1":3,"2":2}',
      },
    );
    final start = find.byKey(const Key('game-start')).hitTestable();
    expect(start, findsOneWidget);
    expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
    expect(find.byKey(const Key('kf-preview-3')), findsOneWidget);
    expect(find.byKey(const Key('kf-board')), findsNothing);
    expect(find.byType(GamePet), findsWidgets);
    expect(find.byKey(const Key('game-feedback')), findsOneWidget);
    await frame(tester, key, 'kids-find-home');
    await tester.tap(start);
    await tester.pump();
    expect(find.byKey(const Key('kf-board')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    closeCaptureHost();
  });

  testWidgets('capture shared Schulte win and Find Differences retry', (
    tester,
  ) async {
    if (_captureVictorySparks) {
      final previous = LevelResult.effects;
      LevelResult.effects = true;
      addTearDown(() => LevelResult.effects = previous);
    }
    const schulte = '/games/schulte';
    const fd = '/games/find-differences';
    final table = await mount(tester, schulte, HybridApp.native[schulte]!);
    final start = find.byKey(const Key('game-start'));
    await tester.tap(start);
    await tester.pump();
    for (var n = 1; n <= 25; n++) {
      final goal = tester.widget<Text>(find.byKey(const Key('цель')));
      expect(
        goal.data ?? goal.textSpan?.toPlainText(),
        L.f('schulteFind', {'x': '$n'}),
      );
      final cell = find.ancestor(
        of: find.text('$n'),
        matching: find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key as ValueKey<String>).value.startsWith('клетка'),
        ),
      );
      await tester.tap(cell);
      await tester.pump(const Duration(milliseconds: 150));
    }
    if (_captureVictorySparks) {
      await tester.pump();
      expect(find.byKey(const Key('level-result-sparks')), findsOneWidget);
      for (final (step, delay) in [(1, 50), (2, 65), (3, 65)]) {
        await tester.pump(Duration(milliseconds: delay));
        expect(find.byKey(const Key('level-result-stars')), findsNothing);
        await frame(tester, table, 'schulte-victory-sparks-$step');
      }
    }
    await tester.pump(const Duration(milliseconds: 700));
    expect(
      find.descendant(
        of: find.byKey(const Key('level-result-stars')),
        matching: find.byIcon(Icons.star_rounded),
      ),
      findsNWidgets(3),
    );
    final next = find.byKey(const Key('level-result-next'));
    expect(next.hitTestable(), findsOneWidget);
    expect(find.byKey(const Key('game-bar-aurora')), findsNothing);
    await frame(tester, table, 'schulte-win');

    final differences = await mount(tester, fd, HybridApp.native[fd]!);
    await tester.tap(start);
    await tester.pump();
    await tester.pump();
    for (var n = 1; n <= 3; n++) {
      await tester.pump(const Duration(minutes: 1));
      await tester.pump(const Duration(milliseconds: 800));
    }
    expect(find.text(L.t('sameLevelRetry')), findsOneWidget);
    expect(find.byKey(const Key('level-result-stars')), findsNothing);
    expect(next.hitTestable(), findsOneWidget);
    expect(find.byKey(const Key('game-bar-aurora')), findsNothing);
    final face = find.descendant(
      of: find.byKey(const Key('level-result-retry-synapse')),
      matching: find.byWidgetPredicate((w) => w is RawImage && w.image != null),
    );
    await tester.runAsync(() async {
      for (var i = 0; i < 30 && face.evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 16));
      }
    });
    expect(face, findsOneWidget);
    final portrait = tester.widget<PetCatBody>(
      find.descendant(
        of: find.byKey(const Key('level-result-retry-synapse')),
        matching: find.byType(PetCatBody),
      ),
    );
    expect(portrait.motion, 'sad');
    await frame(tester, differences, 'find-differences-retry');
    await tester.pumpWidget(const SizedBox());
    // Let the test HTTP client's idle socket expire after decoding the pet.
    await tester.pump(const Duration(seconds: 16));
    closeCaptureHost();
  });

  testWidgets('capture common inline Hanoi win in both themes', (tester) async {
    final oldEffects = LevelResult.effects;
    LevelResult.effects = true;
    addTearDown(() => LevelResult.effects = oldEffects);
    const hanoi = '/games/hanoi';
    for (final brightness in Brightness.values) {
      LevelLadder.newScreen();
      final board = await mount(
        tester,
        hanoi,
        HybridApp.native[hanoi]!,
        brightness: brightness,
        saves: {
          'psygames_active_profile': brightness == Brightness.dark
              ? 'kids'
              : 'nzt48',
        },
      );
      final gotIt = find.text(L.t('btn_got_it')).hitTestable();
      if (gotIt.evaluate().isNotEmpty) {
        await tester.tap(gotIt);
        await tester.pumpAndSettle();
      }
      for (final (from, to) in [
        (0, 2),
        (0, 1),
        (2, 1),
        (0, 2),
        (1, 0),
        (1, 2),
        (0, 2),
      ]) {
        await tester.tap(find.byKey(ValueKey('peg-$from')).hitTestable());
        await tester.pump();
        await tester.tap(find.byKey(ValueKey('peg-$to')).hitTestable());
        await tester.pump();
      }
      final confirm = find
          .widgetWithIcon(FilledButton, Icons.arrow_forward)
          .hitTestable();
      final result = find.byKey(const Key('level-victory-overlay'));
      final sparks = find.byKey(const Key('level-result-sparks'));
      expect(result, findsNothing);
      await tester.tap(confirm);
      for (var i = 0; i < 12 && sparks.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(sparks, findsOneWidget);
      expect(find.byType(LevelAwardStars), findsNothing);
      expect(result, findsNothing);
      for (var i = 0; i < 10 && result.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(result, findsOneWidget);
      expect(sparks, findsNothing);
      expect(find.byType(LevelAwardStars), findsOneWidget);
      expect(
        tester
            .widget<Visibility>(
              find.byKey(const Key('level-pending-board-visibility')),
            )
            .visible,
        isFalse,
        reason: 'the old confirmation cannot overlap the win',
      );
      final surface = find.descendant(
        of: result,
        matching: find.byType(OutcomePlate),
      );
      final decoration =
          tester
                  .widget<DecoratedBox>(
                    find
                        .descendant(
                          of: surface,
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration;
      for (final key in ['level-result-title', 'game-result-subtitle']) {
        final text = tester.widget<Text>(
          find.descendant(of: result, matching: find.byKey(Key(key))),
        );
        final fg = text.style!.color!.computeLuminance();
        for (final color in decoration.gradient!.colors) {
          final bg = color.computeLuminance();
          expect(
            (max(fg, bg) + .05) / (min(fg, bg) + .05),
            greaterThanOrEqualTo(4.5),
          );
        }
      }
      await frame(tester, board, 'hanoi-victory-${brightness.name}');
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }
    closeCaptureHost();
  });

  testWidgets('capture Object Tracker and SDMT native setup', (tester) async {
    for (final (route, id, startKey) in [
      ('/games/object-tracker', 'object_tracker', 'game-start'),
      ('/games/sdmt', 'sdmt', 'начать'),
    ]) {
      final home = await mount(
        tester,
        route,
        HybridApp.native[route]!,
        saves: {
          'psygames_${id}_level_nzt48': '3',
          'psygames_${id}_stars_nzt48': '{"1":3,"2":2}',
        },
      );
      final start = find.byKey(Key(startKey));
      expect(start.hitTestable(), findsOneWidget);
      expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
      expect(find.byType(GamePet), findsWidgets);
      expect(find.byKey(const Key('game-feedback')), findsOneWidget);
      expect(find.byKey(const Key('легенда')), findsNothing);
      expect(find.byKey(const Key('шарик0')), findsNothing);
      if (id == 'object_tracker') {
        expect(
          find.byKey(const Key('tracker-gentle-toggle')).hitTestable(),
          findsOneWidget,
        );
      }
      await frame(tester, home, 'setup-$id');
      await tester.tap(start);
      await tester.pump();
      expect(
        find.byKey(Key(id == 'object_tracker' ? 'поехали' : 'легенда')),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    }
    closeCaptureHost();
  });

  testWidgets('capture three passive search mode homes', (tester) async {
    for (final (route, id, preview, startId, running, level) in const [
      (
        '/games/monster-traits',
        'monster_traits',
        'mt',
        'game-start',
        'mt-check',
        8,
      ),
      (
        '/games/monster-traits?mode=missing',
        'monster_traits_missing',
        'mm',
        'game-start',
        'mm-hand',
        5,
      ),
      (
        '/games/search-runner',
        'search_runner',
        'runner',
        'runner-start',
        'runner-road',
        7,
      ),
    ]) {
      final key = await mount(
        tester,
        route,
        HybridApp.native[route]!,
        saves: {
          'psygames_${id}_level_nzt48': '$level',
          'psygames_${id}_stars_nzt48': '{"${level - 2}":3,"${level - 1}":2}',
        },
      );
      final start = find.byKey(Key(startId)).hitTestable();
      expect(start, findsOneWidget);
      expect(find.byKey(Key('$preview-preview-$level')), findsOneWidget);
      expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
      expect(find.byKey(Key(running)), findsNothing);
      expect(find.byType(GamePet), findsWidgets);
      expect(find.byKey(const Key('game-feedback')), findsOneWidget);
      await frame(tester, key, '$id-home');
      await tester.tap(start);
      await tester.pump();
      expect(find.byKey(Key(running)), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
    closeCaptureHost();
  });

  testWidgets('capture Search hub, picker and original entries', (
    tester,
  ) async {
    final hub = await mount(
      tester,
      '/games/search-hub',
      (s) => SearchHubScreen(state: s),
    );
    await frame(tester, hub, 'search-hub');
    final group = searchModeGroups.single;
    final card = find.byKey(Key('hub-card-${group.routes.first}'));
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.runAsync(() async {
      for (var i = 0; i < 12; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 60));
      }
    });
    for (final route in group.routes) {
      expect(find.byKey(Key('hub-mode-$route')), findsOneWidget);
    }
    expect(find.byKey(const Key('native-tab-bar')), findsOneWidget);
    expect(find.byType(GamePet), findsWidgets);
    expect(find.byKey(const Key('game-feedback')), findsOneWidget);
    await frame(tester, hub, 'search-monsters-picker');

    const routes = [
      '/games/visual-search',
      '/games/find-differences',
      '/games/mahjong',
      '/games/schulte',
      '/games/object-tracker',
      '/games/sdmt',
      '/games/set-game',
      '/games/proofreading',
      '/games/hidden-character',
      '/games/puzzles?mode=Map',
      '/games/puzzles?mode=Dominosa',
      '/games/monster-traits',
      '/games/monster-traits?mode=missing',
      '/games/search-runner',
      '/games/kids-find',
      '/games/submarines',
    ];
    for (final (i, route) in routes.indexed) {
      final uri = Uri.parse(route);
      final id = (i + 1).toString().padLeft(2, '0');
      final dispatch = HybridApp.routeOf(route)!;
      final key = await mount(tester, route, (s) {
        return uri.path == '/games/puzzles'
            ? PuzzlesScreen(
                mode: uri.queryParameters['mode']!,
                seed: 20261130,
                state: s,
                libraryPath:
                    '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}',
              )
            : HybridApp.native[dispatch]!(s);
      });
      final play = find.byKey(const Key('начать-ступень')).hitTestable();
      if (route != '/games/schulte' &&
          route != '/games/proofreading' &&
          play.evaluate().isNotEmpty) {
        await tester.tap(play.first);
        await tester.pump(const Duration(milliseconds: 280));
      }
      final rule = find.byKey(const Key('level-rule-ok')).hitTestable();
      if (rule.evaluate().isNotEmpty) {
        await tester.tap(rule.first);
        await tester.pump(const Duration(milliseconds: 280));
      }
      expect(
        find.byKey(const Key('game-field')),
        findsOneWidget,
        reason: route,
      );
      if (route == '/games/schulte') {
        await tester.tap(find.byKey(const Key('hub-mode-free')));
        await tester.pump(const Duration(milliseconds: 160));
        for (final mode in ['numbers', 'letters', 'mixed']) {
          expect(find.byKey(Key('schulte-content-$mode')), findsOneWidget);
        }
      }
      if (route == '/games/proofreading') {
        expect(find.byKey(const Key('proof-task-fillwords')), findsOneWidget);
        expect(find.byKey(const Key('proof-task-letters')), findsOneWidget);
      }
      await frame(tester, key, 'search-$id');
    }
    await tester.pumpWidget(const SizedBox());
    closeCaptureHost();
  });

  testWidgets('capture Mahjong restored tiles and layers', (tester) async {
    for (final level in [1, 14]) {
      final key = await mount(
        tester,
        '/games/mahjong',
        (s) => MahjongScreen(state: s, rnd: Random(7)),
        saves: {'psygames_mahjong_level_nzt48': '$level'},
      );
      final rule = find.byKey(const Key('level-rule-ok')).hitTestable();
      if (rule.evaluate().isNotEmpty) {
        await tester.tap(rule.first);
        await tester.pump(const Duration(milliseconds: 280));
      }
      final board = tester.widget<MahjongBoard>(
        find.byType(MahjongBoard).first,
      );
      expect(board.tileArt, endsWith('.webp'));
      final digits = '0/${board.tiles.length ~/ 2}';
      final counter = find.descendant(
        of: find.text(digits),
        matching: find.byType(RichText),
      );
      expect(
        tester.renderObject<RenderParagraph>(counter).didExceedMaxLines,
        isFalse,
      );
      final base = board.tiles.indexWhere((t) => t.layer == 0);
      final top = board.tiles.indexWhere((t) => t.layer > 0);
      if (top >= 0) {
        expect(
          tester.getSize(find.byKey(Key('плитка$top'))).width,
          lessThan(tester.getSize(find.byKey(Key('плитка$base'))).width),
        );
      }
      await frame(tester, key, 'mahjong-$level-${_dark ? 'dark' : 'light'}');
    }
    await tester.pumpWidget(const SizedBox());
    closeCaptureHost();
  });
}
