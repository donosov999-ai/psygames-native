import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/mental_rotation/screen.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/lesson.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/puzzles/slide_fixed_boards.dart';
import 'package:psygames_flutter/games/spatial_hub/trail.dart';
import 'package:psygames_flutter/games/spatial_hub/trail_progress.dart';
import 'package:psygames_flutter/shell/aux_action.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _id = 'tatham/Slant/12x10dh#36';
const _nextId = 'mental-rotation/same-09';
const _mode = 'Slant';
const _profile = 'tatham-trail';
const _personalSave = 'psygames_resume_puzzles_native_puzzles_slant_$_profile';
const _personalLevel = 'psygames_puzzles_slant_level_$_profile';
const _personalStars = 'psygames_puzzles_slant_stars_$_profile';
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
  final size = PuzzlesScreen.debugEngine!.size;
  final scale = math.min(box.width / size.w, box.height / size.h);
  final center =
      box.center + Offset((x - size.w / 2) * scale, (y - size.h / 2) * scale);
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
