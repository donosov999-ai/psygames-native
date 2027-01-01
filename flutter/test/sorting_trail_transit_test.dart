import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/animal_queue/screen.dart';
import 'package:psygames_flutter/games/authored_trails/registry.dart';
import 'package:psygames_flutter/games/cake_sort/board.dart';
import 'package:psygames_flutter/games/cake_place/board.dart';
import 'package:psygames_flutter/games/cake_place/model.dart';
import 'package:psygames_flutter/games/card_solitaire/klondike.dart' show Klondike;
import 'package:psygames_flutter/games/card_solitaire/screen.dart';
import 'package:psygames_flutter/games/goods_sort/board.dart';
import 'package:psygames_flutter/games/goods_sort/screen.dart';
import 'package:psygames_flutter/games/hanoi/board.dart';
import 'package:psygames_flutter/games/hanoi/puzzle.dart';
import 'package:psygames_flutter/games/kids_sort/input_preference.dart';
import 'package:psygames_flutter/games/kids_sort/model.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/puzzles/soft_entry.dart';
import 'package:psygames_flutter/games/sort_tubes/board.dart';
import 'package:psygames_flutter/games/sort_tubes/level_bank.dart';
import 'package:psygames_flutter/games/sort_tubes/model.dart';
import 'package:psygames_flutter/games/sort_tubes/screen.dart';
import 'package:psygames_flutter/games/sort_tubes/water_pour.dart';
import 'package:psygames_flutter/games/sorting_hub/trail_siblings.dart';
import 'package:psygames_flutter/games/sorting_hub/trail_credit.dart';
import 'package:psygames_flutter/games/sorting_hub/trail_task.dart';
import 'package:psygames_flutter/games/tower_london/board.dart';
import 'package:psygames_flutter/games/tower_london/model.dart';
import 'package:psygames_flutter/games/tower_london/puzzle.dart';
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/board_solver.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail_checkpoint.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'design/tatham_independent_win_audit_test.dart' show sortingPuzzleTaps;
import 'support/game_clock_fake.dart';
import 'support/klondike_taps.dart';

const _hostId = 'sorting_transit_test';
const _open = Key('sorting-test-open');
const _captureDir = String.fromEnvironment('SORTING_TRAIL_CAPTURE');

class _TestEntry extends StatefulWidget {
  const _TestEntry(this.state, this.host, this.steps, {this.autoUntil = 0});
  final SharedState state;
  final LevelLadder host;
  final List<SortingTrailTask> steps;
  final int autoUntil;

  @override
  State<_TestEntry> createState() => _TestEntryState();
}

class _TestEntryState extends State<_TestEntry> {
  TransitOutcome? _last;

  Future<void> _run() async {
    while (mounted) {
      final task = widget.steps[widget.host.level - 1];
      final result = await LevelTransition.play(
        context,
        state: widget.state,
        host: widget.host,
        step: task.transit,
        buildGuest: task.buildGuest,
      );
      if (!mounted) return;
      setState(() => _last = result);
      if (result != TransitOutcome.passed ||
          widget.host.level > widget.autoUntil) {
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.steps[widget.host.level - 1].taskId),
          Text('${_last?.name ?? '-'}:${widget.host.level}'),
          TextButton(
            key: _open,
            onPressed: _run,
            child: const Text('Test trail entry'),
          ),
        ],
      ),
    ),
  );
}

Future<void> _ready(
  WidgetTester t,
  Finder field, {
  bool open = false,
  String? taskId,
}) async {
  bool ready() =>
      field.evaluate().isNotEmpty &&
      (taskId == null || GamePreset.str('trailTask') == taskId);
  await t.runAsync(() async {
    if (open) await t.tap(find.byKey(_open));
    for (var i = 0; i < 80; i++) {
      await t.pump(const Duration(milliseconds: 75));
      if (ready()) break;
      await Future<void>.delayed(const Duration(milliseconds: 15));
    }
  });
  expect(
    ready(),
    isTrue,
    reason:
        'Expected ${taskId ?? 'ordinary play'}, active task is '
        '${GamePreset.str('trailTask')}, visible boards: ${field.evaluate().length}',
  );
  await t.pumpAndSettle();
  final gotIt = find.text(L.t('btn_got_it'));
  if (gotIt.evaluate().isNotEmpty) {
    await t.tap(gotIt);
    await t.pumpAndSettle();
  }
  expect(field, findsOneWidget);
}

Future<void> _tap(WidgetTester t, String from, String to) async {
  await t.tap(find.byKey(ValueKey(from)));
  await t.pump();
  await t.tap(find.byKey(ValueKey(to)));
  await t.pump();
  if (from.startsWith('tube-') &&
      find.byType(TubesField).evaluate().length == 1 &&
      t.widget<TubesField>(find.byType(TubesField)).transfer != null) {
    await t.pump(TubeTransfer.duration + const Duration(milliseconds: 20));
  }
}

List<TubeMove> _solution(TubeField field) {
  final queue = Queue<({TubeField field, List<TubeMove> path})>()
    ..add((field: field, path: []));
  final seen = {field.fieldKey()};
  while (queue.isNotEmpty) {
    final node = queue.removeFirst();
    if (node.field.isSolved) return node.path;
    for (final move in legalMoves(node.field)) {
      final next = sealDone(pour(node.field, move.from, move.to)!).field;
      if (seen.add(next.fieldKey())) {
        queue.add((field: next, path: [...node.path, move]));
      }
    }
  }
  throw StateError('Unsolvable tube board');
}

Future<void> _waitForResult(WidgetTester t, Finder result) async {
  for (var i = 0; i < 60 && result.evaluate().isEmpty; i++) {
    await t.pump(const Duration(milliseconds: 100));
    await t.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
  }
  await t.pumpAndSettle();
  expect(
    result,
    findsOneWidget,
    reason: 'Guest task: ${GamePreset.str('trailTask')}',
  );
}

Future<void> _capture(WidgetTester t, GlobalKey key, String file) async {
  if (_captureDir.isEmpty) return;
  await t.runAsync(() async {
    await Future.wait([
      for (final element in find.byType(Image).evaluate())
        precacheImage((element.widget as Image).image, element),
    ]).timeout(const Duration(seconds: 5));
    await t.pump();
    final image =
        await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary)
            .toImage(pixelRatio: 2);
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    File('$_captureDir/$file.png').writeAsBytesSync(png.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  late SharedState state;
  late SharedLevelStore store;
  late List<SortingTrailTask> steps;
  late List<Map<String, dynamic>> reports;

  setUpAll(() async {
    await L.load('ru');
    steps = await SortingTrailTask.load();
    if (_captureDir.isNotEmpty) {
      final font = File('/System/Library/Fonts/Supplemental/Arial.ttf')
          .readAsBytesSync();
      await (FontLoader(
        'SortingCapture',
      )..addFont(Future.value(font.buffer.asByteData()))).load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    }
  });
  setUp(() async {
    // Do not carry loadString futures across the fake clock of a widget test.
    rootBundle.evict('assets/levels/goods_sets.json');
    SharedPreferences.setMockInitialValues({});
    state = await SharedState.open();
    store = SharedLevelStore(state);
    GamePreset.clear();
    LevelResult.effects = false;
    reports = [];
    SessionReport.sink = (raw) async =>
        reports.add(jsonDecode(raw) as Map<String, dynamic>);
  });
  tearDown(() {
    GamePreset.clear();
    LevelResult.effects = true;
    SessionReport.sink = null;
  });

  Future<LevelLadder> host() async {
    final ladder = LevelLadder(
      gameId: _hostId,
      store: store,
      lastLevel: steps.length,
    );
    await ladder.load();
    return ladder;
  }

  Future<void> mount(
    WidgetTester t,
    LevelLadder ladder, {
    GlobalKey? key,
    double width = 390,
    int autoUntil = 0,
  }) async {
    t.view.physicalSize = Size(width, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            fontFamily: _captureDir.isEmpty ? null : 'SortingCapture',
          ),
          home: _TestEntry(state, ladder, steps, autoUntil: autoUntil),
        ),
      ),
    );
  }

  test('sorting exposes 271 exact candidates and keeps layout-dependent Goods isolated', () async {
    final service = await sortingCreditService(state);
    final exact = steps
        .where((step) => service.guest(sortingCreditHub, step.taskId) != null)
        .toList();
    expect(exact, hasLength(271));
    expect(exact.any((step) => step.route == '/games/goods-sort'), isFalse);
    expect(
      service.guest(sortingCreditHub, 'water-sort/1')!.task.source,
      isNot(service.guest(sortingCreditHub, 'ball-sort/1')!.task.source),
    );
  });

  test(
    'a projected source best cannot suppress the actual trail win',
    () async {
      final profile = state.activeProfile;
      const hub = 'projection_before_win';
      var linked = <String, int>{};
      final progress = AuthoredTrailProgress(
        state,
        profile,
        hub,
        ['linked-task', 'next-task'],
        1,
        sourceStars: () => linked,
      );
      final ladder = LevelLadder(
        gameId: hub,
        store: progress,
        maxLevel: 3,
        lastLevel: 2,
      );
      await ladder.load();
      // The guest confirmed an exact credit as it left, before the host saves.
      linked = {'linked-task': 3};
      expect(
        await ladder.win(stars: 2, report: false, emitOutcome: false),
        isTrue,
      );
      expect(AuthoredTrailProgress.read(state, profile, hub), {
        'linked-task': 2,
      });
      expect(await ladder.stars(), {1: 3});
      expect(ladder.lastUnlock?.to, 2);
      expect(state.get(SharedState.levelKey(hub, profile)), '2');
      await progress.savePlayedStars(1, 1);
      expect(AuthoredTrailProgress.read(state, profile, hub), {
        'linked-task': 2,
      });
    },
  );

  testWidgets(
    'ordinary Water skips only its trail step; a real Balls guest win credits its game',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final profile = state.activeProfile;
      final tubes = find.byType(TubesField);
      Future<void> solve() async {
        final board = t.widget<TubesField>(tubes);
        for (final move in _solution(board.field)) {
          await _tap(t, 'tube-${move.from}', 'tube-${move.to}');
        }
      }

      final service = (await t.runAsync(() => sortingCreditService(state)))!;
      await t.pumpWidget(
        MaterialApp(
          home: SortTubesScreen(
            state: state,
            gameId: 'water_sort',
            title: L.t('waterSort'),
            skin: TubeSkin.water,
          ),
        ),
      );
      await _ready(t, tubes);
      await solve();
      for (
        var i = 0;
        i < 30 && service.stars(sortingCreditHub, profile)['water-sort/1'] != 3;
        i++
      ) {
        await t.pump(const Duration(milliseconds: 100));
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 8)),
        );
      }
      expect(service.stars(sortingCreditHub, profile), {'water-sort/1': 3});
      expect(await store.readStars('ball_sort'), isEmpty);

      await state.set(
        AuthoredTrailProgress.key(profile, sortingCreditHub),
        jsonEncode({'goods-sort/1': 3}),
      );
      await t.pumpWidget(MaterialApp(home: HubTrailKind.sorting.screen(state)));
      final start = find.byKey(const Key('authored-trail-start'));
      await _waitForResult(t, start);
      await t.tap(start);
      await _ready(t, tubes, taskId: 'ball-sort/1');
      expect(t.widget<TubesField>(tubes).skin, TubeSkin.balls);
      await solve();
      for (
        var i = 0;
        i < 40 && (await store.readStars('ball_sort'))[1] != 3;
        i++
      ) {
        await t.pump(const Duration(milliseconds: 100));
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 8)),
        );
      }
      expect(await store.readStars('ball_sort'), {1: 3});
      expect(service.stars(sortingCreditHub, profile), {
        'water-sort/1': 3,
        'ball-sort/1': 3,
      });
      expect(await store.readInt('ball_sort.level'), isNull);
      // The next route now boots Cake; the credit check need not wait for a
      // separate game's async asset loading under this test's fake clock.
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'an exact ordinary credit does not replace a partial trail board',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final profile = state.activeProfile;
      const water = 'water-sort/1';
      final checkpoint = TrailCheckpoint.forTask(
        state,
        profile: profile,
        host: sortingCreditHub,
        id: water,
      );
      final bank = (await t.runAsync(loadTubeLevelBank))!.bank;
      final level = bank.byLevel(1);
      final before = level.freshField();
      final move = _solution(before).first;
      final after = sealDone(pour(before, move.from, move.to)!).field;
      await t.runAsync(() async {
        final service = await sortingCreditService(state);
        await checkpoint.save({
          'field': {
            'board': after.toJson(),
            'hidden': <int>[],
            'moves': 1,
            'errors': 0,
          },
          'history': [
            {
              'board': before.toJson(),
              'hidden': level.hidden.toList(),
              'moves': 0,
              'errors': 0,
            },
          ],
        });
        await service.recordSourceVictory(
          profile: profile,
          source: service.guest(sortingCreditHub, water)!.task.source!,
          stars: 3,
        );
        await state.set(
          AuthoredTrailProgress.key(profile, sortingCreditHub),
          jsonEncode({'goods-sort/1': 3}),
        );
      });
      await t.pumpWidget(MaterialApp(home: HubTrailKind.sorting.screen(state)));
      final start = find.byKey(const Key('authored-trail-start'));
      await _waitForResult(t, start);
      await t.tap(start);
      final tubes = find.byType(TubesField);
      await _ready(t, tubes, taskId: water);
      expect(t.widget<TubesField>(tubes).field.fieldKey(), after.fieldKey());
      expect(checkpoint.read(), isNotNull);
      Navigator.of(t.element(tubes)).pop();
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'three real wins advance exactly once, then reopen at step four',
    (t) async {
      final key = GlobalKey();
      final ladder = await host();
      await mount(t, ladder, key: key, autoUntil: 3);
      final goods = find.byType(GoodsField);
      final tubes = find.byType(TubesField);
      await _ready(t, goods, open: true);
      expect(GamePreset.str('trailTask'), 'goods-sort/1');
      await _capture(t, key, '01-goods');
      for (final (from, index, to) in [
        (7, 1, 0),
        (5, 0, 2),
        (5, 0, 3),
        (7, 0, 9),
      ]) {
        await _tap(t, 'item-$from-$index', 'niche-$to');
      }
      for (final (expected, skin) in [
        ('water-sort/1', TubeSkin.water),
        ('ball-sort/1', TubeSkin.balls),
      ]) {
        await _ready(t, tubes, taskId: expected);
        expect(GamePreset.str('trailTask'), expected);
        final board = t.widget<TubesField>(tubes);
        expect(board.skin, skin);
        await _capture(
          t,
          key,
          skin == TubeSkin.water ? '02-water' : '03-balls',
        );
        for (final move in _solution(board.field)) {
          await _tap(t, 'tube-${move.from}', 'tube-${move.to}');
        }
        expect(t.widget<TubesField>(tubes).field.isSolved, isTrue);
      }
      await _waitForResult(t, find.text('passed:4'));
      expect(await store.readInt('$_hostId.level'), 4);
      expect((await ladder.stars()).keys.toSet(), {1, 2, 3});
      expect(reports, hasLength(3));
      for (final kind in ['goods_sort', 'water_sort', 'ball_sort']) {
        expect(await store.readInt('$kind.level'), isNull);
        expect(await store.readInt('$kind.best'), isNull);
      }
      await t.pumpWidget(const SizedBox());
      await mount(t, await host());
      expect(find.text('goods-sort/2'), findsOneWidget);
    },
  );

  for (final returning in [false, true]) {
    testWidgets(
      'pinned Sorting plays three boards and resumes (returning=$returning)',
      (t) async {
        const kind = HubTrailKind.sorting;
        final profile = state.activeProfile;
        LevelResult.effects = true;
        await TrailProfileScheduleStore(state, hub: kind.host).save(
          profile,
          TrailProfileScheduleState(selectedGames: [
            '/games/goods-sort', '/games/water-sort', '/games/ball-sort',
          ]),
        );
        if (returning) {
          await store.writeInt('goods_sort.level', 22);
          await store.writeStars('goods_sort', {21: 2});
          await state.set('psygames_goods_sort_set_$profile', 'food');
        }
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(390, 844);
        addTearDown(t.view.reset);
        final key = GlobalKey<NavigatorState>();
        await t.pumpWidget(
          MaterialApp(navigatorKey: key, home: const Scaffold()),
        );
        final nav = key.currentState!;
        final start = find.byKey(const Key('authored-trail-start'));
        final setup = find.byType(LevelSetupTrail);

        Future<void> openPinnedCard() async {
          final choice = nav.push<HubCardTap>(
            MaterialPageRoute(
              builder: (_) => HybridApp.native['/games/sorting-hub']!(state),
            ),
          );
          final cardKey = ValueKey('hub-card-${kind.route}');
          final card = find.byKey(cardKey);
          await _waitForResult(t, card);
          expect(
            find
                .byWidgetPredicate(
                  (w) => w.key.toString().contains('hub-card-'),
                )
                .evaluate()
                .first
                .widget
                .key,
            cardKey,
          );
          await t.tap(card);
          await t.pumpAndSettle();
          final route = (await choice)!.route;
          expect(route, kind.route);
          nav.push<void>(
            MaterialPageRoute(builder: (_) => HybridApp.native[route]!(state)),
          );
          await _waitForResult(t, start);
        }

        final map = find.byKey(const Key('level-advance-trail'));
        final cat = find.byKey(const Key('level-map-synapse'));
        Future<void> checkVictory(String taskId) async {
          // The undoable boards first show the shell's pending board result.
          // A recorded win is separate: assert that before using the map.
          final outcome = find.byType(LevelResult);
          for (var i = 0; i < 70 && outcome.evaluate().isEmpty; i++) {
            await t.pump(const Duration(milliseconds: 30));
          }
          expect(outcome, findsOneWidget);
          expect(
            AuthoredTrailProgress.read(
              state,
              profile,
              kind.host,
            ).containsKey(taskId),
            isFalse,
          );
          final victory = find.byWidgetPredicate(
            (w) => w is LevelResult && (w.report?.goalMet == true || w.passed),
          );
          for (var i = 0; i < 80 && victory.evaluate().isEmpty; i++) {
            await t.pump(const Duration(milliseconds: 30));
          }
          expect(victory, findsOneWidget);
          await t.pump(LevelTransition.closeDelay);
          for (var i = 0; i < 120 && map.evaluate().isEmpty; i++) {
            await t.pump(const Duration(milliseconds: 35));
          }
          expect(map, findsOneWidget);
          expect(
            AuthoredTrailProgress.read(state, profile, kind.host)[taskId],
            inInclusiveRange(1, 3),
          );
          expect(
            TrailCheckpoint.forTask(
              state,
              profile: profile,
              host: kind.host,
              id: taskId,
            ).read(),
            isNull,
          );
          final before = t.getCenter(cat);
          await t.pump(VictoryTrailTiming.departure);
          await t.pump(const Duration(milliseconds: 300));
          expect(t.getCenter(cat), isNot(before));
          for (var i = 0; i < 50 && map.evaluate().isNotEmpty; i++) {
            await t.pump(const Duration(milliseconds: 85));
          }
          expect(map, findsNothing);
        }

        final goods = find.byType(GoodsField);
        final tubes = find.byType(TubesField);
        await openPinnedCard();
        expect(t.widget<LevelSetupTrail>(setup).current, 1);
        await t.tap(start);
        await t.pump();
        await _ready(t, goods, taskId: 'goods-sort/1');
        for (final (from, index, to) in [
          (7, 1, 0),
          (5, 0, 2),
          (5, 0, 3),
          (7, 0, 9),
        ]) {
          await _tap(t, 'item-$from-$index', 'niche-$to');
        }
        await checkVictory('goods-sort/1');
        for (final (id, skin) in [
          ('water-sort/1', TubeSkin.water),
          ('ball-sort/1', TubeSkin.balls),
        ]) {
          await _ready(t, tubes, taskId: id);
          final board = t.widget<TubesField>(tubes);
          expect(board.skin, skin);
          for (final move in _solution(board.field)) {
            await _tap(t, 'tube-${move.from}', 'tube-${move.to}');
          }
          expect(t.widget<TubesField>(tubes).field.isSolved, isTrue);
          await checkVictory(id);
        }
        await _ready(t, goods, taskId: 'goods-sort/2');
        nav.pop();
        await t.pumpAndSettle();
        nav.pop();
        await t.pumpAndSettle();
        state = await SharedState.open();
        store = SharedLevelStore(state);
        await openPinnedCard();
        expect(t.widget<LevelSetupTrail>(setup).current, 4);
        expect(AuthoredTrailProgress.read(state, profile, kind.host).keys, [
          'goods-sort/1',
          'water-sort/1',
          'ball-sort/1',
        ]);
        expect(await store.readInt('goods_sort.level'), returning ? 22 : null);
        expect(
          await store.readStars('goods_sort'),
          returning ? {21: 2} : <int, int>{},
        );
        expect(
          state.get('psygames_goods_sort_set_$profile'),
          returning ? 'food' : null,
        );

        if (returning) {
          nav.pop();
          await t.pumpAndSettle();
          t.view.physicalSize = const Size(800, 844);
          final index = steps.indexWhere(
            (task) => task.taskId == 'goods-sort/16',
          );
          // Jump to a later board only in this fixture. In production the
          // unfinished fourth board must take precedence over this projection.
          await TrailCheckpoint.forTask(
            state,
            profile: profile,
            host: kind.host,
            id: 'goods-sort/2',
          ).clear();
          final before = {for (final task in steps.take(index)) task.taskId: 3};
          await state.set(
            AuthoredTrailProgress.key(profile, kind.host),
            jsonEncode(before),
          );
          await openPinnedCard();
          final filtered = steps.take(index).where((task) =>
              const {'/games/goods-sort', '/games/water-sort', '/games/ball-sort'}
                  .contains(task.route));
          expect(t.widget<LevelSetupTrail>(setup).current, filtered.length + 1);
          await t.tap(start);
          await t.pump();
          await _ready(t, goods, taskId: 'goods-sort/16');
          final startingRack = [...t.widget<GoodsField>(goods).board.cells[0]];
          expect(startingRack, [39, 14, 21]);
          for (var i = 0; i < 13; i++) {
            await _tap(t, 'item-0-2', 'niche-1');
            await _tap(t, 'item-1-0', 'niche-0');
          }
          expect(find.text(L.t('outOfMovesRetry')), findsOneWidget);
          expect(map, findsNothing);
          expect(AuthoredTrailProgress.read(state, profile, kind.host), before);
          await t.tap(find.byKey(const Key('level-result-next')));
          await t.pump();
          await _ready(t, goods, taskId: 'goods-sort/16');
          expect(t.widget<GoodsField>(goods).board.cells[0], startingRack);
        }
      },
    );
  }

  testWidgets(
    'a real loss, reopening and leaving keep the same task and personal records',
    (t) async {
      final position = steps.indexWhere((x) => x.taskId == 'goods-sort/16') + 1;
      await store.writeInt('$_hostId.level', position);
      await store.writeInt('$_hostId.best', position);
      await store.writeInt('goods_sort.level', 22);
      await store.writeInt('goods_sort.best', 23);
      await store.writeStars('goods_sort', {21: 2});
      await state.set('psygames_goods_sort_set_${state.activeProfile}', 'food');
      final goods = find.byType(GoodsField);
      Future<void> ordinary() async {
        await t.pumpWidget(MaterialApp(home: GoodsSortScreen(state: state)));
        await _ready(t, goods);
        expect(t.widget<GoodsField>(goods).level.level, 22);
        expect(find.byKey(const Key('goods-set-pick')), findsOneWidget);
        await t.pumpWidget(const SizedBox());
      }

      await ordinary();
      await mount(t, await host(), width: 800);
      await _ready(t, goods, open: true);
      expect(t.widget<GoodsField>(goods).level.moveLimit, 26);
      expect(t.widget<GoodsField>(goods).board.cells[0], [39, 14, 21]);
      for (var i = 0; i < 13; i++) {
        await _tap(t, 'item-0-2', 'niche-1');
        await _tap(t, 'item-1-0', 'niche-0');
      }
      expect(find.text(L.t('outOfMovesRetry')), findsOneWidget);
      await _waitForResult(t, find.text('failed:$position'));
      await _ready(t, goods, open: true);
      expect(t.widget<GoodsField>(goods).board.cells[0], [39, 14, 21]);
      await _tap(t, 'item-0-2', 'niche-1');
      expect(t.widget<GoodsField>(goods).board.cells[1], [21]);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await _waitForResult(t, find.text('left:$position'));
      expect(await store.readInt('$_hostId.level'), position);
      expect(await store.readInt('goods_sort.level'), 22);
      expect(await store.readInt('goods_sort.best'), 23);
      expect(await store.readStars('goods_sort'), {21: 2});
      expect(
        state.get('psygames_goods_sort_set_${state.activeProfile}'),
        'food',
      );
      expect(reports, hasLength(1));
      await ordinary();
    },
  );

  testWidgets(
    'Cake keeps its win; London Tower retries then advances the sorting trail',
    (t) async {
      const kind = HubTrailKind.sorting;
      final previousResolver = LevelTransition.resolve;
      LevelTransition.resolve = (route) => HybridApp.native[HybridApp.routeOf(route)];
      addTearDown(() => LevelTransition.resolve = previousResolver);
      final profile = state.activeProfile;
      final index = steps.indexWhere((task) => task.taskId == 'cake-sort/1');
      expect(steps[index + 1].taskId, 'tower-london/1');
      final prefix = {for (final task in steps.take(index)) task.taskId: 3};
      await state.set(
        AuthoredTrailProgress.key(profile, kind.host),
        jsonEncode(prefix),
      );
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(home: kind.screen(state)));
      final start = find.byKey(const Key('authored-trail-start'));
      await _waitForResult(t, start);
      await t.tap(start);
      await t.pump();
      final table = find.byType(CakeTable);
      await _ready(t, table, taskId: 'cake-sort/1');
      final data = jsonDecode(
        File('assets/levels/cake_solutions.json').readAsStringSync(),
      ) as Map;
      final moves = ((data['moves'] as Map)['1'] as List).cast<int>();
      for (var i = 0; i < moves.length; i += 3) {
        final board = t.widget<CakeTable>(table).board;
        final slice = board.plates[moves[i]].indexOf(moves[i + 1]);
        expect(slice, isNonNegative);
        await _tap(t, 'plate-${moves[i]}', 'slice-$slice');
        await t.tap(find.byKey(ValueKey('plate-${moves[i + 2]}')));
        await t.pump();
      }
      expect(t.widget<CakeTable>(table).board.isCleared, isTrue);
      await t.pump(const Duration(milliseconds: 1450));
      await t.pump();
      final outcome = find.byWidgetPredicate(
        (w) => w is LevelResult && w.report?.goalMet == true,
      );
      expect(outcome, findsOneWidget);
      expect(t.widget<CakeTable>(table).board.isCleared, isTrue);
      await t.pump(LevelTransition.closeDelay);
      for (
        var i = 0;
        i < 70 && GamePreset.str('trailTask') != 'tower-london/1';
        i++
      ) {
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(GamePreset.str('trailTask'), 'tower-london/1');
      expect(
        AuthoredTrailProgress.read(state, profile, kind.host)['cake-sort/1'],
        3,
      );
      expect(
        TrailCheckpoint.forTask(
          state,
          profile: profile,
          host: kind.host,
          id: 'cake-sort/1',
        ).read(),
        isNull,
      );

      final tower = find.byType(TolBoard);
      await _ready(t, tower, taskId: 'tower-london/1');
      final startBoard = t.widget<TolBoard>(tower);
      final rounds = TolLevelSet.fromJsonString(
        File('assets/levels/tower_london.json').readAsStringSync(),
      ).rounds;
      Future<void> playTower() async {
        for (var round = 0; round < rounds; round++) {
          final board = t.widget<TolBoard>(tower);
          final solution = BoardSolver.solve(
            TolPuzzleAdapter(board.goal.key),
            board.state,
          );
          expect(solution, isNotEmpty);
          for (final move in solution) {
            await _tap(t, 'peg-${move.from}', 'peg-${move.to}');
          }
          // Собранная задача держится на экране, потом открывается следующая.
          if (round < rounds - 1) {
            await t.pump(const Duration(milliseconds: 700));
            await t.pump();
          }
        }
      }

      // Add enough reversible detours to exceed the ordinary game's move
      // budget before finishing all puzzles through its real tap handlers.
      final detour = startBoard.state.legalMoves().firstWhere(
        (move) =>
            startBoard.state.move(move.from, move.to)!.key !=
            startBoard.goal.key,
      );
      for (var i = 0; i <= rounds ~/ 2; i++) {
        await _tap(t, 'peg-${detour.from}', 'peg-${detour.to}');
        await _tap(t, 'peg-${detour.to}', 'peg-${detour.from}');
      }
      await playTower();
      expect(
        find.byWidgetPredicate(
          (w) => w is LevelResult && w.report?.goalMet == false,
        ),
        findsOneWidget,
      );
      expect(
        AuthoredTrailProgress.read(state, profile, kind.host)['tower-london/1'],
        isNull,
      );
      await t.tap(find.byKey(const Key('level-result-next')));
      await t.pump();
      await _ready(t, tower, taskId: 'tower-london/1');
      expect(t.widget<TolBoard>(tower).state.key, startBoard.state.key);
      expect(t.widget<TolBoard>(tower).goal.key, startBoard.goal.key);
      await playTower();
      expect(outcome, findsOneWidget);
      await t.pump(LevelTransition.closeDelay);
      final next = find.byType(TubesField);
      await _ready(t, next, taskId: 'sorting-native/v1/nut-sort/1');
      expect(t.widget<TubesField>(next).skin, TubeSkin.nuts);
      expect(
        AuthoredTrailProgress.read(state, profile, kind.host)['tower-london/1'],
        3,
      );
    },
  );

  for (final (route, mode, personal) in [
    ('/games/nut-sort', '', 'nut_sort'),
    ('/games/pizza-sort', '', 'pizza_sort'),
    ('/games/hanoi', '', 'hanoi'),
    ('/games/animal-queue', '', 'animal_queue'),
    ('/games/kids-sort', '', 'kids_sort'),
    ('/games/card-solitaire', '', 'card_solitaire'),
    ('/games/cake-place', '', 'cake_place'),
    ('/games/puzzles?mode=Flood', 'Flood', 'puzzles_flood'),
    ('/games/puzzles?mode=Same%20Game', 'Same Game', 'puzzles_samegame'),
  ]) {
    testWidgets('expanded Sorting resumes and scores $route', (t) async {
      const kind = HubTrailKind.sorting;
      final profile = state.activeProfile;
      final resolve = LevelTransition.resolve;
      LevelTransition.resolve = (address) => HybridApp.native[HybridApp.routeOf(address)];
      addTearDown(() => LevelTransition.resolve = resolve);
      useFakeGameClock(t);
      LevelResult.effects = true;
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      List<Offset> nativeTaps = const [];
      List<Offset> practiceTaps = const [];
      if (mode.isNotEmpty) {
        final lib = File('build/tatham/${TathamEngine.libraryName}').absolute.path;
        if (!File(lib).existsSync()) {
          final build = await t.runAsync(() => Process.run('bash', ['tool/build_tatham.sh']));
          expect(build!.exitCode, 0, reason: '${build.stdout}\n${build.stderr}');
        }
        TathamEngine.debugLibraryPath = lib;
        addTearDown(() => TathamEngine.debugLibraryPath = null);
        // The native bridge is a singleton. Prepare the oracle before the
        // guest owns it, never while the player's guest is open.
        final oracle = TathamEngine.open(lib);
        final params = mode == 'Flood' ? '12x12c3m0' : '5x5c3s2';
        expect(oracle.start(oracle.indexOf(mode), params, 20261011), isTrue);
        nativeTaps = sortingPuzzleTaps(mode, PuzzleFrame.parse(oracle.draw()));
        final practice = tathamSoftEntry(mode)!.phases[1];
        expect(oracle.start(oracle.indexOf(mode), practice.params, practice.seed!), isTrue);
        practiceTaps = sortingPuzzleTaps(
          mode, PuzzleFrame.parse(oracle.draw()),
          floodSize: mode == 'Flood' ? int.parse(practice.params.split('x').first) : 12,
        );
      }
      await TrailProfileScheduleStore(state, hub: kind.host).save(
        profile, TrailProfileScheduleState(selectedGames: [route]),
      );
      await state.set(kidsInputKey(state), 'tap');
      final catalog = (await t.runAsync(kind.load))!;
      // Прежнее начало тропы — на своих местах; дописанное позже есть, но в конце.
      final ids = [for (final step in catalog) step.id];
      expect(ids.take(sortingTrailFirstEdition), steps.take(sortingTrailFirstEdition).map((step) => step.taskId));
      expect(ids, containsAll(steps.map((step) => step.taskId)));
      final task = catalog.firstWhere((step) => step.preview!.route == route);
      final checkpoint = TrailCheckpoint.forTask(
        state, profile: profile, host: kind.host, id: task.id,
      );
      final nav = GlobalKey<NavigatorState>();
      await t.pumpWidget(MaterialApp(navigatorKey: nav, home: kind.screen(state)));
      final start = find.byKey(const Key('authored-trail-start'));
      final field = switch (personal) {
        'nut_sort' => find.byType(TubesField),
        'pizza_sort' => find.byType(CakeTable),
        'hanoi' => find.byType(HanoiBoard),
        'animal_queue' => find.byType(AnimalQueueBoard),
        'kids_sort' => find.byKey(const Key('ks-card')),
        'card_solitaire' => find.byType(KlondikeBoard),
        'cake_place' => find.byType(PlaceTable),
        _ => find.byKey(const Key('board')),
      };
      Future<void> tapPuzzle(Offset at) async {
        final paint = t.widgetList<CustomPaint>(find.descendant(
          of: field, matching: find.byType(CustomPaint),
        )).map((item) => item.painter).whereType<PuzzlePainter>().single;
        final bounds = t.getRect(field);
        final viewport = PuzzleViewport.fit(bounds.size, paint.engineSize, paint.viewport);
        await t.tapAt(bounds.topLeft + viewport.origin + at * viewport.scale);
        await t.pump();
      }
      Future<void> enter({bool practice = false}) async {
        await _waitForResult(t, start);
        await t.tap(start);
        await t.pump();
        if (practice) {
          final show = find.byKey(const Key('soft-entry-show-move'));
          await _waitForResult(t, show);
          await t.tap(show);
          await t.pump();
          await t.tap(find.byKey(const Key('soft-entry-continue')));
          await t.pump();
          await _ready(t, field, taskId: task.id);
          for (final at in practiceTaps) {
            await tapPuzzle(at);
          }
          expect(find.byKey(const Key('soft-entry-next-phase')), findsOneWidget);
          expect(AuthoredTrailProgress.read(state, profile, kind.host)[task.id], isNull);
          await t.tap(find.byKey(const Key('soft-entry-next-phase')));
          await t.pump();
        }
        await _ready(t, field, taskId: task.id);
      }
      Future<void> resume() async {
        nav.currentState!.pop();
        await t.pumpAndSettle();
        await enter();
      }
      await enter(practice: mode.isNotEmpty);

      switch (personal) {
        case 'nut_sort':
          final startBoard = t.widget<TubesField>(field);
          expect(startBoard.skin, TubeSkin.nuts);
          final moves = _solution(startBoard.field);
          for (final (index, move) in moves.indexed) {
            await _tap(t, 'tube-${move.from}', 'tube-${move.to}');
            if (index == 0) {
              await t.pump(const Duration(milliseconds: 500));
              final actual = t.widget<TubesField>(field).field.fieldKey();
              expect(actual, isNot(startBoard.field.fieldKey()));
              await resume();
              expect(t.widget<TubesField>(field).field.fieldKey(), actual);
            }
          }
        case 'pizza_sort':
          expect(t.widget<CakeTable>(field).skin, CakeSkin.pizza);
          final data = jsonDecode(File('assets/levels/cake_solutions.json').readAsStringSync()) as Map;
          final moves = ((data['moves'] as Map)['1'] as List).cast<int>();
          for (var i = 0; i < moves.length; i += 3) {
            final board = t.widget<CakeTable>(field).board;
            final slice = board.plates[moves[i]].indexOf(moves[i + 1]);
            expect(slice, isNonNegative);
            await _tap(t, 'plate-${moves[i]}', 'slice-$slice');
            await t.tap(find.byKey(ValueKey('plate-${moves[i + 2]}')));
            await t.pump();
            if (i == 0 && moves.length > 3) {
              final saved = checkpoint.read();
              expect(saved, isNotNull);
              await resume();
              expect(checkpoint.read(), saved);
            }
          }
        case 'hanoi':
          const puzzle = HanoiPuzzle();
          final moves = BoardSolver.solve(puzzle, t.widget<HanoiBoard>(field).state);
          for (final (i, move) in moves.indexed) {
            await _tap(t, 'peg-${move.from}', 'peg-${move.to}');
            if (i == 0) {
              final expected = puzzle.keyOf(t.widget<HanoiBoard>(field).state);
              expect(checkpoint.read()!['history'], hasLength(1));
              await resume();
              expect(puzzle.keyOf(t.widget<HanoiBoard>(field).state), expected);
              expect(checkpoint.read()!['history'], hasLength(1));
            }
          }
        case 'animal_queue':
          var board = t.widget<AnimalQueueBoard>(field).game;
          while (!board.done) {
            final animal = board.legal().single;
            await t.tap(find.byKey(ValueKey('aq-animal-$animal')));
            await t.pump();
            board = board.play(animal)!;
            if (board.queue.length == 1) {
              await resume();
              expect(t.widget<AnimalQueueBoard>(field).game.queue, board.queue);
            }
          }
        case 'kids_sort':
          final game = KidsSortSession(
            Random(checkpoint.seed), nCards: kidsCardsFor(1), phases: kidsPhasesFor(1),
          );
          for (final (pi, phase) in game.phases.indexed) {
            for (final (ci, card) in phase.cards.indexed) {
              final box = List.generate(kidsTargets.length, (i) => i)
                  .firstWhere((i) => phase.check(card, i));
              await t.tap(find.byKey(ValueKey('ks-box-$box')));
              await t.pump();
              if (pi == 0 && ci == 0) {
                expect(checkpoint.read()!['boxes'], [box]);
                await resume();
                expect(checkpoint.read()!['boxes'], [box]);
              }
            }
          }
        case 'cake_place':
          PlaceGame table() => t.widget<PlaceTable>(field).game;
          final way = table().level.solution;
          for (var i = 0; i < way.length; i += 2) {
            await t.tap(find.byKey(ValueKey('place-hand-${way[i]}')));
            await t.pump();
            await t.tap(find.byKey(ValueKey('place-cell-${way[i + 1]}')));
            await t.pump();
            await t.pump(const Duration(seconds: 3));
            if (i == 2) {
              final expected = table().toJson();
              expect(checkpoint.read()!['moves'], hasLength(2));
              await resume();
              expect(table().toJson(), expected, reason: 'шаг тропы продолжается с того же стола');
            }
          }
        case 'card_solitaire':
          Klondike board() => t.widget<KlondikeBoard>(field).game;
          final path = klondikeTapPath(board());
          expect(path, isNotNull, reason: 'раздача шага решается нажатиями');
          for (final (i, tap) in path!.indexed) {
            await playKlondikeTap(t, board(), tap);
            if (i == 2) {
              final expected = board().key();
              expect(checkpoint.read()!['moves'], hasLength(greaterThanOrEqualTo(3)));
              await resume();
              expect(board().key(), expected, reason: 'шаг тропы продолжается с того же расклада');
            }
          }
        default:
          var checkedResume = false;
          for (final at in nativeTaps) {
            await tapPuzzle(at);
            final position = PuzzlesScreen.debugEngine!.statePos;
            if (!checkedResume && position > 1 && PuzzlesScreen.debugEngine!.status == 0) {
              final id = base64Url.encode(utf8.encode(task.id));
              final soft = tathamSoftEntry(mode)!;
              final stored = ResumeStore(state, '${soft.resumeId}_guest_$id', soft.version, profile: profile).peek();
              final nativeSave = PuzzlesScreen.debugEngine!.saveGame();
              expect(nativeSave, isNotNull, reason: 'engine saves real move history');
              expect(stored?['scope'], 'soft:2', reason: 'retain the scored native move history');
              expect(stored?['snapshot'], nativeSave);
              await resume();
              expect(PuzzlesScreen.debugEngine!.statePos, position);
              checkedResume = true;
            }
          }
          expect(checkedResume, isTrue);
          expect(PuzzlesScreen.debugEngine!.status, 1);
      }
      final map = find.byKey(const Key('level-advance-trail'));
      await _waitForResult(t, map);
      expect(AuthoredTrailProgress.read(state, profile, kind.host)[task.id], inInclusiveRange(1, 3));
      expect(await store.readStars(personal), isEmpty);
      expect(checkpoint.read(), isNull);
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox.shrink());
    });
  }
}
