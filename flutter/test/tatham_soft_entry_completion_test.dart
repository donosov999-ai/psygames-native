import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/puzzles/setup_examples.dart';
import 'package:flutter/services.dart';
import 'package:psygames_flutter/games/puzzles/size_ladder.dart';
import 'package:psygames_flutter/shell/aux_action.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _seed = 20261011;
const _profile = 'nzt48';
const _modes = [
  'Towers',
  'Solo',
  'Unequal',
  'Keen',
  'Singles',
  'Filling',
  'Unruly',
  'Undead',
];
const _boardKey = Key('board');

typedef _Move = ({Offset cell, int? digit, bool secondary});

Map<Offset, int> _numbers(PuzzleFrame frame) => {
  for (final t in frame.ops.whereType<OpText>())
    if (int.tryParse(t.text) case final n? when n > 0)
      Offset(t.x.toDouble(), t.y.toDouble()): n,
};

List<_Move> _moves(
  String mode,
  String params,
  PuzzleFrame before,
  PuzzleFrame solved,
) {
  if (mode == 'Unruly' || mode == 'Singles') {
    Offset center(OpRect r) => Offset(r.x + r.w / 2, r.y + r.h / 2);
    final target = {
      for (final r in solved.ops.whereType<OpRect>()) center(r): r.colour,
    };
    return {
      for (final r in before.ops.whereType<OpRect>())
        if ((mode == 'Unruly' &&
                r.colour == 2 &&
                r.w == 31 &&
                r.h == 31 &&
                {3, 6}.contains(target[center(r)])) ||
            (mode == 'Singles' &&
                r.colour == 0 &&
                r.w == 32 &&
                r.h == 32 &&
                target[center(r)] == 3))
          (
            cell: center(r),
            digit: null,
            secondary: mode == 'Unruly' && target[center(r)] == 3,
          ),
    }.toList();
  }
  if (mode == 'Undead') {
    final dimensions = RegExp(r'^(\d+)x(\d+)').firstMatch(params)!;
    final width = int.parse(dimensions[1]!);
    final height = int.parse(dimensions[2]!);
    final field = Rect.fromLTWH(80, 144, 64.0 * width, 64.0 * height);
    return [
      for (final t in solved.ops.whereType<OpText>())
        if (field.contains(Offset(t.x.toDouble(), t.y.toDouble())) &&
            const {'G', 'V', 'Z'}.contains(t.text))
          (
            cell: Offset(t.x.toDouble(), t.y.toDouble()),
            digit: const {'G': 1, 'V': 2, 'Z': 3}[t.text]!,
            secondary: false,
          ),
    ];
  }
  final initial = _numbers(before);
  Offset playable(Offset point) {
    if (mode != 'Towers') return point;
    return Offset(
      78 + 48.0 * ((point.dx - 78) / 48).round(),
      77 + 48.0 * ((point.dy - 77) / 48).round(),
    );
  }

  return {
    for (final entry in _numbers(solved).entries)
      if (initial[entry.key] != entry.value)
        (cell: playable(entry.key), digit: entry.value, secondary: false),
  }.toList();
}

Future<void> _waitFor(
  WidgetTester t,
  bool Function() condition, {
  String Function()? failure,
}) async {
  for (var i = 0; i < 80 && !condition(); i++) {
    await t.pump(const Duration(milliseconds: 75));
    if (i % 5 == 0) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 6)),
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
  bool sized = true,
}) async {
  await t.pumpWidget(const SizedBox());
  await t.pump();
  LevelLadder.newScreen();
  GamePreset.set({'auto': '1', if (sized) 'puzzleSizeLadder': '1'});
  await t.runAsync(() async {
    await t.pumpWidget(
      MaterialApp(
        home: PuzzlesScreen(
          state: state,
          mode: mode,
          libraryPath: path,
          seed: sized ? _seed : null,
        ),
      ),
    );
    await t.pump();
  });
  await _waitFor(t, () => find.byKey(_boardKey).evaluate().isNotEmpty);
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
    await t.tapAt(point);
    await t.pump();
    if (move.digit case final digit?) {
      final button = find.byKey(Key('digit$digit')).hitTestable();
      expect(button, findsOneWidget, reason: '$mode input $digit');
      await t.tap(button);
      await t.pump();
    }
    if (firstOnly && engine.statePos > previous) return;
  }
}

void _enter(TathamEngine engine, _Move move) {
  engine.tap(move.cell.dx.round(), move.cell.dy.round(), right: move.secondary);
  if (move.digit case final digit?) engine.key('0'.codeUnitAt(0) + digit);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final library = File('build/tatham/${TathamEngine.libraryName}').absolute;
  final enabled = const bool.fromEnvironment('PSYGAMES_RUN_TATHAM_SOFT_ENTRY');

  late TathamEngine oracle;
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
  });
  setUp(() {
    LevelResult.effects = false;
    LevelResult.autoAdvance = false;
  });
  tearDown(() {
    GamePreset.clear();
    LevelResult.effects = true;
    LevelResult.autoAdvance = true;
  });

  for (final mode in _modes) {
    testWidgets(
      '$mode: regular level 11 unlocks a playable level 12',
      skip: !enabled,
      (t) async {
        t.view.physicalSize = const Size(430, 932);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final config = PuzzleModes.all[mode]!;
        expect(config.steps, hasLength(12));
        final examples = await t.runAsync(
          () => PuzzleSetupExamples.load(mode, rootBundle),
        );
        final index = oracle.indexOf(mode);
        for (final step in config.steps) {
          expect(
            examples!.forParams(step.previewKey),
            isNotNull,
            reason: step.previewKey,
          );
        }
        final step = config.steps[10];
        expect(oracle.start(index, step.params, step.seed!), isTrue);
        if (mode == 'Undead') oracle.key('a'.codeUnitAt(0));
        final before = PuzzleFrame.parse(oracle.draw());
        expect(oracle.solve(), isTrue);
        final moves = _moves(
          mode,
          step.params,
          before,
          PuzzleFrame.parse(oracle.draw()),
        );
        expect(moves, isNotEmpty);
        expect(oracle.start(index, step.params, step.seed!), isTrue);
        var winningIndex = -1;
        for (final (i, move) in moves.indexed) {
          _enter(oracle, move);
          if (oracle.status == 1) {
            winningIndex = i;
            break;
          }
        }
        expect(winningIndex, isNonNegative);
        final key = 'psygames_${config.levelKey}_level___shared__';
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': _profile,
          key: '11',
        });
        final state = await SharedState.open();
        await _open(t, state, mode, library.path, sized: false);
        final live = PuzzlesScreen.debugEngine!;
        for (final move in moves.take(winningIndex)) {
          _enter(live, move);
        }
        expect(live.status, 0);
        await _play(t, mode, [moves[winningIndex]]);
        expect(live.status, 1);
        final next = find.byKey(const Key('next'));
        await _waitFor(t, () => next.evaluate().isNotEmpty);
        expect(state.get(key), '12');
        await t.tap(next);
        await _waitFor(t, () => live.status == 0);
        await t.pump();
        expect(find.text('12/12'), findsOneWidget);
      },
    );
  }

  for (final mode in _modes) {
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
        final introKey =
            'psygames_${puzzleSizeLevelKey(config.levelKey)}_level___shared__';
        final regularKey = 'psygames_${config.levelKey}_level___shared__';
        final steps = puzzleSizeLadder(mode);
        final oracleIndex = oracle.indexOf(mode);
        final regularParams = resolveSteps(
          config,
          oracle,
          oracleIndex,
        ).first.params;
        // The FFI bridge holds a single global board. Read the answers before
        // mounting the screen, then use only UI input on the live engine.
        List<_Move> solutionMoves(String params) {
          expect(oracle.start(oracleIndex, params, _seed), isTrue);
          if (mode == 'Undead') oracle.key('a'.codeUnitAt(0));
          final before = PuzzleFrame.parse(oracle.draw());
          expect(oracle.solve(), isTrue);
          final moves = _moves(
            mode,
            params,
            before,
            PuzzleFrame.parse(oracle.draw()),
          );
          expect(moves, isNotEmpty);
          return moves;
        }

        final regularMoves = solutionMoves(regularParams);
        final regularSize = oracle.size;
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
        await _open(t, state, mode, library.path);
        for (final (index, step) in steps.indexed) {
          final live = PuzzlesScreen.debugEngine!;
          expect(
            live.size,
            intro[index].size,
            reason: '$mode stage ${index + 1}',
          );
          expect(live.status, 0);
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
              return '$mode ${step.params}: no victory button. Stored step: ${state.get(introKey)}. '
                  'Stars: ${level?.lastSavedWin}. Effects: ${LevelResult.effects}. Results: $result.';
            },
          );
          expect(state.get(introKey), '${math.min(index + 2, steps.length)}');
          if (index + 1 < steps.length) {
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
            await _open(t, state, mode, library.path);
          } else {
            expect(find.text(L.t('sudokuRegularLevels')), findsOneWidget);
            await t.tap(next);
            await t.pump();
            await _waitFor(
              t,
              () => PuzzlesScreen.debugEngine!.status == 0,
              failure: () =>
                  '$mode ${step.params}: victory button did not open the next board',
            );
            expect(state.get(regularKey), anyOf(isNull, '1'));
            expect(PuzzlesScreen.debugEngine!.size, regularSize);
            final previous = PuzzlesScreen.debugEngine!.statePos;
            await _play(t, mode, regularMoves, firstOnly: true);
            expect(PuzzlesScreen.debugEngine!.statePos, greaterThan(previous));
          }
        }
      },
    );
  }
}
