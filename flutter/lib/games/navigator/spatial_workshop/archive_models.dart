part of 'model.dart';

const _symbols = ['●', '▲', '■', '◆', '✦', '⬟'];
const _letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

String _symbol(int value) => value < 0 ? '·' : _symbols[value];
String _letter(int value) => _letters[value];

abstract class ArchivePuzzle extends WorkshopPuzzle {
  const ArchivePuzzle(int buttons) : super(1, 1, buttons);
  List<List<String>> diagram(WorkshopMove state);
  List<String> get buttons;
  bool get singleAnswer => false;
}

abstract class ArchiveChoice extends ArchivePuzzle {
  const ArchiveChoice(super.buttons);
  int get answer;

  @override
  bool get singleAnswer => true;

  @override
  List<int> get solution => [answer];

  @override
  WorkshopMove play(List<int> actions) {
    final chosen = actions.lastOrNull;
    return _state(
      [?chosen],
      won: chosen == answer,
      failed: chosen != null && chosen != answer,
    );
  }
}

class TileLanguage extends ArchiveChoice {
  const TileLanguage(
    this.arrows,
    this.patterns, {
    this.start,
    this.end,
    this.labels,
  }) : super(3);
  final List<List<int>> arrows, patterns;
  final int? start, end;
  final List<int>? labels;

  int _tile(int state) => labels?[state] ?? state;

  bool accepts(List<int> sequence) {
    var states = <int>{
      for (var i = 0; i < arrows.length; i++)
        if ((start == null || start == i) && _tile(i) == sequence.first) i,
    };
    for (final tile in sequence.skip(1)) {
      states = {
        for (final state in states)
          for (final next in arrows[state])
            if (_tile(next) == tile) next,
      };
    }
    return end == null ? states.isNotEmpty : states.contains(end);
  }

  String _stateLabel(int node) => labels == null
      ? _symbol(node)
      : '${_letter(node)}${_symbol(_tile(node))}';

  @override
  int get answer =>
      patterns.indexed.singleWhere((option) => !accepts(option.$2)).$1;
  @override
  List<String> get buttons => ['A', 'B', 'C'];

  @override
  List<List<String>> diagram(WorkshopMove state) => [
    if (start != null) ['⚑', _stateLabel(start!), '→', '◎', _stateLabel(end!)],
    for (final (i, edges) in arrows.indexed)
      if (edges.isNotEmpty) [_stateLabel(i), '→', ...edges.map(_stateLabel)],
    for (final (i, pattern) in patterns.indexed)
      [_letter(i), ...pattern.map(_symbol)],
  ];
}

typedef Balloon = ({int x, int y, int dx, int dy});

class BalloonFrame extends ArchivePuzzle {
  BalloonFrame(this.side, this.stems, this.example) : super(stems.length);
  final int side;
  final List<Balloon> stems;
  final List<int> example;

  Set<int> squares(int index, int length) {
    final stem = stems[index];
    return {
      for (var offset = 0; offset < length; offset++)
        (stem.y + stem.dy * offset) * side + stem.x + stem.dx * offset,
    };
  }

  List<int> _step(List<int> before, int index) {
    final result = [...before];
    if (before[index] != 0) {
      result[index] = 0;
      return result;
    }
    final occupied = {
      for (final (i, length) in before.indexed)
        if (i != index) ...squares(i, length),
    };
    final stem = stems[index];
    for (var length = 0; length < side; length++) {
      final x = stem.x + stem.dx * length, y = stem.y + stem.dy * length;
      if (x < 0 ||
          x >= side ||
          y < 0 ||
          y >= side ||
          occupied.contains(y * side + x)) {
        break;
      }
      result[index]++;
    }
    return result;
  }

  List<int> lengths(List<int> actions) =>
      actions.fold(List<int>.filled(choices, 0), _step);

  @override
  List<int> get solution => example;
  @override
  late final List<int> target = lengths(example);
  @override
  List<String> get buttons => [for (var i = 0; i < choices; i++) _letter(i)];

  @override
  WorkshopMove play(List<int> actions) {
    final cells = lengths(actions);
    final won = actions.length <= example.length && _same(cells, target);
    return _state(
      cells,
      won: won,
      legal: actions.length <= example.length,
      failed: actions.length == example.length && !won,
    );
  }

  List<List<String>> frame(List<int> lengths) {
    final colors = <int, String>{
      for (final (index, length) in lengths.indexed)
        for (final cell in squares(index, length)) cell: _letter(index),
    };
    return [
      for (var y = 0; y < side; y++)
        [for (var x = 0; x < side; x++) colors[y * side + x] ?? '·'],
    ];
  }

  @override
  List<List<String>> diagram(WorkshopMove state) => [
    ...frame(target),
    ['↓'],
    ...frame(state.cells),
    [
      for (final (i, stem) in stems.indexed)
        '${_letter(i)} ${stem.dx == 1
            ? '→'
            : stem.dx == -1
            ? '←'
            : stem.dy == 1
            ? '↓'
            : '↑'}',
    ],
  ];
}

class BrickTransfer extends ArchivePuzzle {
  BrickTransfer(this.rows, this.from, this.destination)
    : super(from.length * from.length);
  final int rows;
  final List<List<int>> from, destination;
  int get columns => from.length;
  List<int> get _start => [
    ...from.map((stack) => stack.length),
    ...List.filled(columns, 0),
  ];

  // Bricks are staggered. A brick may have two supports on a lower row.
  bool _obstructed(
    List<int> heights,
    int column,
    int row, {
    required bool removing,
  }) {
    final neighbor = row.isEven ? column - 1 : column + 1;
    if (neighbor < 0 || neighbor >= columns) return false;
    return removing ? heights[neighbor] > row + 1 : heights[neighbor] < row;
  }

  @override
  late final List<int> solution = _solve([]);

  List<int> _solve(List<int> path) {
    if (play(path).won) return path;
    for (var action = 0; action < choices; action++) {
      final next = [...path, action];
      if (!play(next).legal) continue;
      final moves = _solve(next);
      if (moves.isNotEmpty) return moves;
    }
    if (path.isEmpty) throw StateError('Brick wall has no solution');
    return [];
  }

  @override
  List<String> get buttons => [
    for (var source = 0; source < columns; source++)
      for (var destination = 0; destination < columns; destination++)
        '${source + 1} → ${destination + 1}',
  ];

  @override
  WorkshopMove play(List<int> actions) {
    final position = _start;
    var legal = true;
    for (final action in actions) {
      final source = action ~/ columns;
      final goal = action % columns;
      final high = position[source];
      final low = position[columns + goal];
      if (high == 0 ||
          low == destination[goal].length ||
          from[source][high - 1] != destination[goal][low] ||
          _obstructed(
            position.take(columns).toList(),
            source,
            high - 1,
            removing: true,
          ) ||
          _obstructed(
            position.skip(columns).toList(),
            goal,
            low,
            removing: false,
          )) {
        legal = false;
        break;
      }
      position[source]--;
      position[columns + goal]++;
    }
    return _state(
      position,
      legal: legal,
      won: position.take(columns).every((height) => height == 0),
    );
  }

  @override
  List<List<String>> diagram(WorkshopMove state) => [
    for (var y = rows - 1; y >= 0; y--)
      [
        for (var col = 0; col < columns; col++)
          _symbol(y < state.cells[col] ? from[col][y] : -1),
        '→',
        for (var col = 0; col < columns; col++)
          y < state.cells[columns + col]
              ? _symbol(destination[col][y])
              : y < destination[col].length
              ? '(${_symbol(destination[col][y])})'
              : '·',
      ],
    [
      for (var i = 1; i <= columns; i++) '$i',
      '→',
      for (var i = 1; i <= columns; i++) '$i',
    ],
  ];
}

class ZoneSearch extends ArchivePuzzle {
  ZoneSearch(this.regions, this.hidden) : super(regions + 1);
  final int regions, hidden;
  int get minimum => (regions - 1).bitLength;

  @override
  List<String> get buttons => [...List.generate(regions, _letter), '?'];

  @override
  late final List<int> solution = _example();

  List<int> _example() {
    final moves = <int>[];
    var possible = List<int>.generate(regions, (i) => i);
    while (possible.length > 1) {
      final half = possible.take(possible.length ~/ 2);
      final picked = half.toSet();
      moves.addAll(half);
      moves.add(regions);
      possible = possible
          .where((cell) => picked.contains(cell) == picked.contains(hidden))
          .toList();
    }
    return moves;
  }

  @override
  WorkshopMove play(List<int> actions) {
    var possible = (1 << regions) - 1;
    var picked = 0, queries = 0, reply = -1;
    var legal = true;
    for (final action in actions) {
      if (action == regions) {
        if (picked == 0 || picked == possible || queries == minimum) {
          legal = false;
          break;
        }
        final capacity = 1 << (minimum - queries - 1);
        if (_bitCount(picked) > capacity ||
            _bitCount(possible ^ picked) > capacity) {
          legal = false;
          break;
        }
        final yes = picked & (1 << hidden) != 0;
        possible &= yes ? picked : ~picked;
        reply = yes ? 1 : 0;
        picked = 0;
        queries++;
      } else {
        if (possible & (1 << action) == 0 || queries == minimum) {
          legal = false;
          break;
        }
        picked ^= 1 << action;
      }
    }
    final won = possible == 1 << hidden;
    return _state(
      [possible, picked, queries, reply],
      legal: legal,
      won: won,
      failed: queries == minimum && !won,
    );
  }

  @override
  List<List<String>> diagram(WorkshopMove state) => [
    for (var row = 0; row < (regions + 3) ~/ 4; row++)
      [
        for (var col = 0; col < 4 && row * 4 + col < regions; col++)
          _zone(state.cells[0], state.cells[1], row * 4 + col),
      ],
    [
      '?${state.cells[2]}/$minimum',
      const ['', '−', '+'][state.cells[3] + 1],
    ],
  ];

  int _bitCount(int mask) {
    var count = 0;
    while (mask != 0) {
      mask &= mask - 1;
      count++;
    }
    return count;
  }

  String _zone(int allowed, int picked, int index) {
    final mask = 1 << index;
    if (allowed & mask == 0) return '·';
    if (picked & mask != 0) return '${_letter(index)}●';
    return _letter(index);
  }
}

typedef RingClue = ({Set<int> neighbors, int count});

class RingSupplies extends ArchivePuzzle {
  RingSupplies(this.regions, this.total, this.clues) : super(regions + 1);
  final int regions, total;
  final List<RingClue> clues;

  bool matches(int mask) {
    final filled = {
      for (var i = 0; i < regions; i++)
        if (mask & (1 << i) != 0) i,
    };
    return filled.length == total &&
        clues.every(
          (clue) => clue.neighbors.intersection(filled).length == clue.count,
        );
  }

  late final List<int> validMasks = [
    for (var mask = 0; mask < 1 << regions; mask++)
      if (matches(mask)) mask,
  ];
  late final int common = validMasks.reduce((left, right) => left & right);

  @override
  List<int> get solution => [
    for (var cell = 0; cell < regions; cell++)
      if (common & (1 << cell) != 0) cell,
    regions,
  ];
  @override
  List<String> get buttons => [...List.generate(regions, _letter), '✓'];

  @override
  WorkshopMove play(List<int> actions) {
    var mask = 0, won = false, failed = false;
    for (final action in actions) {
      if (action == regions) {
        won = mask == common;
        failed = !won;
      } else {
        mask ^= 1 << action;
        failed = false;
      }
    }
    return _state([mask], won: won, failed: failed);
  }

  @override
  List<List<String>> diagram(WorkshopMove state) => [
    ['Σ', '$total'],
    for (final clue in clues)
      [clue.neighbors.map(_letter).join(' '), '=', '${clue.count}'],
    [
      for (var cell = 0; cell < regions; cell++)
        if (state.cells.single & (1 << cell) != 0)
          '${_letter(cell)}●'
        else
          _letter(cell),
    ],
  ];
}

class LogicLamps extends ArchivePuzzle {
  LogicLamps(this.input, this.gates, this.outputs) : super(outputs.length + 1);
  final List<bool> input;
  final List<(int, int, bool)> gates;
  final List<int> outputs;

  List<bool> signal() {
    final values = [...input];
    for (final (a, b, xor) in gates) {
      values.add(xor ? values[a] != values[b] : values[a] && values[b]);
    }
    return values;
  }

  Set<int> get _expected {
    final values = signal();
    return {
      for (final (i, output) in outputs.indexed)
        if (values[output]) i,
    };
  }

  @override
  List<int> get solution => [..._expected, outputs.length];
  @override
  List<String> get buttons => [...outputs.map(_letter), '✓'];

  @override
  WorkshopMove play(List<int> actions) {
    final selected = List.filled(outputs.length, 0);
    var won = false, failed = false;
    for (final action in actions) {
      if (action == outputs.length) {
        won = selected.indexed.every(
          (pair) => (pair.$2 == 1) == _expected.contains(pair.$1),
        );
        failed = !won;
      } else {
        selected[action] ^= 1;
        failed = false;
      }
    }
    return _state(selected, won: won, failed: failed);
  }

  @override
  List<List<String>> diagram(WorkshopMove state) => [
    [for (final (i, on) in input.indexed) '${_letter(i)} ${on ? '●' : '○'}'],
    for (final (i, gate) in gates.indexed)
      [
        _letter(gate.$1),
        gate.$3 ? '⊕' : '∧',
        _letter(gate.$2),
        '→',
        _letter(input.length + i),
      ],
    [
      for (final (i, output) in outputs.indexed)
        '${_letter(output)} ${state.cells[i] == 1 ? '●' : '○'}',
    ],
  ];
}

class TokenTransitions extends ArchivePuzzle {
  TokenTransitions(this.places, this.initial, this.goal, this.transitions)
    : super(transitions.length);
  final int places, initial, goal;
  final List<(int, int)> transitions;

  int? fire(int state, int action) {
    final (inputs, outputs) = transitions[action];
    if (state & inputs != inputs) return null;
    return (state & ~inputs) | outputs;
  }

  @override
  late final List<int> solution = _shortest(
    initial,
    choices,
    fire,
    (state) => state == goal,
  );
  @override
  List<String> get buttons => [for (var i = 0; i < choices; i++) '${i + 1}'];

  @override
  WorkshopMove play(List<int> actions) {
    var position = initial;
    var legal = true;
    for (final action in actions) {
      final next = fire(position, action);
      if (next == null) {
        legal = false;
        break;
      }
      position = next;
    }
    return _state([position], legal: legal, won: position == goal);
  }

  String _set(int mask) => [
    for (var cell = 0; cell < places; cell++)
      if (mask & (1 << cell) != 0) _letter(cell),
  ].join(' ');

  @override
  List<List<String>> diagram(WorkshopMove state) => [
    [
      for (var cell = 0; cell < places; cell++)
        '${_letter(cell)} ${state.cells.single & (1 << cell) != 0 ? '●' : '○'}',
    ],
    ['◎', _set(goal)],
    for (final (i, (source, target)) in transitions.indexed)
      ['${i + 1}', _set(source), '→', _set(target)],
  ];
}

typedef GridPoint = (int, int);

class SeparatingLine extends ArchiveChoice {
  const SeparatingLine(this.first, this.second, this.probe) : super(3);
  final List<GridPoint> first, second;
  final GridPoint probe;

  static int _cross(GridPoint a, GridPoint b, GridPoint c) =>
      (b.$1 - a.$1) * (c.$2 - a.$2) - (b.$2 - a.$2) * (c.$1 - a.$1);

  static bool _on(GridPoint a, GridPoint b, GridPoint point) =>
      _cross(a, b, point) == 0 &&
      (point.$1 - a.$1) * (point.$1 - b.$1) <= 0 &&
      (point.$2 - a.$2) * (point.$2 - b.$2) <= 0;

  static bool _contains(List<GridPoint> points, GridPoint p) {
    if (points.contains(p)) return true;
    for (var i = 0; i < points.length; i++) {
      for (var j = i + 1; j < points.length; j++) {
        final a = points[i], b = points[j];
        if (_on(a, b, p)) return true;
        for (var k = j + 1; k < points.length; k++) {
          final c = points[k];
          if (_cross(a, b, c) == 0) continue;
          final edges = [_cross(a, b, p), _cross(b, c, p), _cross(c, a, p)];
          if (edges.every((v) => v >= 0) || edges.every((v) => v <= 0)) {
            return true;
          }
        }
      }
    }
    return false;
  }

  static bool _intersects(List<GridPoint> a, List<GridPoint> b) {
    if (a.any((p) => _contains(b, p)) || b.any((p) => _contains(a, p))) {
      return true;
    }
    for (var i = 0; i < a.length; i++) {
      for (var j = i + 1; j < a.length; j++) {
        for (var k = 0; k < b.length; k++) {
          for (var l = k + 1; l < b.length; l++) {
            if (_cross(a[i], a[j], b[k]) * _cross(a[i], a[j], b[l]) < 0 &&
                _cross(b[k], b[l], a[i]) * _cross(b[k], b[l], a[j]) < 0) {
              return true;
            }
          }
        }
      }
    }
    return false;
  }

  @override
  int get answer => _intersects(first, [...second, probe])
      ? 0
      : _intersects([...first, probe], second)
      ? 1
      : 2;

  @override
  List<String> get buttons => ['●', '▲', '?'];

  @override
  List<List<String>> diagram(WorkshopMove state) => [
    for (var y = 0; y < 6; y++)
      [
        for (var x = 0; x < 6; x++)
          if ((x, y) == probe)
            '?'
          else if (first.contains((x, y)))
            '●'
          else if (second.contains((x, y)))
            '▲'
          else
            '·',
      ],
  ];
}

class BuildingOrder extends ArchiveChoice {
  const BuildingOrder(this.buildings) : super(3);
  final List<List<String>> buildings;

  bool allowed(List<String> rows) {
    final bridge = rows.indexWhere((row) => row.contains('='));
    final start = rows[bridge].indexOf('='),
        end = rows[bridge].lastIndexOf('=');
    final supported = [for (var x = start; x <= end; x++) x].any(
      (x) => bridge + 1 < rows.length && '■▭'.contains(rows[bridge + 1][x]),
    );
    final noBaseAbove = rows
        .take(bridge)
        .every(
          (row) =>
              [for (var x = start; x <= end; x++) row[x]]
                  .every((part) => !'■▭'.contains(part)),
        );
    return supported && noBaseAbove;
  }

  @override
  int get answer =>
      buildings.indexed.singleWhere((entry) => !allowed(entry.$2)).$1;
  @override
  List<String> get buttons => ['A', 'B', 'C'];

  @override
  List<List<String>> diagram(WorkshopMove state) => [
    ['A', 'B', 'C'],
    for (var row = 0; row < buildings.first.length; row++)
      [for (final shape in buildings) shape[row].split('').join(' ')],
  ];
}

class FlowerCopy extends ArchivePuzzle {
  FlowerCopy(this.signs, this.start) : super(3);
  final List<int> signs;
  final int start;

  List<int> simulate() {
    final pending = [...signs];
    final flowers = List.filled(signs.length, -1);
    var sign = start;
    while (sign >= 0 && pending[sign] >= 0) {
      final color = pending[sign];
      flowers[sign] = color;
      pending[sign] = -1;
      var right = sign + 1;
      while (right < signs.length &&
          (pending[right] >= 0 || flowers[right] >= 0)) {
        right++;
      }
      if (right >= signs.length) {
        throw StateError('Flower bed runs out of gaps');
      }
      flowers[right] = color;
      sign = right - 1;
      while (sign >= 0 && pending[sign] < 0) {
        sign--;
      }
    }
    return flowers;
  }

  @override
  late final List<int> solution = simulate();

  @override
  List<String> get buttons => ['●', '▲', '■'];

  @override
  WorkshopMove play(List<int> actions) {
    final finalGuess = actions.length == signs.length;
    final won = finalGuess && _same(actions, solution);
    return _state(
      actions,
      won: won,
      failed: finalGuess && !won,
      legal: actions.length <= signs.length,
    );
  }

  @override
  List<List<String>> diagram(WorkshopMove state) => [
    [
      for (final (i, value) in signs.indexed)
        '${i == start ? '⚑' : ''}${_symbol(value)}',
    ],
    [
      for (var i = 0; i < signs.length; i++)
        _symbol(i < state.cells.length ? state.cells[i] : -1),
    ],
  ];
}

class KeyPaths extends ArchivePuzzle {
  KeyPaths(this.next, this.goal) : super(next.length + 1);
  final List<int> next;
  final int goal;

  bool reaches(int start) {
    final seen = <int>{};
    var box = start;
    while (box >= 0 && seen.add(box)) {
      if (box == goal) return true;
      box = next[box];
    }
    return false;
  }

  List<bool> get _expected =>
      next.indexed.map((entry) => reaches(entry.$1)).toList();
  @override
  List<int> get solution => [
    for (final (i, valid) in _expected.indexed)
      if (valid) i,
    next.length,
  ];
  @override
  List<String> get buttons => [...List.generate(next.length, _letter), '✓'];

  @override
  WorkshopMove play(List<int> actions) {
    final selected = List.filled(next.length, 0);
    var finished = false, won = false;
    final expected = _expected;
    for (final action in actions) {
      finished = action == next.length;
      if (finished) {
        won = selected.indexed.every(
          (pair) => (pair.$2 == 1) == expected[pair.$1],
        );
      } else {
        selected[action] ^= 1;
      }
    }
    return _state(selected, won: won, failed: finished && !won);
  }

  @override
  List<List<String>> diagram(WorkshopMove state) => [
    for (final (i, target) in next.indexed)
      [_letter(i), if (i == goal) '⚑' else '→ ${_letter(target)}'],
    [
      for (final (i, chosen) in state.cells.indexed)
        '${_letter(i)} ${chosen == 1 ? '●' : '○'}',
    ],
  ];
}

typedef Melody = (int, int, int);

class PyramidPaths extends ArchivePuzzle {
  PyramidPaths(this.start, this.must, this.banned, this.example)
    : super(start.length + 1);
  final List<int> start, example;
  final Set<Melody> must, banned;

  Set<Melody> paths(List<int> pyramid) => {
    (pyramid[0], pyramid[1], pyramid[3]),
    (pyramid[0], pyramid[1], pyramid[4]),
    (pyramid[0], pyramid[2], pyramid[4]),
    (pyramid[0], pyramid[2], pyramid[5]),
  };

  @override
  late final List<int> solution = _example();
  @override
  List<String> get buttons => [
    ...List.generate(start.length, (i) => '${i + 1}'),
    '✓',
  ];

  List<int> _example() {
    final cells = [...start];
    final actions = <int>[];
    for (var i = 0; i < cells.length; i++) {
      if (cells[i] == example[i]) continue;
      final other = cells.indexOf(example[i]);
      actions.addAll([i, other]);
      final previous = cells[i];
      cells[i] = cells[other];
      cells[other] = previous;
    }
    actions.add(start.length);
    return actions;
  }

  @override
  WorkshopMove play(List<int> actions) {
    final cells = [...start];
    int? selected;
    var checked = false, won = false;
    for (final action in actions) {
      checked = action == start.length;
      if (checked) {
        final possible = paths(cells);
        won =
            possible.containsAll(must) && possible.intersection(banned).isEmpty;
      } else if (selected case final int first) {
        final previous = cells[first];
        cells[first] = cells[action];
        cells[action] = previous;
        selected = null;
      } else {
        selected = action;
      }
    }
    return _state(
      [...cells, selected ?? -1],
      won: won,
      failed: checked && !won,
    );
  }

  String _piece(List<int> values, int cell) =>
      '${cell + 1}${values.last == cell ? '▸' : ' '}${_symbol(values[cell])}';
  String _melody(Melody path) =>
      [_symbol(path.$1), _symbol(path.$2), _symbol(path.$3)].join(' → ');

  @override
  List<List<String>> diagram(WorkshopMove state) => [
    [_piece(state.cells, 0)],
    [_piece(state.cells, 1), _piece(state.cells, 2)],
    [_piece(state.cells, 3), _piece(state.cells, 4), _piece(state.cells, 5)],
    for (final wanted in must) ['✓', _melody(wanted)],
    for (final forbidden in banned) ['×', _melody(forbidden)],
  ];
}

typedef Features = (int, int, int);

class PartTransform extends ArchiveChoice {
  const PartTransform(this.before, this.stimulus, this.examples, this.options)
    : super(3);
  final Features before, stimulus;
  final List<(Features, Features, Features)> examples;
  final List<Features> options;

  Features transform(Features shape, Features input) =>
      (shape.$1 + input.$1, shape.$2 - input.$2, shape.$3 + input.$3);

  @override
  int get answer => options.indexOf(transform(before, stimulus));
  @override
  List<String> get buttons => ['A', 'B', 'C'];

  List<String> _parts(Features f) => ['◉${f.$1}', '◒${f.$2}', '◈${f.$3}'];

  @override
  List<List<String>> diagram(WorkshopMove state) => [
    for (final (base, input, result) in examples)
      [..._parts(base), '+', ..._parts(input), '→', ..._parts(result)],
    [..._parts(before), '+', ..._parts(stimulus), '→', '?'],
    for (final (i, option) in options.indexed) [_letter(i), ..._parts(option)],
  ];
}

class RouteRead extends ArchiveChoice {
  const RouteRead(this.next, this.start, this.objects, this.options) : super(3);
  final List<int> next, objects;
  final int start;
  final List<List<int>> options;

  List<int> collect() {
    final seen = <int>{};
    final collected = <int>[];
    var node = start;
    while (node >= 0 && seen.add(node)) {
      if (objects[node] >= 0) collected.add(objects[node]);
      node = next[node];
    }
    return collected;
  }

  @override
  int get answer =>
      options.indexed.singleWhere((pair) => _same(collect(), pair.$2)).$1;
  @override
  List<String> get buttons => ['A', 'B', 'C'];

  @override
  List<List<String>> diagram(WorkshopMove state) => [
    for (final (i, toward) in next.indexed)
      [
        '${i == start ? '⚑' : ''}${_letter(i)}',
        _symbol(objects[i]),
        '→',
        toward < 0 ? '◎' : _letter(toward),
      ],
    for (final (i, option) in options.indexed)
      [_letter(i), ...option.map(_symbol)],
  ];
}

class TraceLayers extends ArchivePuzzle {
  const TraceLayers(this.layers, this.crossings) : super(layers);
  final int layers;
  final List<(int, int)> crossings;

  bool valid(List<int> actions) {
    if (actions.length != layers || actions.toSet().length != layers) {
      return false;
    }
    return crossings.every(
      (trace) => actions.indexOf(trace.$1) < actions.indexOf(trace.$2),
    );
  }

  @override
  List<int> get solution {
    final sorted = <int>[];
    while (sorted.length < layers) {
      sorted.add(
        Iterable<int>.generate(layers).firstWhere(
          (layer) =>
              !sorted.contains(layer) &&
              crossings
                  .where((crossing) => crossing.$2 == layer)
                  .every((crossing) => sorted.contains(crossing.$1)),
        ),
      );
    }
    return sorted;
  }

  @override
  List<String> get buttons => List.generate(layers, _symbol);

  @override
  WorkshopMove play(List<int> actions) {
    final legal =
        actions.length <= layers && actions.toSet().length == actions.length;
    final won = legal && valid(actions);
    return _state(
      actions,
      legal: legal,
      won: won,
      failed: legal && actions.length == layers && !won,
    );
  }

  @override
  List<List<String>> diagram(WorkshopMove state) => [
    for (final (below, above) in crossings)
      [_symbol(below), '↓', _symbol(above)],
    [
      ...state.cells.map(_symbol),
      for (var i = state.cells.length; i < layers; i++) '·',
    ],
  ];
}

class TreeGrowth extends ArchiveChoice {
  const TreeGrowth(this.nodes, this.estimates) : super(3);
  final List<(int, int)> nodes;
  final List<int> estimates;

  int get heightInEdges {
    final depth = <int>[];
    for (final (parent, _) in nodes) {
      depth.add(parent < 0 ? 0 : depth[parent] + 1);
    }
    return depth.reduce((a, b) => a > b ? a : b);
  }

  @override
  int get answer => estimates.indexOf(heightInEdges);
  @override
  List<String> get buttons => estimates.map((steps) => '$steps').toList();

  @override
  List<List<String>> diagram(WorkshopMove state) => [];
}
