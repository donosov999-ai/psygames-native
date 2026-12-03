import 'dart:math';

enum RowDirection { forward, backward }

enum RowHint { target, stepOne, stepTwo, doubleValue, sum, equivalent, initial }

enum SequenceResult { hit, miss, finished, ignored }

typedef Sign = ({String glyph, int? picture});

class SequenceRow {
  const SequenceRow(
    this.signs, {
    this.direction = RowDirection.forward,
    this.hint = RowHint.target,
  });

  final List<Sign> signs;
  final RowDirection direction;
  final RowHint hint;
}

class SequenceLevel {
  const SequenceLevel(
    this.side,
    this.rows, {
    this.shuffleEvery = 0,
    this.reverseRowAfterFour = false,
  });

  final int side;
  final List<SequenceRow> rows;
  final int shuffleEvery;
  final bool reverseRowAfterFour;
}

typedef SequenceCell = ({int row, int sign, Sign face});

/// Row and sign index together identify a cell even when two rows look alike.
class SequenceBoard {
  SequenceBoard(this.level, this.random)
    : _orders = [
        for (final row in level.rows)
          List<int>.generate(
            row.signs.length,
            (i) => row.direction == RowDirection.forward
                ? i
                : row.signs.length - 1 - i,
          ),
      ],
      _cursors = List.filled(level.rows.length, 0) {
    if (level.rows.isEmpty ||
        level.rows.length > 4 ||
        level.rows.any(
          (row) =>
              row.signs.isEmpty || row.signs.toSet().length != row.signs.length,
        )) {
      throw ArgumentError('Invalid Schulte rows');
    }
    cells = [
      for (var row = 0; row < level.rows.length; row++)
        for (var sign = 0; sign < level.rows[row].signs.length; sign++)
          (row: row, sign: sign, face: level.rows[row].signs[sign]),
    ];
    if (cells.length != level.side * level.side) {
      throw ArgumentError('Incorrect Schulte board area');
    }
    cells.shuffle(random);
  }

  final SequenceLevel level;
  final Random random;
  final List<List<int>> _orders;
  final List<int> _cursors;
  late final List<SequenceCell> cells;
  final _found = <(int, int)>{};
  int active = 0;
  bool reversed = false;

  bool get done => _found.length == cells.length;
  bool found(SequenceCell cell) => _found.contains((cell.row, cell.sign));
  int completedInRow(int row) => _cursors[row];
  Sign get target => done
      ? previous(active)!
      : level.rows[active].signs[_orders[active][_cursors[active]]];
  Sign? previous(int row) => _cursors[row] == 0
      ? null
      : level.rows[row].signs[_orders[row][_cursors[row] - 1]];
  RowDirection direction(int row) =>
      reversed && row == 0 ? RowDirection.backward : level.rows[row].direction;

  SequenceResult press(int position) {
    if (done || position < 0 || position >= cells.length) {
      return SequenceResult.ignored;
    }
    final cell = cells[position];
    if (cell.row != active || cell.sign != _orders[active][_cursors[active]]) {
      return SequenceResult.miss;
    }
    _found.add((cell.row, cell.sign));
    _cursors[active]++;
    if (done) return SequenceResult.finished;

    if (level.reverseRowAfterFour && _found.length == 16) {
      final order = _orders.first;
      final cursor = _cursors.first;
      order.replaceRange(
        cursor,
        order.length,
        order.skip(cursor).toList().reversed.toList(),
      );
      reversed = true;
    }
    do {
      active = (active + 1) % _orders.length;
    } while (_cursors[active] == _orders[active].length);
    if (level.shuffleEvery > 0 && _found.length % level.shuffleEvery == 0) {
      cells.shuffle(random);
    }
    return SequenceResult.hit;
  }
}
