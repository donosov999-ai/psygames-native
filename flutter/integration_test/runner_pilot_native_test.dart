import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/runner/goods_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/sudoku_gate_board.dart';
import 'package:psygames_flutter/games/runner/water_runner.dart';
import 'package:psygames_flutter/games/sudoku/levels.dart';
import 'package:psygames_flutter/runner_pilot_preview.dart';
import 'package:psygames_flutter/shell/answer_feedback.dart';
import 'package:psygames_flutter/shell/game_effect_audio.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder key(String value) => find.byKey(ValueKey(value));

class _PlaybackWitness implements GameSoundBackend {
  _PlaybackWitness(this.played);
  final List<GameSound> played;
  final _native = FlameSoundBackend();

  @override
  Future<void> play(
    GameSound sound,
    double volume,
    bool Function() current,
  ) async {
    if (!current()) return;
    await _native.play(sound, volume, current);
    if (current()) played.add(sound);
  }

  @override
  Future<void> stop() => _native.stop();
  @override
  Future<void> dispose() => _native.dispose();
}

Future<void> until(
  WidgetTester tester,
  Finder finder, {
  int seconds = 18,
}) async {
  final clock = Stopwatch()..start();
  while (finder.evaluate().isEmpty && clock.elapsed.inSeconds < seconds) {
    await tester.pump(const Duration(milliseconds: 75));
  }
  expect(finder, findsOneWidget);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('native Water Sort accepts two gates and solves the real board', (
    tester,
  ) async {
    await L.load('ru');
    final run = WaterRunner(await WaterRunner.loadLevel())..resume();
    await tester.pumpWidget(const RunnerPilotPreview());
    await tester.ensureVisible(key('preview-water'));
    await tester.tap(key('preview-water').hitTestable());
    await until(tester, key('nr-road-3d'));
    await until(tester, key('runner-pilot-start').hitTestable());
    await tester.tap(key('runner-pilot-start').hitTestable());
    await until(tester, key('runner-water-board'));

    Future<void> pourThrough(int from, int to, {bool wrong = false}) async {
      if (from != run.source) {
        await tester.tap(key('runner-water-source-$from'));
        await tester.pump();
        run.selectSource(from);
      }
      if (!run.targets.contains(to)) {
        await tester.tap(key('runner-water-cycle'));
        await tester.pump();
        run.cycleGates();
      }
      final lane = run.targets.indexOf(to);
      expect(lane, isNonNegative);
      await tester.tap(key('runner-pilot-lane-$lane'));
      final row = run.road.nextRow;
      run.choose(lane);
      for (var ticks = 0; ticks < 85 && run.road.nextRow == row; ticks++) {
        run.advance(.1);
      }
      expect(run.road.nextRow, row + 1);
      if (wrong) {
        await until(tester, key('runner-cue-gateWrong'));
        expect(key('runner-water-poured'), findsNothing);
      } else if (run.phase == RunnerPhase.passed) {
        await until(tester, find.text(L.t('runnerPilotPassed')));
      } else {
        final label =
            '${WaterRunner.tubeName(from)} → ${WaterRunner.tubeName(to)}'
            ' · ${L.t('runnerWaterPoured')} ${run.lastPour!.amount}';
        await until(tester, find.text(label));
      }
    }

    await pourThrough(0, 1, wrong: true);
    await pourThrough(0, 3);
    await tester.tap(key('runner-water-undo'));
    await tester.pump();
    run.undoPour();
    expect(key('runner-water-poured'), findsNothing);
    for (final (from, to) in [
      (0, 4),
      (1, 0),
      (1, 4),
      (2, 1),
      (2, 4),
      (0, 2),
      (0, 1),
      (0, 2),
    ]) {
      await pourThrough(from, to);
    }
    expect(find.text('3/3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('native Goods Sort keeps missed cargo and clears real shelves', (
    tester,
  ) async {
    await L.load('ru');
    final expected = GoodsRunner(await loadGoodsRunnerLevel())..resume();
    await tester.pumpWidget(const RunnerPilotPreview());
    await tester.ensureVisible(key('preview-goods'));
    await tester.tap(key('preview-goods').hitTestable());
    await until(tester, key('nr-road-3d'));
    await until(tester, key('runner-pilot-start').hitTestable());
    await tester.tap(key('runner-pilot-start').hitTestable());
    await until(tester, key('runner-goods-board'));

    final initialCargo = key('runner-goods-cargo-${expected.cargo!.type}');
    expect(initialCargo, findsOneWidget);
    await tester.tap(
      key('runner-pilot-lane-${(expected.question!.correctLane + 1) % 3}'),
    );
    await until(tester, key('runner-cue-gateWrong'));
    expect(initialCargo, findsOneWidget);
    expect(find.text('0/4'), findsOneWidget);

    for (var i = 1; i <= 4; i++) {
      final lane = expected.question!.correctLane;
      expect(
        key(
          'runner-goods-shelf-${GoodsRunner.shelfName(expected.shelves[lane])}',
        ),
        findsOneWidget,
      );
      await tester.tap(key('runner-pilot-lane-$lane'));
      // Compute the next station using the same authored board rules, while
      // the native flow progresses only via actual taps and the road clock.
      final station = expected.road.nextRow;
      expected.choose(lane);
      for (
        var frame = 0;
        frame < 85 && expected.road.nextRow == station;
        frame++
      ) {
        expected.advance(.1);
      }
      expect(expected.road.nextRow, station + 1);
      await until(tester, find.text('$i/4'));
    }
    await until(tester, find.text(L.t('runnerPilotPassed')));
    expect(expected.board.isCleared, isTrue);
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('native Sudoku uses live cells on the continuous 3D road', (
    tester,
  ) async {
    await L.load('ru');
    final source = (await SudokuLevels.load()).boardFor(5, seed: 29)!;
    final board = SudokuGateBoard(source);
    await tester.pumpWidget(const RunnerPilotPreview());
    await tester.tap(key('preview-sudoku'));
    await until(tester, key('nr-road-3d'));
    await until(tester, key('runner-pilot-start').hitTestable());
    await tester.tap(key('runner-pilot-start').hitTestable());
    await until(tester, key('runner-sudoku-board'));
    final first = board.current!;
    final wrong = (board.correctLane(first) + 1) % 3;
    await tester.tap(key('runner-pilot-lane-$wrong'));
    await until(tester, key('runner-cue-gateWrong'));
    expect(find.text('0/${source.blanks}'), findsOneWidget);
    board.cross(token: first.token, lane: wrong);
    final next = board.current!;
    final correct = board.correctLane(next);
    final cell = next.lanes[correct];
    final coord = '${String.fromCharCode(65 + cell.col)}${cell.row + 1}';
    await tester.tap(key('runner-pilot-lane-$correct'));
    await until(tester, key('runner-cue-gateCorrect'));
    expect(find.text('1/${source.blanks}'), findsOneWidget);
    expect(
      find.descendant(
        of: key('runner-sudoku-cell-$coord'),
        matching: find.text('${next.digit}'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip(L.t('runnerPilotPause')));
    await until(tester, find.text(L.t('runnerPilotResume')));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'native iOS/Android: gates, native audio, pickup feedback and generated Sprint',
    (tester) async {
      await L.load('ru');
      SharedPreferences.setMockInitialValues({
        'psygames_sound_enabled': 'true',
      });
      final state = SharedState(await SharedPreferences.getInstance());
      final played = <GameSound>[];
      final previous = AnswerFeedback.backendFactory;
      AnswerFeedback.backendFactory = () => _PlaybackWitness(played);
      addTearDown(() {
        AnswerFeedback.backendFactory = previous;
        state.dispose();
      });
      await tester.pumpWidget(RunnerPilotPreview(state: state));
      await tester.tap(key('preview-vocabulary'));
      await until(tester, key('nr-road-3d'));
      await until(tester, key('runner-pilot-start'));
      await tester.tap(key('runner-pilot-start').hitTestable());
      await until(tester, key('runner-pilot-lane-0'));
      expect(find.text('Яблоко'), findsOneWidget);
      await tester.tap(key('runner-pilot-lane-0'));
      await until(tester, find.text('✓ Apple'));
      expect(find.text('Книга'), findsOneWidget);
      await tester.tap(find.byTooltip(L.t('runnerPilotPause')));
      await until(tester, find.text(L.t('runnerPilotResume')));
      expect(find.text('1/3'), findsOneWidget);
      await tester.tap(key('runner-pilot-start').hitTestable());
      await until(tester, key('runner-pilot-lane-1'));
      await tester.tap(key('runner-pilot-lane-1'));
      await until(tester, find.text('✓ Book'));
      expect(find.text('Окно'), findsOneWidget);
      await tester.tap(key('runner-pilot-lane-2'));
      await until(tester, find.text(L.t('runnerPilotPassed')));
      expect(find.text('3/3'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip(L.t('back')));
      await until(tester, key('preview-flight').hitTestable());
      await tester.tap(key('preview-flight'));
      await until(tester, key('runner-flight-3d'));
      await until(tester, key('runner-pilot-start').hitTestable());
      await tester.tap(key('runner-pilot-start').hitTestable());
      await until(tester, key('orbit-glyph-diamond'));
      expect(key('runner-pilot-fire'), findsNothing);
      await until(
        tester,
        find.descendant(
          of: key('orbit-points'),
          matching: find.text(' 1'),
          matchRoot: true,
        ),
      );
      final field = tester.getRect(key('runner-pilot-steering'));
      final margin = (field.height * .1).clamp(0.0, 70.0);
      await tester.tapAt(
        Offset(
          field.center.dx - field.width * (2.65 / SpaceRun.maxX) / 2,
          field.center.dy -
              (field.height - 2 * margin) * (.8 / SpaceRun.maxY) / 2,
        ),
      );
      await until(tester, key('orbit-glyph-ring'));
      expect(tester.widget<Text>(key('orbit-gate-score')).data, '1/3');
      await until(tester, key('runner-cue-gateCorrect'));
      // Stay aligned until the gold pickup following the first arch.
      await until(
        tester,
        find.descendant(
          of: key('orbit-points'),
          matching: find.text(' 4'),
          matchRoot: true,
        ),
      );
      await until(tester, key('runner-cue-pointsPickup'));
      await tester.tapAt(
        Offset(
          field.center.dx,
          field.center.dy -
              (field.height - 2 * margin) * (1.02 / SpaceRun.maxY) / 2,
        ),
      );
      await until(tester, key('orbit-glyph-triangle'));
      expect(tester.widget<Text>(key('orbit-gate-score')).data, '2/3');
      expect(played, containsAll([GameSound.correct, GameSound.transfer]));
      await tester.tap(find.byTooltip(L.t('runnerPilotPause')));
      await until(tester, find.text(L.t('runnerPilotResume')));

      await tester.tap(find.byTooltip(L.t('back')));
      await until(tester, key('preview-sprint').hitTestable());
      await tester.tap(key('preview-sprint').hitTestable());
      await until(tester, key('runner-pilot-start').hitTestable());
      await tester.tap(key('runner-pilot-start').hitTestable());
      await until(tester, key('runner-pilot-lane-0'));
      final expression = tester.widget<Text>(key('runner-pilot-prompt')).data!;
      final terms = RegExp(r'^([0-9]+) ([+−-]) ([0-9]+) = [?]$')
          .firstMatch(expression)!;
      final a = int.parse(terms[1]!);
      final b = int.parse(terms[3]!);
      final answer = terms[2] == '+' ? a + b : a - b;
      final choice = find.ancestor(
        of: find.text('$answer'),
        matching: find.byType(OutlinedButton),
      );
      expect(choice, findsOneWidget);
      await tester.tap(choice);
      await until(tester, key('runner-cue-gateCorrect'));
      expect(find.text('1/16'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
