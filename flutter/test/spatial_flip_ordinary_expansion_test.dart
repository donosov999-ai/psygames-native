import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _extension = [
  (
    params: '6x6r',
    seed: 229,
    width: 6,
    taps: [0, 5, 8, 10, 11, 12, 13, 15, 17, 18, 23, 25, 27, 28, 29, 30, 31, 34],
  ),
  (
    params: '6x6r',
    seed: 291,
    width: 6,
    taps: [
      0,
      1,
      3,
      4,
      5,
      9,
      11,
      12,
      13,
      14,
      15,
      18,
      24,
      27,
      29,
      30,
      31,
      34,
      35,
    ],
  ),
  (
    params: '6x6r',
    seed: 221,
    width: 6,
    taps: [
      3,
      4,
      5,
      6,
      8,
      9,
      11,
      12,
      16,
      17,
      19,
      22,
      23,
      24,
      25,
      26,
      31,
      32,
      34,
      35,
    ],
  ),
  (
    params: '6x6r',
    seed: 248,
    width: 6,
    taps: [
      0,
      2,
      5,
      7,
      10,
      11,
      12,
      13,
      15,
      17,
      18,
      21,
      23,
      25,
      26,
      28,
      29,
      30,
      33,
      34,
      35,
    ],
  ),
  (
    params: '6x6r',
    seed: 57,
    width: 6,
    taps: [
      1,
      2,
      4,
      5,
      7,
      10,
      11,
      12,
      14,
      16,
      17,
      19,
      21,
      22,
      23,
      24,
      25,
      26,
      28,
      31,
      32,
      35,
    ],
  ),
  (
    params: '6x6r',
    seed: 159,
    width: 6,
    taps: [
      0,
      1,
      2,
      3,
      4,
      5,
      7,
      9,
      10,
      12,
      13,
      14,
      16,
      17,
      19,
      22,
      24,
      26,
      27,
      28,
      30,
      32,
      33,
    ],
  ),
  (
    params: '6x7r',
    seed: 224,
    width: 6,
    taps: [
      0,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      11,
      12,
      13,
      14,
      16,
      18,
      22,
      23,
      25,
      27,
      30,
      33,
      38,
      40,
      41,
    ],
  ),
  (
    params: '6x7r',
    seed: 313,
    width: 6,
    taps: [
      1,
      2,
      3,
      5,
      7,
      8,
      11,
      12,
      13,
      14,
      15,
      17,
      18,
      20,
      21,
      22,
      24,
      25,
      27,
      28,
      29,
      31,
      32,
      33,
      41,
    ],
  ),
  (
    params: '6x7r',
    seed: 121,
    width: 6,
    taps: [
      0,
      1,
      2,
      3,
      6,
      7,
      8,
      9,
      10,
      11,
      13,
      19,
      20,
      22,
      24,
      25,
      26,
      27,
      28,
      31,
      32,
      33,
      34,
      35,
      36,
      39,
    ],
  ),
  (
    params: '6x7r',
    seed: 188,
    width: 6,
    taps: [
      1,
      4,
      5,
      9,
      10,
      11,
      12,
      13,
      15,
      16,
      17,
      18,
      20,
      23,
      24,
      25,
      26,
      27,
      28,
      30,
      32,
      34,
      35,
      36,
      38,
      39,
      40,
    ],
  ),
  (
    params: '7x7r',
    seed: 261,
    width: 7,
    taps: [
      1,
      2,
      3,
      4,
      6,
      9,
      10,
      11,
      12,
      15,
      16,
      17,
      18,
      19,
      21,
      29,
      31,
      32,
      36,
      37,
      38,
      39,
      41,
      42,
      43,
      44,
      46,
      48,
    ],
  ),
  (
    params: '7x7r',
    seed: 259,
    width: 7,
    taps: [
      1,
      2,
      3,
      8,
      10,
      11,
      12,
      14,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      25,
      26,
      28,
      30,
      31,
      34,
      36,
      37,
      38,
      41,
      42,
      45,
      46,
      47,
    ],
  ),
  (
    params: '7x7r',
    seed: 276,
    width: 7,
    taps: [
      1,
      2,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      14,
      15,
      16,
      19,
      20,
      23,
      24,
      26,
      27,
      28,
      29,
      30,
      32,
      33,
      36,
      37,
      40,
      43,
      46,
      48,
    ],
  ),
  (
    params: '7x7r',
    seed: 72,
    width: 7,
    taps: [
      0,
      1,
      3,
      5,
      6,
      8,
      9,
      10,
      12,
      14,
      15,
      18,
      19,
      20,
      21,
      22,
      24,
      27,
      30,
      31,
      32,
      33,
      36,
      37,
      38,
      39,
      41,
      42,
      43,
      44,
      46,
      47,
    ],
  ),
];

void main() {
  test(
    'Flip exposes 20 ordinary levels and preserves every saved preset slot',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await PuzzleModes.load();
      final engine = TathamEngine.open(
        '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}',
      );
      final index = engine.indexOf('Flip');
      final original = engine.presetsOf(index);
      final steps = resolveSteps(PuzzleModes.all['Flip']!, engine, index);

      expect(original, hasLength(6));
      expect(steps, hasLength(20));
      for (final (i, old) in original.indexed) {
        expect(steps[i].params, old.params);
        expect(steps[i].title, old.name);
        expect(steps[i].seed, isNull);
      }

      var previous = 0;
      for (final (i, fixture) in _extension.indexed) {
        final step = steps[original.length + i];
        final label = 'level ${original.length + i + 1}';
        expect(step.params, fixture.params, reason: label);
        expect(step.seed, fixture.seed, reason: label);
        expect(fixture.taps.length, greaterThan(previous), reason: label);
        previous = fixture.taps.length;
        expect(engine.start(index, step.params, step.seed!), isTrue);
        expect(engine.status, 0, reason: label);
        final tile = engine.size.w ~/ (fixture.width + 1);
        for (final cell in fixture.taps) {
          engine.tap(
            (cell % fixture.width + 1) * tile,
            (cell ~/ fixture.width + 1) * tile,
          );
        }
        expect(engine.status, 1, reason: label);
      }
    },
  );

  testWidgets(
    'Flip opens saved level 19 and advances to 20 on a 312 px screen',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(312, 730);
      addTearDown(tester.view.reset);
      final oldClock = gameWallMs;
      gameWallMs = () => tester.binding.clock.now().millisecondsSinceEpoch;
      final oldEffects = LevelResult.effects;
      LevelResult.effects = true;
      final reports = <Map<String, dynamic>>[];
      SessionReport.sink = (body) async {
        reports.add(jsonDecode(body) as Map<String, dynamic>);
      };
      addTearDown(() {
        gameWallMs = oldClock;
        LevelResult.effects = oldEffects;
        SessionReport.sink = null;
      });
      const levelKey = 'psygames_puzzles_flip_level___shared__';
      const starsKey = 'psygames_puzzles_flip_stars___shared__';
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'test',
        levelKey: '19',
        starsKey: '{"1":2,"6":3}',
      });
      final state = await SharedState.open();
      final library = File('build/tatham/${TathamEngine.libraryName}').absolute;
      final board = find.byKey(const Key('board'));
      await tester.runAsync(() async {
        await L.load('ru');
        await tester.pumpWidget(
          MaterialApp(
            theme: appShellTheme(
              state,
              templateOverride: UiTemplate.aurora,
              brightness: Brightness.dark,
            ),
            home: PuzzlesScreen(
              state: state,
              mode: 'Flip',
              libraryPath: library.path,
            ),
          ),
        );
        for (var i = 0; i < 50 && board.evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 60));
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      expect(board, findsOneWidget);
      expect(state.get(levelKey), '19');
      final engine = PuzzlesScreen.debugEngine!;
      final paint = find.descendant(
        of: board,
        matching: find.byWidgetPredicate(
          (widget) => widget is CustomPaint && widget.painter is PuzzlePainter,
        ),
      );
      Future<void> tapCell(int cell, int width) async {
        final painter =
            tester.widget<CustomPaint>(paint).painter! as PuzzlePainter;
        final rect = tester.getRect(board);
        final viewport = PuzzleViewport.fit(
          rect.size,
          painter.engineSize,
          painter.viewport,
        );
        final tile = engine.size.w ~/ (width + 1);
        final gridPoint = Offset(
          ((cell % width + 1) * tile).toDouble(),
          ((cell ~/ width + 1) * tile).toDouble(),
        );
        final screenPoint =
            rect.topLeft + viewport.origin + gridPoint * viewport.scale;
        expect(rect.contains(screenPoint), isTrue);
        await tester.tapAt(screenPoint);
        await tester.pump();
      }

      await tester.pump(const Duration(seconds: 2));
      final level19 = _extension[_extension.length - 2];
      for (final cell in level19.taps) {
        await tapCell(cell, level19.width);
      }
      expect(engine.status, 1);
      expect(reports, hasLength(1));

      final trail = find.byKey(const Key('level-advance-trail'));
      for (
        var i = 0;
        i < 60 && (engine.status != 0 || trail.evaluate().isNotEmpty);
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      expect(
        engine.status,
        0,
        reason: 'victory starts the next ordinary board',
      );
      final reopened = await SharedState.open();
      expect(reopened.get(levelKey), '20');
      expect(jsonDecode(reopened.get(starsKey)!), {'1': 2, '6': 3, '19': 3});
      final level20 = _extension.last;
      final start20 = engine.statePos;
      await tapCell(level20.taps.first, level20.width);
      expect(engine.statePos, greaterThan(start20));
      expect(reports, hasLength(1));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
