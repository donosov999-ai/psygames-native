import 'package:flutter/material.dart';

import '../../shell/aurora_scope.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/l10n.dart';
import '../sudoku/keypad.dart';

import 'fleet_art.dart';
import 'model.dart';

class ObserverFleetBoard extends StatefulWidget {
  const ObserverFleetBoard({
    super.key,
    required this.fleet,
    required this.onChanged,
    this.maxBoardWidth = 420,
  });

  final ObserverFleet fleet;
  final VoidCallback onChanged;
  final double maxBoardWidth;

  @override
  State<ObserverFleetBoard> createState() => _ObserverFleetBoardState();
}

class _ObserverFleetBoardState extends State<ObserverFleetBoard> {
  int? _length;
  var _heading = FleetHeading.right;
  FleetCell? _focus;
  var _rejected = false;

  @override
  void didUpdateWidget(ObserverFleetBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fleet == widget.fleet) return;
    _length = null;
    _heading = FleetHeading.right;
    _focus = null;
    _rejected = false;
  }

  void _tap(FleetCell point, List<int> sizes) {
    final fleet = widget.fleet;
    if (fleet.puzzle.observers.contains(point)) {
      setState(() => _focus = _focus == point ? null : point);
      return;
    }
    if (fleet.solved) return;
    if (fleet.shipAt(point) != null) {
      fleet.removeAt(point);
    } else {
      final length = _length ?? sizes.lastOrNull;
      if (length == null ||
          !fleet.place(ObservedShip(point, _heading, length))) {
        setState(() => _rejected = true);
        return;
      }
    }
    setState(() => _rejected = false);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final fleet = widget.fleet;
    final puzzle = fleet.puzzle;
    final sizes = puzzle.fleets.single.toSet().toList();
    final selected = _length ?? sizes.last;
    final colors = GamePlaySurface.boardOf(context);
    final observations = {
      for (final point in puzzle.observers) point: fleet.visible(point),
    };
    final score = observations.values.fold(0, (sum, set) => sum + set.length);
    final focused = observations[_focus];
    final seen =
        focused ?? observations.values.expand((points) => points).toSet();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          '${L.t('diogenUiLogicalFleetObserverBoardVisible')}: $score'
          '  ·  ${L.t('goalLabel')}: ≤${puzzle.observerTarget}',
          key: const Key('fleet-observers-score'),
          style: Theme.of(context).textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
        Text(
          [
            for (final (i, cells) in observations.values.indexed)
              '${String.fromCharCode(65 + i)}: ${cells.length}',
          ].join('   ·   '),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: widget.maxBoardWidth),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Column(
                children: [
                  for (var row = 0; row < puzzle.side; row++)
                    Row(
                      children: [
                        for (var column = 0; column < puzzle.side; column++)
                          Expanded(
                            child: _pointCell(
                              colors,
                              (row: row, column: column),
                              seen,
                              sizes,
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
        if (!fleet.solved)
          Theme(
            data: AuroraFrame.of(context) ?? Theme.of(context),
            child: SudokuKeys(
              values: [...sizes, -1, -2],
              selectedValues: {
                selected,
                _heading == FleetHeading.right ? -1 : -2,
              },
              onErase: null,
              onPaint: (_) {},
              canUse: (value) => value < 0 || fleet.remaining(value) > 0,
              digitKey: (value) => ValueKey(switch (value) {
                -1 => 'observer-heading-right',
                -2 => 'observer-heading-down',
                _ => 'observer-length-$value',
              }),
              icon: (value) {
                if (value < 0) {
                  return Icon(
                    value == -1 ? Icons.arrow_forward : Icons.arrow_downward,
                    semanticLabel: L.t(
                      value == -1
                          ? 'diogenUiPuzzlesDominoBalanceHorizontal'
                          : 'diogenUiPuzzlesDominoBalanceVertical',
                    ),
                  );
                }
                return Tooltip(
                  message: L.f('diogenUiLogicalFleetObserverBoardLengthLeft', {
                    'v0': '$value',
                    'v1': '${fleet.remaining(value)}',
                  }),
                  child: Text(
                    '$value × ${fleet.remaining(value)}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                );
              },
              onDigit: (value) => setState(() {
                if (value < 0) {
                  _heading = value == -1
                      ? FleetHeading.right
                      : FleetHeading.down;
                } else {
                  _length = value;
                }
                _rejected = false;
              }),
            ),
          ),
        if (_rejected)
          Text(
            L.t('diogenUiLogicalFleetObserverBoardThisShipDoesNotFit'),
            style: TextStyle(color: colors.wrongInk),
            textAlign: TextAlign.center,
          ),
      ],
    );
  }

  Widget _pointCell(
    GameColors colors,
    FleetCell point,
    Set<FleetCell> seen,
    List<int> sizes,
  ) {
    final fleet = widget.fleet;
    final observerIndex = fleet.puzzle.observers.indexOf(point);
    final selectedObserver = _focus == point;
    final ship = fleet.shipAt(point);
    final visible = seen.contains(point);
    final label = observerIndex >= 0
        ? String.fromCharCode(65 + observerIndex)
        : null;
    final background = observerIndex >= 0
        ? selectedObserver
              ? Color.lerp(colors.cell, colors.highlight, .55)
              : Color.lerp(colors.cell, colors.highlight, .28)
        : fleetOcean(colors, point);

    return AspectRatio(
      aspectRatio: 1,
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: selectedObserver ? colors.selected : colors.boardLine,
            width: selectedObserver ? 2 : .6,
          ),
        ),
        child: InkWell(
          key: ValueKey('observer-point-${point.row}-${point.column}'),
          onTap: fleet.solved && label == null
              ? null
              : () => _tap(point, sizes),
          child: LayoutBuilder(
            builder: (_, bounds) {
              final edge = bounds.biggest.shortestSide;
              return Semantics(
                label: label == null
                    ? ship == null
                          ? L.t('diogenUiLogicalFleetObserverBoardEmptyPoint')
                          : visible
                          ? L.t('diogenUiLogicalFleetObserverBoardVisiblePoint')
                          : L.t('diogenUiLogicalFleetObserverBoardHiddenPoint')
                    : L.f('diogenUiLogicalFleetObserverBoardObserver', {
                        'v0': label,
                      }),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (ship != null) ...[
                      CustomPaint(
                        key: ValueKey(
                          'observer-hull-${point.row}-${point.column}',
                        ),
                        painter: FleetHullPainter(
                          joins: {
                            for (final d in FleetHeading.values)
                              if (ship.cells.contains((
                                row: point.row + d.dr,
                                column: point.column + d.dc,
                              )))
                                d,
                          },
                          body: visible ? colors.wrong : colors.selected,
                          light: colors.cell,
                        ),
                      ),
                      if (visible)
                        Align(
                          alignment: const Alignment(.59, -.72),
                          child: Icon(
                            Icons.visibility_rounded,
                            size: edge * .27,
                            color: colors.wrongInk,
                          ),
                        ),
                    ],
                    if (label != null)
                      ExcludeSemantics(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.visibility_outlined,
                              size: edge * .42,
                              color: colors.onCell,
                            ),
                            Text(
                              label,
                              style: TextStyle(
                                color: colors.onCell,
                                fontWeight: FontWeight.w900,
                                fontSize: edge * .28,
                                height: 1,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
