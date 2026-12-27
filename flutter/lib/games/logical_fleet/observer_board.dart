import 'package:flutter/material.dart';

import '../../shell/l10n.dart';

import 'model.dart';

class ObserverFleetBoard extends StatefulWidget {
  const ObserverFleetBoard({
    super.key,
    required this.fleet,
    required this.onChanged,
  });

  final ObserverFleet fleet;
  final VoidCallback onChanged;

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
    final colors = Theme.of(context).colorScheme;
    final observations = {
      for (final point in puzzle.observers) point: fleet.visible(point),
    };
    final score = observations.values.fold(0, (sum, set) => sum + set.length);
    final focused = observations[_focus];
    final seen =
        focused ?? observations.values.expand((points) => points).toSet();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${L.t('diogenUiLogicalFleetObserverBoardVisible')}: $score'
          '  ·  ${L.t('goalLabel')}: ≤${puzzle.observerTarget}',
          key: const Key('fleet-observers-score'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Text(
          [
            for (final (i, cells) in observations.values.indexed)
              '${String.fromCharCode(65 + i)}: ${cells.length}',
          ].join('   ·   '),
        ),
        const SizedBox(height: 8),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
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
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          children: [
            for (final size in sizes)
              ChoiceChip(
                key: ValueKey('observer-length-$size'),
                label: Text('$size × ${fleet.remaining(size)}'),
                tooltip: L.f('diogenUiLogicalFleetObserverBoardLengthLeft', {
                  'v0': '${size}',
                  'v1': '${fleet.remaining(size)}',
                }),
                selected: selected == size,
                onSelected: fleet.remaining(size) == 0
                    ? null
                    : (_) => setState(() {
                        _length = size;
                        _rejected = false;
                      }),
              ),
          ],
        ),
        if (!fleet.solved)
          Wrap(
            spacing: 6,
            children: [
              for (final heading in [FleetHeading.right, FleetHeading.down])
                ChoiceChip(
                  key: ValueKey('observer-heading-${heading.name}'),
                  label: Text(heading.symbol),
                  selected: _heading == heading,
                  onSelected: (_) => setState(() {
                    _heading = heading;
                    _rejected = false;
                  }),
                ),
            ],
          ),
        if (_rejected)
          Text(
            L.t('diogenUiLogicalFleetObserverBoardThisShipDoesNotFit'),
            style: TextStyle(color: colors.error),
          ),
      ],
    );
  }

  Widget _pointCell(
    ColorScheme colors,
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
    final ink = visible ? colors.error : colors.primary;
    final background = observerIndex >= 0
        ? selectedObserver
              ? colors.tertiaryContainer
              : colors.secondaryContainer
        : (point.row + point.column).isEven
        ? colors.surfaceContainerLow
        : colors.surfaceContainerHighest;

    return Padding(
      padding: const EdgeInsets.all(1),
      child: AspectRatio(
        aspectRatio: 1,
        child: Material(
          color: background,
          borderRadius: BorderRadius.circular(3),
          child: InkWell(
            key: ValueKey('observer-point-${point.row}-${point.column}'),
            onTap: fleet.solved && label == null
                ? null
                : () => _tap(point, sizes),
            child: CustomPaint(
              painter: ship == null
                  ? null
                  : _ObserverConnections(ink, [
                      for (final direction in FleetHeading.values)
                        if (ship.cells.contains((
                          row: point.row + direction.dr,
                          column: point.column + direction.dc,
                        )))
                          direction,
                    ]),
              child: Center(
                child: Text(
                  label ??
                      (ship == null
                          ? '·'
                          : visible
                          ? '●'
                          : '○'),
                  style: TextStyle(
                    color: ship == null ? colors.onSurface : ink,
                    fontWeight: label == null
                        ? FontWeight.normal
                        : FontWeight.bold,
                    fontSize: 19,
                  ),
                  semanticsLabel: label == null
                      ? ship == null
                            ? L.t('diogenUiLogicalFleetObserverBoardEmptyPoint')
                            : visible
                            ? L.t(
                                'diogenUiLogicalFleetObserverBoardVisiblePoint',
                              )
                            : L.t(
                                'diogenUiLogicalFleetObserverBoardHiddenPoint',
                              )
                      : L.f('diogenUiLogicalFleetObserverBoardObserver', {
                          'v0': '${label}',
                        }),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ObserverConnections extends CustomPainter {
  const _ObserverConnections(this.color, this.directions);

  final Color color;
  final List<FleetHeading> directions;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.5;
    for (final direction in directions) {
      canvas.drawLine(
        center,
        center +
            Offset(
              direction.dc * (size.width / 2 + 1),
              direction.dr * (size.height / 2 + 1),
            ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ObserverConnections oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.directions.length != directions.length ||
      !oldDelegate.directions.every(directions.contains);
}
