import 'model.dart' show FleetCell;

const fleetRetrogradeRoute = '/games/logical-fleet?mode=retrograde';

/// The grid offers an optional segment in every cell. A mask lists the
/// directions in which that segment would join the rest of its ship.
class RetrogradeFleet {
  RetrogradeFleet({
    required this.side,
    required List<int> lengths,
    required List<int> outlines,
  }) : lengths = List.unmodifiable(lengths),
       outlines = List.unmodifiable(outlines) {
    if (side < 2 ||
        side > 7 ||
        outlines.length != side * side ||
        outlines.any((mask) => !const {0, 1, 2, 4, 5, 8, 10}.contains(mask)) ||
        lengths.isEmpty ||
        lengths.any((length) => length < 1 || length > side)) {
      throw ArgumentError('Invalid retrograde fleet definition');
    }
  }

  final int side;
  final List<int> lengths;
  final List<int> outlines;

  late final _fleets = _scan();
  int get fullFleetCount => _fleets.count;
  Set<FleetCell> get forcedShip => Set.unmodifiable([
    if (_fleets.common.length == 1)
      for (final cell in _fleets.common.single)
        (row: cell ~/ side, column: cell % side),
  ]);

  int outlineAt(FleetCell cell) => outlines[cell.row * side + cell.column];

  bool accepts(Map<FleetCell, int> marked) {
    final answer = forcedShip;
    return answer.isNotEmpty &&
        marked.length == answer.length &&
        marked.entries.every(
          (entry) => entry.value == 1 && answer.contains(entry.key),
        );
  }

  bool hasCompleteOutlines(Set<FleetCell> marked) =>
      marked.isNotEmpty &&
      marked.every((cell) {
        final (row, column) = (cell.row, cell.column);
        final joins =
            (marked.contains((row: row - 1, column: column)) ? 1 : 0) |
            (marked.contains((row: row, column: column + 1)) ? 2 : 0) |
            (marked.contains((row: row + 1, column: column)) ? 4 : 0) |
            (marked.contains((row: row, column: column - 1)) ? 8 : 0);
        return outlineAt(cell) == joins;
      });

  ({int count, List<List<int>> common}) _scan() {
    final ordered = lengths.toList()..sort((a, b) => b.compareTo(a));
    final candidates = {
      for (final size in ordered.toSet()) size: _candidates(size).toList(),
    };
    final chosen = <_Placement>[];
    Map<BigInt, List<int>> common = {};
    var count = 0;

    void visit(int ship, BigInt blocked, int begin) {
      if (ship == ordered.length) {
        final fleet = {
          for (final placement in chosen) placement.occupied: placement.cells,
        };
        if (count++ == 0) {
          common = fleet;
        } else {
          common.removeWhere((mask, _) => !fleet.containsKey(mask));
        }
        return;
      }

      final size = ordered[ship];
      final options = candidates[size]!;
      final repeated = ship + 1 < ordered.length && ordered[ship + 1] == size;
      for (var index = begin; index < options.length; index++) {
        final candidate = options[index];
        if (candidate.occupied & blocked != BigInt.zero) continue;
        chosen.add(candidate);
        visit(ship + 1, blocked | candidate.blocked, repeated ? index + 1 : 0);
        chosen.removeLast();
      }
    }

    visit(0, BigInt.zero, 0);
    return (count: count, common: common.values.toList());
  }

  Iterable<_Placement> _candidates(int size) sync* {
    for (var row = 0; row < side; row++) {
      for (var col = 0; col < side; col++) {
        for (final vertical
            in size == 1 ? const [false] : const [false, true]) {
          if ((vertical ? row : col) + size > side) continue;
          final cells = [
            for (var i = 0; i < size; i++)
              (row + (vertical ? i : 0)) * side + col + (vertical ? 0 : i),
          ];
          final back = vertical ? 1 : 8;
          final forward = vertical ? 4 : 2;
          if (cells.indexed.any(
            (entry) =>
                outlines[entry.$2] !=
                ((entry.$1 == 0 ? 0 : back) |
                    (entry.$1 == size - 1 ? 0 : forward)),
          )) {
            continue;
          }
          var occupied = BigInt.zero;
          var blocked = BigInt.zero;
          for (final cell in cells) {
            occupied |= BigInt.one << cell;
            final y = cell ~/ side;
            final x = cell % side;
            for (var r = y - 1; r <= y + 1; r++) {
              for (var c = x - 1; c <= x + 1; c++) {
                if (r >= 0 && r < side && c >= 0 && c < side) {
                  blocked |= BigInt.one << (r * side + c);
                }
              }
            }
          }
          yield (cells: cells, occupied: occupied, blocked: blocked);
        }
      }
    }
  }
}

typedef _Placement = ({List<int> cells, BigInt occupied, BigInt blocked});
