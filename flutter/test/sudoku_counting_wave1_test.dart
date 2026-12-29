import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/puzzles/one_map.dart';
import 'package:psygames_flutter/games/puzzles/size_ladder.dart';
import 'package:psygames_flutter/games/puzzles/soft_entry.dart';
import 'package:psygames_flutter/games/puzzles/sprite_atlas.dart';
import 'package:psygames_flutter/games/sudoku/trail_credit.dart';
import 'package:psygames_flutter/games/sudoku/screen.dart';
import 'package:psygames_flutter/games/sudoku/trail_plan.dart';
import 'package:psygames_flutter/games/sudoku/trail_profile.dart';
import 'package:psygames_flutter/games/sudoku/trail_sources.dart';
import 'package:psygames_flutter/shell/aux_action.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_mode_home.dart';
import 'package:psygames_flutter/shell/hub_mode_picker.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/default_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _seed = 20261011;
const _profile = 'nzt48';
const _countingModes = [
  'Tents',
  'Rectangles',
  'Palisade',
  'Mosaic',
  'Pattern',
  'Range',
  'Light Up',
  'Magnets',
];
const _boardKey = Key('board');

HubModeOption _modeHome(PuzzleMode mode) => (
  route: '/games/puzzles?mode=${Uri.encodeComponent(mode.engineName)}',
  name: mode.engineName,
  description: '',
  art: null,
  icon: Icons.grid_on,
  level: null,
  levelKey: mode.levelKey,
);

typedef _Move = ({Offset cell, bool secondary, Offset? dragTo});

Offset _center(OpRect r) => Offset(r.x + r.w / 2, r.y + r.h / 2);

_Move _tap(Offset cell, {bool secondary = false, Offset? dragTo}) =>
    (cell: cell, secondary: secondary, dragTo: dragTo);

List<_Move> _countingMoves(
  String mode,
  PuzzleFrame before,
  PuzzleFrame solved,
) {
  if (mode == 'Tents') {
    return [
      for (final sprite in puzzleSpriteStamps(solved, mode).values)
        if (sprite.piece == PuzzlePiece.tent) _tap(sprite.box.center),
    ];
  }
  if (mode == 'Light Up') {
    return [
      for (final lamp in solved.ops.whereType<OpCircle>())
        if (lamp.r == 11 && lamp.fill == 3 && lamp.outline == 2)
          _tap(Offset(lamp.cx.toDouble(), lamp.cy.toDouble())),
    ];
  }
  if (mode == 'Magnets') {
    final cells = {
      for (final r in before.ops.whereType<OpRect>())
        if (r.w == 32 && r.h == 32 && r.colour == 0) _center(r),
    };
    return {
      for (final r in solved.ops.whereType<OpRect>())
        if (r.colour == 7 || r.colour == 9)
          for (final cell in cells)
            if (cell.dx >= r.x &&
                cell.dx < r.x + r.w &&
                cell.dy >= r.y &&
                cell.dy < r.y + r.h &&
                (r.colour == 9 ||
                    r.x + r.w == cell.dx + 17 ||
                    r.y + r.h == cell.dy + 17))
              _tap(cell, secondary: r.colour == 7),
    }.toList();
  }
  if (mode == 'Rectangles') {
    final unused = <Offset>{
      for (final r in before.ops.whereType<OpRect>())
        if (r.w == 23 && r.h == 23 && r.colour == 0) Offset(r.x + 11, r.y + 11),
    };
    final edges = [
      for (final r in solved.ops.whereType<OpRect>())
        if (r.colour == 2 &&
            ((r.w == 2 && r.h == 25) || (r.w == 25 && r.h == 2)))
          Rect.fromLTWH(
            r.x.toDouble(),
            r.y.toDouble(),
            r.w.toDouble(),
            r.h.toDouble(),
          ),
    ];
    final moves = <_Move>[];
    while (unused.isNotEmpty) {
      final region = [unused.first];
      unused.remove(region.first);
      for (var i = 0; i < region.length; i++) {
        final cell = region[i];
        for (final shift in const [
          Offset(24, 0),
          Offset(0, 24),
          Offset(-24, 0),
          Offset(0, -24),
        ]) {
          final next = cell + shift;
          if (unused.contains(next) &&
              !edges.any((edge) => edge.contains(cell + shift / 2))) {
            unused.remove(next);
            region.add(next);
          }
        }
      }
      final xs = region.map((p) => p.dx).toList()..sort();
      final ys = region.map((p) => p.dy).toList()..sort();
      expect(
        region.length,
        (1 + (xs.last - xs.first) ~/ 24) * (1 + (ys.last - ys.first) ~/ 24),
      );
      final from = Offset(xs.first, ys.first);
      final to = Offset(xs.last, ys.last);
      moves.add(_tap(from, dragTo: from == to ? null : to));
    }
    return moves;
  }
  final wanted = {
    for (final r in solved.ops.whereType<OpRect>()) _center(r): r.colour,
  };
  final moves = <_Move>{};
  for (final r in before.ops.whereType<OpRect>()) {
    final at = _center(r);
    final colour = wanted[at];
    if (mode == 'Range' &&
        r.colour == 0 &&
        r.w == 31 &&
        r.h == 31 &&
        colour == 1) {
      moves.add(_tap(at));
    }
    if (mode == 'Pattern' &&
        r.colour == 4 &&
        r.w > 15 &&
        r.w < 25 &&
        r.h > 15 &&
        r.h < 25 &&
        (colour == 1 || colour == 2)) {
      moves.add(_tap(at, secondary: colour == 1));
    }
    if (mode == 'Mosaic' &&
        r.colour == 1 &&
        r.w == 31 &&
        r.h == 31 &&
        (colour == 3 || colour == 4)) {
      moves.add(_tap(at, secondary: colour == 4));
    }
    if (mode == 'Palisade' &&
        r.colour == 3 &&
        ((r.w == 4 && r.h == 44) || (r.w == 44 && r.h == 4)) &&
        (colour == 2 || colour == 4)) {
      moves.add(_tap(at, secondary: colour == 4));
    }
  }
  return moves.toList();
}

Future<void> _waitFor(
  WidgetTester t,
  bool Function() condition, {
  String Function()? failure,
}) async {
  for (var i = 0; i < 120 && !condition(); i++) {
    await t.pump(const Duration(milliseconds: 75));
    if (i % 5 == 0) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
    }
  }
  if (!condition()) fail(failure?.call() ?? 'The board did not open');
}

Future<void> _open(
  WidgetTester t,
  SharedState state,
  String mode,
  String path, {
  Map<String, String> params = const {'auto': '1'},
  int? seed = _seed,
  bool waitForBoard = true,
}) async {
  await t.pumpWidget(const SizedBox());
  await t.pump();
  LevelLadder.newScreen();
  GamePreset.set(params);
  await t.runAsync(() async {
    await t.pumpWidget(
      MaterialApp(
        home: PuzzlesScreen(
          state: state,
          mode: mode,
          libraryPath: path,
          seed: seed,
        ),
      ),
    );
    await t.pump();
  });
  if (waitForBoard) await _waitFor(t, () => find.byKey(_boardKey).evaluate().isNotEmpty);
}

Future<void> _play(
  WidgetTester t,
  String mode,
  List<_Move> moves, {
  bool firstOnly = false,
}) async {
  final surface = find.byKey(_boardKey);
  final paint = find.descendant(
    of: surface,
    matching: find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is PuzzlePainter,
    ),
  );
  final toggle = find.byKey(const Key('puzzle-second-action')).hitTestable();
  var secondary =
      toggle.evaluate().isNotEmpty && t.widget<AuxAction>(toggle).active;
  final engine = PuzzlesScreen.debugEngine!;
  for (final move in moves) {
    if (engine.status == 1) break;
    if (move.secondary != secondary) {
      expect(toggle, findsOneWidget, reason: '$mode alternate action');
      await t.tap(toggle);
      await t.pump();
      secondary = move.secondary;
    }
    final painter = t.widget<CustomPaint>(paint).painter! as PuzzlePainter;
    final rect = t.getRect(surface);
    final viewport = PuzzleViewport.fit(
      rect.size,
      painter.engineSize,
      painter.viewport,
    );
    final point = rect.topLeft + viewport.origin + move.cell * viewport.scale;
    expect(
      rect.contains(point),
      isTrue,
      reason: '$mode playable square ${move.cell}',
    );
    final previous = engine.statePos;
    if (move.dragTo case final target?) {
      await t.dragFrom(
        point,
        (target - move.cell) * viewport.scale,
        touchSlopX: 0,
        touchSlopY: 0,
      );
    } else {
      await t.tapAt(point);
    }
    await t.pump();
    if (firstOnly && engine.statePos > previous) return;
  }
}

Future<void> _continueToBoard(WidgetTester t, Finder next) async {
  await t.tap(next);
  // The C engine reports a new board before Flutter has replaced the result
  // actions and repainted the controls. Verify the playable screen, not just
  // the engine status, before trying the secondary button on the new board.
  await t.pump();
  await _waitFor(
    t,
    () =>
        PuzzlesScreen.debugEngine!.status == 0 &&
        next.evaluate().isEmpty &&
        find.byKey(_boardKey).hitTestable().evaluate().isNotEmpty,
  );
}

void _enter(TathamEngine engine, _Move move) {
  if (move.dragTo case final target?) {
    engine.pointer(move.cell.dx.round(), move.cell.dy.round(), 0);
    engine.pointer(target.dx.round(), target.dy.round(), 1);
    engine.pointer(target.dx.round(), target.dy.round(), 2);
  } else {
    engine.tap(
      move.cell.dx.round(),
      move.cell.dy.round(),
      right: move.secondary,
    );
  }
}

List<_Move> _solveAsMoves(
  TathamEngine oracle,
  String mode,
  String params,
  int seed,
) {
  final index = oracle.indexOf(mode);
  expect(oracle.start(index, params, seed), isTrue);
  final before = PuzzleFrame.parse(oracle.draw());
  expect(oracle.solve(), isTrue);
  final moves = _countingMoves(mode, before, PuzzleFrame.parse(oracle.draw()));
  expect(moves, isNotEmpty, reason: '$mode $params should have real moves');
  return moves;
}

/// Number of full row/column passes when every line is reduced to its possible
/// arrangements. Agreement across those arrangements fixes a cell.
int _nonogramPasses(PuzzleFrame solved) {
  const side = 9;
  final black = <int, bool>{};
  for (final r in solved.ops.whereType<OpRect>()) {
    if ((r.w == 22 || r.w == 23) &&
        (r.h == 22 || r.h == 23) &&
        (r.colour == 1 || r.colour == 2) &&
        r.x >= 102 &&
        r.y >= 102) {
      final x = (r.x - 102) ~/ 24;
      final y = (r.y - 102) ~/ 24;
      if (x < side && y < side) black[y * side + x] = r.colour == 2;
    }
  }
  expect(black, hasLength(side * side));
  String runs(int mask) {
    final bits = [for (var i = 0; i < side; i++) (mask >> i) & 1];
    return bits
        .join()
        .split('0')
        .where((run) => run.isNotEmpty)
        .map((run) => run.length)
        .join(',');
  }

  final patterns = <String, List<int>>{};
  for (var mask = 0; mask < 1 << side; mask++) {
    (patterns[runs(mask)] ??= []).add(mask);
  }
  final units = [
    for (var y = 0; y < side; y++)
      [for (var x = 0; x < side; x++) y * side + x],
    for (var x = 0; x < side; x++)
      [for (var y = 0; y < side; y++) y * side + x],
  ];
  final domains = [
    for (final unit in units)
      patterns[runs(
        [
          for (var i = 0; i < side; i++)
            if (black[unit[i]]!) 1 << i,
        ].fold(0, (a, b) => a | b),
      )]!,
  ];
  final known = <int, int>{};
  var passes = 0;
  while (known.length < side * side) {
    final previous = known.length;
    for (final (index, unit) in units.indexed) {
      final domain = domains[index]
          .where(
            (mask) => unit.indexed.every(
              (cell) =>
                  known[cell.$2] == null ||
                  known[cell.$2] == ((mask >> cell.$1) & 1),
            ),
          )
          .toList();
      expect(domain, isNotEmpty);
      domains[index] = domain;
      for (final (i, cell) in unit.indexed) {
        final bit = (domain.first >> i) & 1;
        if (domain.every((mask) => ((mask >> i) & 1) == bit)) known[cell] = bit;
      }
    }
    expect(
      known.length,
      greaterThan(previous),
      reason: 'the added Pattern board should resolve by line propagation',
    );
    passes++;
  }
  return passes;
}

int _continuationEffort(TathamEngine oracle, String mode) {
  if (mode == 'Pattern') {
    expect(oracle.solve(), isTrue);
    return _nonogramPasses(PuzzleFrame.parse(oracle.draw()));
  }
  if (const {'Light Up', 'Tents', 'Rectangles'}.contains(mode)) {
    final trace = oracle.solveExplain()!;
    return mode == 'Rectangles'
        ? trace.where((line) => line.contains('candidate position')).length
        : trace.length;
  }
  final clues = PuzzleFrame.parse(oracle.draw()).ops
      .whereType<OpText>()
      .where((t) => t.x >= 0 && t.y >= 0 && int.tryParse(t.text) != null);
  // At fixed geometry and rules, fewer printed clues provide less information.
  return -clues.length;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final library = File('build/tatham/${TathamEngine.libraryName}').absolute;
  final enabled = const bool.fromEnvironment('PSYGAMES_RUN_TATHAM_SOFT_ENTRY');

  late TathamEngine oracle;
  late SudokuTrailSources trailSources;
  setUpAll(() async {
    if (!enabled) return;
    expect(
      library.existsSync(),
      isTrue,
      reason: 'run flutter/tool/build_tatham.sh first',
    );
    oracle = TathamEngine.open(library.path);
    await L.load('ru');
    await PuzzleModes.load();
    trailSources = await SudokuTrailSources.load(oracle);
  });
  setUp(() {
    LevelResult.effects = false;
    LevelResult.autoAdvance = false;
  });
  tearDown(() {
    GamePreset.clear();
    LevelLadder.onOutcome = null;
    SessionReport.sink = null;
    LevelResult.effects = true;
    LevelResult.autoAdvance = true;
  });

  for (final mode in _countingModes) {
    test(
      '$mode: original presets plus ranked, playable boards up to level 12',
      skip: !enabled,
      () {
        final config = PuzzleModes.all[mode]!;
        final index = oracle.indexOf(mode);
        final legacy = oracle.presetsOf(index);
        final steps = resolveSteps(config, oracle, index);
        expect(steps, hasLength(12));
        expect(
          steps.take(legacy.length).map((s) => (s.title, s.params)),
          legacy.map((p) => (p.name, p.params)),
        );
        expect(steps.map((s) => s.previewKey).toSet(), hasLength(12));
        final efforts = <int>[];
        for (final step in steps.skip(legacy.length)) {
          final seed = step.seed!;
          expect(oracle.start(index, step.params, seed), isTrue);
          efforts.add(_continuationEffort(oracle, mode));
          final moves = _solveAsMoves(oracle, mode, step.params, seed);
          expect(oracle.start(index, step.params, seed), isTrue);
          for (final move in moves) {
            _enter(oracle, move);
            if (oracle.status == 1) break;
          }
          expect(
            oracle.status,
            1,
            reason: '$mode ${step.previewKey} must be winnable by moves',
          );
        }
        expect(efforts, orderedEquals(efforts.toSet().toList()..sort()));
      },
    );

    testWidgets(
      '$mode: real wins, cold resume and first regular move',
      skip: !enabled,
      (t) async {
        t.view.physicalSize = const Size(430, 932);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': _profile,
        });
        final config = PuzzleModes.all[mode]!;
        final oracleIndex = oracle.indexOf(mode);
        final map = puzzleOneMap(mode, resolveSteps(config, oracle, oracleIndex));
        // Все лёгкие поля по порядку карты и первый уровень за последним из них.
        final steps = [
          for (final entry in map.take(map.lastIndexWhere((e) => e.size) + 2))
            entry.step,
        ];
        // The FFI bridge holds a single global board. Read the answers before
        // mounting the screen, then use only UI input on the live engine.
        List<_Move> solutionMoves(String params) {
          expect(oracle.start(oracleIndex, params, _seed), isTrue);
          final before = PuzzleFrame.parse(oracle.draw());
          expect(oracle.solve(), isTrue);
          final moves = _countingMoves(
            mode,
            before,
            PuzzleFrame.parse(oracle.draw()),
          );
          expect(moves, isNotEmpty);
          return moves;
        }

        final intro = [
          for (final step in steps)
            (moves: solutionMoves(step.params), size: oracle.size),
        ];
        final winningMoves = [
          for (final (index, step) in steps.indexed)
            () {
              expect(oracle.start(oracleIndex, step.params, _seed), isTrue);
              final moves = intro[index].moves;
              for (final (at, move) in moves.indexed) {
                _enter(oracle, move);
                if (oracle.status == 1) return moves.take(at + 1).toList();
              }
              fail(
                '$mode ${step.params}: could not compute a winning sequence',
              );
            }(),
        ];
        var state = await SharedState.open();
        final home = _modeHome(config);
        await _open(
          t,
          state,
          mode,
          library.path,
          params: HubModeHome.quickParams(home, state),
        );
        for (final (index, step) in steps.indexed) {
          final live = PuzzlesScreen.debugEngine!;
          expect(
            live.size,
            intro[index].size,
            reason: '$mode stage ${index + 1}',
          );
          expect(live.status, 0);
          if (index + 1 == steps.length) {
            final previous = live.statePos;
            await _play(t, mode, intro[index].moves, firstOnly: true);
            expect(live.statePos, greaterThan(previous));
            break;
          }
          final initialPosition = live.statePos;
          await _play(t, mode, winningMoves[index]);
          expect(live.statePos, greaterThan(initialPosition));
          expect(
            live.status,
            1,
            reason: '$mode ${step.params}: a real move must win',
          );
          final next = find.byKey(const Key('next'));
          await _waitFor(
            t,
            () => next.evaluate().isNotEmpty,
            failure: () {
              final level = LevelLadder.current;
              final result = find
                  .byType(LevelResult)
                  .evaluate()
                  .map((e) => e.widget);
              return '$mode ${step.params}: no victory button. Map level: ${level?.level}. '
                  'Stars: ${level?.lastSavedWin}. Effects: ${LevelResult.effects}. Results: $result.';
            },
          );
          expect(
            await PuzzleMapStore(state, config, map).readInt('x.level'),
            index + 2,
            reason: '$mode ${step.params}: the next level of the same map',
          );
          expect(find.text(L.t('sudokuRegularLevels')), findsNothing);
          await t.tap(next);
            await t.pump();
            await _waitFor(
              t,
              () => PuzzlesScreen.debugEngine!.status == 0,
              failure: () =>
                  '$mode ${step.params}: victory button did not open the next board',
            );
            await t.pumpWidget(const SizedBox());
            await t.pump();
            state = await SharedState.open();
            await _open(
              t,
              state,
              mode,
              library.path,
              params: HubModeHome.quickParams(home, state),
            );
        }
      },
    );
  }

  testWidgets(
    'Rectangles: last legacy victory opens the shaped course',
    skip: !enabled,
    (t) async {
      t.view.physicalSize = const Size(430, 932);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);

      const mode = 'Rectangles';
      final config = PuzzleModes.all[mode]!;
      final levelKey = 'psygames_${config.levelKey}_level___shared__';
      final steps = resolveSteps(config, oracle, oracle.indexOf(mode));
      final finalLegacy = steps.last;
      final map = puzzleOneMap(mode, steps);
      final firstShaped = map.indexWhere((step) => step.step is ShikakuStep);
      expect(firstShaped, greaterThan(0));
      expect(map[firstShaped - 1].level, steps.length);
      expect(map[firstShaped].level, steps.length + 1);
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': _profile,
        levelKey: '${steps.length}',
      });
      final state = await SharedState.open();
      final moves = _solveAsMoves(
        oracle,
        mode,
        finalLegacy.params,
        finalLegacy.seed!,
      );
      await _open(
        t,
        state,
        mode,
        library.path,
        params: HubModeHome.quickParams(_modeHome(config), state),
        seed: null,
      );
      expect(LevelLadder.current!.level, firstShaped);
      await _play(t, mode, moves);
      expect(PuzzlesScreen.debugEngine!.status, 1);
      final next = find.byKey(const Key('next'));
      await _waitFor(t, () => next.evaluate().isNotEmpty);
      final stars = await SharedLevelStore(state, profile: _profile)
          .readStars(config.levelKey);
      expect(stars[steps.length], greaterThan(0));
      expect(state.get(levelKey), '${steps.length + 1}');
      await t.tap(next);
      await t.pump();
      final shapedBoard = find.byKey(const Key('shikaku-board'));
      await _waitFor(t, () => shapedBoard.evaluate().isNotEmpty);
      expect(LevelLadder.current!.level, firstShaped + 1);
      expect(shapedBoard, findsOneWidget);
    },
  );

  const trailStarts = {
    'Tents': 102,
    'Rectangles': 154,
    'Palisade': 161,
    'Mosaic': 213,
    'Pattern': 220,
    'Range': 251,
    'Light Up': 258,
    'Magnets': 305,
  };
  for (final mode in _countingModes) {
    testWidgets('$mode: a regular victory opens level 12', skip: !enabled, (
      t,
    ) async {
      t.view.physicalSize = const Size(430, 932);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);

      final config = PuzzleModes.all[mode]!;
      final levelKey = 'psygames_${config.levelKey}_level___shared__';
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': _profile,
        levelKey: '11',
      });
      final state = await SharedState.open();
      final steps = resolveSteps(config, oracle, oracle.indexOf(mode));
      final level11 = steps[10];
      final level12 = steps[11];
      final moves11 = _solveAsMoves(
        oracle,
        mode,
        level11.params,
        level11.seed!,
      );
      final moves12 = _solveAsMoves(
        oracle,
        mode,
        level12.params,
        level12.seed!,
      );
      await _open(
        t,
        state,
        mode,
        library.path,
        params: HubModeHome.quickParams(_modeHome(config), state),
        seed: null,
      );
      final map = puzzleOneMap(mode, steps);
      int mapPosition(int regularLevel) => map.indexWhere(
        (step) => (step.size ? step.twin : step.level) == regularLevel,
      ) + 1;
      final start = mapPosition(11);
      final following = mapPosition(12);
      expect(start, greaterThan(0));
      expect(following, start + 1);
      expect(LevelLadder.current!.maxLevel, map.length);
      expect(LevelLadder.current!.level, start);
      await _play(t, mode, moves11);
      expect(PuzzlesScreen.debugEngine!.status, 1);
      final next = find.byKey(const Key('next'));
      await _waitFor(t, () => next.evaluate().isNotEmpty);
      expect(state.get(levelKey), '12');
      await _continueToBoard(t, next);
      expect(LevelLadder.current!.level, following);
      final previous = PuzzlesScreen.debugEngine!.statePos;
      await _play(t, mode, moves12, firstOnly: true);
      expect(PuzzlesScreen.debugEngine!.statePos, greaterThan(previous));
    });

    testWidgets(
      '$mode: real trail wins credit only identical personal intro boards',
      skip: !enabled,
      (t) async {
        t.view.physicalSize = const Size(430, 932);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);

        final config = PuzzleModes.all[mode]!;
        final personal = 'psygames_${config.levelKey}';
        const stars = '{"1":3}';
        final first = trailStarts[mode]!;
        final route = _modeHome(config).route;
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': _profile,
          'psygames_sudoku_level___shared__': '$first',
          '${personal}_level___shared__': '2',
          '${personal}_best___shared__': '2',
          '${personal}_stars___shared__': stars,
        });
        final state = await SharedState.open();
        final bindings = [
          for (var level = 1; level <= 6; level++)
            trailSources.describe(
              SudokuTrailStep(route, level, SudokuTrailTrack.counting),
            ),
        ];
        final sourceProgress = SudokuTrailSourceProgress(state, bindings);
        final credit = await t.runAsync(() => sudokuCreditService(state));
        final host = LevelLadder(
          gameId: 'sudoku',
          store: SharedLevelStore(state),
          maxLevel: 534,
        );
        await host.load();
        final resolve = LevelTransition.resolve;
        addTearDown(() => LevelTransition.resolve = resolve);
        SessionReport.sink = (_) async {};
        LevelTransition.resolve = (target) => target == route
            ? (state) => PuzzlesScreen(
                state: state,
                mode: mode,
                libraryPath: library.path,
              )
            : null;
        final steps = sudokuCountingTrailSteps(mode);
        expect(steps, hasLength(6));
        expect(steps.map((step) => step.seed).toSet(), hasLength(6));
        final moves = [
          for (final step in steps)
            _solveAsMoves(oracle, mode, step.params, step.seed!),
        ];
        for (final (index, _) in steps.indexed) {
          TransitOutcome? outcome;
          final step = LadderTransit.levelOf({
            'kind': 'game',
            'game': route,
            'gameLevel': index + 1,
            'sudokuCountingTrail': true,
            'trailTaskId': bindings[index].taskId,
          })!;
          await t.pumpWidget(
            MaterialApp(
              home: Builder(
                builder: (context) {
                  return Scaffold(
                    body: TextButton(
                      onPressed: () async {
                        outcome = await LevelTransition.play(
                          context,
                          state: state,
                          host: host,
                          step: step,
                          credit: credit!.guest(
                            sudokuCreditHub,
                            bindings[index].taskId,
                          ),
                        );
                      },
                      child: const Text('Play trail step'),
                    ),
                  );
                },
              ),
            ),
          );
          expect(host.level, first + index);
          await t.tap(find.text('Play trail step'));
          await _waitFor(t, () => find.byKey(_boardKey).evaluate().isNotEmpty);
          await t.pumpAndSettle();
          await _play(t, mode, moves[index]);
          expect(
            PuzzlesScreen.debugEngine!.status,
            1,
            reason: '$mode trail board ${index + 1}',
          );
          await t.pump(LevelTransition.closeDelay);
          await t.pumpAndSettle();
          await _waitFor(
            t,
            () => outcome != null,
            failure: () =>
                '$mode trail board ${index + 1}: no transit outcome at host level ${host.level}',
          );
          expect(outcome, TransitOutcome.passed);
          expect(host.level, first + index + 1);
          final binding = bindings[index];
          if (binding.source case final source?) {
            expect(index, lessThan(2));
            expect(sourceProgress.starsFor(_profile, source), 3);
            expect(credit!.stars(sudokuCreditHub, _profile)[binding.taskId], 3);
          } else {
            expect(index, greaterThanOrEqualTo(2));
            expect(
              credit!.stars(sudokuCreditHub, _profile)[binding.taskId],
              isNull,
            );
          }
          expect(state.get('${personal}_level___shared__'), '2');
          expect(state.get('${personal}_best___shared__'), '2');
          expect(state.get('${personal}_stars___shared__'), stars);
        }
        expect(
          await SharedLevelStore(state)
              .readStars(puzzleSizeLevelKey(config.levelKey)),
          {1: 3, 2: 3},
        );
      },
    );

    testWidgets(
      '$mode: old progress opens the same board of the one map',
      skip: !enabled,
      (t) async {
        t.view.physicalSize = const Size(430, 932);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);

        final config = PuzzleModes.all[mode]!;
        final personal = 'psygames_${config.levelKey}';
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': _profile,
          '${personal}_level___shared__': '3',
          '${personal}_best___shared__': '3',
          '${personal}_stars___shared__': '{"1":3,"2":2}',
        });
        final state = await SharedState.open();
        final regular = resolveSteps(config, oracle, oracle.indexOf(mode))[2];
        final moves = _solveAsMoves(oracle, mode, regular.params, _seed);
        final size = oracle.size;
        await _open(t, state, mode, library.path);
        expect(PuzzlesScreen.debugEngine!.size, size);
        await _play(t, mode, moves, firstOnly: true);
        // Открыть и сделать ход — ещё не повод трогать сохранения.
        expect(state.get('${personal}_level___shared__'), '3');
        expect(state.get('${personal}_best___shared__'), '3');
        expect(state.get('${personal}_stars___shared__'), '{"1":3,"2":2}');
      },
    );
  }

  testWidgets(
    'a real standalone Mosaic win is visible for the same trail deal',
    (t) async {
      t.view.physicalSize = const Size(430, 932);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': _profile,
      });
      final state = await SharedState.open();
      const route = '/games/puzzles?mode=Mosaic';
      final binding = trailSources.describe(
        const SudokuTrailStep(route, 1, SudokuTrailTrack.counting),
      );
      final adapter = SudokuTrailSourceProgress(state, [binding]);
      final credit = await t.runAsync(() => sudokuCreditService(state));
      final first = puzzleSizeLadder('Mosaic').first;
      final moves = _solveAsMoves(oracle, 'Mosaic', first.params, first.seed!);
      final practice = tathamSoftEntry('Mosaic')!.phases[1];
      final practiceMoves = _solveAsMoves(oracle, 'Mosaic', practice.params, practice.seed!);
      expect(adapter.starsFor(_profile, binding.source!), 0);
      await _open(t, state, 'Mosaic', library.path, seed: null, waitForBoard: false);
      final demo = find.byKey(const Key('soft-entry-show-move'));
      await _waitFor(t, () => demo.evaluate().isNotEmpty);
      await t.tap(demo);
      await t.pump();
      await t.tap(find.byKey(const Key('soft-entry-continue')));
      await t.pump();
      await _waitFor(t, () => find.byKey(_boardKey).evaluate().isNotEmpty);
      await _play(t, 'Mosaic', practiceMoves);
      expect(adapter.starsFor(_profile, binding.source!), 0,
          reason: 'winning the practice board must not credit the trail');
      await t.tap(find.byKey(const Key('soft-entry-next-phase')));
      await t.pump();
      await _play(t, 'Mosaic', moves);
      expect(PuzzlesScreen.debugEngine!.status, 1);
      expect(adapter.starsFor(_profile, binding.source!), 3);
      await _waitFor(
        t,
        () => credit!.stars(sudokuCreditHub, _profile)[binding.taskId] == 3,
      );
      final plan = SudokuTrailPlan.decode(
        File(SudokuTrailPlan.asset).readAsStringSync(),
      );
      final expanded = (await t.runAsync(() => loadSudokuTrailPlan()))!;
      final position =
          1 + plan.steps.indexWhere((s) => s.taskId == binding.taskId);
      expect(position, greaterThan(SudokuTrailPlan.fixedThrough));
      final order = jsonEncode(
        plan.steps.map((step) => step.toJson()).toList(),
      );
      await state.set(sudokuTrailOrderKey(_profile), order);
      const level = 'psygames_sudoku_level___shared__';
      await state.set(level, '$position');
      GamePreset.clear();
      final resolve = LevelTransition.resolve;
      addTearDown(() => LevelTransition.resolve = resolve);
      LevelTransition.resolve = (target) => target == route
          ? (_) => fail('The game already won must not reopen')
          : null;
      await t.pumpWidget(
        MaterialApp(home: SudokuScreen(state: state, useAuthoredTrail: true)),
      );
      final play = find.byKey(const Key('ladderstep-go'));
      await _waitFor(t, () => play.evaluate().isNotEmpty);
      await t.tap(play);
      await _waitFor(t, () => state.get(level) == '${position + 1}');
      final saved =
          jsonDecode(state.get(sudokuTrailOrderKey(_profile))!) as List;
      expect(saved.take(position), (jsonDecode(order) as List).take(position));
      expect(
        saved,
        expanded
            .orderForProfile(
              previousOrder: plan.steps,
              reached: position,
              initial: TrailDefaultSettings.of('/games/sudoku'),
            )
            .map((step) => step.toJson())
            .toList(),
      );
    },
    skip: !enabled,
  );

  testWidgets(
    'the Sudoku trail credits a real Mosaic win to the ordinary intro',
    (t) async {
      t.view.physicalSize = const Size(430, 932);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      const route = '/games/puzzles?mode=Mosaic';
      final binding = trailSources.describe(
        const SudokuTrailStep(route, 1, SudokuTrailTrack.counting),
      );
      final plan = (await t.runAsync(() => loadSudokuTrailPlan()))!;
      final position =
          1 + plan.steps.indexWhere((s) => s.taskId == binding.taskId);
      final order = jsonEncode(
        plan.steps.map((step) => step.toJson()).toList(),
      );
      const level = 'psygames_sudoku_level___shared__';
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': _profile,
        level: '$position',
        sudokuTrailOrderKey(_profile): order,
      });
      final state = await SharedState.open();
      final adapter = SudokuTrailSourceProgress(state, [binding]);
      final resolve = LevelTransition.resolve;
      addTearDown(() => LevelTransition.resolve = resolve);
      LevelTransition.resolve = (target) => target == route
          ? (state) => PuzzlesScreen(
              state: state,
              mode: 'Mosaic',
              libraryPath: library.path,
            )
          : null;
      final first = sudokuCountingTrailSteps('Mosaic').first;
      final moves = _solveAsMoves(oracle, 'Mosaic', first.params, first.seed!);
      await t.pumpWidget(
        MaterialApp(home: SudokuScreen(state: state, useAuthoredTrail: true)),
      );
      final play = find.byKey(const Key('ladderstep-go'));
      await _waitFor(t, () => play.evaluate().isNotEmpty);
      await t.tap(play);
      await _waitFor(t, () => find.byKey(_boardKey).evaluate().isNotEmpty);
      await t.pumpAndSettle();
      await _play(t, 'Mosaic', moves);
      expect(PuzzlesScreen.debugEngine!.status, 1);
      await t.pump(LevelTransition.closeDelay);
      await _waitFor(t, () => state.get(level) == '${position + 1}');
      expect(adapter.starsFor(_profile, binding.source!), 3);
      final saved =
          jsonDecode(state.get(sudokuTrailOrderKey(_profile))!) as List;
      expect(saved.take(position), (jsonDecode(order) as List).take(position));
    },
    skip: !enabled,
  );
}
