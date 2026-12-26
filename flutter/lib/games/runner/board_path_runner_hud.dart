import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../dots_connect/model.dart' as dots;
import '../navigator/board.dart' show NavigatorMap;
import '../puzzles/frame.dart';
import '../traffic_jam/model.dart';
import '../traffic_jam/parking_art.dart';
import 'board_path_runner.dart';
import 'native_route_board_runner.dart';
import 'navigator_route_runner.dart';

class BoardPathRunnerHud extends StatelessWidget {
  const BoardPathRunnerHud({
    super.key,
    required this.run,
    required this.ink,
    this.onPick,
    this.onUndo,
    this.onClear,
    this.onBoardPick,
    this.onNextPage,
    this.onTool,
  });

  final BoardPathRunner run;
  final Color ink;
  final ValueChanged<int>? onPick;
  final VoidCallback? onUndo, onClear;
  final ValueChanged<Offset>? onBoardPick;
  final VoidCallback? onNextPage;
  final VoidCallback? onTool;

  Widget _note(String text, {String? id}) => Text(
    text,
    key: id == null ? null : ValueKey(id),
    textAlign: TextAlign.center,
    style: TextStyle(color: ink, fontWeight: FontWeight.w700),
  );

  @override
  Widget build(BuildContext context) => switch (run) {
    final TrafficPathRunner traffic => _traffic(context, traffic),
    final DotsPathRunner dotsRun => _dots(dotsRun),
    final OneLinePathRunner line => _line(line),
    final TrailMakingPathRunner trail => _trail(trail),
    final NavigatorRouteRunner navigation => _navigation(navigation),
    final NativeRouteBoardRunner native => _native(native),
    _ => const SizedBox.shrink(),
  };

  Widget _navigation(NavigatorRouteRunner run) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _note(
        run.strings.t(run.showingRoute ? 'study' : 'recall'),
        id: 'runner-navigation-phase',
      ),
      if (run.showingMap)
        NavigatorMap(
          key: const Key('runner-navigation-map'),
          session: run.session,
          strings: run.strings,
          side: 152,
          showRoute: run.showingRoute,
          showCurrent: !run.showingRoute,
        ),
      if (!run.showingRoute)
        _note('${L.t('errors')}: ${run.session.extraSteps}'),
    ],
  );

  Widget _native(NativeRouteBoardRunner run) {
    final slide = run is SlideRouteRunner ? run : null;
    final ports = run is GridPortsRouteRunner ? run : null;
    final height = (178.0 * run.viewport.height / run.viewport.width).clamp(
      145.0,
      188.0,
    );
    final area =
        ports != null || run is BlackBoxRouteRunner || run is SudokuCellRoad
        ? const Size(228, 210)
        : Size(208, height);
    final view = PuzzleViewport.fit(area, run.size, run.viewport);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          key: const Key('runner-native-route-board'),
          behavior: HitTestBehavior.opaque,
          onTapUp: !run.canEdit || onBoardPick == null
              ? null
              : (event) => onBoardPick!(
                  (event.localPosition - view.origin) / view.scale,
                ),
          child: CustomPaint(
            size: area,
            painter: PuzzlePainter(
              frame: run.frame,
              palette: run.colours,
              engineSize: run.size,
              background: const Color(0xffedf3f3),
              viewport: run.viewport,
              slideArt: slide?.art,
            ),
            foregroundPainter: _NativeRouteMarks(run, view),
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: const Key('runner-native-route-undo'),
              tooltip: L.t('btn_undo'),
              color: ink,
              onPressed: run.canUndo ? onUndo : null,
              icon: const Icon(Icons.undo_rounded),
            ),
            _note(L.f('runnerLabMoves', {'n': '${run.moves}'})),
            if (run is UntangleRouteRunner && run.selected != null)
              IconButton(
                key: const Key('runner-untangle-clear'),
                tooltip: L.t('btn_cancel'),
                onPressed: run.canEdit ? onClear : null,
                icon: const Icon(Icons.close_rounded),
              ),
            if (run is SignpostLinkRoad && run.from != null)
              IconButton(
                key: const Key('runner-signpost-clear'),
                tooltip: L.t('btn_cancel'),
                onPressed: run.canEdit ? onClear : null,
                icon: const Icon(Icons.close_rounded),
              ),
            if ((run is RectangleAreaRoad && run.selection != null) ||
                (run is FillingAreaRoad && run.selected.isNotEmpty))
              IconButton(
                key: const Key('runner-area-clear'),
                tooltip: L.t('btn_cancel'),
                onPressed: run.canEdit ? onClear : null,
                icon: const Icon(Icons.close_rounded),
              ),
            if (run is FillingAreaRoad)
              TextButton(
                key: const Key('runner-filling-next'),
                style: TextButton.styleFrom(foregroundColor: ink),
                onPressed: run.canEdit ? onNextPage : null,
                child: Text(
                  '${L.t('runnerFillingDigits')} ${run.page + 1}/${run.pageCount}',
                ),
              ),
            if (run is TentsAreaRoad || run is NonogramMarkRoad)
              TextButton(
                key: const Key('runner-native-route-tool'),
                style: TextButton.styleFrom(foregroundColor: ink),
                onPressed: run.canEdit ? onTool : null,
                child: Text(
                  L.t(switch (run) {
                    TentsAreaRoad(:final strip) =>
                      strip ? 'runnerTentsStrip' : 'runnerTentsSingle',
                    NonogramMarkRoad(:final strip) =>
                      strip ? 'runnerNonogramStrip' : 'runnerTentsSingle',
                    _ => 'runnerTentsSingle',
                  }),
                ),
              ),
            if (run is BlackBoxRouteRunner) ...[
              const SizedBox(width: 12),
              _note(
                '● ${run.guesses}/${run.maxBalls}',
                id: 'runner-black-box-guesses',
              ),
            ],
            if (ports != null && ports.hasTool)
              TextButton(
                key: const Key('runner-native-route-tool'),
                style: TextButton.styleFrom(foregroundColor: ink),
                onPressed: run.canEdit ? onTool : null,
                child: Text(
                  L.t(
                    ports is PalisadeAreaRoad
                        ? (ports.secondary
                              ? 'runnerFenceOpen'
                              : 'runnerFenceWall')
                        : ports is DominoPairRoad
                        ? (ports.secondary
                              ? 'runnerDominoExclude'
                              : 'runnerDominoPairTool')
                        : (ports.secondary
                              ? 'runnerNativeNoLinkTool'
                              : 'runnerNativeLinkTool'),
                  ),
                ),
              ),
            if (run is KeyedSudokuCellRoad)
              TextButton(
                key: const Key('runner-native-route-tool'),
                style: TextButton.styleFrom(foregroundColor: ink),
                onPressed: run.canEdit ? onTool : null,
                child: Text(
                  L.t(run.pencil ? 'runnerSudokuPencil' : 'runnerSudokuInk'),
                ),
              ),
            if (run is MapColourRoad)
              TextButton(
                key: const Key('runner-native-route-tool'),
                style: TextButton.styleFrom(foregroundColor: ink),
                onPressed: run.canEdit ? onTool : null,
                child: Text(
                  L.t(run.pencil ? 'runnerSudokuPencil' : 'runnerSudokuInk'),
                ),
              ),
            if (run is InertiaSlideRoad)
              TextButton(
                key: const Key('runner-inertia-bank'),
                style: TextButton.styleFrom(foregroundColor: ink),
                onPressed: run.canEdit && !run.dead ? onTool : null,
                child: Text(
                  L.t(
                    run.angled
                        ? 'runnerInertiaDiagonal'
                        : 'runnerInertiaCardinal',
                  ),
                ),
              ),
            if (slide != null && slide.pageCount > 1)
              TextButton(
                key: const Key('runner-slide-next-page'),
                style: TextButton.styleFrom(foregroundColor: ink),
                onPressed: run.canEdit ? onNextPage : null,
                child: Text(
                  '${L.t('runnerSlideDestinations')} ${slide.page + 1}/${slide.pageCount}',
                ),
              ),
          ],
        ),
        if (run is MapColourRoad)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 4; i++)
                Container(
                  key: ValueKey('runner-map-swatch-$i'),
                  width: 28,
                  height: 22,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Color(0xff000000 | run.roadColors[i]),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    MapColourRoad.swatches[i],
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
        if (run is FillingAreaRoad) _note(L.t('runnerFillingCells')),
        if (run is InertiaSlideRoad)
          _note(
            run.dead
                ? L.t('runnerInertiaDead')
                : L.f('runnerInertiaGems', {'n': '${run.gems}'}),
            id: 'runner-inertia-status',
          ),
        if (run is PegJumpRoad && run.deadEnd)
          _note(L.t('runnerPegsDeadEnd'), id: 'runner-pegs-dead-end'),
        if (run is RectangleAreaRoad)
          _note(
            L.t(
              run.staged != null
                  ? 'runnerRectangleReady'
                  : (run.selection == null
                        ? 'runnerRectangleStart'
                        : 'runnerRectangleEnd'),
            ),
          ),
        if (run is TentsAreaRoad && run.strip && run.selection != null)
          _note(L.t('runnerTentsPickEnd')),
        if (run is NonogramMarkRoad &&
            run.strip &&
            run.selection != null &&
            run.end == null)
          _note(L.t('runnerStripEnd')),
        if (run is SudokuCellRoad &&
            run is! FillingAreaRoad &&
            run is! RectangleAreaRoad &&
            run.selection == null)
          _note(L.t('runnerNativeChooseCell')),
        if (ports != null && ports.selection == null)
          _note(
            L.t(
              run is BridgesRouteRunner
                  ? 'runnerNativeChooseIsland'
                  : 'runnerNativeChooseCell',
            ),
          ),
        if (run is UntangleRouteRunner)
          _note(
            L.t(
              run.selected == null
                  ? 'runnerUntangleVertex'
                  : 'runnerUntangleDestination',
            ),
          ),
        if (run is BlackBoxRouteRunner) _note(L.t('runnerBlackBoxLegend')),
      ],
    );
  }

  Widget _traffic(BuildContext context, TrafficPathRunner run) {
    const cell = 26.0;
    final movement = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: cell * (tjSize + 1),
          height: cell * tjSize,
          child: Stack(
            textDirection: TextDirection.ltr,
            children: [
              for (var row = 0; row < tjSize; row++)
                for (var col = 0; col < tjSize; col++)
                  Positioned(
                    left: col * cell,
                    top: row * cell,
                    width: cell,
                    height: cell,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xff222c3b),
                        border: Border.all(
                          color: const Color(0xff586678),
                          width: .5,
                        ),
                      ),
                    ),
                  ),
              Positioned(
                left: cell * tjSize,
                top: cell * tjExitRow,
                width: cell,
                height: cell,
                child: Icon(
                  Icons.exit_to_app_rounded,
                  color: ink,
                  semanticLabel: L.t('runnerPathExit'),
                ),
              ),
              for (final (i, car) in run.board.cars.indexed)
                AnimatedPositioned(
                  key: ValueKey('runner-traffic-car-position-$i'),
                  left:
                      (car.horizontal ? run.board.positions[i] : car.fixed) *
                      cell,
                  top:
                      (car.horizontal ? car.fixed : run.board.positions[i]) *
                      cell,
                  width: (car.horizontal ? car.length : 1) * cell,
                  height: (car.horizontal ? 1 : car.length) * cell,
                  duration: movement,
                  child: Semantics(
                    label: i == 0
                        ? L.t('runnerPathRedCar')
                        : L.f('runnerPathCar', {'n': '$i'}),
                    selected: i == run.selection,
                    button: true,
                    child: GestureDetector(
                      key: ValueKey('runner-traffic-car-$i'),
                      behavior: HitTestBehavior.opaque,
                      onTap: run.canEdit ? () => onPick?.call(i) : null,
                      child: CustomPaint(
                        painter: ParkingCarPainter(
                          index: i,
                          horizontal: car.horizontal,
                          long: car.length == 3,
                          highlight: i == run.selection,
                          accent: const Color(0xffffdb84),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: const Key('runner-traffic-undo'),
              tooltip: L.t('btn_undo'),
              color: ink,
              onPressed: run.canUndo ? onUndo : null,
              icon: const Icon(Icons.undo_rounded),
            ),
            _note(
              L.f('runnerLabMoves', {'n': '${run.moves}'}),
              id: 'runner-traffic-moves',
            ),
          ],
        ),
        if (!run.laneMoves.any((move) => move != null))
          _note(L.t('runnerPathNoCarMove')),
      ],
    );
  }

  Widget _dots(DotsPathRunner run) {
    const cell = 30.0;
    final side = run.level.size * cell;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: side,
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  key: const Key('runner-dots-grid'),
                  painter: _DotsRoutePainter(run),
                ),
              ),
              for (var row = 0; row < run.level.size; row++)
                for (var col = 0; col < run.level.size; col++)
                  Positioned(
                    left: col * cell,
                    top: row * cell,
                    width: cell,
                    height: cell,
                    child: Semantics(
                      label: L.f('runnerLabCell', {
                        'r': '${row + 1}',
                        'c': '${col + 1}',
                      }),
                      child: GestureDetector(
                        key: ValueKey('runner-dots-cell-$row-$col'),
                        behavior: HitTestBehavior.opaque,
                        onTap: run.mayStartAt(dots.Cell(row, col))
                            ? () => onPick?.call(row * run.level.size + col)
                            : null,
                      ),
                    ),
                  ),
            ],
          ),
        ),
        if (run.activePair == null)
          _note(L.t('runnerPathPickPair'), id: 'runner-dots-pick')
        else
          TextButton(
            key: const Key('runner-dots-cancel'),
            onPressed: run.canEdit ? onClear : null,
            style: TextButton.styleFrom(foregroundColor: ink),
            child: Text(L.t('runnerPathCancelLine')),
          ),
      ],
    );
  }

  Widget _line(OneLinePathRunner run) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox.square(
        dimension: 155,
        child: CustomPaint(
          key: const Key('runner-one-line-graph'),
          painter: _LineRoutePainter(run, ink),
        ),
      ),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: const Key('runner-one-line-undo'),
            tooltip: L.t('btn_undo'),
            color: ink,
            onPressed: run.canUndo ? onUndo : null,
            icon: const Icon(Icons.undo_rounded),
          ),
          Flexible(
            child: _note(
              L.t(
                run.game.current == null
                    ? 'runnerPathStartVertex'
                    : 'runnerPathNextVertex',
              ),
            ),
          ),
          IconButton(
            key: const Key('runner-one-line-erase'),
            tooltip: L.t('runnerPathEraseLine'),
            color: ink,
            onPressed: run.canEdit && run.game.current != null ? onClear : null,
            icon: const Icon(Icons.cleaning_services_outlined),
          ),
        ],
      ),
    ],
  );

  Widget _trail(TrailMakingPathRunner run) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        width: TrailMakingPathRunner.fieldWidth,
        height: TrailMakingPathRunner.fieldHeight,
        child: CustomPaint(
          key: const Key('runner-chain-map'),
          painter: _ChainRoutePainter(run, ink),
        ),
      ),
      _note(
        '${L.t('nextLabel')}: ${run.game.layout.nodes[run.game.current].label}'
        '   ·   ${run.remainingSeconds} ${L.t('secShort')}'
        '   ·   ${L.t('errors')}: ${run.game.errors}',
        id: 'runner-chain-info',
      ),
    ],
  );
}

class _NativeRouteMarks extends CustomPainter {
  _NativeRouteMarks(this.run, this.view)
    : revision = switch (run) {
        final SlideRouteRunner slide => '${slide.anchor}:${slide.pageTargets}',
        final SlantRouteRunner slant => '${slant.selection}',
        final LoopyRouteRunner loop => '${loop.selection}',
        final GridPortsRouteRunner grid =>
          '${grid.selection}:${grid.secondary}',
        final UntangleRouteRunner untangle =>
          '${untangle.selected}:${untangle.destination}',
        final BlackBoxRouteRunner box => '${box.selected}',
        final FillingAreaRoad fill => '${fill.selected}',
        final RectangleAreaRoad rect => '${rect.selection}:${rect.opposite}',
        final TentsAreaRoad tents =>
          '${tents.selection}:${tents.end}:${tents.strip}',
        final NonogramMarkRoad pic => '${pic.selection}:${pic.end}',
        final KeyedSudokuCellRoad cell => '${cell.selection}:${cell.pencil}',
        final MapColourRoad map => '${map.selection}:${map.pencil}',
        final SignpostLinkRoad signs => '${signs.from}:${signs.to}',
        final SudokuCellRoad cell => '${cell.selection}',
        _ => '',
      };

  final NativeRouteBoardRunner run;
  final PuzzleViewport view;
  final String revision;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(view.origin.dx, view.origin.dy);
    canvas.scale(view.scale);
    final edge = Paint()
      ..color = const Color(0xff00596f)
      ..strokeWidth = 3 / view.scale
      ..style = PaintingStyle.stroke;
    switch (run) {
      case final SlideRouteRunner slide:
        for (final cell in slide.selection) {
          canvas.drawRect(slide.art.cells[cell].rect.deflate(2), edge);
        }
        for (final (i, target) in slide.pageTargets.indexed) {
          final center = slide.art.cells[target].rect.center;
          canvas.drawCircle(
            center,
            7 / view.scale,
            Paint()..color = edge.color,
          );
          _paintLabel(
            canvas,
            center,
            SlideRouteRunner.marks[i],
            Colors.white,
            11 / view.scale,
          );
        }
      case final SlantRouteRunner slant:
        if (slant.selection case final index?) {
          canvas.drawRect(slant.cellRect(index).deflate(2), edge);
        }
      case final LoopyRouteRunner loop:
        if (loop.selection case final index?) {
          final picked = loop.edges[index];
          canvas.drawLine(picked.a, picked.b, edge);
        }
      case final MapColourRoad map:
        if (map.selection case final point?) {
          final radius = 7 / view.scale;
          canvas.drawCircle(
            point,
            radius,
            Paint()..color = const Color(0xb2ffffff),
          );
          canvas.drawCircle(point, radius, edge);
        }
      case final SignpostLinkRoad signs:
        if (signs.from case final from?) {
          final start = signs.cellRect(from).deflate(2);
          canvas.drawRect(start, edge);
          if (signs.to case final to?) {
            final end = signs.cellRect(to).deflate(2);
            canvas.drawLine(start.center, end.center, edge);
            canvas.drawRect(end, edge);
          }
        }
      case final GridPortsRouteRunner grid:
        if (grid.selection case final index?) {
          final rect = grid.cellRect(index);
          canvas.drawRect(rect.deflate(2), edge);
          if (grid is BridgesRouteRunner) {
            for (final direction in GridRoadDirection.values) {
              if (grid.targetFor(direction) case final destination?) {
                canvas.drawCircle(
                  grid.cellRect(destination).center,
                  5 / view.scale,
                  edge,
                );
              }
            }
          }
          if (grid is PegJumpRoad) {
            for (final direction in GridRoadDirection.values) {
              if (grid.destination(index, direction) case final destination?) {
                canvas.drawCircle(
                  grid.cellRect(destination).center,
                  5 / view.scale,
                  edge,
                );
              }
            }
          }
        }
      case final UntangleRouteRunner untangle:
        if (untangle.selected case final from?) {
          canvas.drawCircle(from, 10 / view.scale, edge);
          if (untangle.destination case final to?) {
            canvas.drawLine(from, to, edge);
            canvas.drawCircle(to, 7 / view.scale, edge);
          }
        }
      case final BlackBoxRouteRunner box:
        if (box.selected case (final x, final y)) {
          canvas.drawRect(
            Rect.fromCenter(
              center: box.center(x, y),
              width: box.tile - 4.0,
              height: box.tile - 4.0,
            ),
            edge,
          );
        }
      case final FillingAreaRoad fill:
        for (final cell in fill.selected) {
          canvas.drawRect(fill.cellRect(cell).deflate(2), edge);
        }
      case final RectangleAreaRoad rect:
        if (rect.staged case final staged?) {
          canvas.drawRect(staged.deflate(1), edge);
        } else if (rect.selection case final cell?) {
          canvas.drawRect(rect.cellRect(cell).deflate(2), edge);
        }
      case final TentsAreaRoad tents:
        if (tents.selection case final cell?) {
          final center = tents.cellRect(cell);
          final end = tents.end;
          canvas.drawRect(
            (end == null ? center : center.expandToInclude(tents.cellRect(end)))
                .deflate(2),
            edge,
          );
        }
      case final NonogramMarkRoad pic:
        for (final cell in pic.staged) {
          canvas.drawRect(pic.cellRect(cell).deflate(2), edge);
        }
      case final MagnetPairRoad mag:
        if (mag.selection case final a?) {
          canvas.drawRect(
            mag
                .cellRect(a)
                .expandToInclude(mag.cellRect(mag.partner[a]!))
                .deflate(2),
            edge,
          );
        }
      case final SudokuCellRoad puzzle:
        if (puzzle.selection case final cell?) {
          if (puzzle is KeyedSudokuCellRoad && puzzle.pencil) {
            edge.color = const Color(0xff97551a);
          }
          canvas.drawRect(puzzle.cellRect(cell).deflate(2), edge);
        }
      default:
        break;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_NativeRouteMarks oldDelegate) =>
      oldDelegate.run != run ||
      oldDelegate.revision != revision ||
      oldDelegate.view.scale != view.scale;
}

Color _pathColor(String hex) =>
    Color(int.parse(hex.substring(1), radix: 16) | 0xff000000);

void _paintLabel(
  Canvas canvas,
  Offset center,
  String label,
  Color color, [
  double size = 13,
]) {
  final painter = TextPainter(
    text: TextSpan(
      text: label,
      style: TextStyle(
        color: color,
        fontWeight: FontWeight.w800,
        fontSize: size,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  painter.paint(canvas, center - Offset(painter.width / 2, painter.height / 2));
  painter.dispose();
}

class _DotsRoutePainter extends CustomPainter {
  _DotsRoutePainter(this.run)
    : revision = (
        run,
        run.game.paths.values.map((path) => path.join()).join('|'),
        run.draft.join(),
      );
  final DotsPathRunner run;
  final (DotsPathRunner, String, String) revision;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / run.level.size;
    Offset position(dots.Cell p) =>
        Offset((p.col + .5) * cell, (p.row + .5) * cell);
    for (var r = 0; r < run.level.size; r++) {
      for (var c = 0; c < run.level.size; c++) {
        final rect = Rect.fromLTWH(c * cell, r * cell, cell, cell);
        canvas.drawRect(
          rect,
          Paint()
            ..color = run.level.walls.contains(dots.Cell(r, c))
                ? const Color(0xff586475)
                : const Color(0xffedf5f6),
        );
        canvas.drawRect(
          rect,
          Paint()
            ..color = const Color(0xffa6bdc6)
            ..style = PaintingStyle.stroke,
        );
      }
    }
    for (final pair in run.level.pairs) {
      final color = _pathColor(pair.color);
      final path = run.activePair == pair ? run.draft : run.game.paths[pair.id];
      if (path != null) {
        for (var i = 1; i < path.length; i++) {
          canvas.drawLine(
            position(path[i - 1]),
            position(path[i]),
            Paint()
              ..strokeWidth = 7
              ..strokeCap = StrokeCap.round
              ..color = color,
          );
        }
      }
      for (final end in pair.ends) {
        canvas.drawCircle(position(end), 10, Paint()..color = color);
        _paintLabel(canvas, position(end), pair.symbol, Colors.white, 12);
      }
      if (run.activePair == pair) {
        canvas.drawCircle(
          position(run.draft.last),
          9,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = const Color(0xff032637),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_DotsRoutePainter oldDelegate) =>
      oldDelegate.revision != revision;
}

class _LineRoutePainter extends CustomPainter {
  _LineRoutePainter(this.run, this.ink)
    : revision = (run, run.game.current, run.game.trail.join('|'));
  final OneLinePathRunner run;
  final Color ink;
  final (OneLinePathRunner, String?, String) revision;

  @override
  void paint(Canvas canvas, Size size) {
    final level = run.level;
    Offset point(String id) {
      final v = level.vertexById(id);
      return Offset(v.x * size.width, v.y * size.height);
    }

    for (final edge in level.edges) {
      final a = point(edge.a);
      final b = point(edge.b);
      final delta = b - a;
      final used = run.game.used[edge.id] ?? 0;
      final paint = Paint()
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round
        ..color = used >= edge.passes
            ? const Color(0xff75ebc5)
            : const Color(0xff7e94aa);
      canvas.drawLine(a, b, paint);
      if (edge.passes == 2 && used < 2 && delta.distance > 0) {
        final offset = Offset(-delta.dy, delta.dx) / delta.distance * 4;
        canvas.drawLine(a + offset, b + offset, paint);
      }
      if (edge.oneWay && delta.distance > 0) {
        final middle = (a + b) / 2;
        final forward = delta / delta.distance * 5;
        final side = Offset(-forward.dy, forward.dx);
        canvas.drawLine(middle - forward + side, middle + forward, paint);
        canvas.drawLine(middle - forward - side, middle + forward, paint);
      }
    }
    for (final vertex in level.vertices) {
      final p = point(vertex.id);
      final current = run.game.current == vertex.id;
      final start = run.game.current == null && level.startHint == vertex.id;
      canvas.drawCircle(
        p,
        12,
        Paint()
          ..color = current ? const Color(0xff008677) : const Color(0xff253c54),
      );
      if (current || start) {
        canvas.drawCircle(
          p,
          12,
          Paint()
            ..color = const Color(0xffa4ffe1)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
      _paintLabel(canvas, p, run.label(vertex.id), ink);
    }
  }

  @override
  bool shouldRepaint(_LineRoutePainter oldDelegate) =>
      oldDelegate.revision != revision || oldDelegate.ink != ink;
}

class _ChainRoutePainter extends CustomPainter {
  _ChainRoutePainter(this.run, this.ink) : cursor = run.game.current;
  final TrailMakingPathRunner run;
  final Color ink;
  final int cursor;

  @override
  void paint(Canvas canvas, Size size) {
    final nodes = run.game.layout.nodes;
    Offset point(int i) => Offset(nodes[i].x, nodes[i].y);
    final radius = math.min(15.0, run.game.layout.size * .5);
    final paint = Paint()
      ..color = const Color(0xff8be6fc)
      ..strokeWidth = 3;
    for (var i = 1; i < run.game.current; i++) {
      canvas.drawLine(point(i - 1), point(i), paint);
    }
    for (final (i, node) in nodes.indexed) {
      final p = point(i);
      canvas.drawCircle(
        p,
        radius,
        Paint()
          ..color = i < run.game.current
              ? const Color(0xff086f7c)
              : const Color(0xff375375),
      );
      _paintLabel(canvas, p, node.label, ink);
    }
  }

  @override
  bool shouldRepaint(_ChainRoutePainter oldDelegate) =>
      oldDelegate.run != run ||
      oldDelegate.cursor != cursor ||
      oldDelegate.ink != ink;
}
