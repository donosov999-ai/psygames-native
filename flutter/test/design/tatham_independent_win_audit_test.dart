// Opt-in: provide PSYGAMES_TATHAM_WIN_OUTPUT as an absolute JSON path.
// The engine's answer is read on a separate, unmounted control board. The
// actual attempt is opened afresh and played only through real UI actions.
import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/one_map.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/puzzles/size_ladder.dart';
import 'package:psygames_flutter/games/puzzles/sprite_atlas.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'tatham_independent_win_moves.dart';
part 'tatham_independent_board_moves.dart';
part 'tatham_independent_grid_moves.dart';
part 'tatham_independent_win_fixtures.dart';

const _output = String.fromEnvironment('PSYGAMES_TATHAM_WIN_OUTPUT');
const _seed = 20261011;
const _modes = [
  'Solo',
  'Towers',
  'Unequal',
  'Keen',
  'Filling',
  'Dominosa',
  'Pattern',
  'Unruly',
  'Singles',
  'Light Up',
  'Range',
  'Mosaic',
  'Slant',
  'Galaxies',
  'Palisade',
  'Signpost',
  'Loopy',
  'Pearl',
  'Rectangles',
  'Tents',
  'Undead',
  'Fifteen',
  'Twiddle',
  'Sixteen',
  'Flip',
  'Guess',
  'Black Box',
  'Net',
  'Magnets',
  'Bridges',
  'Mines',
  'Map',
  'Train Tracks',
  'Untangle',
  'Pegs',
  'Flood',
  'Same Game',
  'Inertia',
  'Netslide',
  'Cube',
  'Slide',
  'Sokoban',
];

typedef _Move = ({Offset at, int? digit, bool secondary, Offset? to});

List<({Offset at, bool secondary, Offset? to})> countingPuzzlePointerMoves(
  String mode,
  PuzzleFrame before,
  PuzzleFrame answer,
) => [
  for (final move in switch (mode) {
    'Mines' => _mineMoves(answer),
    'Guess' => _guessMoves(before, answer),
    _ => throw ArgumentError.value(mode, 'mode'),
  })
    (at: move.at, secondary: move.secondary, to: move.to),
];

({List<({Offset at, Offset to})> drags, List<String> directions})
    chessPuzzleControls(String mode, TathamEngine oracle) {
  final before = PuzzleFrame.parse(oracle.draw());
  final directions = mode == 'Inertia' ? _inertiaDirections(oracle) : <String>[];
  final moves = switch (mode) {
    'Inertia' => <_Move>[],
    'Pegs' => _pegMoves(before),
    'Signpost' => () {
      expect(oracle.solve(), isTrue);
      return _other(mode, PuzzleFrame.parse(oracle.draw()));
    }(),
    _ => throw ArgumentError.value(mode, 'mode'),
  };
  return (drags: [for (final move in moves) (at: move.at, to: move.to!)],
      directions: directions);
}

/// Same control-board oracle for the independent native and Search trails.
List<({Offset at, Offset? to})> searchPuzzlePointerMoves(
  String mode,
  PuzzleFrame before,
  PuzzleFrame answer,
) => [
  for (final move in switch (mode) {
    'Map' => _mapMoves(before, answer),
    'Dominosa' => _dominoes(before, answer),
    _ => throw ArgumentError.value(mode, 'mode'),
  })
    (at: move.at, to: move.to),
];

List<Offset> sortingPuzzleTaps(String mode, PuzzleFrame before, {int floodSize = 12}) => [
  for (final move in switch (mode) {
    'Flood' => _floodMoves(before, size: floodSize),
    'Same Game' => _sameGameMoves(before),
    _ => throw ArgumentError.value(mode, 'mode'),
  })
    move.at,
];

_Move _tap(double x, double y, {bool secondary = false}) =>
    (at: Offset(x, y), digit: null, secondary: secondary, to: null);

List<_Move> _numbers(String mode, PuzzleFrame before, PuzzleFrame answer) {
  Map<Offset, int> digits(PuzzleFrame frame) => {
    for (final t in frame.ops.whereType<OpText>())
      if (int.tryParse(t.text) case final n? when n > 0)
        Offset(t.x.toDouble(), t.y.toDouble()): n,
  };
  final initial = digits(before);
  final missing = <Offset, int>{};
  for (final MapEntry(key: at, value: digit) in digits(answer).entries) {
    if (initial[at] == digit) continue;
    if (mode == 'Towers') {
      // The top of a rendered tower is projected up-right from its
      // playable square. The pinned small-board tile is 48 engine pixels.
      final column = ((at.dx - 78) / 48).round();
      final row = ((at.dy - 77) / 48).round();
      expect(column, inInclusiveRange(0, 3));
      expect(row, inInclusiveRange(0, 3));
      final square = Offset(78 + 48.0 * column, 77 + 48.0 * row);
      expect(missing[square] ?? digit, digit);
      missing[square] = digit;
    } else {
      missing[at] = digit;
    }
  }
  if (mode == 'Towers') expect(missing, hasLength(16));
  return [
    for (final MapEntry(key: at, value: digit) in missing.entries)
      (at: at, digit: digit, secondary: false, to: null),
  ];
}

List<_Move> _tiles(String mode, PuzzleFrame before, PuzzleFrame answer) {
  Offset centre(OpRect r) => Offset(r.x + r.w / 2, r.y + r.h / 2);
  final wanted = <Offset, int>{
    for (final r in answer.ops.whereType<OpRect>()) centre(r): r.colour,
  };
  final moves = <_Move>{};
  for (final r in before.ops.whereType<OpRect>()) {
    final at = centre(r);
    final colour = wanted[at];
    if (mode == 'Pattern' &&
        r.colour == 4 &&
        r.w > 15 &&
        r.w < 25 &&
        r.h > 15 &&
        r.h < 25 &&
        (colour == 1 || colour == 2)) {
      moves.add(_tap(at.dx, at.dy, secondary: colour == 1));
    }
    if (mode == 'Unruly' &&
        r.colour == 2 &&
        r.w == 31 &&
        r.h == 31 &&
        (colour == 3 || colour == 6)) {
      moves.add(_tap(at.dx, at.dy, secondary: colour == 3));
    }
    if (mode == 'Singles' &&
        r.colour == 0 &&
        r.w == 32 &&
        r.h == 32 &&
        colour == 3) {
      moves.add(_tap(at.dx, at.dy));
    }
    if (mode == 'Range' &&
        r.colour == 0 &&
        r.w == 31 &&
        r.h == 31 &&
        colour == 1) {
      moves.add(_tap(at.dx, at.dy));
    }
    if (mode == 'Mosaic' &&
        r.colour == 1 &&
        r.w == 31 &&
        r.h == 31 &&
        (colour == 3 || colour == 4)) {
      moves.add(_tap(at.dx, at.dy, secondary: colour == 4));
    }
    if (mode == 'Palisade' &&
        r.colour == 3 &&
        ((r.w == 4 && r.h == 44) || (r.w == 44 && r.h == 4)) &&
        (colour == 2 || colour == 4)) {
      moves.add(_tap(at.dx, at.dy, secondary: colour == 4));
    }
  }
  if (mode == 'Pattern') expect(moves, hasLength(100));
  return moves.toList();
}

List<_Move> _other(String mode, PuzzleFrame answer) {
  switch (mode) {
    case 'Tents':
      return [
        for (final s in puzzleSpriteStamps(answer, mode).values)
          if (s.piece == PuzzlePiece.tent)
            _tap(s.box.center.dx, s.box.center.dy),
      ];
    case 'Undead':
      const field = Rect.fromLTWH(80, 144, 256, 256);
      return [
        for (final s in puzzleSpriteStamps(answer, mode).values)
          if (field.contains(s.box.center))
            (
              at: s.box.center,
              digit: switch (s.piece) {
                PuzzlePiece.ghost => 1,
                PuzzlePiece.vampire => 2,
                PuzzlePiece.zombie => 3,
                _ => throw StateError('Unexpected monster stamp: ${s.piece}'),
              },
              secondary: false,
              to: null,
            ),
      ];
    case 'Loopy':
      return <_Move>{
        for (final l in answer.ops.whereType<OpLine>())
          if (l.colour == 1 && l.width != null)
            _tap((l.x1 + l.x2) / 2, (l.y1 + l.y2) / 2),
      }.toList();
    case 'Light Up':
      return [
        for (final c in answer.ops.whereType<OpCircle>())
          if (c.r == 11 && c.fill == 3 && c.outline == 2)
            _tap(c.cx.toDouble(), c.cy.toDouble()),
      ];
    case 'Slant':
      return <_Move>{
        for (final l in answer.ops.whereType<OpLine>())
          if ((l.x2 - l.x1).abs() == 32 &&
              (l.y2 - l.y1).abs() == 32 &&
              l.x1 % 32 == 0 &&
              l.y1 % 32 == 0)
            _tap(
              (l.x1 + l.x2) / 2,
              (l.y1 + l.y2) / 2,
              secondary: (l.x2 - l.x1) * (l.y2 - l.y1) < 0,
            ),
      }.toList();
    case 'Galaxies':
      final moves = <_Move>{};
      for (final r in answer.ops.whereType<OpRect>()) {
        if (r.colour != 6) continue;
        if (r.w <= 2 && r.h == 32) {
          final x = ((r.x + r.w / 2) / 32).round() * 32.0;
          if (x > 32 && x < 256) moves.add(_tap(x, r.y + 16));
        }
        if (r.h <= 2 && r.w == 32) {
          final y = ((r.y + r.h / 2) / 32).round() * 32.0;
          if (y > 32 && y < 256) moves.add(_tap(r.x + 16, y));
        }
      }
      return moves.toList();
    case 'Signpost':
      final numbers = <int, Offset>{
        for (final t in answer.ops.whereType<OpText>())
          if (int.tryParse(t.text) case final n? when n > 0)
            n: Offset(t.x + 21, t.y + 12),
      };
      expect(numbers, hasLength(16));
      return [
        for (var n = 1; n < numbers.length; n++)
          (at: numbers[n]!, digit: null, secondary: false, to: numbers[n + 1]!),
      ];
  }
  throw StateError('No ordinary move decoder for $mode');
}

List<_Move> _masyu(PuzzleFrame before, PuzzleFrame answer) {
  final centres = <Offset>{
    for (final r in before.ops.whereType<OpRect>())
      if (r.w == 31 && r.h == 31 && r.colour == 0) Offset(r.x + 15, r.y + 15),
  };
  final strokes = [
    for (final r in answer.ops.whereType<OpRect>())
      if (r.colour == 3 && (r.w == 16 || r.h == 16))
        Rect.fromLTWH(
          r.x.toDouble(),
          r.y.toDouble(),
          r.w.toDouble(),
          r.h.toDouble(),
        ),
  ];
  return [
    for (final a in centres)
      for (final shift in const [Offset(31, 0), Offset(0, 31)])
        if (centres.contains(a + shift) &&
            strokes.any((r) => r.contains(a + shift / 2)))
          (at: a, digit: null, secondary: false, to: a + shift),
  ];
}

List<_Move> _rectangles(PuzzleFrame before, PuzzleFrame answer) {
  final unseen = <Offset>{
    for (final r in before.ops.whereType<OpRect>())
      if (r.w == 23 && r.h == 23 && r.colour == 0) Offset(r.x + 11, r.y + 11),
  };
  final boundaries = [
    for (final r in answer.ops.whereType<OpRect>())
      if (r.colour == 2 && ((r.w == 2 && r.h == 25) || (r.w == 25 && r.h == 2)))
        Rect.fromLTWH(
          r.x.toDouble(),
          r.y.toDouble(),
          r.w.toDouble(),
          r.h.toDouble(),
        ),
  ];
  expect(unseen, hasLength(49));
  final moves = <_Move>[];
  while (unseen.isNotEmpty) {
    final first = unseen.first;
    final region = <Offset>[first];
    unseen.remove(first);
    for (var i = 0; i < region.length; i++) {
      final a = region[i];
      for (final shift in const [
        Offset(24, 0),
        Offset(-24, 0),
        Offset(0, 24),
        Offset(0, -24),
      ]) {
        final next = a + shift;
        if (!unseen.contains(next) ||
            boundaries.any((r) => r.contains(a + shift / 2))) {
          continue;
        }
        unseen.remove(next);
        region.add(next);
      }
    }
    final xs = region.map((p) => p.dx).toList()..sort();
    final ys = region.map((p) => p.dy).toList()..sort();
    expect(
      region.length,
      (1 + (xs.last - xs.first) ~/ 24) * (1 + (ys.last - ys.first) ~/ 24),
      reason: 'oracle lines enclose a rectangle',
    );
    final from = Offset(xs.first, ys.first);
    final to = Offset(xs.last, ys.last);
    moves.add((
      at: from,
      digit: null,
      secondary: false,
      to: from == to ? null : to,
    ));
  }
  return moves;
}

// The C bridge emits some status messages as negative-coordinate text;
// they are not board pixels and may be emitted only on the first frame.
List<String> _boardOnly(List<String> lines) =>
    lines.where((line) => !line.startsWith('T -1 -1 ')).toList();

List<_Move> _dominoes(PuzzleFrame before, PuzzleFrame answer) {
  final cells = <({int x, int y, int tile})>{
    for (final r in before.ops.whereType<OpRect>())
      if (r.colour == 0 && r.w == r.h && r.w >= 24 && r.w <= 64)
        (x: r.x, y: r.y, tile: r.w),
  };
  final painted = [
    for (final r in answer.ops.whereType<OpRect>())
      if (r.colour == 2)
        Rect.fromLTWH(
          r.x.toDouble(),
          r.y.toDouble(),
          r.w.toDouble(),
          r.h.toDouble(),
        ),
  ];
  final moves = <_Move>[];
  for (final c in cells) {
    final right = (x: c.x + c.tile, y: c.y, tile: c.tile);
    final below = (x: c.x, y: c.y + c.tile, tile: c.tile);
    for (final (neighbour, x, y) in [
      (right, right.x.toDouble(), c.y + c.tile / 2),
      (below, c.x + c.tile / 2, below.y.toDouble()),
    ]) {
      if (cells.contains(neighbour) &&
          painted.any(
            (r) =>
                r.contains(Offset(x - 1, y - 1)) &&
                r.contains(Offset(x + 1, y + 1)),
          )) {
        moves.add(_tap(x, y));
      }
    }
  }
  expect(cells, isNotEmpty);
  expect(moves, hasLength(cells.length ~/ 2));
  return moves;
}

Future<void> _eventually(WidgetTester t, bool Function() condition) async {
  for (var i = 0; i < 30 && !condition(); i++) {
    await t.pump(const Duration(milliseconds: 150));
  }
  expect(condition(), isTrue);
}

void main() {
  if (_output.isEmpty) {
    test('manual Tatham independent win audit', () {}, skip: true);
    return;
  }
  TestWidgetsFlutterBinding.ensureInitialized();
  final lib = File('build/tatham/${TathamEngine.libraryName}').absolute;
  final rows = <Map<String, Object?>>[];
  setUpAll(() async {
    expect(
      lib.existsSync(),
      isTrue,
      reason: 'Compile the host Tatham engine first.',
    );
    await L.load('ru');
    await PuzzleModes.load();
    expect(
      _modes.toSet(),
      PuzzleModes.all.keys.toSet(),
      reason: 'exercise every shipped Tatham mode, not a stale subset',
    );
    expect(_modes.length, PuzzleModes.all.length, reason: 'no duplicate modes');
  });
  tearDown(() {
    SessionReport.sink = null;
    GamePreset.clear();
    LevelResult.effects = false;
  });
  tearDownAll(
    () => File(_output)
        .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(rows)),
  );

  for (final (order, (mode, replay)) in [
    for (final mode in _modes) (mode, false),
    ('Towers', true),
    ('Dominosa', true),
  ].indexed) {
    testWidgets(
      'earned win through public controls: $mode${replay ? ' replay' : ''}',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(390, 844);
        addTearDown(t.view.reset);
        LevelLadder.newScreen();
        LevelResult.effects = true;
        final config = PuzzleModes.all[mode]!;
        final oracle = TathamEngine.open(lib.path);
        final index = oracle.indexOf(mode);
        final steps = resolveSteps(config, oracle, index);
        expect(steps.length, greaterThan(1));
        final map = puzzleSizeLadder(mode).isEmpty ? const <PuzzleMapStep>[] : puzzleOneMap(mode, steps);
        // The legacy lane still saves ordinary board 1. Its node on the
        // merged ladder may follow one or more introductory small boards.
        final playedPosition = map.isEmpty ? 1 : map.indexWhere(
          (entry) => entry.size ? entry.twin == 1 : entry.level == 1,
        ) + 1;
        expect(playedPosition, greaterThan(0));
        expect(oracle.start(index, steps.first.params, _seed), isTrue);
        final initial = oracle.draw();
        final before = PuzzleFrame.parse(initial);
        final List<_Move> moves;
        var directions = <String>[];
        final fixture = _winFixtures[mode];
        if (fixture != null) {
          expect(steps.first.params, fixture.params);
          expect(_seed, _fixtureSeed);
          moves = fixture.moves;
          directions = fixture.directions;
        } else if ({'Fifteen', 'Twiddle', 'Sixteen'}.contains(mode)) {
          // Decode the starting permutation; target order is defined by the
          // rules. No engine solver is needed for these three mechanics.
          moves = _permutationMoves(mode, before);
        } else if (mode == 'Pegs') {
          moves = _pegMoves(before);
        } else if (mode == 'Flood') {
          moves = _floodMoves(before);
        } else if (mode == 'Same Game') {
          moves = _sameGameMoves(before);
        } else if (mode == 'Inertia') {
          directions = _inertiaDirections(oracle);
          moves = [];
        } else {
          // Mines plants its deterministic layout at the first safe click.
          if (mode == 'Mines') oracle.tap(120, 120);
          expect(oracle.solve(), isTrue);
          // Some solvers paint hints or reveal the board rather than win.
          if (!{
            'Rectangles',
            'Undead',
            'Flip',
            'Guess',
            'Black Box',
            'Mines',
          }.contains(mode)) {
            expect(oracle.status, 1);
          }
          final answer = PuzzleFrame.parse(oracle.draw());
          moves = switch (mode) {
            'Pattern' ||
            'Unruly' ||
            'Singles' ||
            'Range' ||
            'Mosaic' ||
            'Palisade' => _tiles(mode, before, answer),
            'Dominosa' => _dominoes(before, answer),
            'Pearl' => _masyu(before, answer),
            'Rectangles' => _rectangles(before, answer),
            'Flip' => _flipMoves(answer),
            'Guess' => _guessMoves(before, answer),
            'Black Box' => _blackBoxMoves(answer),
            'Net' => _netMoves(before, answer),
            'Magnets' => _magnetMoves(answer),
            'Bridges' => _bridgeMoves(before, answer),
            'Mines' => _mineMoves(answer),
            'Map' => _mapMoves(before, answer),
            'Train Tracks' => _trackMoves(before, answer),
            'Untangle' => _untangleMoves(before, answer),
            'Netslide' => _netslideMoves(before, answer),
            'Solo' ||
            'Towers' ||
            'Unequal' ||
            'Keen' ||
            'Filling' => _numbers(mode, before, answer),
            _ => _other(mode, answer),
          };
        }
        expect(moves.isNotEmpty || directions.isNotEmpty, isTrue);

        final levelKey = SharedState.gamePreferenceKey('${config.levelKey}_level');
        final starsKey = SharedState.gamePreferenceKey('${config.levelKey}_stars');
        final reports = <Map<String, dynamic>>[];
        final saved = Completer<void>();
        SessionReport.sink = (body) async {
          reports.add(jsonDecode(body) as Map<String, dynamic>);
          await saved.future;
        };
        addTearDown(() {
          if (!saved.isCompleted) saved.complete();
        });
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': 'nzt48',
          levelKey: replay ? '2' : '1',
          if (replay) SharedState.gamePreferenceKey('${config.levelKey}_best'): '2',
        });
        if (replay) GamePreset.set({'menuReplayLevel': '$playedPosition'});
        final state = await SharedState.open();
        final previousClock = gameWallMs;
        gameWallMs = () => t.binding.clock.now().millisecondsSinceEpoch;
        addTearDown(() => gameWallMs = previousClock);
        final brightness = order.isEven ? Brightness.light : Brightness.dark;
        final board = find.byKey(const Key('board'));
        await t.runAsync(() async {
          await t.pumpWidget(
            MaterialApp(
              theme: appShellTheme(
                state,
                templateOverride: UiTemplate.aurora,
                brightness: brightness,
              ),
              home: PuzzlesScreen(
                state: state,
                mode: mode,
                libraryPath: lib.path,
                seed: _seed,
              ),
            ),
          );
          for (var i = 0; i < 50 && board.evaluate().isEmpty; i++) {
            await t.pump(const Duration(milliseconds: 60));
            await Future<void>.delayed(const Duration(milliseconds: 20));
          }
        });
        await t.pump();
        expect(board, findsOneWidget);
        await t.pump(const Duration(seconds: 2));
        final engine = PuzzlesScreen.debugEngine!;
        expect(engine.status, 0);
        expect(
          _boardOnly(engine.draw()),
          _boardOnly(initial),
          reason: 'fresh identical board, no solved state injected',
        );
        final startPos = engine.statePos;
        final paint = find.descendant(
          of: board,
          matching: find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is PuzzlePainter,
          ),
        );
        final second = find
            .byKey(const Key('puzzle-second-action'))
            .hitTestable();
        for (final direction in directions) {
          final button = find.byKey(Key('cursor-$direction')).hitTestable();
          expect(button, findsOneWidget);
          await t.tap(button);
          await t.pump();
        }
        var isSecondary = false;
        for (final move in moves) {
          if (engine.status == 1) break; // Some engines accept unmarked blanks.
          if (move.secondary != isSecondary) {
            final action = mode == 'Twiddle'
                ? find
                      .descendant(
                        of: find.byKey(const Key('twiddle-rotation-choice')),
                        matching: find.text(
                          L.t(move.secondary ? 'a11yRight' : 'a11yLeft'),
                        ),
                      )
                      .hitTestable()
                : second;
            await t.tap(action);
            await t.pump();
            isSecondary = move.secondary;
          }
          final painter =
              t.widget<CustomPaint>(paint).painter! as PuzzlePainter;
          final rect = t.getRect(board);
          final viewport = PuzzleViewport.fit(
            rect.size,
            painter.engineSize,
            painter.viewport,
          );
          Offset screenPoint(Offset at) =>
              rect.topLeft + viewport.origin + at * viewport.scale;
          final tap = screenPoint(move.at);
          expect(
            rect.contains(tap),
            isTrue,
            reason: 'the recorded cell is on the visible board',
          );
          if (move.to case final to?) {
            await t.dragFrom(tap, screenPoint(to) - tap);
          } else {
            await t.tapAt(tap);
          }
          await t.pump();
          if (move.digit case final digit?) {
            await t.tap(find.byKey(Key('digit$digit')).hitTestable());
            await t.pump();
          }
        }
        expect(engine.status, 1, reason: 'ordinary moves complete $mode');
        expect(engine.statePos, greaterThan(startPos));
        final position = engine.statePos;
        if (fixture != null) {
          expect(position - startPos, moves.length + directions.length);
        }
        expect(reports, hasLength(1));
        expect(reports.single['mode'], mode);
        expect(reports.single['time_seconds'], greaterThanOrEqualTo(2));
        expect(reports.single['details'], containsPair('solver_used', false));
        final overlay = find.byKey(const Key('level-victory-overlay'));
        final trail = find.byKey(const Key('level-advance-trail'));
        final stars = find.byKey(const Key('level-result-stars'));
        expect(
          overlay,
          findsNothing,
          reason: 'result storage is still pending',
        );
        expect(trail, findsNothing);
        expect(state.get(starsKey), isNull);
        saved.complete();
        final sparks = find.byKey(const Key('level-result-sparks'));
        await _eventually(t, () => sparks.evaluate().isNotEmpty);
        expect(stars, findsNothing);
        expect(overlay, findsNothing);
        await _eventually(
          t,
          () => (replay ? stars : overlay).evaluate().isNotEmpty,
        );
        expect(sparks, findsNothing);
        expect(state.get(levelKey), '2');
        expect(jsonDecode(state.get(starsKey)!), {'1': 3});
        final reopenedState = await SharedState.open();
        expect(reopenedState.get(levelKey), '2');
        expect(jsonDecode(reopenedState.get(starsKey)!), {'1': 3});
        if (!replay) {
          expect(LevelLadder.current?.lastUnlock, (from: playedPosition, to: playedPosition + 1, stars: 3));
        }
        expect(
          trail,
          findsNothing,
          reason: 'the earned result has its own display time',
        );
        if (replay) {
          await t.pump(const Duration(seconds: 4));
          expect(overlay, findsOneWidget, reason: 'the saved replay keeps its result until Continue');
          expect(stars, findsOneWidget);
          expect(sparks, findsNothing);
          expect(trail, findsNothing);
          expect(engine.status, 1, reason: 'no automatic deal on a replay');
          await t.tap(find.byKey(const Key('next')).hitTestable());
        } else {
          await _eventually(t, () => trail.evaluate().isNotEmpty);
          expect(find.byKey(const Key('level-map-synapse')), findsOneWidget);
          final earned = find.byKey(Key('level-stars-$playedPosition'));
          await _eventually(t, () => earned.evaluate().isNotEmpty);
          expect(
            find.descendant(of: earned, matching: find.byIcon(Icons.star_rounded)),
            findsNWidgets(3),
          );
        }
        await _eventually(
          t,
          () => engine.status == 0 && trail.evaluate().isEmpty,
        );
        expect(board, findsOneWidget);
        expect(reports, hasLength(1));
        expect(t.takeException(), isNull);
        rows.add({
          'mode': mode,
          'seed': _seed,
          'brightness': brightness.name,
          'scenario': replay ? 'replay' : 'unlock',
          'engineMoves': position - startPos,
          'earnedStars': 3,
          'savedLevel': 2,
          'sharedVictory': true,
          'synapseTrail': !replay,
          'nextBoard': true,
          'solverUsedOnLiveBoard': false,
        });
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}
