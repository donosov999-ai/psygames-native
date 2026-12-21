import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/dots_connect/board.dart';
import 'package:psygames_flutter/games/mental_rotation/screen.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/lesson.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/puzzles/slide_fixed_boards.dart';
import 'package:psygames_flutter/games/puzzles/soft_entry.dart';
import 'package:psygames_flutter/games/spatial_hub/trail.dart';
import 'package:psygames_flutter/games/spatial_hub/trail_progress.dart';
import 'package:psygames_flutter/games/trail_making/screen.dart';
import 'package:psygames_flutter/shell/aux_action.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _id = 'tatham/Slant/12x10dh#36';
const _nextId = 'mental-rotation/same-09';
const _mode = 'Slant';
const _profile = 'tatham-trail';
const _personalSave = 'psygames_resume_puzzles_native_puzzles_slant___shared__';
const _personalLevel = 'psygames_puzzles_slant_level___shared__';
const _personalStars = 'psygames_puzzles_slant_stars___shared__';
final _board = find.byKey(const Key('board'));

Future<void> _pumpUntil(WidgetTester tester, Finder finder) async {
  await tester.runAsync(() async {
    for (var i = 0; i < 80 && finder.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 25));
      await Future<void>.delayed(const Duration(milliseconds: 8));
    }
  });
  expect(finder, findsOneWidget);
  await tester.pumpAndSettle();
}

Future<void> _tapBoard(
  WidgetTester tester,
  int x,
  int y, {
  bool secondary = false,
}) async {
  final box = tester.getRect(_board);
  final painters = tester.widgetList<CustomPaint>(
    find.descendant(of: _board, matching: find.byType(CustomPaint)),
  );
  final painter = painters
      .map((paint) => paint.painter)
      .whereType<PuzzlePainter>()
      .single;
  final fit = PuzzleViewport.fit(
    box.size,
    painter.engineSize,
    painter.viewport,
  );
  final center =
      box.topLeft + fit.origin + Offset(x.toDouble(), y.toDouble()) * fit.scale;
  final pointer = await tester.startGesture(
    center,
    kind: PointerDeviceKind.mouse,
    buttons: secondary ? kSecondaryMouseButton : kPrimaryMouseButton,
  );
  await pointer.up();
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final path = 'build/tatham/${TathamEngine.libraryName}';
  final testPath = File(path).absolute.path;

  setUpAll(() async {
    if (!File(path).existsSync()) {
      final result = Process.runSync('bash', ['tool/build_tatham.sh']);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    }
    await L.load('ru');
  });

  setUp(() {
    LevelLadder.newScreen();
    GamePreset.clear();
    TathamEngine.debugLibraryPath = testPath;
  });
  tearDown(() {
    TathamEngine.debugLibraryPath = null;
    GamePreset.clear();
  });

  for (final returning in [false, true]) {
    testWidgets(
      'pinned Spatial trail: retry and native Rotation, Dots, Slide wins (returning=$returning)',
      (t) async {
        const profile = 'nzt48';
        const hub = '/games/spatial-hub';
        const trail = '/games/spatial-trail';
        const rotation = 'mental-rotation/rotation-00';
        const dotsId = 'dots-connect/flutter-pilot:1';
        const slide = 'tatham/Slide/7x6m5#1';
        const following = 'trail-making/A/1';
        const personal = 'psygames_mental_rotation_level___shared__';
        const personalStars = 'psygames_mental_rotation_stars___shared__';
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': profile,
          'psygames_sound_enabled': 'false',
          if (returning) personal: '7',
          if (returning) personalStars: '{"6":2}',
        });
        var state = await SharedState.open();
        // Get the two drags from the native solver on a separate probe,
        // before opening a trail screen. The player attempt only receives
        // actual pointer gestures, never solve or direct completion calls.
        final probe = TathamEngine.open(testPath);
        final slideIndex = probe.indexOf('Slide');
        List<List<int>> solveDrags() {
          expect(probe.solve(), isTrue);
          final moveList = RegExp(r':S(\d+-\d+(?:,\d+-\d+)*)\b')
              .firstMatch(probe.saveGame()!)
              ?.group(1);
          expect(moveList, isNotNull);
          return moveList!
              .split(',')
              .map((move) => move.split('-').map(int.parse).toList())
              .toList();
        }

        final practice = tathamSoftEntry('Slide')!.phases[1];
        expect(
          probe.start(slideIndex, practice.params, practice.seed!),
          isTrue,
        );
        final practiceDrags = solveDrags();
        expect(
          probe.restoreGame(slideIndex, authoredSlideSnapshot('7x6m5', 1)!),
          isTrue,
        );
        final drags = solveDrags();
        expect(drags, hasLength(2));

        final delay = LevelTransition.closeDelay;
        final resolve = LevelTransition.resolve;
        final effects = LevelResult.effects;
        LevelTransition.closeDelay = const Duration(seconds: 2);
        LevelTransition.resolve = (path) =>
            HybridApp.native[HybridApp.routeOf(path)];
        LevelResult.effects = true;
        addTearDown(() {
          LevelTransition.closeDelay = delay;
          LevelTransition.resolve = resolve;
          LevelResult.effects = effects;
        });
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(430, 920);
        addTearDown(t.view.reset);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        final key = GlobalKey<NavigatorState>();
        await t.pumpWidget(
          MaterialApp(navigatorKey: key, home: const Scaffold()),
        );
        final nav = key.currentState!;
        final begin = find.byKey(const Key('rotation-trail-resume'));
        final map = find.byKey(const Key('level-advance-trail'));
        final cat = find.byKey(const Key('level-map-synapse'));
        final rotationScreen = find.byType(MentalRotationScreen);
        final dots = find.byType(DotsBoard);
        final result = find.byType(LevelResult);
        final expected = <String, int>{};
        ({String? current, Map<String, int> stars}) progress() =>
            SpatialTrailProgress.read(state, profile);

        Future<void> frames(bool Function() condition) async {
          for (var i = 0; i < 180 && !condition(); i++) {
            await t.pump(const Duration(milliseconds: 40));
          }
          expect(condition(), isTrue);
        }

        Future<void> open() async {
          final choice = nav.push<HubCardTap>(
            MaterialPageRoute(builder: (_) => HybridApp.native[hub]!(state)),
          );
          final card = find.byKey(const Key('hub-card-$trail'));
          await _pumpUntil(t, card);
          final cards = find.byWidgetPredicate(
            (v) =>
                v.key is ValueKey<String> &&
                (v.key! as ValueKey<String>).value.startsWith('hub-card-'),
          );
          expect(
            cards.evaluate().first.widget.key,
            const Key('hub-card-$trail'),
          );
          await t.tap(card);
          await t.pumpAndSettle();
          expect((await choice)?.route, trail);
          nav.push<void>(
            MaterialPageRoute(builder: (_) => HybridApp.native[trail]!(state)),
          );
          await _pumpUntil(t, begin);
        }

        Future<void> answerRotation(bool correct) async {
          await frames(
            () =>
                rotationScreen.evaluate().length == 1 &&
                result.evaluate().isEmpty,
          );
          final task = t
              .widget<MentalRotationScreen>(rotationScreen)
              .fixedTask!;
          expect(task.id, rotation);
          final valid = task.build().correctIdx;
          final answer = find.byKey(
            Key('вариант${correct ? valid : 1 - valid}'),
          );
          await frames(() => answer.hitTestable().evaluate().isNotEmpty);
          await t.tap(answer);
          await t.pump();
          if (!correct) {
            final finish = find.byKey(const Key('следующий-раунд'));
            await frames(() => finish.hitTestable().evaluate().isNotEmpty);
            await t.tap(finish);
            await t.pump();
          }
          await frames(
            () =>
                result.evaluate().isNotEmpty &&
                t.widget<LevelResult>(result.first).report?.goalMet != null,
          );
          expect(t.widget<LevelResult>(result.first).report?.goalMet, correct);
        }

        Future<void> journey(String id) async {
          await frames(() => map.evaluate().isNotEmpty);
          final old = t.getCenter(cat);
          await t.pump(VictoryTrailTiming.departure);
          await t.pump(const Duration(milliseconds: 300));
          expect(t.getCenter(cat), isNot(old));
          await frames(() => map.evaluate().isEmpty);
          await t.pumpAndSettle();
          expected[id] = 3;
          expect(progress().stars, expected);
        }

        await open();
        expect(
          t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
          1,
        );
        await t.tap(begin);
        await _pumpUntil(t, rotationScreen);
        final run = GamePreset.str('ladderRun');
        await answerRotation(false);
        expect(progress().stars, isEmpty);
        expect(map, findsNothing);
        final retry = find.byKey(const Key('level-result-next'));
        await frames(() => retry.hitTestable().evaluate().isNotEmpty);
        await t.tap(retry);
        await t.pump();
        await t.pump(const Duration(milliseconds: 350));
        expect(GamePreset.str('ladderRun'), isNot(run));
        await answerRotation(true);
        await journey(rotation);

        await _pumpUntil(t, dots);
        expect(GamePreset.str('spatialTask'), dotsId);
        final view = t.widget<DotsBoard>(dots);
        final rect = t.getRect(dots);
        final size = math.min(rect.width, rect.height) - 16;
        final cell = size / view.level.size;
        final origin = rect.center - Offset(size / 2, size / 2);
        for (final pair in view.level.solution.values) {
          final points = [
            for (final point in pair)
              origin + Offset((point.col + .5) * cell, (point.row + .5) * cell),
          ];
          final gesture = await t.startGesture(points.first);
          await gesture.moveBy(Offset(cell * .30, 0));
          for (final point in points.skip(1)) {
            await gesture.moveTo(point);
          }
          await gesture.up();
          await t.pump();
        }
        await journey(dotsId);

        Future<void> playSlide(int width, List<List<int>> moves) async {
          await _pumpUntil(t, _board);
          final engine = PuzzlesScreen.debugEngine!;
          final box = t.getRect(_board);
          final dimensions = engine.size;
          final tile = dimensions.w ~/ (width + 1);
          final zoom = math.min(
            box.width / dimensions.w,
            box.height / dimensions.h,
          );
          Offset anchor(int i) =>
              box.center +
              Offset(
                ((i % width + 1) * tile - dimensions.w / 2) * zoom,
                ((i ~/ width + 1) * tile - dimensions.h / 2) * zoom,
              );
          expect(engine.status, 0);
          for (final [from, to] in moves) {
            final drag = await t.startGesture(
              anchor(from),
              kind: PointerDeviceKind.mouse,
              buttons: kPrimaryMouseButton,
            );
            await drag.moveTo(anchor(to));
            await drag.up();
            await t.pump();
          }
          expect(engine.status, 1);
        }

        final show = find.byKey(const Key('soft-entry-show-move'));
        await _pumpUntil(t, show);
        expect(GamePreset.str('spatialTask'), slide);
        await t.tap(show);
        await t.pump();
        await t.tap(find.byKey(const Key('soft-entry-continue')));
        await t.pump();
        await playSlide(6, practiceDrags);
        expect(
          progress().stars,
          expected,
          reason: 'practice is not a trail win',
        );
        await t.tap(find.byKey(const Key('soft-entry-next-phase')));
        await t.pump();
        expect(GamePreset.str('spatialTask'), slide);
        await playSlide(7, drags);
        await journey(slide);

        await _pumpUntil(t, find.byType(TrailMakingScreen));
        expect(GamePreset.str('spatialTask'), following);
        expect(progress().current, following);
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
        expect(progress().stars, expected);
        expect(state.get(personal), returning ? '7' : null);
        expect(state.get(personalStars), returning ? '{"6":2}' : null);
      },
    );
  }

  test(
    'every published spatial Tatham record opens its exact native board',
    () {
      final catalog = jsonDecode(
        File('assets/levels/spatial-trail.json').readAsStringSync(),
      ) as List;
      final cards = jsonDecode(
        File('assets/puzzles/modes.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final ordinaryCount = cards.values
          .where((row) => row['hub'] == '/games/spatial-hub')
          .fold<int>(0, (total, row) => total + (row['steps'] as List).length);
      final engine = TathamEngine.open(testPath);
      final modes = <String>{};
      var tested = 0;
      for (final row in catalog.cast<Map>()) {
        final route = Uri.parse(row['route'] as String);
        if (route.path != '/games/puzzles') continue;
        final mode = route.queryParameters['mode']!;
        final index = engine.indexOf(mode);
        final id = row['id'] as String;
        expect(index, greaterThanOrEqualTo(0), reason: id);
        expect(
          engine.start(index, row['params'] as String, row['seed'] as int),
          isTrue,
          reason: id,
        );
        expect(engine.status, 0, reason: id);
        expect(engine.statePos, 1, reason: id);
        final seeded = engine.draw();
        expect(seeded, isNotEmpty, reason: id);
        if (mode == 'Slide') {
          final snapshot = authoredSlideSnapshot(
            row['params'] as String,
            row['seed'] as int,
          );
          expect(snapshot, isNotNull, reason: id);
          expect(engine.restoreGame(index, snapshot!), isTrue, reason: id);
          expect(
            engine.draw(),
            seeded,
            reason: 'frozen data must be the same board: $id',
          );
        }
        modes.add(mode);
        tested++;
      }
      expect(tested, ordinaryCount + 3);
      expect(modes, hasLength(17));
    },
  );

  test(
    'native snapshots preserve undone moves even after solver preview',
    () async {
      final ordinary = TathamEngine.open(testPath);
      final slant = ordinary.indexOf(_mode);
      expect(ordinary.start(slant, '8x8de', 29), isTrue);
      ordinary.tap(48, 48);
      ordinary.tap(80, 48, right: true);
      final twoMoves = ordinary.draw();
      final twoPos = ordinary.statePos;
      ordinary.undo();
      final oneMove = ordinary.draw();
      final snapshot = ordinary.saveGame()!;
      expect(snapshot, contains('NSTATES :1:3'));
      expect(snapshot, contains('STATEPOS:1:2'));

      final other = TathamEngine.open(testPath);
      expect(other.start(slant, '12x10dh', 36), isTrue);
      expect(ordinary.saveGame(), isNull);
      expect(other.restoreGame(slant, 'truncated'), isFalse);
      expect(
        other.statePos,
        1,
        reason: 'failed restore does not replace the board',
      );
      expect(ordinary.restoreGame(ordinary.indexOf('Cube'), snapshot), isFalse);
      expect(ordinary.restoreGame(slant, snapshot), isTrue);
      expect(ordinary.draw(), oneMove);
      expect(
        await TathamLesson(ordinary, gameName: _mode, canSolve: true).steps(),
        isNotEmpty,
      );
      expect(ordinary.saveGame(), snapshot);
      ordinary.key('r'.codeUnitAt(0));
      expect(ordinary.statePos, twoPos);
      expect(ordinary.draw(), twoMoves);
    },
  );

  testWidgets('a real Slant trail win never changes a saved personal game', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': _profile,
      'psygames_sound_enabled': 'false',
      _personalLevel: '1',
      _personalStars: '{"1":2}',
      SpatialTrailProgress.key(_profile): jsonEncode({'current': _id}),
    });
    final state = await SharedState.open();
    final probe = TathamEngine.open(testPath);
    expect(probe.start(probe.indexOf(_mode), '12x10dh', 36), isTrue);
    expect(probe.solve(), isTrue);
    final answer = PuzzleFrame.parse(probe.draw());
    final moves = {
      for (final l in answer.ops.whereType<OpLine>())
        if ((l.x2 - l.x1).abs() == 32 &&
            (l.y2 - l.y1).abs() == 32 &&
            l.x1 % 32 == 0 &&
            l.y1 % 32 == 0)
          (
            x: (l.x1 + l.x2) ~/ 2,
            y: (l.y1 + l.y2) ~/ 2,
            secondary: (l.x2 - l.x1) * (l.y2 - l.y1) < 0,
          ),
    }.toList();
    expect(moves, hasLength(120));

    final home = ValueNotifier<String>('personal');
    addTearDown(home.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder<String>(
          valueListenable: home,
          builder: (_, screen, _) => screen == 'personal'
              ? PuzzlesScreen(
                  key: const Key('personal'),
                  state: state,
                  mode: _mode,
                )
              : SpatialRotationTrail(state: state, includeTatham: true),
        ),
      ),
    );
    await _pumpUntil(tester, _board);
    final personalStart = PuzzlesScreen.debugEngine!.statePos;
    await _tapBoard(tester, 48, 48);
    final personalPosition = PuzzlesScreen.debugEngine!.statePos;
    expect(personalPosition, greaterThan(personalStart));
    final beforeMap = PuzzlesScreen.debugEngine!.saveGame();

    home.value = 'trail';
    final resume = find.byKey(const Key('rotation-trail-resume'));
    await _pumpUntil(tester, resume);
    final personalRaw = state.get(_personalSave);
    expect(personalRaw, isNotNull);
    await tester.tap(resume);
    await _pumpUntil(tester, _board);
    final first = moves.first;
    await _tapBoard(tester, first.x, first.y, secondary: first.secondary);
    final savedTrail = PuzzlesScreen.debugEngine!.saveGame();
    expect(savedTrail, isNot(beforeMap));
    Navigator.of(tester.element(find.byType(PuzzlesScreen))).pop();
    await tester.pumpAndSettle();
    expect(state.get(_personalSave), personalRaw);
    await tester.tap(resume);
    await _pumpUntil(tester, _board);
    expect(PuzzlesScreen.debugEngine!.saveGame(), savedTrail);
    for (final move in moves.skip(1)) {
      await _tapBoard(tester, move.x, move.y, secondary: move.secondary);
    }
    expect(PuzzlesScreen.debugEngine!.status, 1);
    expect(find.byType(LevelResult), findsWidgets);
    for (var i = 0; i < 160; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pumpAndSettle();
    expect(SpatialTrailProgress.read(state, _profile).stars, {_id: 3});
    expect(state.get(_personalSave), personalRaw);
    expect(state.get(_personalLevel), '1');
    expect(state.get(_personalStars), '{"1":2}');

    final next = find.byType(MentalRotationScreen);
    await _pumpUntil(tester, next);
    expect(SpatialTrailProgress.read(state, _profile).current, _nextId);
    expect(tester.widget<MentalRotationScreen>(next).fixedTask?.id, _nextId);
    Navigator.of(tester.element(next)).pop();
    await _pumpUntil(tester, resume);
    expect(SpatialTrailProgress.read(state, _profile).current, _nextId);

    home.value = 'personal';
    await _pumpUntil(tester, _board);
    expect(PuzzlesScreen.debugEngine!.saveGame(), beforeMap);
    expect(PuzzlesScreen.debugEngine!.statePos, personalPosition);
    final undo = find.byWidgetPredicate(
      (w) => w is AuxAction && w.icon == Icons.undo,
    );
    await tester.tap(undo);
    await tester.pump();
    expect(PuzzlesScreen.debugEngine!.statePos, personalStart);
  });
}
