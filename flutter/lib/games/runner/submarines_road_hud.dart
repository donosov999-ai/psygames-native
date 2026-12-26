import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../submarines/model.dart' show Cell;
import 'submarines_road.dart';

class SubmarinesRoadHud extends StatelessWidget {
  const SubmarinesRoadHud({
    super.key,
    required this.run,
    required this.ink,
    this.updated,
  });

  final SubmarinesRoad run;
  final Color ink;
  final ValueChanged<VoidCallback>? updated;

  @override
  Widget build(BuildContext context) {
    final reveal = updated == null;
    final sunk = run.sunkCells;
    final remaining = reveal
        ? run.board.sea.ships.values
              .expand((ship) => ship)
              .toSet()
              .difference(sunk)
        : const <Cell>{};
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 236),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${L.t('subShots')} ${run.shots}/${run.board.budget} · ${L.t('subSunk')} ${run.score}/${run.possible}',
            style: TextStyle(color: ink, fontWeight: FontWeight.w800),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          for (var row = 0; row < run.size; row++)
            Row(
              textDirection: TextDirection.ltr,
              children: [
                for (var half = 0; half < 2; half++) ...[
                  if (half > 0) const SizedBox(width: 4),
                  Expanded(child: _bank(row, half, sunk, remaining)),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _bank(int row, int half, Set<Cell> sunk, Set<Cell> remaining) {
    final bank = row * 2 + half;
    final selected = run.selectedRow == bank && updated != null;
    final label = '${run.cellName(bank, 0)}–${run.cellName(bank, 2)}';
    final water = selected ? const Color(0xffbdf3ed) : const Color(0xffe0f3fc);
    return Semantics(
      button: updated != null,
      selected: selected,
      label: label,
      child: InkWell(
        key: ValueKey('runner-sea-bank-$row-$half'),
        onTap: run.canEdit && updated != null
            ? () => updated!(() => run.selectRow(bank))
            : null,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: water,
            border: Border.all(
              color: selected
                  ? const Color(0xff0f817c)
                  : const Color(0xffa3cbe0),
            ),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(
            textDirection: TextDirection.ltr,
            children: [
              for (var col = 0; col < 3; col++)
                Expanded(child: _cell(run.cellAt(bank, col), sunk, remaining)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cell(int id, Set<Cell> sunk, Set<Cell> remaining) {
    final cell = run.coord(id);
    final shot = run.board.sea.shots[cell];
    final (icon, label, color) = switch (shot) {
      _ when sunk.contains(cell) => (
        Icons.directions_boat_filled,
        L.t('subSunk'),
        const Color(0xff303b59),
      ),
      true => (Icons.close, L.t('subHit'), const Color(0xff9b3042)),
      false => (Icons.circle_outlined, L.t('subMiss'), const Color(0xff366c8b)),
      _ when remaining.contains(cell) => (
        Icons.directions_boat_outlined,
        L.t('subFleet'),
        const Color(0xff52728b),
      ),
      _ => (null, '', const Color(0xff174559)),
    };
    return SizedBox(
      key: ValueKey('runner-sea-cell-$id'),
      height: 25,
      child: Center(
        child: icon == null
            ? Text(
                '${String.fromCharCode(65 + cell.$2)}${cell.$1 + 1}',
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              )
            : Icon(icon, size: 16, color: color, semanticLabel: label),
      ),
    );
  }
}
