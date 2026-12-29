import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../cube_route/screen.dart';
import '../puzzles/setup_preview.dart';
import '../spatial_arrow_loop/screen.dart';
import '../spatial_cuboid_snakes/screen.dart';
import '../spatial_cuts/digit_reassembly.dart';
import '../spatial_cuts/grid_cuts.dart';
import '../spatial_cuts/hex_reassembly.dart';
import '../spatial_cuts/screen.dart';
import '../spatial_cuts/triangular_cuts.dart';
import '../spatial_cuts/triangular_screen.dart';
import '../spatial_hex_loops/screen.dart';
import '../spatial_loop_editor/screen.dart';
import '../spatial_prime_snakes/screen.dart';
import '../spatial_snakes/screen.dart';
import '../spatial_symmetry/screen.dart';
import 'native_lesson.dart';

// Passive examples reuse the same board renderers as the lessons.
// They never open a game, start a level or read/write its saved attempt.
final snakeModeExamples = <String, Widget>{
  hiddenSnakeRoute: _example(
    hiddenSnakeRoute,
    () => snakeLesson(SnakeMode.hidden),
  ),
  stripedSnakeRoute: _example(
    stripedSnakeRoute,
    () => snakeLesson(SnakeMode.striped),
  ),
  primeSnakesRoute: _example(primeSnakesRoute, primeSnakeLesson),
  cuboidSnakesRoute: _example(cuboidSnakesRoute, cuboidLesson),
  sectionSnakeRoute: _example(
    sectionSnakeRoute,
    () => loopEditorLesson(LoopEditorMode.sections),
  ),
  countedLoopRoute: _example(
    countedLoopRoute,
    () => snakeLesson(SnakeMode.loop),
  ),
};

final loopModeExamples = <String, Widget>{
  '/games/puzzles?mode=Loopy': _tatham('Loopy', '7x7t0de'),
  '/games/puzzles?mode=Pearl': _tatham('Pearl', '6x6de'),
  arrowLoopRoute: _example(arrowLoopRoute, arrowLoopLesson),
  honeycombLoopsRoute: _example(
    honeycombLoopsRoute,
    () => hexLoopLesson(HexLoopMode.many),
  ),
  markedHexLoopRoute: _example(
    markedHexLoopRoute,
    () => hexLoopLesson(HexLoopMode.clockwise),
  ),
  cityWallRoute: _example(
    cityWallRoute,
    () => loopEditorLesson(LoopEditorMode.city),
  ),
  robotLoopRoute: _example(
    robotLoopRoute,
    () => loopEditorLesson(LoopEditorMode.robots),
  ),
  symmetricLineRoute: _example(symmetricLineRoute, symmetryLesson),
  cubeNumberLoopRoute: _example(
    cubeNumberLoopRoute,
    () => loopEditorLesson(LoopEditorMode.cube),
  ),
};

final cubeModeExamples = <String, Widget>{
  classicCubeRoute: _tatham('Cube', 'c4x4'),
  for (final mode in CubeRouteMode.values)
    mode.route: _example(mode.route, () => cubeRouteLesson(mode)),
};

final cutModeExamples = <String, Widget>{
  fewestCutsRoute: _example(
    fewestCutsRoute,
    () => gridCutLesson(GridCutMode.fewest),
  ),
  tenCutsRoute: _example(tenCutsRoute, () => gridCutLesson(GridCutMode.ten)),
  cornerCutsRoute: _example(
    cornerCutsRoute,
    () => gridCutLesson(GridCutMode.corners),
  ),
  arithmeticCutsRoute: _example(
    arithmeticCutsRoute,
    () => triangleCutLesson(TriangleCutMode.areas),
  ),
  similarCutsRoute: _example(
    similarCutsRoute,
    () => triangleCutLesson(TriangleCutMode.similar),
  ),
  hexReassemblyRoute: _example(hexReassemblyRoute, hexReassemblyLesson),
  digitReassemblyRoute: _example(digitReassemblyRoute, digitReassemblyLesson),
};

Widget _example(String route, NativeSpatialLesson Function() lesson) =>
    LayoutBuilder(
      key: ValueKey('hub-mode-field-$route'),
      builder: (context, box) {
        final frame = lesson().frames.first;
        final side = math.max(
          40.0,
          math.min(box.maxWidth - 12, box.maxHeight - 16),
        );
        return frame.field(context, side);
      },
    );

Widget _tatham(String mode, String params) => PuzzleSetupPreview(
  key: ValueKey('hub-mode-field-/games/puzzles?mode=$mode'),
  mode: mode,
  engineName: mode, // Both preview assets use the engine's own mode id.
  params: params,
  art: null,
  fallback: const Icon(Icons.grid_on),
);
