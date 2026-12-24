import 'dart:convert';
import 'dart:io';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/gestures.dart' show kPrimaryButton, kSecondaryButton;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/one_map.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/puzzles/size_ladder.dart';
import 'package:psygames_flutter/games/puzzles/slide_fixed_boards.dart';
import 'package:psygames_flutter/games/puzzles/soft_entry.dart';
import 'package:psygames_flutter/games/sudoku/trail_sources.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/soft_entry_players.dart';

const _profile = 'nzt48';
const _boardKey = Key('board');
const _modes = ['Towers', 'Keen', 'Unequal', 'Solo'];

typedef _Move = ({Offset cell, int? digit, bool secondary});

Map<Offset, int> _numbers(PuzzleFrame frame) => {
  for (final t in frame.ops.whereType<OpText>())
    if (int.tryParse(t.text) case final n? when n > 0)
      Offset(t.x.toDouble(), t.y.toDouble()): n,
};

/// Ходы из кадра ДО в кадр ПОСЛЕ решателя — тот же разбор, что в пробе
/// существующего ввода: координата клетки и цифра, без знания правил игры.
List<_Move> _moves(String mode, PuzzleFrame before, PuzzleFrame solved) {
  Offset playable(Offset point) {
    if (mode != 'Towers') return point;
    return Offset(
      78 + 48.0 * ((point.dx - 78) / 48).round(),
      77 + 48.0 * ((point.dy - 77) / 48).round(),
    );
  }

  final initial = _numbers(before);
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
  String path,
) async {
  await t.pumpWidget(const SizedBox());
  await t.pump();
  LevelLadder.newScreen();
  GamePreset.set(const {'auto': '1'});
  await t.runAsync(() async {
    await t.pumpWidget(
      MaterialApp(
        home: PuzzlesScreen(state: state, mode: mode, libraryPath: path),
      ),
    );
    await t.pump();
  });
}

Future<void> _play(WidgetTester t, String mode, List<_Move> moves) async {
  final surface = find.byKey(_boardKey);
  final paint = find.descendant(
    of: surface,
    matching: find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is PuzzlePainter,
    ),
  );
  final engine = PuzzlesScreen.debugEngine!;
  for (final move in moves) {
    if (engine.status == 1) break;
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
      expect(
        engine.statePos,
        greaterThan(previous),
        reason: '$mode: a real tap must be a real move',
      );
    }
  }
}

void _enter(TathamEngine engine, _Move move) {
  engine.tap(move.cell.dx.round(), move.cell.dy.round(), right: move.secondary);
  if (move.digit case final digit?) engine.key('0'.codeUnitAt(0) + digit);
}

Future<void> _playScript(WidgetTester t, SoftScript script) async {
  final board = find.byKey(_boardKey);
  final paint = find.descendant(
    of: board,
    matching: find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is PuzzlePainter,
    ),
  );
  final engine = PuzzlesScreen.debugEngine!;
  for (final tap in script.taps) {
    if (engine.status == 1) break;
    final p = t.widget<CustomPaint>(paint).painter! as PuzzlePainter;
    final rect = t.getRect(board);
    final map = PuzzleViewport.fit(rect.size, p.engineSize, p.viewport);
    Offset toScreen(Offset at) => rect.topLeft + map.origin + at * map.scale;
    for (var i = 0; i < tap.taps && engine.status != 1; i++) {
      if (tap.at != Offset.zero || tap.digit == null) {
        final gesture = await t.startGesture(
          toScreen(tap.at),
          kind: tap.secondary
              ? PointerDeviceKind.mouse
              : PointerDeviceKind.touch,
          buttons: tap.secondary ? kSecondaryButton : kPrimaryButton,
        );
        if (tap.to case final end?) {
          await gesture.moveTo(toScreen((tap.at + end) / 2));
          await gesture.moveTo(toScreen(end));
        }
        await gesture.up();
      }
      if (tap.digit case final digit?) {
        final button = find.byKey(Key('digit$digit')).hitTestable();
        expect(button, findsOneWidget);
        await t.tap(button);
      }
      await t.pump();
    }
  }
  for (final cursor in script.arrows) {
    if (engine.status == 1) break;
    await t.tap(find.byKey(Key(cursor)).hitTestable());
    await t.pump();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final library = File('build/tatham/${TathamEngine.libraryName}').absolute;
  final enabled = const bool.fromEnvironment('PSYGAMES_RUN_TATHAM_SOFT_ENTRY');

  late TathamEngine oracle;
  setUpAll(() async {
    await L.load('ru');
    await PuzzleModes.load();
    if (!enabled) return;
    expect(
      library.existsSync(),
      isTrue,
      reason: 'run flutter/tool/build_tatham.sh first',
    );
    oracle = TathamEngine.open(library.path);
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

  const secondBatch = [
    'Pegs',
    'Signpost',
    'Inertia',
    'Mines',
    'Mosaic',
    'Pattern',
    'Range',
    'Magnets',
    'Palisade',
    'Light Up',
    'Tents',
    'Rectangles',
    'Guess',
    'Dominosa',
    'Map',
    'Flood',
    'Same Game',
  ];
  for (final mode in secondBatch) {
    testWidgets(
      '$mode: real input completes the training and scored boards',
      skip: !enabled,
      (t) async {
        t.view.physicalSize = const Size(430, 932);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': _profile,
        });
        final plan = tathamSoftEntry(mode)!;
        final player = softEntryPlayer(mode);
        final practice = player.moves(
          oracle,
          plan.phases[1].params,
          plan.phases[1].seed!,
        );
        final scored = player.moves(
          oracle,
          plan.scored.params,
          plan.scored.seed!,
        );
        final state = await SharedState.open();
        await _open(t, state, mode, library.path);
        final demo = find.byKey(const Key('soft-entry-show-move'));
        await _waitFor(t, () => demo.evaluate().isNotEmpty);
        await t.tap(demo);
        await t.pump();
        await t.tap(find.byKey(const Key('soft-entry-continue')));
        await _waitFor(t, () => find.byKey(_boardKey).evaluate().isNotEmpty);
        await _playScript(t, practice);
        expect(PuzzlesScreen.debugEngine!.status, 1, reason: '$mode practice');
        expect(state.get(plan.doneKey(_profile)), isNull);
        final next = find.byKey(const Key('soft-entry-next-phase'));
        await _waitFor(t, () => next.evaluate().isNotEmpty);
        await t.tap(next);
        await t.pump();
        await _waitFor(t, () => PuzzlesScreen.debugEngine!.status == 0);
        await _playScript(t, scored);
        expect(PuzzlesScreen.debugEngine!.status, 1, reason: '$mode scored');
        await _waitFor(t, () => state.get(plan.doneKey(_profile)) == '1');
      },
    );
  }

  const remaining = [
    'Slide',
    'Sokoban',
    'Net',
    'Netslide',
    'Twiddle',
    'Cube',
    'Flip',
    'Sixteen',
    'Fifteen',
    'Untangle',
    'Loopy',
    'Pearl',
    'Bridges',
    'Train Tracks',
    'Galaxies',
    'Slant',
    'Black Box',
    'Singles',
    'Filling',
    'Undead',
    'Unruly',
  ];
  for (final mode in remaining) {
    testWidgets(
      '$mode: both deals open and the practice board resumes uncredited',
      skip: !enabled,
      (t) async {
        t.view.physicalSize = const Size(390, 844);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': _profile,
        });
        final plan = tathamSoftEntry(mode)!;
        final index = oracle.indexOf(mode);
        for (final phase in plan.phases.skip(1)) {
          final snapshot = mode == 'Slide'
              ? authoredSlideSnapshot(phase.params, phase.seed!)
              : null;
          expect(
            snapshot == null
                ? oracle.start(index, phase.params, phase.seed!)
                : oracle.restoreGame(index, snapshot),
            isTrue,
            reason: '$mode ${phase.kind}',
          );
          expect(oracle.status, 0, reason: '$mode should start unsolved');
        }
        final state = await SharedState.open();
        await _open(t, state, mode, library.path);
        final demo = find.byKey(const Key('soft-entry-show-move'));
        await _waitFor(t, () => demo.evaluate().isNotEmpty);
        await t.tap(demo);
        await t.pump();
        await t.tap(find.byKey(const Key('soft-entry-continue')));
        await _waitFor(t, () => find.byKey(_boardKey).evaluate().isNotEmpty);
        final snapshot = PuzzlesScreen.debugEngine!.saveGame();
        expect(snapshot, isNotNull);
        await _open(t, state, mode, library.path);
        await _waitFor(t, () => find.byKey(_boardKey).evaluate().isNotEmpty);
        expect(
          PuzzlesScreen.debugEngine!.saveGame(),
          snapshot,
          reason: '$mode restored exact deal',
        );
        expect(state.get(plan.doneKey(_profile)), isNull);
        expect(
          find.byKey(const Key('soft-entry-practice-caption')),
          findsOneWidget,
        );
      },
    );
  }

  group('soft entry catalog contract', () {
    test(
      'four pilot modes: demo → practice → scored, pinned and versioned',
      () {
        for (final mode in _modes) {
          final plan = tathamSoftEntry(mode)!;
          expect(plan.version, tathamSoftEntryVersion);
          expect(plan.phases.map((p) => p.kind), [
            SoftEntryPhaseKind.demo,
            SoftEntryPhaseKind.practice,
            SoftEntryPhaseKind.scored,
          ], reason: mode);
          final demo = plan.phases[0].demo!;
          expect(demo.cells.length, 2);
          expect(demo.cells[0].length, 2);
          expect(demo.cells[1].length, 2);
          expect(
            demo.cells[demo.target.row][demo.target.col],
            isNull,
            reason: '$mode: the shown move is exactly one empty cell',
          );
          expect(demo.answer, greaterThan(0));
          for (final phase in plan.phases.skip(1)) {
            expect(phase.params, isNotEmpty, reason: mode);
            expect(phase.seed, isNotNull, reason: '$mode: deal must be pinned');
            expect(phase.ruleKey, isNotEmpty, reason: mode);
          }
        }
        // Путь «Небоскрёбов», «Клеток с арифметикой» и «Неравенств»: учебный
        // фрагмент 2×2 → самостоятельная 3×3 → посильная зачётная 4×4. У
        // «Судоку Тэтхэма» минимальное честное поле — 4×4 (пресет `2x2db`).
        for (final mode in ['Towers', 'Keen', 'Unequal']) {
          final plan = tathamSoftEntry(mode)!;
          expect(plan.phases[1].params, '3de', reason: mode);
          expect(plan.phases[2].params, '4de', reason: mode);
          expect(plan.phases[1].seed, isNot(plan.phases[2].seed));
        }
        final solo = tathamSoftEntry('Solo')!;
        expect(solo.phases[1].params, '2x2db');
        expect(solo.phases[2].params, '2x2db');
        expect(solo.phases[1].seed, isNot(solo.phases[2].seed));
        expect(solo.stepOf(solo.phases[1]).title, '4×4');
        expect(tathamSoftEntry('not-a-mode'), isNull);
      },
    );

    test('scored deals are pinned in the size ladder and prove the source', () {
      for (final mode in _modes) {
        final plan = tathamSoftEntry(mode)!;
        final first = puzzleSizeLadder(mode).first;
        expect(first.params, plan.scored.params, reason: mode);
        expect(first.seed, plan.scored.seed, reason: '$mode: pinned deal');
        expect(
          tathamIntroSource(
            PuzzleModes.all[mode]!,
            plan.scored.params,
            plan.scored.seed,
          ),
          isNotNull,
          reason: '$mode: scored win must credit the exact source',
        );
      }
    });

    test('every catalog rule key is bundled in all twelve dictionaries', () {
      const locales = [
        'ru',
        'en',
        'es',
        'de',
        'zh',
        'hi',
        'pt',
        'fr',
        'it',
        'ja',
        'ko',
        'ar',
      ];
      final dicts = {
        for (final code in locales)
          code: jsonDecode(
            File('assets/l10n/$code.json').readAsStringSync(),
          ) as Map<String, dynamic>,
      };
      final keys = <String>{
        'softEntryDemoTitle',
        'softEntryShowMove',
        'softEntryContinue',
        'softEntryPracticeCaption',
        for (final mode in _modes)
          ...tathamSoftEntry(mode)!.phases.map((p) => p.ruleKey),
      };
      for (final key in keys) {
        for (final code in locales) {
          expect(
            dicts[code]!.containsKey(key),
            isTrue,
            reason: '$code missing $key',
          );
        }
      }
    });
  });

  group('soft entry phases on the real engine', skip: !enabled, () {
    List<_Move> winningMoves(String mode, SoftEntryPhase phase) {
      final index = oracle.indexOf(mode);
      expect(oracle.start(index, phase.params, phase.seed!), isTrue);
      final before = PuzzleFrame.parse(oracle.draw());
      expect(oracle.solve(), isTrue, reason: '$mode ${phase.params}');
      final moves = _moves(mode, before, PuzzleFrame.parse(oracle.draw()));
      expect(moves, isNotEmpty, reason: '$mode ${phase.params}');
      expect(oracle.start(index, phase.params, phase.seed!), isTrue);
      for (final (at, move) in moves.indexed) {
        _enter(oracle, move);
        if (oracle.status == 1) return moves.take(at + 1).toList();
      }
      fail('$mode ${phase.params}: could not compute a winning sequence');
    }

    for (final mode in _modes) {
      testWidgets('$mode: demo, practice without credit, one scored win', (
        t,
      ) async {
        t.view.physicalSize = const Size(430, 932);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': _profile,
        });
        final plan = tathamSoftEntry(mode)!;
        final config = PuzzleModes.all[mode]!;
        final progressKey =
            'psygames_${puzzleSizeLevelKey(config.levelKey)}_level___shared__';
        // Мост FFI держит одну доску: ходы считаем ДО монтирования экрана.
        final practice = winningMoves(mode, plan.phases[1]);
        final practiceSize = oracle.size;
        final scored = winningMoves(mode, plan.phases[2]);
        final scoredSize = oracle.size;

        final state = await SharedState.open();
        await _open(t, state, mode, library.path);

        // 1. Показ одного хода: доски нет, номер и сохранения не тронуты.
        await _waitFor(
          t,
          () => find
              .byKey(const Key('soft-entry-demo-title'))
              .evaluate()
              .isNotEmpty,
          failure: () => '$mode: demo panel did not open',
        );
        expect(find.byKey(_boardKey), findsNothing, reason: '$mode demo');
        expect(state.get(progressKey), isNull, reason: '$mode demo');
        expect(find.text('1/${puzzleOneMap(mode, config.steps).length}'), findsOneWidget, reason: '$mode demo HUD');

        // 2. Реальное касание: показать ход — ответ появился.
        final demo = plan.phases[0].demo!;
        final cell = find.byKey(
          Key('soft-demo-cell-${demo.target.row}-${demo.target.col}'),
        );
        await _waitFor(
          t,
          () => find
              .byKey(const Key('soft-entry-show-move'))
              .evaluate()
              .isNotEmpty,
        );
        await t.tap(find.byKey(const Key('soft-entry-show-move')));
        await t.pump();
        expect(
          find.descendant(of: cell, matching: find.text('${demo.answer}')),
          findsOneWidget,
          reason: '$mode: shown move',
        );
        expect(state.get(progressKey), isNull, reason: '$mode shown move');

        // 3. «Дальше» — самостоятельная тренировочная доска.
        await t.tap(find.byKey(const Key('soft-entry-continue')));
        await _waitFor(
          t,
          () => find.byKey(_boardKey).evaluate().isNotEmpty,
          failure: () => '$mode: practice board did not open',
        );
        var live = PuzzlesScreen.debugEngine!;
        expect(live.size, practiceSize, reason: '$mode practice size');
        expect(
          find.byKey(const Key('soft-entry-practice-caption')),
          findsOneWidget,
        );
        await _play(t, mode, practice);
        expect(live.status, 1, reason: '$mode: practice solved by real taps');
        await _waitFor(
          t,
          () => find
              .byKey(const Key('soft-entry-next-phase'))
              .evaluate()
              .isNotEmpty,
          failure: () => '$mode: practice continue did not appear',
        );
        // Подготовка не даёт исхода: ни уровня, ни звёзд, ни «Следующая ступень».
        expect(state.get(progressKey), isNull, reason: '$mode prep credit');
        expect(
          find.byKey(const Key('next')),
          findsNothing,
          reason: '$mode: prep must not award a scored result',
        );
        expect(state.get(plan.doneKey(_profile)), isNull);

        // 4. Зачётная доска: один исход — уровень, звёзды, «Дальше».
        await t.tap(find.byKey(const Key('soft-entry-next-phase')));
        await _waitFor(
          t,
          () =>
              PuzzlesScreen.debugEngine!.status == 0 &&
              find.byKey(_boardKey).evaluate().isNotEmpty,
          failure: () => '$mode: scored board did not open',
        );
        live = PuzzlesScreen.debugEngine!;
        expect(live.size, scoredSize, reason: '$mode scored size');
        await _play(t, mode, scored);
        expect(live.status, 1, reason: '$mode: scored solved by real taps');
        await _waitFor(
          t,
          () => find.byKey(const Key('next')).evaluate().isNotEmpty,
          failure: () => '$mode: scored win did not produce the one result',
        );
        expect(
          state.get(progressKey),
          '2',
          reason: '$mode: exactly one credit',
        );
        expect(state.get(plan.doneKey(_profile)), '1');
        expect(find.text('1/${puzzleOneMap(mode, config.steps).length}'), findsOneWidget, reason: '$mode scored HUD');
      });

      testWidgets('$mode: cold restart restores phase, deal and moves', (
        t,
      ) async {
        t.view.physicalSize = const Size(430, 932);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': _profile,
        });
        final plan = tathamSoftEntry(mode)!;
        final practice = winningMoves(mode, plan.phases[1]);
        final practiceSize = oracle.size;

        var state = await SharedState.open();
        await _open(t, state, mode, library.path);
        await _waitFor(
          t,
          () =>
              find
                  .byKey(const Key('soft-entry-continue'))
                  .evaluate()
                  .isNotEmpty ||
              find
                  .byKey(const Key('soft-entry-show-move'))
                  .evaluate()
                  .isNotEmpty,
          failure: () => '$mode: demo did not open',
        );
        await t.tap(find.byKey(const Key('soft-entry-show-move')));
        await t.pump();
        await t.tap(find.byKey(const Key('soft-entry-continue')));
        await _waitFor(t, () => find.byKey(_boardKey).evaluate().isNotEmpty);
        // Один настоящий ход, потом уход.
        await _play(t, mode, practice.take(1).toList());
        final live = PuzzlesScreen.debugEngine!;
        final saved = live.saveGame();
        expect(saved, isNotNull);
        expect(live.status, 0);

        // Холодный перезапуск: та же фаза, та же раздача, тот же ход.
        await t.pumpWidget(const SizedBox());
        await t.pump();
        state = await SharedState.open();
        await _open(t, state, mode, library.path);
        await _waitFor(
          t,
          () => find.byKey(_boardKey).evaluate().isNotEmpty,
          failure: () => '$mode: resume did not bring the practice board back',
        );
        expect(
          find.byKey(const Key('soft-entry-demo-title')),
          findsNothing,
          reason: '$mode: resume must not fall back to the demo',
        );
        final restored = PuzzlesScreen.debugEngine!;
        expect(restored.size, practiceSize);
        expect(restored.saveGame(), saved, reason: '$mode: exact deal+move');
        // Доигрываем ту же раздачу — это и есть повтор той же доски.
        await _play(t, mode, practice.skip(1).toList());
        expect(restored.status, 1, reason: '$mode: resumed deal wins');
      });

      testWidgets('$mode: existing progress and done marker skip the entry', (
        t,
      ) async {
        t.view.physicalSize = const Size(430, 932);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final plan = tathamSoftEntry(mode)!;
        final config = PuzzleModes.all[mode]!;
        final progressKey =
            'psygames_${puzzleSizeLevelKey(config.levelKey)}_level___shared__';
        // Доказанно освоивший: уровень введения 3 — доска сразу, без фаз.
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': _profile,
          progressKey: '3',
        });
        final index = oracle.indexOf(mode);
        final steps = puzzleSizeLadder(mode);
        expect(oracle.start(index, steps[2].params, 20261221), isTrue);
        final thirdSize = oracle.size;

        var state = await SharedState.open();
        await _open(t, state, mode, library.path);
        await _waitFor(t, () => find.byKey(_boardKey).evaluate().isNotEmpty);
        expect(find.byKey(const Key('soft-entry-demo-title')), findsNothing);
        expect(PuzzlesScreen.debugEngine!.size, thirdSize);
        final map = puzzleOneMap(mode, config.steps);
        final third = 1 + map.indexWhere((e) => e.size && e.level == 3);
        expect(find.text('$third/${map.length}'), findsOneWidget);

        // Отметка освоения: вход не повторяется даже с первой ступенью.
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': _profile,
          plan.doneKey(_profile): '1',
        });
        state = await SharedState.open();
        await _open(t, state, mode, library.path);
        await _waitFor(t, () => find.byKey(_boardKey).evaluate().isNotEmpty);
        expect(find.byKey(const Key('soft-entry-demo-title')), findsNothing);
        expect(find.text('1/${puzzleOneMap(mode, config.steps).length}'), findsOneWidget);
      });
    }

    testWidgets('transit skip defers the whole mechanic without a victory', (
      t,
    ) async {
      t.view.physicalSize = const Size(430, 932);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': _profile,
      });
      final plan = tathamSoftEntry('Towers')!;
      final config = PuzzleModes.all['Towers']!;
      final progressKey =
          'psygames_${puzzleSizeLevelKey(config.levelKey)}_level___shared__';
      final state = await SharedState.open();
      final host = LevelLadder(
        gameId: 'soft_skip_host',
        store: MemoryLevelStore(),
        maxLevel: 10,
      );
      await host.load();
      TransitOutcome? outcome;
      LevelLadder.newScreen();
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => FilledButton(
              key: const Key('launch-transit'),
              onPressed: () async {
                outcome = await LevelTransition.play(
                  context,
                  state: state,
                  host: host,
                  step: const LadderTransit(
                    game: '/games/puzzles?mode=Towers',
                    gameLevel: 1,
                    taskId: 'soft-entry-test/towers',
                    sudokuTrailIntro: true,
                  ),
                  buildGuest: (state) => PuzzlesScreen(
                    state: state,
                    mode: 'Towers',
                    libraryPath: library.path,
                  ),
                  skipAction: () {},
                );
              },
              child: const Text('go'),
            ),
          ),
        ),
      );
      await t.tap(find.byKey(const Key('launch-transit')));
      await _waitFor(
        t,
        () => find
            .byKey(const Key('soft-entry-demo-title'))
            .evaluate()
            .isNotEmpty,
        failure: () => 'transit did not open the soft entry demo',
      );
      final skip = find.byKey(
        const Key('warmup-skip-step'),
        skipOffstage: false,
      );
      await _waitFor(
        t,
        () => skip.evaluate().isNotEmpty,
        failure: () => 'skip is not available inside the soft entry',
      );
      await t.tap(skip);
      await _waitFor(t, () => outcome != null);
      expect(outcome, TransitOutcome.skipped);
      // Пропуск — без победы: уровень, звёзды, освоение и доска не записаны.
      expect(host.level, 1);
      expect(state.get(progressKey), isNull);
      expect(state.get(plan.doneKey(_profile)), isNull);
      expect(find.byKey(const Key('next')), findsNothing);
    });
  });
}
