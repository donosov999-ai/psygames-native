import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/corsi/screen.dart';
import 'package:psygames_flutter/games/corsi/model.dart' as corsi;
import 'package:psygames_flutter/games/memory_matrix/model.dart';
import 'package:psygames_flutter/games/memory_matrix/screen.dart';
import 'package:psygames_flutter/games/n_back/model.dart' as nback;
import 'package:psygames_flutter/games/n_back/screen.dart';
import 'package:psygames_flutter/games/picture_pairs/model.dart';
import 'package:psygames_flutter/games/picture_pairs/screen.dart';
import 'package:psygames_flutter/games/quick_count/model.dart' as quick;
import 'package:psygames_flutter/games/quick_count/screen.dart';
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/games/span_hub/trail_map.g.dart';
import 'package:psygames_flutter/games/span_hub/trail_screen.dart';
import 'package:psygames_flutter/games/span_hub/trail_sources.dart';
import 'package:psygames_flutter/games/spatial_span/model.dart' as reverse;
import 'package:psygames_flutter/games/spatial_span/screen.dart';
import 'package:psygames_flutter/games/targets/model.dart';
import 'package:psygames_flutter/games/targets/screen.dart';
import 'package:psygames_flutter/shell/arcade_announcer.dart';
import 'package:psygames_flutter/shell/coach_voice.dart';
import 'package:psygames_flutter/shell/answer_feedback.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule_store.dart';
import 'package:psygames_flutter/shell/voice.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/real_fonts.dart';

String _attemptKey(String id) =>
    'psygames_resume_span_timed_${base64Url.encode(utf8.encode(id)).replaceAll('=', '')}___shared__';

/// The guest mechanics below deliberately replay the already reached,
/// published campaign. The editor test exercises a fresh dynamic schedule.
Future<SharedState> _openPublishedCampaign() async {
  final state = await SharedState.open();
  await TrailProfileScheduleStore(state, hub: 'span_grid_trail').save(
    state.activeProfile,
    TrailProfileScheduleState(protectedPrefix: spanTrailMap),
  );
  return state;
}

class _VoiceSpy implements ArcadeVoicePlayer {
  final cues = <VoiceClip>[];

  @override
  Future<void> play(
    VoiceClip cue,
    double volume,
    bool Function() current,
  ) async {
    if (current()) cues.add(cue);
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

class _NBackVoice implements VoiceBackend {
  int played = 0;
  @override
  Future<bool> hasSystemVoice(String bcp47) async => true;
  @override
  Future<bool> playUrl(String url, double rate) async {
    played += 1;
    return true;
  }

  @override
  Future<bool> speakSystem(String text, String bcp47, double rate) async {
    played += 1;
    return true;
  }

  @override
  Future<void> cancel() async {}
}

void main() {
  setUpAll(() async => L.load('ru'));

  test(
    'the published map opens each selected task once and appends new tasks',
    () {
      final catalog = spanTrailSources();
      const modes = [
        'main',
        'shape',
        'color',
        'multi',
        'cross',
        'reverse',
        'count',
        'arithmetic',
        'self',
      ];
      for (final mode in modes) {
        final steps = catalog['n-back/$mode'];
        expect(steps, hasLength(60), reason: mode);
        expect(
          Uri.parse(steps!.first.route).queryParameters['nbMode'],
          mode == 'main' ? isNull : mode,
          reason: mode,
        );
      }
      expect(
        spanTrailStepsFrom(catalog)
            .where((step) => step.id.startsWith('n-back/')),
        hasLength(540),
      );
      var sameGame = 0;
      String? lastGame;
      final remaining = <String, int>{};
      // Check the authored opening, independent of later append-only sets.
      final opening = spanTrailSteps.take(112);
      for (final step in opening) {
        remaining.update(
          Uri.parse(step.route).path,
          (n) => n + 1,
          ifAbsent: () => 1,
        );
      }
      for (final step in opening) {
        final game = Uri.parse(step.route).path;
        sameGame = game == lastGame ? sameGame + 1 : 1;
        if (remaining.entries.any(
          (entry) => entry.key != game && entry.value > 0,
        )) {
          expect(sameGame, lessThanOrEqualTo(3), reason: step.id);
        }
        remaining.update(game, (n) => n - 1);
        lastGame = game;
      }
      expect(
        spanTrailSteps.map((step) => step.id).take(spanTrailMap.length),
        spanTrailMap,
      );
      expect(spanTrailMap.skip(110).take(2), [
        'targets/field/1',
        'targets/joker/1',
      ]);
      expect(spanTrailMap.take(6), [
        'matrix/static/1',
        'matrix/static/2',
        'matrix/static/3',
        'corsi/grid/1',
        'corsi/grid/2',
        'corsi/grid/3',
      ]);
      expect(
        planSpanTrail(
          catalog,
          published: spanTrailMap,
        ).take(spanTrailMap.length),
        spanTrailMap,
      );
      final matrix = catalog['matrix/static']!;
      matrix.add(
        const SpanTrailStep(
          'matrix/static/19',
          '/games/memory-matrix?spanTrail=1',
          19,
          'memoryMatrix',
          'label_mode_static',
        ),
      );
      final updated = planSpanTrail(catalog, published: spanTrailMap);
      expect(updated, contains('matrix/static/19'));
      expect(
        spanTrailStepsFrom(catalog).map((step) => step.id),
        contains('matrix/static/19'),
      );
      expect(planSpanTrail(catalog, published: updated), updated);
      matrix.removeAt(0);
      expect(
        () => planSpanTrail(catalog, published: updated),
        throwsStateError,
      );
    },
  );

  testWidgets('the expanded memory map renders on a phone', (t) async {
    await loadRoboto();
    final font = File(
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(font.readAsBytesSync()))))
        .load();
    SharedPreferences.setMockInitialValues({
      'psygames_voice_style': 'arcade',
      'language': 'ru',
      'psygames_active_profile': 'nzt48',
    });
    final state = await SharedState.open();
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final frame = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: frame,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appShellTheme(
            state,
            brightness: Brightness.light,
            templateOverride: UiTemplate.aurora,
          ),
          home: AuroraGameScope(
            route: '/games/span-trail',
            child: SpanTrailScreen(state: state),
          ),
        ),
      ),
    );
    final start = find.byKey(const Key('span-trail-start'));
    await t.runAsync(() async {
      for (var i = 0; i < 100 && start.evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await t.pump(const Duration(milliseconds: 30));
      }
    });
    expect(start, findsOneWidget);
    await t.pumpAndSettle();
    expect(spanTrailSteps, hasLength(spanTrailMap.length));
    expect(t.takeException(), isNull);
    final dir = Platform.environment['NBACK_CAPTURE_DIR'];
    if (dir != null) {
      await t.runAsync(() async {
        final boundary = frame.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$dir/memory-trail-723-390.png').writeAsBytesSync(
          data!.buffer.asUint8List(),
        );
        image.dispose();
      });
    }
    await t.pumpWidget(const SizedBox.shrink());
  });

  for (final returning in [false, true]) {
    testWidgets(
      'pinned Span trail retries Matrix and opens Corsi after three wins (returning=$returning)',
      (t) async {
        const hub = '/games/span';
        const route = '/games/span-trail';
        const progress = 'psygames_span_grid_trail_level___shared__';
        const personalLevel = 'psygames_memory_matrix_level___shared__';
        const personalStars = 'psygames_memory_matrix_stars___shared__';
        SharedPreferences.setMockInitialValues({
          'psygames_voice_style': 'arcade',
          'psygames_active_profile': 'nzt48',
          if (returning) personalLevel: '21',
          if (returning) personalStars: '{"20":2}',
        });
        var state = await _openPublishedCampaign();
        Map<String, int> stars() => AuthoredTrailProgress.read(state, state.activeProfile, 'span_grid_trail');
        final effects = LevelResult.effects;
        final delay = LevelTransition.closeDelay;
        final resolve = LevelTransition.resolve;
        final clock = gameWallMs;
        addTearDown(() {
          GamePreset.clear();
          LevelResult.effects = effects;
          LevelTransition.closeDelay = delay;
          LevelTransition.resolve = resolve;
          gameWallMs = clock;
        });
        LevelResult.effects = true;
        LevelTransition.closeDelay = const Duration(seconds: 2);
        LevelTransition.resolve = (path) =>
            HybridApp.native[HybridApp.routeOf(path)];
        gameWallMs = () => t.binding.clock.now().millisecondsSinceEpoch;
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(390, 844);
        addTearDown(t.view.reset);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        final navigation = GlobalKey<NavigatorState>();
        await t.pumpWidget(
          MaterialApp(navigatorKey: navigation, home: const Scaffold()),
        );
        final nav = navigation.currentState!;
        final start = find.byKey(const Key('span-trail-start'));
        final journey = find.byKey(const Key('level-advance-trail'));
        final cat = find.byKey(const Key('level-map-synapse'));
        final result = find.byType(LevelResult);

        Future<void> waitFrames(bool Function() condition) async {
          for (var frame = 0; frame < 160 && !condition(); frame++) {
            await t.pump(const Duration(milliseconds: 50));
          }
          expect(condition(), isTrue);
        }

        Future<void> ready(Finder finder) async {
          await t.runAsync(() async {
            for (var i = 0; i < 80 && finder.evaluate().isEmpty; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 12));
              await t.pump(const Duration(milliseconds: 25));
            }
          });
          expect(finder, findsOneWidget);
        }

        Future<void> open() async {
          final selected = nav.push<HubCardTap>(
            MaterialPageRoute(builder: (_) => HybridApp.native[hub]!(state)),
          );
          final card = find.byKey(const Key('hub-card-$route'));
          await ready(card);
          await t.pumpAndSettle();
          final cards = find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('hub-card-'),
          );
          expect(
            cards.evaluate().first.widget.key,
            const Key('hub-card-$route'),
          );
          await t.tap(card);
          await t.pumpAndSettle();
          expect((await selected)?.route, route);
          nav.push<void>(
            MaterialPageRoute(builder: (_) => HybridApp.native[route]!(state)),
          );
          await ready(start);
          await t.pumpAndSettle();
        }

        Iterable<MatrixCellView> cells() => t
            .widgetList<MatrixCellView>(find.byType(MatrixCellView))
            .where((cell) => cell.keyPrefix == 'mm-cell-');
        Set<int> lit() => {
          for (final cell in cells())
            if (cell.state == MmCellState.lit) cell.index,
        };
        final caption = find.byKey(const Key('mm-caption'));
        Future<void> runMatrix({
          required bool pass,
          Set<int>? sameOpening,
        }) async {
          for (var round = 0; round < mmTotalRounds; round++) {
            await waitFrames(() => lit().isNotEmpty);
            final visible = lit();
            if (round == 0 && sameOpening != null) expect(visible, sameOpening);
            await waitFrames(
              () =>
                  caption.evaluate().isNotEmpty &&
                  t.widget<Text>(caption).data == L.t('matrixRecall'),
            );
            final clicks = pass
                ? visible
                : {cells().firstWhere((c) => !visible.contains(c.index)).index};
            for (final i in clicks) {
              await t.tap(find.byKey(Key('mm-cell-$i')));
              await t.pump();
            }
            await t.pump(const Duration(milliseconds: mmFeedbackMs + 20));
          }
          await waitFrames(() => result.evaluate().isNotEmpty);
          expect(t.widget<LevelResult>(result).report?.goalMet, pass);
        }

        await open();
        expect(
          t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
          1,
        );
        await t.tap(start);
        await t.pump();
        await t.pump(const Duration(milliseconds: 350));
        expect(GamePreset.str('spanTrailTask'), 'matrix/static/1');
        final failedRun = GamePreset.str('ladderRun');
        await waitFrames(() => lit().isNotEmpty);
        final opening = lit();
        await runMatrix(pass: false);
        expect(state.get(progress) ?? '1', '1');
        expect(stars(), isEmpty);
        expect(journey, findsNothing);
        final retry = find.byKey(const Key('level-result-next'));
        await waitFrames(() => retry.hitTestable().evaluate().isNotEmpty);
        await t.tap(retry);
        await t.pump();
        await t.pump(const Duration(milliseconds: 350));
        expect(GamePreset.str('ladderRun'), isNot(failedRun));

        final won = <String, int>{};
        for (var level = 1; level <= 3; level++) {
          expect(GamePreset.str('spanTrailTask'), 'matrix/static/$level');
          await runMatrix(pass: true, sameOpening: level == 1 ? opening : null);
          await waitFrames(() => journey.evaluate().isNotEmpty);
          final before = t.getCenter(cat);
          await t.pump(VictoryTrailTiming.departure);
          await t.pump(const Duration(milliseconds: 300));
          expect(t.getCenter(cat), isNot(before));
          await waitFrames(() => journey.evaluate().isEmpty);
          await t.pumpAndSettle();
          won['matrix/static/$level'] = 3;
          expect(stars(), won);
          expect(state.get(progress), '${level + 1}');
        }

        await ready(find.byType(CorsiScreen));
        expect(GamePreset.str('spanTrailTask'), 'corsi/grid/1');
        expect(GamePreset.str('layout'), 'grid');
        nav.pop();
        await t.pumpAndSettle();
        nav.pop();
        await t.pumpAndSettle();
        state = await SharedState.open();
        await open();
        expect(
          t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
          4,
        );
        expect(stars(), won);
        expect(state.get(personalLevel), returning ? '21' : null);
        expect(state.get(personalStars), returning ? '{"20":2}' : null);
      },
    );
  }

  testWidgets('a partial Matrix answer resumes and advances only the trail', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'psygames_voice_style': 'arcade',
      'psygames_memory_matrix_level___shared__': '21',
      'psygames_span_grid_trail_level___shared__': '1',
    });
    final state = await _openPublishedCampaign();
    final previousResolver = LevelTransition.resolve;
    final previousDelay = LevelTransition.closeDelay;
    final previousClock = gameWallMs;
    addTearDown(() {
      GamePreset.clear();
      LevelTransition.resolve = previousResolver;
      LevelTransition.closeDelay = previousDelay;
      gameWallMs = previousClock;
    });
    LevelTransition.closeDelay = const Duration(milliseconds: 10);
    LevelTransition.resolve = (route) {
      // Плейлист спрашивает и про другие игры; открыться здесь может только эта.
      if (Uri.parse(route).path != '/games/memory-matrix') return null;
      return (state) => MemoryMatrixScreen(state: state);
    };
    gameWallMs = () => tester.binding.clock.now().millisecondsSinceEpoch;
    await tester.pumpWidget(MaterialApp(home: SpanTrailScreen(state: state)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('span-trail-start')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(GamePreset.str('spanTrailTask'), 'matrix/static/1');
    expect(GamePreset.num('lvl', 0), 1);

    Set<int> lit() => {
      for (final cell in tester.widgetList<MatrixCellView>(
        find.byType(MatrixCellView),
      ))
        if (cell.keyPrefix == 'mm-cell-' && cell.state == MmCellState.lit)
          cell.index,
    };
    String? caption() =>
        tester.widget<Text>(find.byKey(const Key('mm-caption'))).data;
    Future<void> waitFor(bool Function() condition) async {
      for (var t = 0; t < 160 && !condition(); t++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(condition(), isTrue);
    }

    for (var round = 1; round <= mmTotalRounds; round++) {
      await waitFor(() => lit().isNotEmpty);
      final shown = lit();
      await waitFor(() => caption() == L.t('matrixRecall'));
      final expected = shown.toList();
      for (final (index, cell) in expected.indexed) {
        await tester.tap(find.byKey(Key('mm-cell-$cell')));
        await tester.pump();
        if (round == 1 && index == 0) {
          Navigator.of(tester.element(find.byType(MemoryMatrixScreen))).pop();
          await tester.pumpAndSettle();
          expect(state.get('psygames_span_grid_trail_level___shared__'), '1');
          await tester.pump(const Duration(seconds: 60));
          await tester.tap(find.byKey(const Key('span-trail-start')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));
          expect(caption(), L.t('matrixRecall'));
          final checkpoint = state.snapshot().entries.singleWhere(
            (entry) => entry.key.startsWith('psygames_resume_span_timed_'),
          );
          final saved = (jsonDecode(checkpoint.value) as Map)['state'] as Map;
          expect(saved['current'], [cell]);
          expect((saved['elapsed'] as int), lessThan(60000));
        }
      }
      await tester.pump(const Duration(milliseconds: mmFeedbackMs + 20));
    }
    await tester.pumpAndSettle();
    expect(find.byType(MemoryMatrixScreen), findsOneWidget);
    expect(GamePreset.str('spanTrailTask'), spanTrailMap[1]);
    expect(state.get('psygames_span_grid_trail_level___shared__'), '2');
    expect(state.get('psygames_memory_matrix_level___shared__'), '21');
    expect(state.get(mmBestStreakKey), isNull);
    expect(state.get(_attemptKey(spanTrailMap.first)), isNull);
  });

  testWidgets(
    'sequential Matrix restores an active flash and the remaining sequence',
    (tester) async {
      const id = 'matrix/sequential/1';
      const key = 'psygames_span_grid_trail_level___shared__';
      final position = spanTrailMap.indexOf(id) + 1;
      SharedPreferences.setMockInitialValues({'psygames_voice_style': 'arcade', key: '$position'});
      final state = await _openPublishedCampaign();
      final resolver = LevelTransition.resolve;
      final previousClock = gameWallMs;
      final delay = LevelTransition.closeDelay;
      addTearDown(() {
        LevelTransition.resolve = resolver;
        LevelTransition.closeDelay = delay;
        gameWallMs = previousClock;
        GamePreset.clear();
      });
      LevelTransition.resolve = (_) =>
          (state) => MemoryMatrixScreen(state: state);
      LevelTransition.closeDelay = const Duration(milliseconds: 10);
      var ms = gameWallMs();
      gameWallMs = () => ms;
      final seed = id.codeUnits.fold<int>(
        7,
        (hash, ch) => (hash * 31 + ch) & 0x7fffffff,
      );
      final rng = Random(seed).nextDouble;
      final game = MatrixLevel(
        level: 1,
        mode: 'sequential',
        gridSize: LevelParams.of(1).gridSize,
      );
      final first = game.nextRound(rng);
      final intro = mmReadPauseMs(L.t('matrixMemorize'), '');
      final launch = find.byKey(const Key('span-trail-start'));
      Future<void> advance(int amount) async {
        ms += amount;
        await tester.pump(Duration(milliseconds: amount));
        await tester.pump();
      }

      Set<int> lit() => {
        for (final cell in tester.widgetList<MatrixCellView>(
          find.byType(MatrixCellView),
        ))
          if (cell.keyPrefix == 'mm-cell-' && cell.state == MmCellState.lit)
            cell.index,
      };

      await tester.pumpWidget(MaterialApp(home: SpanTrailScreen(state: state)));
      await tester.pumpAndSettle();
      await tester.tap(launch);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await advance(intro);
      expect(lit(), {first.seq.first});
      await advance(120);
      Navigator.of(tester.element(find.byType(MemoryMatrixScreen))).pop();
      await tester.pumpAndSettle();
      ms += 60000;
      await tester.tap(launch);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(lit(), {first.seq.first});
      await advance(game.seqFlashMs - 121);
      expect(lit(), {first.seq.first});
      await advance(1);
      expect(lit(), isEmpty);
      for (final cell in first.seq.skip(1)) {
        await advance(mmSeqGapMs);
        expect(lit(), {cell});
        await advance(game.seqFlashMs);
      }
      await advance(mmSeqGapMs + mmSeqTailMs);
      expect(
        tester.widget<Text>(find.byKey(const Key('mm-caption'))).data,
        L.t('matrixRecall'),
      );
      for (final cell in first.seq) {
        await tester.tap(find.byKey(Key('mm-cell-$cell')));
        await tester.pump();
      }
      await advance(mmFeedbackMs);
      final row = state.snapshot().entries.singleWhere(
        (entry) => entry.key.startsWith('psygames_resume_span_timed_'),
      );
      final data = (jsonDecode(row.value) as Map)['state'] as Map;
      expect(data['completed'], [first.seq]);
      expect(data['phase'], 'showing');
      expect(state.get(key), '$position');
      Navigator.of(tester.element(find.byType(MemoryMatrixScreen))).pop();
      await tester.pumpAndSettle();
    },
  );

  testWidgets('Picture Pairs resumes collected groups inside the hub trail', (
    tester,
  ) async {
    final index = spanTrailMap.indexOf('picture-pairs/pictures/2/1');
    SharedPreferences.setMockInitialValues({
      'psygames_voice_style': 'arcade',
      'psygames_span_grid_trail_level___shared__': '${index + 1}',
    });
    final state = await _openPublishedCampaign();
    final step = spanTrailSteps[index];
    final game = PairsGame.common(step.level, Random(12));
    final symbol = game.cards.first.symbol;
    for (final card in game.cards.where((card) => card.symbol == symbol)) {
      card.matched = true;
    }
    game.moves = 1;
    final resume = ResumeStore(
      state,
      'span_grid_picture-pairs_pictures_2_1',
      pairsResumeVersion,
    );
    await resume.save(pairsSnapshot(game, free: false, score: 0, elapsed: 2));
    final previous = LevelTransition.resolve;
    addTearDown(() {
      GamePreset.clear();
      LevelTransition.resolve = previous;
    });
    LevelTransition.resolve = (route) {
      // Плейлист спрашивает и про другие игры; открыться здесь может только эта.
      if (Uri.parse(route).path != '/games/picture-pairs') return null;
      return (state) => PicturePairsScreen(
        state: state,
        theme: PairsTheme(
          sprites: List.filled(12, 'assets/pairs/brain/0.webp'),
          back: Colors.blue,
          icon: Icons.circle,
        ),
      );
    };
    await tester.pumpWidget(MaterialApp(home: SpanTrailScreen(state: state)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('span-trail-start')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(GamePreset.str('spanTrailTask'), step.id);
    final cards = tester
        .widgetList<PairCardView>(find.byType(PairCardView))
        .toList();
    expect(
      cards.map((card) => card.card.symbol),
      game.cards.map((card) => card.symbol),
    );
    expect(cards.where((card) => card.faceUp), hasLength(2));
    Navigator.of(tester.element(find.byType(PicturePairsScreen))).pop();
    await tester.pumpAndSettle();
    expect(
      state.get('psygames_span_grid_trail_level___shared__'),
      '${index + 1}',
    );
    expect(resume.peek()?['moves'], 1);
  });

  testWidgets(
    'Quick Count restores the flash and feedback, then advances the hub only',
    (t) async {
      const level = 'psygames_span_grid_trail_level___shared__';
      const personal = 'psygames_quick_count_level___shared__';
      final position = spanTrailMap.indexOf('quick-count/grid/1') + 1;
      SharedPreferences.setMockInitialValues({
        'psygames_voice_style': 'arcade',
        'psygames_active_profile': 'nzt48',
        level: '$position',
        personal: '21',
      });
      final state = await _openPublishedCampaign();
      final previous = LevelTransition.resolve;
      final oldDelay = LevelTransition.closeDelay;
      final oldClock = gameWallMs;
      final oldSink = SessionReport.sink;
      addTearDown(() {
        GamePreset.clear();
        LevelTransition.resolve = previous;
        LevelTransition.closeDelay = oldDelay;
        gameWallMs = oldClock;
        SessionReport.sink = oldSink;
      });
      final reports = <Map<String, dynamic>>[];
      SessionReport.sink = (raw) async =>
          reports.add(jsonDecode(raw) as Map<String, dynamic>);
      var ms = gameWallMs();
      gameWallMs = () => ms;
      LevelTransition.closeDelay = const Duration(milliseconds: 900);
      LevelTransition.resolve = (route) {
        // Плейлист спрашивает и про другие игры; открыться здесь может только эта.
        if (Uri.parse(route).path != '/games/quick-count') return null;
        return (state) => QuickCountScreen(state: state);
      };
      final settings = quick.levelParams(1);
      await t.pumpWidget(MaterialApp(home: SpanTrailScreen(state: state)));
      await t.pumpAndSettle();
      final start = find.byKey(const Key('span-trail-start'));
      Future<void> open() async {
        await t.tap(start);
        await t.pump();
        await t.pumpAndSettle();
      }

      Future<void> leave() async {
        Navigator.of(t.element(find.byType(QuickCountScreen))).pop();
        await t.pumpAndSettle();
        expect(state.get(level), '$position');
        expect(reports, isEmpty);
        ms += 60000;
      }

      Future<void> step(int amount) async {
        ms += amount;
        await t.pump(Duration(milliseconds: amount));
        await t.pump();
      }

      await open();
      expect(GamePreset.num('lvl', 0), 1);
      expect(find.byKey(const Key('quick-count-cell-8')), findsOneWidget);
      expect(find.byKey(const Key('quick-count-cell-9')), findsNothing);
      final dots = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('точка'),
      );
      for (var round = 0; round < quick.trialsPerRound; round++) {
        final count = dots.evaluate().length;
        expect(count, inInclusiveRange(settings.minN, settings.maxN));
        if (round == 0) {
          final positions = [
            for (var i = 0; i < count; i++)
              t.getCenter(find.byKey(Key('точка$i'))),
          ];
          await step(100);
          await leave();
          await open();
          expect([
            for (var i = 0; i < count; i++)
              t.getCenter(find.byKey(Key('точка$i'))),
          ], positions);
          await step(settings.exposureMs - 101);
          expect(dots, findsNWidgets(count));
          await step(1);
          expect(dots, findsNothing);
        } else {
          await step(settings.exposureMs);
        }
        if (settings.holdMs > 0) {
          await step(settings.holdMs);
        }
        if (round == 1) {
          // Ошибка, и выход посреди разбора: он доигрывается с того же места, ответ не теряется.
          final miss = find.byKey(Key('ответ${count + 1}')).evaluate().isNotEmpty ? count + 1 : count - 1;
          await t.tap(find.byKey(Key('ответ$miss')));
          await t.pump();
          await step(AnswerFeedback.hold.inMilliseconds);
          final back = [
            for (var i = 0; i < count; i++) t.getCenter(find.byKey(Key('qc-review-$i'))),
          ];
          await step(100);
          await leave();
          await open();
          expect([
            for (var i = 0; i < count; i++) t.getCenter(find.byKey(Key('qc-review-$i'))),
          ], back);
          await step(1300 + 250 * (count / 3).ceil() - 100);
          expect(find.byKey(const Key('qc-review-0')), findsNothing);
          continue;
        }
        await t.tap(find.byKey(Key('ответ$count')));
        await t.pump();
        if (round == 0) {
          await step(100);
          await leave();
          await open();
          final feedback = t
              .widgetList<AnswerMark>(find.byType(AnswerMark))
              .firstWhere((mark) => mark.value == count)
              .feedback;
          expect(feedback.mark.value?.picked, count);
          await step(499);
          expect(dots, findsNothing);
          await step(1);
        } else {
          await step(AnswerFeedback.hold.inMilliseconds);
        }
      }
      final result = t.widget<LevelResult>(find.byType(LevelResult).first);
      expect(result.report?.goalMet, isTrue);
      await t.pump(const Duration(milliseconds: 950));
      await t.pumpAndSettle();
      expect(state.get(level), '${position + 1}');
      expect(state.get(personal), '21');
      expect(state.get('psygames_quick_count_stars___shared__'), isNull);
      expect(reports, hasLength(1));
      expect(state.get(_attemptKey(spanTrailMap[position - 1])), isNull);
      expect(GamePreset.str('spanTrailTask'), spanTrailMap[position]);
    },
  );

  for (final layout in CorsiLayout.values) {
    testWidgets('trail opens the scheduled Corsi layout: ${layout.name}', (
      tester,
    ) async {
      final index = spanTrailMap.indexOf('corsi/${layout.name}/1');
      SharedPreferences.setMockInitialValues({
        'psygames_voice_style': 'arcade',
        'psygames_span_grid_trail_level___shared__': '${index + 1}',
        'psygames_corsi_layout___shared__': layout == CorsiLayout.grid
            ? 'classic'
            : 'grid',
      });
      final state = await _openPublishedCampaign();
      final previous = LevelTransition.resolve;
      addTearDown(() {
        GamePreset.clear();
        LevelTransition.resolve = previous;
      });
      LevelTransition.resolve = (_) =>
          (state) => CorsiScreen(state: state);
      await tester.pumpWidget(MaterialApp(home: SpanTrailScreen(state: state)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('span-trail-start')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(
        tester.widget<CorsiBoardView>(find.byType(CorsiBoardView)).layout,
        layout,
      );
      Navigator.of(tester.element(find.byType(CorsiScreen))).pop();
      await tester.pumpAndSettle();
    });
  }

  testWidgets(
    'Corsi restores a live flash and partial recall inside the trail',
    (tester) async {
      const id = 'corsi/grid/1';
      const level = 'psygames_span_grid_trail_level___shared__';
      const personal = 'psygames_corsi_grid_level___shared__';
      final position = spanTrailMap.indexOf(id) + 1;
      SharedPreferences.setMockInitialValues({
        'psygames_voice_style': 'arcade',
        'psygames_active_profile': 'nzt48',
        level: '$position',
        personal: '11',
      });
      final state = await _openPublishedCampaign();
      final previous = LevelTransition.resolve;
      final previousClock = gameWallMs;
      final oldSink = SessionReport.sink;
      addTearDown(() {
        LevelTransition.resolve = previous;
        gameWallMs = previousClock;
        SessionReport.sink = oldSink;
        GamePreset.clear();
      });
      final reports = <Map<String, dynamic>>[];
      SessionReport.sink = (raw) async =>
          reports.add(jsonDecode(raw) as Map<String, dynamic>);
      var ms = gameWallMs();
      gameWallMs = () => ms;
      LevelTransition.resolve = (_) =>
          (state) => CorsiScreen(state: state);
      final seed = id.codeUnits.fold<int>(
        7,
        (hash, ch) => (hash * 31 + ch) & 0x7fffffff,
      );
      final round = corsi.CorsiGame(level: 1, rnd: Random(seed));
      final route = find.byType(CorsiScreen);
      final launch = find.byKey(const Key('span-trail-start'));
      Finder block(int n) => find.byKey(Key('corsi-block-$n'));
      bool lit(int n) {
        final item = block(n);
        final material = tester.widget<Material>(
          find.ancestor(of: item, matching: find.byType(Material)).first,
        );
        return material.color ==
            Theme.of(tester.element(item)).colorScheme.primary;
      }

      Map<String, dynamic> saved() {
        final row = state.snapshot().entries.singleWhere(
          (entry) => entry.key.startsWith('psygames_resume_span_timed_'),
        );
        return (jsonDecode(row.value) as Map)['state'] as Map<String, dynamic>;
      }

      await tester.pumpWidget(MaterialApp(home: SpanTrailScreen(state: state)));
      await tester.pumpAndSettle();
      Future<void> open() async {
        await tester.tap(launch);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(route, findsOneWidget);
      }

      Future<void> leave() async {
        Navigator.of(tester.element(route)).pop();
        await tester.pumpAndSettle();
        expect(route, findsNothing);
        expect(state.get(level), '$position');
        expect(reports, isEmpty);
        ms += 60000;
      }

      Future<void> step(int amount) async {
        ms += amount;
        await tester.pump(Duration(milliseconds: amount));
        await tester.pump();
      }

      await open();
      await step(round.params.tickMs);
      expect(lit(round.sequence.first), isTrue);
      await step(100);
      await leave();
      expect(saved()['remaining'], round.params.flashMs - 100);
      expect(saved()['beat'], 'dim');
      await open();
      expect(lit(round.sequence.first), isTrue);
      await step(round.params.flashMs - 101);
      expect(lit(round.sequence.first), isTrue);
      await step(1);
      expect(lit(round.sequence.first), isFalse);
      for (final expected in round.sequence.skip(1)) {
        await step(round.params.tickMs - round.params.flashMs);
        expect(lit(expected), isTrue);
        await step(round.params.flashMs);
      }
      await step(round.params.tickMs - round.params.flashMs);
      await tester.tap(block(round.expected.first));
      await tester.pump();
      await leave();
      expect(saved()['current'], [round.expected.first]);
      expect(saved()['phase'], 'recall');
      await open();
      for (final expected in round.expected.skip(1)) {
        await tester.tap(block(expected));
        await tester.pump();
      }
      expect(saved()['beat'], 'result');
      await step(600);
      round.nextRound();
      await leave();
      expect((saved()['completed'] as List).single, hasLength(3));
      await open();
      for (var miss = 0; miss < 2; miss++) {
        await step(round.params.tickMs);
        for (final expected in round.sequence) {
          expect(lit(expected), isTrue);
          await step(round.params.flashMs);
          await step(round.params.tickMs - round.params.flashMs);
        }
        await tester.tap(block((round.expected.first + 1) % corsi.corsiBlocks));
        await tester.pump();
        await step(700);
        round.retryRound();
      }
      expect(find.byType(LevelResult), findsWidgets);
      await tester.pump(LevelTransition.closeDelay);
      for (var frame = 0; frame < 140; frame++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.pumpAndSettle();
      expect(state.get(level), '${position + 1}');
      expect(state.get(personal), '11');
      expect(reports, hasLength(1));
      expect((reports.single['details'] as Map)['span'], 3);
      expect(reports.single['errors'], 2);
      expect(state.get(_attemptKey(spanTrailMap[position - 1])), isNull);
      expect(GamePreset.str('spanTrailTask'), spanTrailMap[position]);
    },
  );

  testWidgets('Spatial Span restores reverse recall and errors on retry', (
    tester,
  ) async {
    const id = 'spatial/reverse/1';
    const map = 'psygames_span_grid_trail_level___shared__';
    const personal = 'psygames_spatial_span_level___shared__';
    final position = spanTrailMap.indexOf(id) + 1;
    SharedPreferences.setMockInitialValues({'psygames_voice_style': 'arcade', map: '$position', personal: '9'});
    final state = await _openPublishedCampaign();
    final resolver = LevelTransition.resolve;
    final priorClock = gameWallMs;
    final delay = LevelTransition.closeDelay;
    addTearDown(() {
      LevelTransition.resolve = resolver;
      gameWallMs = priorClock;
      LevelTransition.closeDelay = delay;
      GamePreset.clear();
    });
    LevelTransition.closeDelay = const Duration(milliseconds: 10);
    LevelTransition.resolve = (_) =>
        (state) => SpatialSpanScreen(state: state);
    var ms = gameWallMs();
    gameWallMs = () => ms;
    final seed = id.codeUnits.fold<int>(
      7,
      (hash, ch) => (hash * 31 + ch) & 0x7fffffff,
    );
    final game = reverse.SpatialSpanGame(level: 1, random: Random(seed))
      ..deal(2);
    final launch = find.byKey(const Key('span-trail-start'));
    final guest = find.byType(SpatialSpanScreen);
    Finder cell(int n) => find.byKey(Key('клетка$n'));
    Future<void> open() async {
      await tester.tap(launch);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(guest, findsOneWidget);
    }

    Future<void> leave() async {
      Navigator.of(tester.element(guest)).pop();
      await tester.pumpAndSettle();
      expect(state.get(map), '$position');
      ms += 60000;
    }

    Future<void> step(int amount) async {
      ms += amount;
      await tester.pump(Duration(milliseconds: amount));
      await tester.pump();
    }

    Future<void> watch() async {
      await step(game.params.tickMs);
      for (final n in game.sequence) {
        expect(
          tester.widget<Material>(cell(n)).color,
          Theme.of(tester.element(cell(n))).colorScheme.primary,
        );
        await step(game.params.flashMs);
        await step(game.params.tickMs - game.params.flashMs);
      }
    }

    Map<String, dynamic> saved() {
      final value = state
          .snapshot()
          .entries
          .singleWhere((e) => e.key.startsWith('psygames_resume_span_timed_'))
          .value;
      return (jsonDecode(value) as Map)['state'] as Map<String, dynamic>;
    }

    await tester.pumpWidget(MaterialApp(home: SpanTrailScreen(state: state)));
    await tester.pumpAndSettle();
    await open();
    await watch();
    await tester.tap(cell(game.expected.first));
    await tester.pump();
    await leave();
    expect(saved()['current'], [game.expected.first]);
    await open();
    await tester.tap(cell(game.expected.last));
    await tester.pump();
    await step(600);
    game.deal(3);
    await watch();
    final wrongFirst = (game.expected.first + 1) % game.params.cells;
    await tester.tap(cell(wrongFirst));
    await tester.pump();
    await leave();
    expect(saved()['current'], [wrongFirst]);
    expect(saved()['beat'], 'result');
    await open();
    await step(700);
    game.deal(3);
    await watch();
    await tester.tap(cell((game.expected.first + 1) % game.params.cells));
    await tester.pump();
    await step(700);
    expect(find.byType(LevelResult), findsWidgets);
    await tester.pump(LevelTransition.closeDelay);
    await tester.pumpAndSettle();
    expect(state.get(map), '${position + 1}');
    expect(state.get(personal), '9');
    expect(state.get(_attemptKey(spanTrailMap[position - 1])), isNull);
    expect(GamePreset.str('spanTrailTask'), spanTrailMap[position]);
  });

  for (final (level, dual) in [(1, false), (9, true)]) {
    testWidgets('N-back $level keeps the live stimulus and accepted input', (
      tester,
    ) async {
      final id = 'n-back/main/$level';
      final position = spanTrailMap.indexOf(id) + 1;
      const progress = 'psygames_span_grid_trail_level___shared__';
      const personal = 'psygames_n_back_level___shared__';
      SharedPreferences.setMockInitialValues({
        'psygames_voice_style': 'arcade',
        progress: '$position',
        personal: '22',
      });
      final state = await _openPublishedCampaign();
      final resolver = LevelTransition.resolve;
      final oldClock = gameWallMs;
      final priorSink = SessionReport.sink;
      final delay = LevelTransition.closeDelay;
      addTearDown(() {
        LevelTransition.resolve = resolver;
        gameWallMs = oldClock;
        SessionReport.sink = priorSink;
        LevelTransition.closeDelay = delay;
        GamePreset.clear();
      });
      LevelTransition.closeDelay = const Duration(milliseconds: 900);
      var now = gameWallMs();
      gameWallMs = () => now;
      final reports = <Map<String, dynamic>>[];
      SessionReport.sink = (raw) async =>
          reports.add(jsonDecode(raw) as Map<String, dynamic>);
      final voice = _NBackVoice();
      LevelTransition.resolve = (_) =>
          (state) => NBackScreen(
            state: state,
            voice: VoiceLayer(backend: voice, soundOn: () => true),
            strings: NbStrings.empty,
          );
      final seed = id.codeUnits.fold<int>(
        7,
        (hash, ch) => (hash * 31 + ch) & 0x7fffffff,
      );
      final rng = Random(seed).nextDouble;
      final p = nback.NbLevelParams.of(level);
      final game = nback.NbackGame(
        n: p.n,
        trials: nback.nbDefaultTrials,
        modality: p.modality,
        gridSize: p.gridSize,
        lureRate: p.lureRate,
        switchEvery: p.switchEvery,
        farLures: p.farLures,
        rng: rng,
      );
      final guest = find.byType(NBackScreen);
      final launch = find.byKey(const Key('span-trail-start'));
      final visual = find.byKey(Key(dual ? 'nb-position' : 'nb-match'));
      final audio = find.byKey(const Key('nb-sound'));
      final grid = find.byType(NbGrid);
      Future<void> open() async {
        await tester.tap(launch);
        await tester.pump();
        await tester.pumpAndSettle();
        expect(guest, findsOneWidget);
      }

      Future<void> step(int amount) async {
        now += amount;
        await tester.pump(Duration(milliseconds: amount));
        await tester.pump();
      }

      await tester.pumpWidget(MaterialApp(home: SpanTrailScreen(state: state)));
      await tester.pumpAndSettle();
      await open();
      await step(600);
      var resumed = false;
      var sawAudio = false;
      while (game.next()) {
        final index = game.index;
        expect(tester.widget<NbGrid>(grid).lit, game.cell);
        if (game.isVisualMatch) {
          expect(visual, findsOneWidget);
          await tester.tap(visual);
          await tester.pump();
          game.pressVisual();
        }
        if (dual && game.isAudioMatch) {
          expect(audio, findsOneWidget);
          await tester.tap(audio);
          await tester.pump();
          game.pressAudio();
          sawAudio = true;
        }
        final splitHere =
            !resumed && (dual ? game.isAudioMatch : game.isVisualMatch);
        final elapsed = splitHere ? 120 : 0;
        if (splitHere) {
          await step(elapsed);
          final calls = voice.played;
          Navigator.of(tester.element(guest)).pop();
          await tester.pumpAndSettle();
          expect(state.get(progress), '$position');
          expect(reports, isEmpty);
          now += 60000;
          await open();
          expect(
            voice.played,
            calls,
            reason: 'restoring must not replay a heard letter',
          );
          expect(tester.widget<NbGrid>(grid).lit, game.cell);
          final checkpoint = state.snapshot().entries.singleWhere(
            (entry) => entry.key.startsWith('psygames_resume_span_timed_'),
          );
          final data = (jsonDecode(checkpoint.value) as Map)['state'] as Map;
          expect(data['index'], index);
          expect(data['closed'], hasLength(index));
          expect(
            data['current'],
            (game.visualAnswered ? 1 : 0) | (game.audioAnswered ? 2 : 0),
          );
          await step(p.showMs - elapsed - 1);
          expect(tester.widget<NbGrid>(grid).lit, game.cell);
          await step(1);
          resumed = true;
        } else {
          await step(p.showMs);
        }
        expect(tester.widget<NbGrid>(grid).lit, isNull);
        game.closeTrial();
        await step(nback.jitteredGapMs(p.gapMs, rng));
      }
      expect(resumed, isTrue);
      expect(sawAudio, dual);
      expect(find.byType(LevelResult), findsWidgets);
      await tester.pump(LevelTransition.closeDelay);
      await tester.pumpAndSettle();
      expect(state.get(progress), '${position + 1}');
      expect(state.get(personal), '22');
      expect(reports, hasLength(1));
      expect(reports.single['errors'], 0);
      expect(reports.single['time_seconds'], inInclusiveRange(20, 85));
      expect(state.get(_attemptKey(id)), isNull);
      expect(GamePreset.str('spanTrailTask'), spanTrailMap[position]);
    });
  }

  testWidgets('Targets field and joker use the shared win, loss and replay', (
    t,
  ) async {
    const level = 'psygames_span_grid_trail_level___shared__';
    const mine = 'psygames_targets_level___shared__';
    const mineStars = 'psygames_targets_stars___shared__';
    const map = Key('level-advance-trail');
    final position = spanTrailMap.indexOf('targets/field/1') + 1;
    SharedPreferences.setMockInitialValues({
      'psygames_voice_style': 'arcade',
      'psygames_active_profile': 'nzt48',
      'psygames_arcade_announcer_enabled': 'true',
      'psygames_sound_enabled': 'true',
      level: '$position',
      mine: '9',
      mineStars: '{"7":3}',
    });
    final state = await _openPublishedCampaign();
    Map<String, int> stars() => AuthoredTrailProgress.read(state, state.activeProfile, 'span_grid_trail');
    final voice = _VoiceSpy();
    List<VoiceClip> outcomes() => voice.cues
        .where(
          (cue) => cue == ArcadeCue.playerWins || cue == ArcadeCue.roundLost,
        )
        .toList();
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final previous = LevelTransition.resolve;
    final closeDelay = LevelTransition.closeDelay;
    final effects = LevelResult.effects;
    addTearDown(() {
      GamePreset.clear();
      LevelTransition.resolve = previous;
      LevelTransition.closeDelay = closeDelay;
      LevelResult.effects = effects;
    });
    LevelResult.effects = true;
    LevelTransition.closeDelay = const Duration(milliseconds: 900);
    LevelTransition.resolve = (route) {
      if (Uri.parse(route).path != '/games/targets') {
        return HybridApp.native[HybridApp.routeOf(route)];
      }
      return (state) => TargetsScreen(
        state: state,
        clock: () => t.binding.clock.now().millisecondsSinceEpoch,
      );
    };
    await t.pumpWidget(
      ArcadeAnnouncerHost(
        state: state,
        player: voice,
        child: MaterialApp(home: SpanTrailScreen(state: state)),
      ),
    );
    await t.pumpAndSettle();

    List<TargetsShape> shapes() =>
        t.widgetList<TargetsShape>(find.byType(TargetsShape)).toList();
    Future<List<String>> start(String mode) async {
      await t.tap(find.byKey(const Key('span-trail-start')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 510));
      expect(GamePreset.str('mode'), mode);
      expect(GamePreset.num('lvl', 0), 1);
      expect(shapes(), hasLength(3));
      return shapes().map((shape) => shape.color).toList();
    }

    Future<void> play({required bool joker, required bool correct}) async {
      String? last;
      for (var i = 0; i < roundsPerLevel; i++) {
        final active = shapes();
        final circle = active.singleWhere((s) => s.round).color;
        final squares = active.where((s) => !s.round).map((s) => s.color);
        final colors = [circle, ...squares];
        final isTarget = joker
            ? squares.contains(last)
            : colors.toSet().length != colors.length;
        last = circle;
        if (isTarget == correct) {
          await t.tap(find.byKey(const Key('targets-press')));
          await t.pump();
        } else {
          await t.pump(Duration(milliseconds: TargetsLevel.of(1).delayMs));
        }
        await t.pump(const Duration(milliseconds: targetsFeedbackMs));
        if (find.byType(LevelResult).evaluate().isNotEmpty) break;
        await t.pump(const Duration(milliseconds: targetsGapMs));
      }
      final result = t.widget<LevelResult>(find.byType(LevelResult).first);
      expect(result.report?.goalMet, correct);
    }

    final opening = await start('field');
    await play(joker: false, correct: false);
    expect(outcomes(), isEmpty);
    await t.pump(const Duration(milliseconds: 940));
    await t.pumpAndSettle();
    expect(state.get(level), '$position');
    expect(stars(), isEmpty);
    expect(find.byKey(map), findsNothing);
    expect(outcomes(), [ArcadeCue.roundLost]);

    expect(await start('field'), opening);
    await play(joker: false, correct: true);
    expect(outcomes(), [ArcadeCue.roundLost]);
    for (var i = 0; i < 30 && find.byKey(map).evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 40));
    }
    expect(find.byKey(map), findsOneWidget);
    expect(outcomes(), [ArcadeCue.roundLost, ArcadeCue.playerWins]);
    for (var i = 0; i < 150 && find.byKey(map).evaluate().isNotEmpty; i++) {
      await t.pump(const Duration(milliseconds: 40));
    }
    expect(
      find.byKey(map),
      findsNothing,
      reason: 'arrival proceeds from the shared map into the next round',
    );
    await t.pumpAndSettle();
    expect(state.get(level), '${position + 1}');
    expect(stars().values, [3]);

    expect(GamePreset.str('mode'), 'joker');
    expect(GamePreset.num('lvl', 0), 1);
    await play(joker: true, correct: true);
    await t.pump(const Duration(milliseconds: 940));
    await t.pumpAndSettle();
    expect(state.get(level), '${position + 2}');
    expect(stars().values, [3, 3]);
    expect(
      find.byKey(map),
      findsOneWidget,
      reason: 'Joker now unlocks the first real OSPAN board',
    );
    for (var i = 0; i < 150 && find.byKey(map).evaluate().isNotEmpty; i++) {
      await t.pump(const Duration(milliseconds: 40));
    }
    await t.pumpAndSettle();
    expect(find.byKey(map), findsNothing);
    expect(GamePreset.str('spanTrailTask'), 'ospan/main/1');
    expect(find.byKey(const Key('равенство')), findsOneWidget);
    expect(outcomes(), [
      ArcadeCue.roundLost,
      ArcadeCue.playerWins,
      ArcadeCue.playerWins,
    ]);
    expect(state.get(mine), '9');
    expect(state.get(mineStars), '{"7":3}');
    Navigator.of(t.element(find.byKey(const Key('равенство')))).pop();
    await t.pumpAndSettle();
  });

  testWidgets(
    'Joker resumes the exact stimulus, previous circle and remaining time',
    (t) async {
      const level = 'psygames_span_grid_trail_level___shared__';
      const resumeId = 'span_grid_targets_joker_1';
      final position = spanTrailMap.indexOf('targets/joker/1') + 1;
      SharedPreferences.setMockInitialValues({
        'psygames_voice_style': 'arcade',
        'psygames_active_profile': 'nzt48',
        level: '$position',
      });
      final state = await _openPublishedCampaign();
      final saved = ResumeStore(state, resumeId, 1);
      final previous = LevelTransition.resolve;
      addTearDown(() {
        GamePreset.clear();
        LevelTransition.resolve = previous;
      });
      LevelTransition.resolve = (_) =>
          (state) => TargetsScreen(
            state: state,
            clock: () => t.binding.clock.now().millisecondsSinceEpoch,
          );
      final start = find.byKey(const Key('span-trail-start'));
      const prevKey = Key('targets-prev-circle');
      List<String> shapes() => t
          .widgetList<TargetsShape>(find.byType(TargetsShape))
          .map((shape) => shape.color)
          .toList();
      Color? previousCircle() =>
          (t.widget<Container>(find.byKey(prevKey)).decoration as BoxDecoration)
              .color;

      await t.pumpWidget(MaterialApp(home: SpanTrailScreen(state: state)));
      await t.pumpAndSettle();
      await t.tap(start);
      await t.pump();
      for (var i = 0; i < 20 && shapes().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(shapes(), hasLength(3));
      await t.pump(Duration(milliseconds: TargetsLevel.of(1).delayMs));
      for (var i = 0; i < 15 && find.byKey(prevKey).evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 30));
      }
      expect(find.byKey(prevKey), findsOneWidget);
      await t.pump(const Duration(milliseconds: 400));
      final active = shapes();
      final previousColor = previousCircle();
      Navigator.of(t.element(find.byType(TargetsScreen))).pop();
      await t.pumpAndSettle();

      final snapshot = saved.peek()!;
      expect(snapshot['responses'], [
        null,
      ], reason: 'the first hold is already accepted');
      final elapsed = snapshot['stimulusMs'] as int;
      expect(elapsed, inInclusiveRange(400, 900));
      expect(
        state.get(level),
        '$position',
        reason: 'leaving does not complete the task',
      );
      await t.pump(const Duration(seconds: 9));
      await t.tap(start);
      await t.pump();
      for (var i = 0; i < 20 && find.byKey(prevKey).evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 20));
      }
      expect(shapes(), active);
      expect(previousCircle(), previousColor);
      expect(saved.peek()?['responses'], [null]);
      // At the original deadline, the resumed stimulus ends; time off route
      // neither consumes the response window nor grants a fresh full one.
      await t.pump(
        Duration(milliseconds: TargetsLevel.of(1).delayMs - elapsed + 40),
      );
      expect((saved.peek()?['responses'] as List), hasLength(2));
      expect(state.get(level), '$position');
    },
  );

  testWidgets(
    'Targets retains the exact gap and accepted feedback after leaving',
    (t) async {
      const level = 'psygames_span_grid_trail_level___shared__';
      final position = spanTrailMap.indexOf('targets/field/1') + 1;
      SharedPreferences.setMockInitialValues({'psygames_voice_style': 'arcade', level: '$position'});
      final state = await _openPublishedCampaign();
      final checkpoint = ResumeStore(state, 'span_grid_targets_field_1', 1);
      final resolver = LevelTransition.resolve;
      final oldClock = gameWallMs;
      addTearDown(() {
        LevelTransition.resolve = resolver;
        gameWallMs = oldClock;
        GamePreset.clear();
      });
      var ms = gameWallMs();
      gameWallMs = () => ms;
      LevelTransition.resolve = (_) =>
          (state) => TargetsScreen(state: state, clock: () => ms);
      final start = find.byKey(const Key('span-trail-start'));
      final stimuli = find.byType(TargetsShape);
      final guest = find.byType(TargetsScreen);
      Future<void> open() async {
        await t.tap(start);
        await t.pumpAndSettle();
        expect(guest, findsOneWidget);
      }

      Future<void> leave() async {
        Navigator.of(t.element(guest)).pop();
        await t.pumpAndSettle();
        expect(state.get(level), '$position');
        ms += 60000;
      }

      Future<void> step(int amount) async {
        ms += amount;
        await t.pump(Duration(milliseconds: amount));
        await t.pump();
      }

      await t.pumpWidget(MaterialApp(home: SpanTrailScreen(state: state)));
      await t.pumpAndSettle();
      await open();
      await step(100);
      await leave();
      expect(checkpoint.peek()?['remainingMs'], targetsFirstGapMs - 100);
      await open();
      await step(targetsFirstGapMs - 101);
      expect(stimuli, findsNothing);
      await step(1);
      expect(stimuli, findsWidgets);

      await t.tap(find.byKey(const Key('targets-press')));
      await t.pump();
      await step(100);
      final outcome = find.byKey(const Key('targets-hit')).evaluate().isNotEmpty
          ? const Key('targets-hit')
          : const Key('targets-wrong');
      expect(find.byKey(outcome), findsOneWidget);
      await leave();
      expect(checkpoint.peek()?['feedback'], isTrue);
      expect(checkpoint.peek()?['remainingMs'], targetsFeedbackMs - 100);
      expect(checkpoint.peek()?['responses'], hasLength(1));
      await open();
      await step(targetsFeedbackMs - 101);
      expect(find.byKey(outcome), findsOneWidget);
      await step(1);
      expect(find.byKey(outcome), findsNothing);
      expect(checkpoint.peek()?['feedback'], isFalse);
      expect(checkpoint.peek()?['remainingMs'], targetsGapMs);
      await step(targetsGapMs);
      expect(stimuli, findsWidgets);
      await leave();
      expect(checkpoint.peek()?['responses'], hasLength(1));
    },
  );
}
