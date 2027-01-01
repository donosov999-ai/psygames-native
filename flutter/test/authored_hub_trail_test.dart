import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bishop/bishop.dart';
import 'package:flutter/material.dart' hide Step;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/authored_trails/registry.dart';
import 'package:psygames_flutter/games/authored_trails/existing_cards.dart';
import 'package:psygames_flutter/games/attention_trail/screen.dart';
import 'package:psygames_flutter/games/chess_common/board_frame.dart';
import 'package:psygames_flutter/games/chess_common/trail_tape.dart';
import 'package:psygames_flutter/games/counter/screen.dart';
import 'package:psygames_flutter/games/find_move/corpus.dart';
import 'package:psygames_flutter/games/find_move/screen.dart';
import 'package:psygames_flutter/games/knights_queens/queens.dart';
import 'package:psygames_flutter/games/knights_queens/screen.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/games/languages/trail/course.dart';
import 'package:psygames_flutter/games/languages/trail/screen.dart';
import 'package:psygames_flutter/games/languages/trail/progress.dart';
import 'package:psygames_flutter/games/pause/eye_gym.dart';
import 'package:psygames_flutter/games/pause/screen.dart';
import 'package:psygames_flutter/games/pause/trail_plan.dart';
import 'package:psygames_flutter/games/phoneme_pairs/screen.dart';
import 'package:psygames_flutter/games/scholars_mate/screen.dart';
import 'package:psygames_flutter/games/span_hub/trail_screen.dart';
import 'package:psygames_flutter/games/vocab_srs/screen.dart';
import 'package:psygames_flutter/games/spatial_hub/trail.dart';
import 'package:psygames_flutter/games/sudoku/screen.dart';
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/catalog_options.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/hub_trail_setup.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule_store.dart';
import 'package:psygames_flutter/shell/trail_step_preview.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/game_clock_fake.dart';

const _entryCaptureDir = String.fromEnvironment('TRAIL_ENTRY_CAPTURE_DIR');

Future<void> _captureEntry(WidgetTester t, GlobalKey frame, String file) async {
  if (_entryCaptureDir.isEmpty) return;
  await t.runAsync(() async {
    await Future.wait([
      for (final element in find.byType(Image).evaluate())
        if ((element.widget as Image).image is AssetImage ||
            (element.widget as Image).image is ExactAssetImage)
          precacheImage((element.widget as Image).image, element),
    ]);
    await t.pump();
    final boundary =
        frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    try {
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      await Directory(_entryCaptureDir).create(recursive: true);
      await File('$_entryCaptureDir/$file.png')
          .writeAsBytes(png.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

void main() {
  setUpAll(() async {
    await L.load('ru');
    if (_entryCaptureDir.isEmpty) return;
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    final font = File('/System/Library/Fonts/Supplemental/Arial.ttf');
    if (font.existsSync()) {
      final bytes = (await font.readAsBytes()).buffer.asByteData();
      for (final family in ['Roboto', '.SF Pro Text']) {
        await (FontLoader(family)..addFont(Future.value(bytes))).load();
      }
    }
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'psygames_counter_level_nzt48': '12',
      'psygames_counter_stars_nzt48': '{"11":3}',
    });
  });

  test(
    'all eight authored maps load with the expected sizes and unique IDs',
    () async {
      final authored = HubTrailKind.values
          // «Тропу пазлов» собирает плейлист: её состав держит sudoku_hub_families_test.
          .where((t) => t != HubTrailKind.unified && t != HubTrailKind.puzzles)
          .toList();
      for (final (i, trail) in authored.indexed) {
        final steps = await trail.load();
        expect(steps, hasLength([171, 311, 179, 694, 67, 91, 17, 117][i]));
        expect(steps.map((s) => s.id).toSet(), hasLength(steps.length));
      }
    },
  );

  test(
    'relaxation keeps its three openings and all published exercise IDs',
    () async {
      final original = relaxationTrailPlan();
      final live = await HubTrailKind.relaxation.load();
      expect(live.map((step) => step.id), [
        'breathing/box/1',
        'eye-gym/full/1',
        'pause/solo/1',
        for (var level = 2; level <= 15; level++) 'eye-gym/full/$level',
      ]);
      expect(original.map((step) => step.id), live.map((step) => step.id));
      final expanded = relaxationTrailPlan(eyeLevels: 16, published: original);
      expect(expanded.take(original.length), original);
      expect(expanded.last.id, 'eye-gym/full/16');
      expect(
        () => relaxationTrailPlan(eyeLevels: 14, published: original),
        throwsStateError,
      );
    },
  );

  test(
    'the live Languages map still alternates its two source maps by ID',
    () async {
      final words = (await LanguageTrailCourse.load()).stages;
      final hearing = await HubTrailKind.hearing.load();
      final live = await HubTrailKind.languages.load();
      expect(live.take(words.length + hearing.length).map((step) => step.id), [
        for (var index = 0; index < hearing.length; index++) ...[
          if (index < words.length) 'language-course/${words[index].key}',
          hearing[index].id,
        ],
      ]);
    },
  );

  test(
    'progress follows task identities while projection order changes',
    () async {
      final state = await SharedState.open();
      const host = 'test_hub_trail';
      final profile = state.activeProfile;
      final store = AuthoredTrailProgress(state, profile, host, ['a', 'b'], 1);
      await store.writeStars(host, {1: 2});
      expect(AuthoredTrailProgress.read(state, profile, host), {'a': 2});
      final revised = AuthoredTrailProgress(state, profile, host, [
        'new',
        'b',
        'a',
      ], 1);
      expect(await revised.readStars(host), {3: 2});
      expect(await revised.readInt('$host.level'), 1);
    },
  );

  test('chess replay preserves ordered actions and remaining time after a long exit', () {
    var clock = 1000;
    final before = ChessTrailTape(() => clock);
    clock += 300;
    before.record('tap', 'e2');
    clock += 420;
    before.record('tap', 'e4');
    clock += 230;
    final saved = before.snapshot();
    clock += 500000;
    final restored = ChessTrailTape(() => clock);
    final replayed = <(int, String, Object?)>[];
    restored.restore(saved, (name, value) {
      replayed.add((restored.now(), name, value));
    });
    expect(replayed, [(301, 'tap', 'e2'), (721, 'tap', 'e4')]);
    expect(restored.now(), 951);
    clock += 200;
    expect(restored.now(), 1151);
    expect(restored.snapshot()['events'], saved['events']);
  });

  final nativeHubTrails = [
    (
      '/games/counting-hub',
      HubTrailKind.counting.route,
      AuthoredHubTrail,
      true,
    ),
    ('/games/search-hub', HubTrailKind.search.route, AuthoredHubTrail, true),
    ('/games/chess-hub', HubTrailKind.chess.route, AuthoredHubTrail, true),
    ('/games/sorting-hub', HubTrailKind.sorting.route, AuthoredHubTrail, true),
    ('/games/sudoku-hub', sudokuTrailCard.route, SudokuScreen, false),
    (
      '/games/attention-conflict',
      attentionTrailCard.route,
      AttentionTrailScreen,
      false,
    ),
    ('/games/span', spanTrailCard.route, SpanTrailScreen, false),
    ('/games/spatial-hub', spatialTrailCard.route, SpatialRotationTrail, false),
    ('/games/words-hub', wordsTrailCard.route, LanguageTrailScreen, false),
    (
      '/games/mnemonics-hub',
      HubTrailKind.mnemonics.route,
      AuthoredHubTrail,
      true,
    ),
    ('/games/hearing-hub', HubTrailKind.hearing.route, AuthoredHubTrail, true),
    (
      '/games/relaxation-hub',
      HubTrailKind.relaxation.route,
      AuthoredHubTrail,
      true,
    ),
    (
      '/games/languages-hub',
      HubTrailKind.languages.route,
      AuthoredHubTrail,
      true,
    ),
  ];
  test('every catalog hub has exactly one tested native trail route', () {
    final manifest =
        jsonDecode(File('assets/hubs.json').readAsStringSync()) as Map;
    final hubs = (manifest['hubs'] as Map).keys;
    expect(nativeHubTrails.map((row) => row.$1), unorderedEquals(hubs));
    expect(
      nativeHubTrails.map((row) => row.$2).toSet(),
      hasLength(hubs.length),
    );
    for (final (hub, trail, _, preview) in nativeHubTrails) {
      expect(HybridApp.routeOf(hub), hub);
      if (!preview || hubTrailsPreview) expect(HybridApp.routeOf(trail), trail);
    }
  });
  testWidgets('the common trail picks a number, but only Start launches it', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(312, 568);
    addTearDown(tester.view.reset);
    final launched = <int>[];
    const start = Key('test-hub-trail-start');
    await tester.pumpWidget(
      MaterialApp(
        theme: applyUiTemplate(
          classicShellTheme(Brightness.light),
          UiTemplate.aurora,
        ),
        home: HubTrailSetup(
          title: 'Тропа',
          startKey: start,
          last: 9,
          current: 3,
          stars: const {1: 2},
          onStart: launched.add,
          previewAt: (number) => TrailStepPreview(
            taskId: 'preview/$number',
            route: '/games/stroop',
            example: Text('Field $number'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final step = find.byType(LevelSetupTrail);
    expect(tester.widget<LevelSetupTrail>(step).current, 3);
    expect(find.text('Field 3'), findsOneWidget);
    final gap = find.byKey(const Key('level-node-2'));
    expect(tester.widget<GestureDetector>(gap).onTap, isNull);
    await tester.tap(gap);
    expect(launched, isEmpty);
    expect(find.text('Field 3'), findsOneWidget);
    expect(find.byKey(const Key('setup-level-stars-1')), findsOneWidget);
    await tester.tap(find.byKey(const Key('level-node-1')));
    await tester.pumpAndSettle();
    expect(launched, isEmpty);
    expect(tester.widget<LevelSetupTrail>(step).current, 1);
    expect(find.text('Field 3'), findsNothing);
    expect(find.text('Field 1'), findsOneWidget);
    await tester.tap(find.byKey(start));
    expect(launched, [1]);
  });
  for (final (hub, route, screen, preview) in nativeHubTrails) {
    testWidgets('$hub: trail stays pinned in every sort and both layouts', (
      tester,
    ) async {
      if (preview && !hubTrailsPreview) return;
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(430, 930);
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(GamePreset.clear);
      final state = await SharedState.open();
      final before = state.snapshot();
      final cardKey = ValueKey('hub-card-$route');
      final trail = find.byKey(cardKey);
      final cards = find.byWidgetPredicate(
        (widget) =>
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith('hub-card-'),
      );

      for (final order in CatalogOrder.values) {
        GamePreset.set({CatalogOptions.orderParam: order.name});
        // The real catalog passes sort as a launch parameter when opening a hub.
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(order),
            theme: applyUiTemplate(
              classicShellTheme(Brightness.light),
              UiTemplate.aurora,
            ),
            home: HybridApp.native[hub]!(state),
          ),
        );
        await tester.runAsync(() async {
          for (var i = 0; i < 100 && trail.evaluate().isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 12));
            await tester.pump(const Duration(milliseconds: 30));
          }
        });
        for (final (scale, columns) in [(1.0, 3), (1.75, 1)]) {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          await tester.pumpAndSettle();
          expect(find.byKey(ValueKey('hub-grid-$columns')), findsOneWidget);
          expect(
            trail,
            findsOneWidget,
            reason: '${order.name}, $columns columns',
          );
          expect(
            cards.evaluate().first.widget.key,
            cardKey,
            reason: '${order.name}, $columns columns',
          );
        }
      }
      expect(state.snapshot(), before);
    });

    testWidgets('$hub: first sorted card opens its one native trail', (
      tester,
    ) async {
      if (preview && !hubTrailsPreview) return;
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(430, 930);
      addTearDown(tester.view.reset);
      GamePreset.set({CatalogOptions.orderParam: 'alphabet'});
      addTearDown(GamePreset.clear);
      final state = await SharedState.open();
      final nav = GlobalKey<NavigatorState>();
      final frame = GlobalKey();
      final slug = Uri.parse(hub).pathSegments.last;
      await tester.pumpWidget(
        RepaintBoundary(
          key: frame,
          child: MaterialApp(
            navigatorKey: nav,
            debugShowCheckedModeBanner: false,
            theme: applyUiTemplate(
              classicShellTheme(Brightness.light),
              UiTemplate.aurora,
            ),
            home: const Scaffold(),
          ),
        ),
      );
      final result = nav.currentState!.push<HubCardTap>(
        MaterialPageRoute(builder: (_) => HybridApp.native[hub]!(state)),
      );
      final cardKey = ValueKey('hub-card-$route');
      final card = find.byKey(cardKey);
      await tester.runAsync(() async {
        for (var i = 0; i < 70 && card.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await tester.pump(const Duration(milliseconds: 25));
        }
      });
      await tester.pumpAndSettle();
      expect(card, findsOneWidget);
      final visibleCards = find.byWidgetPredicate(
        (widget) =>
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith('hub-card-'),
      );
      expect(visibleCards.evaluate().first.widget.key, cardKey);
      await _captureEntry(tester, frame, '$slug-01-hub');
      tester.widget<InkWell>(card).onTap!();
      await tester.pumpAndSettle();
      expect((await result)?.route, route);
      nav.currentState!.push<void>(
        MaterialPageRoute(builder: (_) => HybridApp.native[route]!(state)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(screen), findsOneWidget);
      final map = find.byType(LevelSetupTrail);
      await tester.runAsync(() async {
        for (var i = 0; i < 100 && map.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await tester.pump(const Duration(milliseconds: 35));
        }
      });
      await tester.pumpAndSettle();
      expect(map, findsOneWidget);
      expect(tester.widget<LevelSetupTrail>(map).current, 1);
      expect(
        tester.getSize(find.byType(GameSetupPreview)).height,
        GameSetupPreview.trailHeight,
      );
      if (screen != SudokuScreen) {
        final card = find.byType(TrailStepPreviewCard);
        expect(card, findsOneWidget);
        expect(
          tester.widget<TrailStepPreviewCard>(card).preview.taskId,
          isNotEmpty,
        );
        expect(GamePreset.isTransit, isFalse);
      }
      final strip = find.byKey(const Key('setup-level-trail'));
      expect(tester.widget<ListView>(strip).scrollDirection, Axis.horizontal);
      expect(
        find.descendant(of: strip, matching: find.byType(ListTile)),
        findsNothing,
      );
      expect(find.text(L.t('start')), findsOneWidget);
      expect(
        tester
            .widget<GestureDetector>(find.byKey(const Key('level-node-2')))
            .onTap,
        isNull,
      );
      await _captureEntry(tester, frame, '$slug-02-entry');
    });
  }

  testWidgets('chess hub wins the published mate deck and walks into tactics', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final originalEffects = LevelResult.effects;
    final originalDelay = LevelTransition.closeDelay;
    LevelResult.effects = true;
    LevelTransition.closeDelay = const Duration(milliseconds: 200);
    addTearDown(() {
      LevelResult.effects = originalEffects;
      LevelTransition.closeDelay = originalDelay;
      GamePreset.clear();
    });
    final state = await SharedState.open();
    final profile = state.activeProfile;
    final personal = SharedState.levelKey('scholars_mate', profile);
    await state.set(personal, '8');
    final map = jsonDecode(
      File('lib/games/chess_trail/chess-trail.candidate.json')
          .readAsStringSync(),
    ) as Map;
    final steps = (map['steps'] as List).cast<Map>();
    final first = steps.first;
    final deck = (first['round'] as List).cast<List>();
    final kind = HubTrailKind.chess;
    await t.pumpWidget(MaterialApp(home: kind.screen(state)));
    Future<void> ready(Finder target) async {
      await t.runAsync(() async {
        for (var i = 0; i < 160 && target.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await t.pump(const Duration(milliseconds: 40));
        }
      });
      expect(target, findsOneWidget);
    }

    final start = find.byKey(const Key('authored-trail-start'));
    await ready(start);
    await t.tap(start);
    final progress = find.byKey(const Key('sm-count'));
    await ready(progress);
    // The board exists during the incoming route animation, before its
    // hit-test coordinates are in their final positions.
    await t.pumpAndSettle();
    for (final (index, board) in deck.indexed) {
      expect(
        t.widget<Text>(progress).data,
        endsWith('${index + 1}/${deck.length}'),
      );
      final fen = board[1] as String;
      final white = fen.split(' ')[1] == 'w';
      final move = (board[3] as List).first as String;
      for (final square in [move.substring(0, 2), move.substring(2, 4)]) {
        final cell = scholarsSquareIndex(square, whiteBottom: white);
        final target = find.byKey(Key('sm-$cell')).hitTestable();
        expect(target, findsOneWidget, reason: 'visible chess square $square');
        await t.tap(target);
        await t.pump();
      }
      final verdict = find.byKey(const Key('sm-verdict'));
      expect(
        t.widget<Text>(verdict).data,
        contains('✓'),
        reason: '$index: $move',
      );
      // The native game measures board time with a monotonic Stopwatch.
      // Move the real stopwatch before pumping the game's periodic ticker.
      await t.runAsync(() async {
        final next = '${index + 2}/${deck.length}';
        for (var i = 0; i < 24; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 80));
          await t.pump(const Duration(milliseconds: 100));
          if (progress.evaluate().isEmpty ||
              (t.widget<Text>(progress).data ?? '').endsWith(next)) {
            break;
          }
        }
      });
    }
    final journey = find.byKey(const Key('level-advance-trail'));
    await ready(journey);
    expect(find.byKey(const Key('level-map-synapse')), findsOneWidget);
    final stars = AuthoredTrailProgress.read(state, profile, kind.host);
    expect(stars.keys, [first['taskId']]);
    expect(stars.values.single, inInclusiveRange(1, 3));
    expect(state.get(personal), '8');
    for (var i = 0; i < 50 && journey.evaluate().isNotEmpty; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await ready(find.byType(FindMoveScreen));
    expect(GamePreset.str('trailTask'), steps[1]['taskId']);
    expect(AuthoredTrailProgress.read(state, profile, kind.host), stars);
    Navigator.of(t.element(find.byType(FindMoveScreen))).pop();
    await t.pumpAndSettle();
  });

  for (final returning in [false, true]) {
    testWidgets(
      'pinned Chess trail retries and crosses three native games (returning=$returning)',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(390, 844);
        addTearDown(t.view.reset);
        useFakeGameClock(t);
        final effects = LevelResult.effects;
        final delay = LevelTransition.closeDelay;
        LevelResult.effects = true;
        LevelTransition.closeDelay = const Duration(seconds: 2);
        addTearDown(() {
          LevelResult.effects = effects;
          LevelTransition.closeDelay = delay;
          GamePreset.clear();
        });
        const kind = HubTrailKind.chess;
        const hub = '/games/chess-hub';
        const profile = 'nzt48';
        final mateKey = SharedState.levelKey('scholars_mate', profile);
        final findKey = SharedState.levelKey('find_move', profile);
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': profile,
          if (returning) mateKey: '8',
          if (returning) findKey: '5',
        });
        var state = await SharedState.open();
        final map = jsonDecode(
          File('lib/games/chess_trail/chess-trail.candidate.json')
              .readAsStringSync(),
        ) as Map;
        final steps = (map['steps'] as List).cast<Map>();
        String id(int i) => steps[i]['taskId'] as String;
        await TrailProfileScheduleStore(state, hub: kind.host).save(
          profile,
          TrailProfileScheduleState(protectedPrefix: List.generate(4, id)),
        );
        List<List> round(int i) => (steps[i]['round'] as List).cast<List>();
        final key = GlobalKey<NavigatorState>();
        await t.pumpWidget(
          MaterialApp(navigatorKey: key, home: const Scaffold()),
        );
        final nav = key.currentState!;

        Future<void> ready(Finder target) async {
          for (var i = 0; i < 80 && target.evaluate().isEmpty; i++) {
            await t.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)),
            );
            await t.pump(const Duration(milliseconds: 25));
          }
          expect(target, findsOneWidget);
        }

        final start = find.byKey(const Key('authored-trail-start'));
        Future<void> openCard() async {
          final selected = nav.push<HubCardTap>(
            MaterialPageRoute(builder: (_) => HybridApp.native[hub]!(state)),
          );
          final card = find.byKey(ValueKey('hub-card-${kind.route}'));
          await ready(card);
          await t.pumpAndSettle();
          expect(
            find
                .byWidgetPredicate(
                  (w) => w.key.toString().contains('hub-card-'),
                )
                .evaluate()
                .first
                .widget
                .key,
            ValueKey('hub-card-${kind.route}'),
          );
          await t.tap(card);
          await t.pumpAndSettle();
          expect((await selected)?.route, kind.route);
          nav.push<void>(
            MaterialPageRoute(
              builder: (_) => HybridApp.native[kind.route]!(state),
            ),
          );
          await ready(start);
          await t.pumpAndSettle();
        }

        Future<void> press(String control) async {
          await t.tap(find.byKey(Key(control)));
          await t.pump();
        }

        Future<void> move(
          String prefix,
          String uci,
          String fen, {
          bool afterOpponent = false,
        }) async {
          final white = (fen.split(' ')[1] == 'w') != afterOpponent;
          for (final sq in [uci.substring(0, 2), uci.substring(2, 4)]) {
            await press(
              '$prefix-${scholarsSquareIndex(sq, whiteBottom: white)}',
            );
          }
          if (uci.length > 4) {
            await press('$prefix-promote-${uci.substring(4)}');
          }
        }

        String label(String control) =>
            t.widget<Text>(find.byKey(Key(control))).data ?? '';
        final journey = find.byKey(const Key('level-advance-trail'));
        final result = find.byType(LevelResult);
        Finder settled(bool won) => find.byWidgetPredicate(
          (w) => w is LevelResult && w.report?.goalMet == won,
        );

        Future<void> victory() async {
          await ready(settled(true));
          await t.pump(LevelTransition.closeDelay);
          await ready(journey);
          final cat = find.byKey(const Key('level-map-synapse'));
          final before = t.getCenter(cat);
          await t.pump(VictoryTrailTiming.departure);
          await t.pump(const Duration(milliseconds: 300));
          expect(t.getCenter(cat), isNot(before));
          for (var i = 0; i < 45 && journey.evaluate().isNotEmpty; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
          expect(journey, findsNothing);
        }

        await openCard();
        expect(
          t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
          1,
        );
        await t.tap(start);
        await t.pump();
        final mate = find.byKey(const Key('sm-count'));
        await ready(mate);
        await t.pumpAndSettle();
        expect(GamePreset.str('trailTask'), id(0));
        for (final (i, puzzle) in round(0).indexed) {
          expect(label('sm-count'), endsWith('${i + 1}/${round(0).length}'));
          await move(
            'sm',
            (puzzle[3] as List).first as String,
            puzzle[1] as String,
          );
          expect(label('sm-verdict'), contains('✓'));
          // This guest deliberately uses the real monotonic Stopwatch.
          await t.runAsync(() async {
            for (var poll = 0; poll < 24; poll++) {
              await Future<void>.delayed(const Duration(milliseconds: 80));
              await t.pump(const Duration(milliseconds: 100));
              if (mate.evaluate().isEmpty ||
                  label('sm-count').endsWith('${i + 2}/${round(0).length}')) {
                break;
              }
            }
          });
        }
        await victory();

        final tactics = find.byKey(const Key('fm-count'));
        await ready(tactics);
        expect(GamePreset.str('trailTask'), id(1));
        final retryRun = GamePreset.str('ladderRun');
        final firstTactic = label('fm-question');
        for (final row in round(1)) {
          final puzzle = FindMovePuzzle(
            id: row[0] as String,
            fen: row[1] as String,
            opponent: row[2] as String,
            line: (row[3] as List).cast<String>(),
            rating: 0,
            theme: row[4] as int,
            band: 0,
          );
          final board = findMovePosition(puzzle, 0);
          final wrong = board
              .generateLegalMoves()
              .map(board.toAlgebraic)
              .firstWhere((uci) => !findMoveAccepts(puzzle, 0, uci));
          await move('fm', wrong, board.fen);
          expect(label('fm-verdict'), contains('✕'));
          await t.pump(const Duration(milliseconds: 1750));
        }
        await ready(settled(false));
        expect(journey, findsNothing);
        expect(AuthoredTrailProgress.read(state, profile, kind.host).keys, [
          id(0),
        ]);
        await press('level-result-next');
        await ready(tactics);
        await t.pumpAndSettle();
        expect(result, findsNothing);
        expect(GamePreset.str('trailTask'), id(1));
        expect(label('fm-question'), firstTactic);
        expect(GamePreset.str('ladderRun'), isNot(retryRun));
        for (final puzzle in round(1)) {
          final line = (puzzle[3] as List).cast<String>();
          for (var ply = 0; ply < line.length; ply += 2) {
            await move(
              'fm',
              line[ply],
              puzzle[1] as String,
              afterOpponent: true,
            );
          }
          expect(label('fm-verdict'), contains('✓'));
          await t.pump(const Duration(milliseconds: 850));
        }
        await victory();

        await ready(find.byKey(const Key('kq-rule')));
        expect(GamePreset.str('trailTask'), id(2));
        for (final puzzle in round(2)) {
          final board = QueensBoard.parse(
            puzzle[1] as int,
            puzzle[2] as String,
          );
          for (final cell in board.solutions.first.difference(board.givens)) {
            await press('kq-$cell');
          }
          expect(label('kq-verdict'), '✓');
          await t.pump(const Duration(milliseconds: 1050));
        }
        await victory();
        await ready(find.byType(KnightsQueensScreen));
        expect(GamePreset.str('trailTask'), id(3));
        nav.pop();
        await t.pumpAndSettle();
        nav.pop();
        await t.pumpAndSettle();
        state = await SharedState.open();
        await openCard();
        expect(
          t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
          4,
        );
        final stars = AuthoredTrailProgress.read(state, profile, kind.host);
        expect(stars.keys, [id(0), id(1), id(2)]);
        expect(stars.values, everyElement(inInclusiveRange(1, 3)));
        expect(state.get(mateKey), returning ? '8' : null);
        expect(state.get(findKey), returning ? '5' : null);
      },
    );
  }

  testWidgets(
    'relaxation completes the real eye exercise without changing its personal level',
    (t) async {
      final engine = await t.runAsync(loadPauseCatalog);
      final copy = await t.runAsync(loadPauseCopy);
      final prior = LevelTransition.resolve;
      final oldEffects = LevelResult.effects;
      LevelResult.effects = false;
      var now = 0;
      addTearDown(() {
        LevelTransition.resolve = prior;
        LevelResult.effects = oldEffects;
        GamePreset.clear();
      });
      final state = await SharedState.open();
      final host = HubTrailKind.relaxation;
      final levelKey = SharedState.levelKey('eye_gym', state.activeProfile);
      await state.set(levelKey, '8');
      await state.set(
        AuthoredTrailProgress.key(state.activeProfile, host.host),
        '{"breathing/box/1":3}',
      );
      LevelTransition.resolve = (route) {
        if (route != '/games/eye-gym' && route != '/games/pause') return null;
        return (s) => PauseScreen(
          state: s,
          flavor: route == '/games/eye-gym'
              ? PauseFlavor.eyeGym
              : PauseFlavor.hub,
          engine: engine,
          copy: copy,
          clock: () => now,
        );
      };
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(splashFactory: NoSplash.splashFactory),
          home: host.screen(state),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('authored-trail-start')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 350));
      expect(find.byKey(const Key('pause-eye')), findsOneWidget);
      expect(GamePreset.str('trailTask'), 'eye-gym/full/1');
      now =
          eyeSteps('full', eyeGymLevel(1).scale).fold(0, (n, s) => n + s.dur) *
          1000;
      await t.pump(const Duration(milliseconds: 16));
      await t.pump();
      expect(find.byKey(const Key('pause-done')), findsOneWidget);
      await t.pump(LevelTransition.closeDelay);
      for (
        var i = 0;
        i < 25 && GamePreset.str('trailTask') != 'pause/solo/1';
        i++
      ) {
        await t.pump(const Duration(milliseconds: 50));
      }
      await t.pump(const Duration(milliseconds: 350));
      expect(GamePreset.str('trailTask'), 'pause/solo/1');
      expect(state.get(levelKey), '8');
      expect(
        AuthoredTrailProgress.read(state, state.activeProfile, host.host),
        {'breathing/box/1': 3, 'eye-gym/full/1': 3},
      );
      final nextPractice = find.byWidgetPredicate(
        (w) => w is PauseScreen && w.flavor == PauseFlavor.hub,
      );
      Navigator.of(t.element(nextPractice)).pop();
      await t.pumpAndSettle();
      expect(
        AuthoredTrailProgress.read(state, state.activeProfile, host.host),
        {'breathing/box/1': 3, 'eye-gym/full/1': 3},
      );
    },
  );

  testWidgets(
    'languages wins the actual word board and enters phonemes without touching Words',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(430, 930);
      addTearDown(t.view.reset);
      final resolve = LevelTransition.resolve;
      final effects = LevelResult.effects;
      LevelResult.effects = false;
      const testWords = <Map<String, String>>[
        {'en': 'house', 'ru': 'дом', 'es': 'casa', 'cat': 'home'},
        {'en': 'water', 'ru': 'вода', 'es': 'agua', 'cat': 'food'},
        {'en': 'dog', 'ru': 'собака', 'es': 'perro', 'cat': 'animals'},
        {'en': 'book', 'ru': 'книга', 'es': 'libro', 'cat': 'things'},
        {'en': 'table', 'ru': 'стол', 'es': 'mesa', 'cat': 'things'},
      ];
      LevelTransition.resolve = (route) => switch (Uri.parse(route).path) {
        '/games/vocab-srs' => (s) => VocabSrsScreen(
          state: s,
          vocabOverride: testWords,
        ),
        _ => HybridApp.native[HybridApp.routeOf(route)],
      };
      addTearDown(() {
        LevelTransition.resolve = resolve;
        LevelResult.effects = effects;
        GamePreset.clear();
      });
      final state = await SharedState.open();
      final kind = HubTrailKind.languages;
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(splashFactory: NoSplash.splashFactory),
          home: HybridApp.native[kind.route]!(state),
        ),
      );
      final start = find.byKey(const Key('authored-trail-start'));
      await t.runAsync(() async {
        for (var i = 0; i < 60 && start.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await t.pump(const Duration(milliseconds: 25));
        }
      });
      await t.pumpAndSettle();
      await t.tap(start);
      final question = find.byKey(const Key('vocab-word'));
      await t.runAsync(() async {
        for (var i = 0; i < 60 && question.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await t.pump(const Duration(milliseconds: 25));
        }
      });
      await t.pumpAndSettle();
      expect(question, findsOneWidget);
      final first = GamePreset.str('trailTask');
      const words = testWords;
      for (var i = 0; i < 40 && question.evaluate().isNotEmpty; i++) {
        final shown = t.widget<Text>(question).data!;
        final word = words.firstWhere((row) => row.values.contains(shown));
        final answer = word[learningAnchor(state)] ?? word['en']!;
        await t.tap(find.byKey(Key('vocab-option-$answer')));
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
        await t.pumpAndSettle();
      }
      expect(find.byType(LevelResult), findsOneWidget);
      await t.pump(
        LevelTransition.closeDelay + const Duration(milliseconds: 50),
      );
      await t.pumpAndSettle();
      final phonemes = find.byType(PhonemePairsScreen);
      expect(phonemes, findsOneWidget);
      expect(GamePreset.str('trailTask'), 'phoneme-pairs/regular/l1');
      expect(
        AuthoredTrailProgress.read(state, state.activeProfile, kind.host),
        {first: 3},
      );
      expect(
        state.get(
          LanguageTrailProgress.keyFor(state.activeProfile, 'ru', 'en'),
        ),
        isNull,
      );
      Navigator.of(t.element(phonemes)).pop();
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'real hub card opens its own trail, restores a partial board and advances once',
    (tester) async {
      useFakeGameClock(tester);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(430, 930);
      addTearDown(tester.view.reset);
      GamePreset.set({CatalogOptions.orderParam: 'alphabet'});
      addTearDown(GamePreset.clear);
      final savedEffects = LevelResult.effects;
      LevelResult.effects = false;
      addTearDown(() => LevelResult.effects = savedEffects);
      final state = await SharedState.open();
      final nav = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(navigatorKey: nav, home: const Scaffold()),
      );
      const hub = '/games/counting-hub';
      const route = '/games/counting-trail';
      expect(HybridApp.native.containsKey(route), hubTrailsPreview);
      if (!hubTrailsPreview) {
        return; // Normal builds intentionally hide the preview.
      }
      HubCardTap? choice;
      nav.currentState!
          .push<HubCardTap>(
            MaterialPageRoute(builder: (_) => HybridApp.native[hub]!(state)),
          )
          .then((result) => choice = result);
      final card = find.byKey(const ValueKey('hub-card-$route'));
      await tester.runAsync(() async {
        for (var i = 0; i < 70 && card.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await tester.pump(const Duration(milliseconds: 25));
        }
      });
      await tester.pumpAndSettle();
      expect(card, findsOneWidget);
      final gameCards = find.byWidgetPredicate(
        (widget) =>
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith('hub-card-'),
      );
      expect(
        gameCards.evaluate().first.widget.key,
        const ValueKey('hub-card-$route'),
      );
      tester.widget<InkWell>(card).onTap!();
      await tester.pumpAndSettle();
      expect(choice?.route, route);
      nav.currentState!.push<void>(
        MaterialPageRoute(builder: (_) => HybridApp.native[route]!(state)),
      );
      final start = find.byKey(const Key('authored-trail-start'));
      await tester.runAsync(() async {
        for (var i = 0; i < 40 && start.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await tester.pump(const Duration(milliseconds: 25));
        }
      });
      await tester.pumpAndSettle();
      await tester.tap(start);
      await tester.pumpAndSettle();
      CounterField board() =>
          tester.widget<CounterField>(find.byType(CounterField));
      final numbers = [...board().numbers];
      final target = board().target;
      final pair = [
        for (var i = 0; i < numbers.length; i++)
          for (var j = i + 1; j < numbers.length; j++)
            if (numbers[i] + numbers[j] == target) [i, j],
      ].first;
      await tester.tap(find.byKey(Key('cell${pair.first}')));
      await tester.pump(const Duration(milliseconds: 400));
      nav.currentState!.pop();
      await tester.pumpAndSettle();
      expect(
        AuthoredTrailProgress.read(
          state,
          state.activeProfile,
          HubTrailKind.counting.host,
        ),
        isEmpty,
      );
      await tester.tap(start);
      await tester.pumpAndSettle();
      expect(board().numbers, numbers);
      expect(board().picked, {pair.first});
      await tester.tap(find.byKey(Key('cell${pair.last}')));
      await tester.pump(const Duration(milliseconds: 850));
      final second = board();
      final secondPair = [
        for (var i = 0; i < second.numbers.length; i++)
          for (var j = i + 1; j < second.numbers.length; j++)
            if (second.numbers[i] + second.numbers[j] == second.target) [i, j],
      ].first;
      for (final i in secondPair) {
        await tester.tap(find.byKey(Key('cell$i')));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 850));
      await tester.pump(
        LevelTransition.closeDelay + const Duration(milliseconds: 100),
      );
      await tester.pumpAndSettle();
      final stars = AuthoredTrailProgress.read(
        state,
        state.activeProfile,
        HubTrailKind.counting.host,
      );
      expect(stars.keys, ['counter/intro-two']);
      expect(state.get('psygames_counter_level_nzt48'), '12');
      expect(state.get('psygames_counter_stars_nzt48'), '{"11":3}');
    },
  );

  testWidgets(
    'a completed level on the real sorting trail opens from the map',
    (t) async {
      final state = await SharedState.open();
      const kind = HubTrailKind.sorting;
      final steps = await kind.load();
      final completed = {for (final step in steps.take(5)) step.id: 3};
      await state.set(
        AuthoredTrailProgress.key(state.activeProfile, kind.host),
        jsonEncode(completed),
      );
      addTearDown(GamePreset.clear);
      await t.pumpWidget(MaterialApp(home: kind.screen(state)));
      final map = find.byType(LevelSetupTrail);
      await t.runAsync(() async {
        for (var i = 0; i < 100 && map.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await t.pump(const Duration(milliseconds: 35));
        }
      });
      await t.pumpAndSettle();
      expect(t.widget<LevelSetupTrail>(map).current, 6);
      await t.tap(find.byKey(const Key('level-node-5')));
      await t.pumpAndSettle();
      expect(t.widget<LevelSetupTrail>(map).current, 5);
      await t.tap(find.byKey(const Key('authored-trail-start')));
      await t.pumpAndSettle();
      expect(GamePreset.str('trailTask'), steps[4].id);
    },
  );

  testWidgets('every authored trail exposes Skip before Start', (t) async {
    final resolver = LevelTransition.resolve;
    LevelTransition.resolve = (url) => HybridApp.native[HybridApp.routeOf(url)];
    addTearDown(() => LevelTransition.resolve = resolver);
    for (final kind in HubTrailKind.values) {
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'aurora',
      });
      final state = await SharedState.open();
      await t.pumpWidget(
        MaterialApp(
          theme: applyUiTemplate(
            classicShellTheme(Brightness.light),
            UiTemplate.aurora,
          ),
          home: kind.screen(state),
        ),
      );
      final map = find.byType(LevelSetupTrail);
      await t.runAsync(() async {
        for (var i = 0; i < 100 && map.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await t.pump(const Duration(milliseconds: 35));
        }
      });
      await t.pumpAndSettle();
      expect(
        find.byKey(const Key('warmup-skip-step')),
        findsOneWidget,
        reason: '${kind.host}: пропуск должен быть на экране тропы',
      );
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets(
    'skip opens the next game at the same level and never gets stuck',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'aurora',
      });
      final state = await SharedState.open();
      const kind = HubTrailKind.sorting;
      const prefix = [
        'cake-sort/1',
        'tower-london/1',
        'cake-sort/2',
        'tower-london/2',
        'cake-sort/3',
        'tower-london/3',
        'cake-sort/4',
        'tower-london/4',
        'tower-london/5',
      ];
      final earned = {for (final id in prefix.take(8)) id: 3};
      await state.set(
        AuthoredTrailProgress.key('aurora', kind.host),
        jsonEncode(earned),
      );
      await TrailProfileScheduleStore(state, hub: kind.host).save(
        'aurora',
        TrailProfileScheduleState(
          selectedGames: const {'/games/cake-sort', '/games/tower-london'},
          protectedPrefix: prefix,
        ),
      );
      await state.set(
        'psygames_${kind.host}_adaptive_v2_aurora',
        jsonEncode({
          'events': <Object?>[],
          'queue': ['tower-london/5', 'cake-sort/6'],
          'deferred': <String>[],
          'round': 1,
        }),
      );
      addTearDown(GamePreset.clear);
      await t.pumpWidget(
        MaterialApp(
          theme: applyUiTemplate(
            classicShellTheme(Brightness.light),
            UiTemplate.aurora,
          ),
          home: kind.screen(state),
        ),
      );

      Future<void> ready(bool Function() condition) async {
        await t.runAsync(() async {
          for (var i = 0; i < 100 && !condition(); i++) {
            await Future<void>.delayed(const Duration(milliseconds: 15));
            await t.pump(const Duration(milliseconds: 35));
          }
        });
        await t.pump();
        expect(condition(), isTrue);
      }

      await ready(() => find.byType(LevelSetupTrail).evaluate().isNotEmpty);
      expect(
        t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
        9,
      );
      await t.tap(find.byKey(const Key('warmup-skip-step')));
      await ready(() => GamePreset.str('trailTask').isNotEmpty);
      expect(GamePreset.str('trailTask'), 'cake-sort/5');
      expect(GamePreset.str('lvl'), '5');
      expect(find.byKey(const Key('adaptive-skip-panel')), findsNothing);

      await t.pump(const Duration(milliseconds: 400));
      final nextSkip = find.byKey(const Key('warmup-skip-step')).hitTestable();
      expect(nextSkip, findsOneWidget);
      await t.tap(nextSkip);
      await ready(() => GamePreset.str('trailTask') == 'tower-london/5');
      expect(GamePreset.str('lvl'), '5');
      expect(find.byKey(const Key('adaptive-skip-panel')), findsNothing);
      expect(AuthoredTrailProgress.read(state, 'aurora', kind.host), earned);
      await t.pumpWidget(const SizedBox());
      await t.pump();
    },
  );

  testWidgets(
    'a win after Skip follows the queue without returning to the skipped game',
    (t) async {
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'aurora',
      });
      final state = await SharedState.open();
      final played = <String>[];
      AuthoredTrailStep step(String id, String route) => AuthoredTrailStep(
        id,
        id,
        (context, state, host, {skipAction}) async {
          played.add(id);
          if (id == 'A1' && played.where((task) => task == 'A1').length == 1) {
            return TransitOutcome.skipped;
          }
          if (id == 'B1') {
            await host.win(report: false, emitOutcome: false, stars: 3);
            return TransitOutcome.passed;
          }
          return TransitOutcome.left;
        },
        preview: TrailStepPreview(taskId: id, route: route, example: Text(id)),
      );
      await t.pumpWidget(
        MaterialApp(
          theme: applyUiTemplate(
            classicShellTheme(Brightness.light),
            UiTemplate.aurora,
          ),
          home: AuthoredHubTrail(
            state: state,
            host: 'test_skip_queue',
            title: 'Тропа',
            adaptive: true,
            composition: const AuthoredTrailComposition(
              hubRoute: '/games/test-hub',
              trailRoute: '/games/test-trail',
              rosterFromPlayable: true,
            ),
            load: () async => [
              step('A1', '/games/a'),
              step('B1', '/games/b'),
              step('C1', '/games/c'),
              step('A2', '/games/a'),
              step('B2', '/games/b'),
              step('C2', '/games/c'),
            ],
          ),
        ),
      );
      final start = find.byKey(const Key('authored-trail-start'));
      await t.runAsync(() async {
        for (var i = 0; i < 100 && start.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await t.pump(const Duration(milliseconds: 35));
        }
      });
      await t.tap(start);
      await t.pumpAndSettle();

      expect(played, ['A1', 'B1', 'C1']);
      expect(AuthoredTrailProgress.read(state, 'aurora', 'test_skip_queue'), {
        'B1': 3,
      });
    },
  );

  testWidgets('Aurora trail uses the workout skip control', (tester) async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'aurora',
    });
    final state = await SharedState.open();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: applyUiTemplate(
          classicShellTheme(Brightness.light),
          UiTemplate.aurora,
        ),
        home: HubTrailKind.search.screen(state),
      ),
    );
    final map = find.byType(LevelSetupTrail);
    await tester.runAsync(() async {
      for (var i = 0; i < 100 && map.evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
        await tester.pump(const Duration(milliseconds: 35));
      }
    });
    await tester.pumpAndSettle();
    final skip = find.byKey(const Key('warmup-skip-step'));
    expect(skip, findsOneWidget);
    await tester.tap(skip);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Chess trail centers the board inside its preview', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'aurora',
    });
    final state = await SharedState.open();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 930);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: applyUiTemplate(
          classicShellTheme(Brightness.light),
          UiTemplate.aurora,
        ),
        home: HubTrailKind.chess.screen(state),
      ),
    );
    final board = find.byType(ChessBoardFrame);
    await tester.runAsync(() async {
      for (var i = 0; i < 100 && board.evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
        await tester.pump(const Duration(milliseconds: 35));
      }
    });
    await tester.pumpAndSettle();
    expect(board, findsOneWidget);
    final preview = find.byType(GameSetupPreview);
    expect(preview, findsOneWidget);
    final left = tester.getCenter(find.byKey(const Key('sml-0'))).dx;
    final right = tester.getCenter(find.byKey(const Key('sml-7'))).dx;
    expect(
      (left + right) / 2,
      moreOrLessEquals(
        tester.getCenter(preview).dx + ChessBoardFrame.labels / 2,
        epsilon: 0.5,
      ),
    );
  });
}
