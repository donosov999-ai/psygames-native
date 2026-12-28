import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/one_map.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/puzzles/shikaku.dart';
import 'package:psygames_flutter/games/puzzles/shikaku_board.dart';
import 'package:psygames_flutter/games/puzzles/shikaku_course.dart';
import 'package:psygames_flutter/games/puzzles/size_ladder.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/shikaku_exact_cover.dart';

const _regular = 'puzzles_rectangles';
final _library = 'build/tatham/${TathamEngine.libraryName}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('saturated regions keep distinct fills and readable clue contrast', () {
    final puzzle = shikakuCourse[7];
    final regions = shikakuExactCover(puzzle).solution;
    for (final dark in [false, true]) {
      final colours = shikakuRegionFills(
        regions,
        dark ? const Color(0xFF141419) : Colors.white,
        dark: dark,
      );
      for (final (index, colour) in colours.indexed) {
        final a = colour.computeLuminance(),
            b = shikakuRegionInk(colour).computeLuminance();
        final contrast = ((a > b ? a : b) + .05) / ((a > b ? b : a) + .05);
        expect(contrast, greaterThanOrEqualTo(4.5));
        for (var other = index + 1; other < regions.length; other++) {
          if (regions[index].touches(regions[other])) {
            expect(colour, isNot(colours[other]));
          }
        }
        expect(HSVColor.fromColor(colour).saturation, greaterThan(.42));
      }
    }
  });

  test(
    'the 10 levels grow in size and candidate count and have unique covers',
    () {
      expect(shikakuCourse, hasLength(10));
      expect(shikakuCourse.map((p) => p.id).toSet(), hasLength(10));
      var area = 0, candidates = 0;
      for (final (index, puzzle) in shikakuCourse.indexed) {
        expect(puzzle.cutouts.isEmpty, index < 4);
        expect(puzzle.area, greaterThan(area));
        area = puzzle.area;
        expect(puzzle.cells.containsAll(puzzle.clues.keys), isTrue);
        final connected = <int>{puzzle.cells.first};
        final queue = connected.toList();
        for (var i = 0; i < queue.length; i++) {
          final x = queue[i] % puzzle.width, y = queue[i] ~/ puzzle.width;
          for (final (a, b) in [
            (x - 1, y),
            (x + 1, y),
            (x, y - 1),
            (x, y + 1),
          ]) {
            if (puzzle.contains(a, b) && connected.add(b * puzzle.width + a)) {
              queue.add(b * puzzle.width + a);
            }
          }
        }
        expect(connected, puzzle.cells, reason: puzzle.id);
        final cover = shikakuExactCover(puzzle);
        expect(cover.count, 1, reason: puzzle.id);
        expect(cover.candidates, greaterThanOrEqualTo(candidates));
        candidates = cover.candidates;
        final round = ShikakuRound(puzzle);
        for (final rect in cover.solution) {
          expect(round.apply(rect), isTrue, reason: puzzle.id);
        }
        expect(round.solved, isTrue);
      }
    },
  );

  test(
    'cutouts, clue count, area and overlaps are checked before committing',
    () {
      final puzzle = shikakuCourse[7];
      final round = ShikakuRound(puzzle);
      const acrossCutout = ShikakuRect(0, 0, 7, 0);
      expect(puzzle.contains(0, 0) && puzzle.contains(7, 0), isTrue);
      expect(puzzle.issue(acrossCutout, round.regions), ShikakuIssue.cutout);
      expect(round.apply(acrossCutout), isFalse);
      expect(round.apply(const ShikakuRect(-1, 0, 1, 0)), isFalse);
      final solution = shikakuExactCover(puzzle).solution;
      final first = solution.first;
      expect(round.apply(first), isTrue);
      expect(puzzle.issue(first, round.regions), ShikakuIssue.overlap);
      expect(round.apply(first), isFalse);
      final clue = first
          .indices(puzzle.width)
          .firstWhere(puzzle.clues.containsKey);
      expect(puzzle.clues[clue], greaterThan(1));
      final x = clue % puzzle.width, y = clue ~/ puzzle.width;
      expect(
        puzzle.issue(ShikakuRect(x, y, x, y), const []),
        ShikakuIssue.clue,
      );
      round.undo();
      expect(round.regions, isEmpty);
      expect(round.apply(first), isTrue);
      expect(round.apply(ShikakuRect(x, y, x, y), erase: true), isTrue);
      expect(round.regions, isEmpty);
      round.undo();
      expect(round.regions.single.toJson(), first.toJson());
      final restored = ShikakuRound.restore(puzzle, round.toJson())!;
      expect(restored.canUndo, isTrue);
      expect(restored.regions.single.toJson(), first.toJson());
      expect(
        ShikakuRound.restore(puzzle, [
          [0, 0, 7, 0, 0],
        ]),
        isNull,
      );
    },
  );

  testWidgets(
    'legacy IDs and draft survive; real shaped moves resume and win',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      await tester.runAsync(() async {
        await L.load('ru');
        await PuzzleModes.load();
      });
      final engine = TathamEngine.openPlatform(path: _library);
      final mode = PuzzleModes.all['Rectangles']!;
      final index = engine.indexOf('Rectangles');
      final normal = resolveSteps(mode, engine, index);
      final map = puzzleOneMap('Rectangles', normal);
      final firstNew = map.indexWhere((entry) => entry.step is ShikakuStep);
      expect(map.length, firstNew + 10);
      expect(map[firstNew].level, normal.length + 1);
      expect(
        map
            .take(firstNew)
            .map((e) => (e.size, e.level, e.step.params, e.step.seed)),
        [
          for (final (i, step) in puzzleSizeLadder('Rectangles').indexed)
            (true, i + 1, step.params, step.seed),
          for (final (i, step) in normal.indexed)
            (false, i + 1, step.params, step.seed),
        ],
      );
      final store = SharedLevelStore(state);
      await store.writeInt('$_regular.level', normal.length);
      await store.writeInt('$_regular.best', normal.length);
      await store.writeStars(_regular, {1: 2, normal.length: 3});
      await state.set(puzzleSizeChoiceKey(state, _regular), '0');
      final projected = PuzzleMapStore(state, mode, map);
      expect(await projected.readInt('$_regular.best'), firstNew + 1);
      expect(await projected.readInt('$_regular.level'), firstNew + 1);

      expect(engine.start(index, normal.last.params, 14821), isTrue);
      engine.pointer(22, 22, 0);
      engine.pointer(45, 22, 1);
      engine.pointer(45, 22, 2);
      final native = engine.saveGame()!;
      final initialPos = engine.statePos;
      expect(initialPos, greaterThan(1));
      final legacy = ResumeStore(state, 'puzzles_native_$_regular', 1);
      await legacy.save({
        'scope': 'level:${normal.length}',
        'snapshot': native,
        'elapsedMs': 1500,
      });

      final shaped = map[firstNew + 7];
      await store.writeInt('$_regular.level', shaped.level);
      await store.writeInt('$_regular.best', shaped.level);
      final puzzle = (shaped.step as ShikakuStep).puzzle;
      final resume = ResumeStore(
        state,
        'puzzles_native_${_regular}_${puzzle.id}',
        1,
      );
      final previousEffects = LevelResult.effects,
          previousAuto = LevelResult.autoAdvance;
      LevelResult.effects = false;
      LevelResult.autoAdvance = false;
      addTearDown(() {
        GamePreset.clear();
        LevelLadder.newScreen();
        LevelResult.effects = previousEffects;
        LevelResult.autoAdvance = previousAuto;
      });

      Future<void> open({int? replay}) async {
        LevelLadder.newScreen();
        GamePreset.set({
          'auto': '1',
          if (replay != null) 'menuReplayLevel': '$replay',
        });
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            home: PuzzlesScreen(
              state: state,
              mode: 'Rectangles',
              libraryPath: _library,
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      final board = find.byKey(const Key('shikaku-board'));
      Offset at(int x, int y) {
        final rect = tester.getRect(board);
        return rect.topLeft +
            Offset(
              (x + .5) * rect.width / puzzle.width,
              (y + .5) * rect.height / puzzle.height,
            );
      }

      Future<void> draw(ShikakuRect rect) async {
        final begin = at(rect.left, rect.top),
            end = at(rect.right, rect.bottom);
        final g = await tester.startGesture(begin);
        if (begin != end) await g.moveTo(end);
        await tester.pump();
        await g.up();
        await tester.pumpAndSettle();
      }

      await open();
      expect(board, findsOneWidget);
      final gesture = await tester.startGesture(at(0, 0));
      await gesture.moveTo(at(7, 0));
      await tester.pump();
      expect(find.textContaining(L.t('shikakuCutout')), findsOneWidget);
      expect(
        find.textContaining(L.f('shikakuArea', {'n': '5'})),
        findsOneWidget,
      );
      await gesture.up();
      await tester.pumpAndSettle();
      expect(resume.peek(), isNull);
      final solution = shikakuExactCover(puzzle).solution;
      await draw(solution.first);
      expect(resume.peek()?['moves'], hasLength(1));
      await tester.tap(find.byKey(const Key('puzzle-undo')));
      await tester.pumpAndSettle();
      expect(resume.peek()?['moves'], isEmpty);
      await draw(solution.first);
      await tester.pumpWidget(const SizedBox());
      await open();
      expect(resume.peek()?['moves'], hasLength(1));
      await draw(solution.first);
      expect(
        find.textContaining(L.t('shikakuOverlap')),
        findsOneWidget,
        reason: 'the first placed rectangle was restored',
      );
      for (final rect in solution.skip(1)) {
        await draw(rect);
      }
      expect(find.byType(LevelResult), findsOneWidget);
      expect((await store.readStars(_regular))[shaped.level], 3);
      expect((await store.readStars(_regular))[1], 2);
      expect((await store.readStars(_regular))[normal.length], 3);
      expect(await store.readInt('$_regular.level'), shaped.level + 1);
      expect(legacy.peek()?['snapshot'], native);
      await open(replay: firstNew);
      expect(board, findsNothing);
      expect(PuzzlesScreen.debugEngine?.statePos, initialPos);
      expect(legacy.peek()?['snapshot'], native);
    },
    skip: !File(_library).existsSync(),
  );
}
