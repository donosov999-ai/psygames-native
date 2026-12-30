import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import 'fleet_art.dart';
import 'model.dart';
import 'quad_fleet.dart';

class QuadFleetBoard extends StatelessWidget {
  const QuadFleetBoard({
    super.key,
    required this.puzzle,
    required this.rounds,
    this.focus,
    this.onMark,
  });

  final QuadFleetPuzzle puzzle;
  final List<FleetRound> rounds;
  final int? focus;
  final void Function(int quadrant, FleetCell cell)? onMark;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final side = puzzle.side;
    final zoom = focus;
    final stride = side + 1;
    final dimension = zoom == null ? 2 * side + 3 : side + 2;
    final offsets = <int, ({int row, int column})>{
      if (zoom != null)
        zoom: (row: 1, column: 1)
      else
        for (var i = 0; i < 4; i++)
          i: (row: 1 + (i ~/ 2) * stride, column: 1 + (i % 2) * stride),
    };

    FleetCell labelAt(int quadrant, FleetHeading edge, int lane) {
      final offset = offsets[quadrant]!;
      return switch (edge) {
        FleetHeading.up => (row: offset.row - 1, column: offset.column + lane),
        FleetHeading.right => (
          row: offset.row + lane,
          column: offset.column + side,
        ),
        FleetHeading.down => (
          row: offset.row + side,
          column: offset.column + lane,
        ),
        FleetHeading.left => (
          row: offset.row + lane,
          column: offset.column - 1,
        ),
      };
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final extent = math.min(constraints.maxWidth, constraints.maxHeight);
        final cellSize = extent / dimension;
        Widget at(FleetCell cell, Widget child) => Positioned(
          left: cell.column * cellSize,
          top: cell.row * cellSize,
          width: cellSize,
          height: cellSize,
          child: child,
        );

        final children = <Widget>[];
        for (final entry in offsets.entries) {
          final quadrant = entry.key;
          final offset = entry.value;
          final round = rounds[quadrant];
          for (final cell in round.puzzle.allCells) {
            children.add(
              at((
                row: offset.row + cell.row,
                column: offset.column + cell.column,
              ), _tile(quadrant, cell, round, colors, cellSize)),
            );
          }
          for (final clue in puzzle.externalClues[quadrant]) {
            children.add(
              at(
                labelAt(quadrant, clue.edge, clue.lane),
                _clue(clue.length, colors, cellSize),
              ),
            );
          }
        }
        for (final (index, seam) in QuadFleetPuzzle.seams.indexed) {
          if (zoom != null && zoom != seam.a && zoom != seam.b) continue;
          final anchor = zoom == seam.b ? seam.b : seam.a;
          final edge = anchor == seam.b ? seam.bEdge : seam.aEdge;
          for (final clue in puzzle.seamClues[index]) {
            children.add(
              at(
                labelAt(anchor, edge, clue.lane),
                _clue(clue.length, colors, cellSize, seam: true),
              ),
            );
          }
        }
        return Center(
          child: SizedBox.square(
            dimension: extent,
            child: Stack(children: children),
          ),
        );
      },
    );
  }

  Widget _clue(
    int number,
    GameColors colors,
    double size, {
    bool seam = false,
  }) => Padding(
    padding: EdgeInsets.all(size * .10),
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * .10),
        border: seam ? Border.all(color: colors.boardLineStrong) : null,
        color: seam ? colors.cellAlt : null,
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$number',
            style: TextStyle(
              fontSize: size * .50,
              fontWeight: FontWeight.w800,
              color: colors.onCell,
            ),
          ),
        ),
      ),
    ),
  );

  Widget _tile(
    int quadrant,
    FleetCell cell,
    FleetRound round,
    GameColors colors,
    double size,
  ) {
    final ink = round.cells[round.index(cell)];
    final ship = ink == 1;
    final water = ink == round.water;
    final tile = DecoratedBox(
      decoration: BoxDecoration(
        color: fleetOcean(colors, cell),
        border: Border.all(color: colors.boardLine, width: .65),
      ),
      child: ship
          ? CustomPaint(
              painter: FleetHullPainter(
                joins: {
                  for (final direction in FleetHeading.values)
                    if (_joins(round, cell, direction)) direction,
                },
                body: colors.selected,
                light: colors.cell,
              ),
            )
          : water
          ? Icon(Icons.waves_rounded, color: colors.inkPlaced, size: size * .42)
          : null,
    );
    if (onMark == null || round.puzzle.locked(cell)) return tile;
    return Semantics(
      button: true,
      selected: ship,
      label: '${quadrant + 1}, ${cell.row + 1}, ${cell.column + 1}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        key: ValueKey('quad-fleet-$quadrant-${cell.row}-${cell.column}'),
        onTap: () => onMark!(quadrant, cell),
        child: tile,
      ),
    );
  }

  bool _joins(FleetRound round, FleetCell cell, FleetHeading direction) {
    final neighbor = (
      row: cell.row + direction.dr,
      column: cell.column + direction.dc,
    );
    return round.puzzle.contains(neighbor) &&
        round.cells[round.index(neighbor)] == 1;
  }
}
