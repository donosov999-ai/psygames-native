import 'package:flutter/material.dart';

import '../../../shell/puzzle_cover_art.dart';

import '../../../shell/game_shell.dart';
import '../../../shell/l10n.dart';
import '../domino_balance/screen.dart';
import '../domino_layout.dart' show DominoLayout;
import 'abc.dart';
import 'equations.dart';
import 'loop.dart';
import 'model.dart';

enum DominoPlacementMode { sums, abc, loop, equations }

class DominoSumsScreen extends StatefulWidget {
  const DominoSumsScreen({super.key, this.mode = DominoPlacementMode.sums});

  final DominoPlacementMode mode;

  static String get title =>
      L.locale == 'ru' ? 'Домино с суммами' : 'Domino sums';

  static String get abcTitle =>
      L.locale == 'ru' ? 'ABC-домино' : 'ABC dominoes';

  static String get loopTitle =>
      L.locale == 'ru' ? 'Оптимальное домино' : 'Optimum dominoes';

  static String get equationsTitle =>
      L.locale == 'ru' ? 'Уравнения из домино' : 'Domino equations';

  static void choose(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const PuzzleCover('069', size: 40),
                title: Text(DominoBalanceScreen.title),
                onTap: () {
                  Navigator.of(sheet).pop();
                  DominoBalanceScreen.open(context);
                },
              ),
              for (final mode in DominoPlacementMode.values)
                ListTile(
                  leading: PuzzleCover(switch (mode) {
                    DominoPlacementMode.sums => '087',
                    DominoPlacementMode.abc => '073',
                    DominoPlacementMode.loop => '116',
                    DominoPlacementMode.equations => '026',
                  }, size: 40),
                  title: Text(_titleFor(mode)),
                  onTap: () {
                    Navigator.of(sheet).pop();
                    Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => DominoSumsScreen(mode: mode),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  static String _titleFor(DominoPlacementMode mode) => switch (mode) {
    DominoPlacementMode.sums => title,
    DominoPlacementMode.abc => abcTitle,
    DominoPlacementMode.loop => loopTitle,
    DominoPlacementMode.equations => equationsTitle,
  };

  @override
  State<DominoSumsScreen> createState() => _DominoSumsScreenState();
}

class _DominoSumsScreenState extends State<DominoSumsScreen> {
  var _level = 0;
  late final _boards = _newBoards();
  DominoLayout get _board => _boards[_level];
  String get _prefix => 'domino-${widget.mode.name}';

  List<DominoLayout> _newBoards() => switch (widget.mode) {
    DominoPlacementMode.sums => DominoSums.levels(),
    DominoPlacementMode.abc => [DominoAbc.level()],
    DominoPlacementMode.loop => DominoLoop.levels(),
    DominoPlacementMode.equations => [DominoEquations()],
  };

  DominoPips? _tile;
  int? _first;
  var _reverse = false;
  var _row = 0;
  var _column = 0;
  var _slotRejected = false;

  void _restart({bool next = false}) {
    if (next) {
      _level = (_level + 1) % _boards.length;
    }
    _boards[_level] = _newBoards()[_level];
    _tile = null;
    _first = null;
    _reverse = false;
    _row = _column = 0;
    _slotRejected = false;
  }

  void _tap(int cell) {
    final board = _board;
    if (board is DominoEquations) {
      _row = cell ~/ board.width;
      _column = cell % board.width;
      _slotRejected = false;
    }
    if (board.partnerAt(cell) != null) {
      _board.remove(cell);
      _first = null;
      return;
    }
    if (_tile case final tile?) {
      if (board is DominoEquations) {
        if (board.place(
          cell,
          board.slotPartner(cell),
          tile,
          reverse: _reverse,
        )) {
          _tile = null;
        } else {
          _slotRejected = true;
        }
        return;
      }
      if (_first case final a?) {
        if (_board.place(a, cell, tile, reverse: _reverse)) {
          if (_board.remaining[tile] == 0) _tile = null;
          _first = null;
          return;
        }
      }
      _first = _first == cell ? null : cell;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ru = L.locale == 'ru';
    final colors = Theme.of(context).colorScheme;
    final abc = _board is DominoAbc ? _board as DominoAbc : null;
    final loop = _board is DominoLoop ? _board as DominoLoop : null;
    final equations = _board is DominoEquations
        ? _board as DominoEquations
        : null;
    final solved = _board.solved;
    return GameShell(
      title: DominoSumsScreen._titleFor(widget.mode),
      allowPause: false,
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            abc != null
                ? ru
                      ? 'Разложи все костяшки. В каждой строке и столбце нужны числа от 1 до 5 по одному разу. Подсказка у края показывает первое занятое поле с этой стороны.'
                      : 'Place every domino. Each row and column needs the digits 1 to 5 once. A clue gives the first occupied square from that edge.'
                : loop != null
                ? ru
                      ? 'Собери из всех костяшек одну петлю. Половинки соседних костяшек должны совпадать. Петля не касается себя даже углами, кроме соседних клеток на повороте. Складывай числа, которые читаются слева направо до пробела.'
                      : 'Make one loop using every domino. Adjacent domino ends must match. The loop cannot touch itself, even diagonally, except across a turn. Add the numbers read left to right, splitting at gaps.'
                : equations != null
                ? ru
                      ? 'Заполни размеченные пары клеток. На выделенные места подходят только костяшки с 7 или 8. Все равенства должны сойтись, числа не могут начинаться с нуля.'
                      : 'Fill the marked pairs. Only dominoes with a 7 or 8 go in the highlighted slots. Every equation must hold, and numbers cannot start with zero.'
                : ru
                ? 'Размести все костяшки. Число в подсказке равно сумме точек двух белых клеток, которые касаются её стороной.'
                : 'Place all dominoes. Each clue sums the pips of the two white squares touching it by a side.',
          ),
          const SizedBox(height: 8),
          Text(
            equations != null
                ? ru
                      ? 'Выбери костяшку и нажми на клетку для её первой половинки. Номера строк и буквы столбцов показывают их уравнения.'
                      : 'Pick a domino and tap the square for its first half. Tap a row number or column letter to read its equation.'
                : ru
                ? 'Выбери костяшку, затем две соседние клетки. Нажми на уложенную костяшку, чтобы вернуть её.'
                : 'Pick a domino, then two adjacent cells. Tap a placed domino to return it.',
          ),
          const SizedBox(height: 12),
          if (loop != null) ...[
            Wrap(
              spacing: 8,
              children: [
                for (final (index, board) in _boards.indexed)
                  ChoiceChip(
                    key: ValueKey('domino-loop-board-$index'),
                    label: Text('${board.width}×${board.height}'),
                    selected: _level == index,
                    onSelected: (_) => setState(() {
                      _level = index;
                      _tile = null;
                      _first = null;
                      _reverse = false;
                    }),
                  ),
              ],
            ),
            Text(
              '${ru ? 'Сумма' : 'Sum'}: ${loop.score}  ·  '
              '${ru ? 'Цель' : 'Target'}: ${loop.target}',
              key: const Key('domino-loop-score'),
            ),
          ],
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final height = loop == null
                        ? (abc != null ? 40.0 : 44.0)
                        : (constraints.maxWidth / loop.width).clamp(0.0, 48.0);
                    final board = Table(
                      defaultVerticalAlignment:
                          TableCellVerticalAlignment.middle,
                      columnWidths: {
                        if (equations != null) 0: const FixedColumnWidth(32),
                        if (abc != null) ...{
                          0: const FixedColumnWidth(24),
                          _board.width + 1: const FixedColumnWidth(24),
                        },
                      },
                      children: [
                        if (abc != null) _columnClues(abc, colors, top: true),
                        if (equations != null)
                          TableRow(
                            children: [
                              const SizedBox(height: 36),
                              for (var col = 0; col < equations.width; col++)
                                _equationHeader(
                                  equations,
                                  col,
                                  colors,
                                  vertical: true,
                                ),
                            ],
                          ),
                        for (var row = 0; row < _board.height; row++)
                          TableRow(
                            children: [
                              if (equations != null)
                                _equationHeader(
                                  equations,
                                  row,
                                  colors,
                                  vertical: false,
                                ),
                              if (abc != null)
                                _edge(
                                  abc.left[row],
                                  abc.lineCorrect(row, vertical: false),
                                  colors,
                                ),
                              for (var col = 0; col < _board.width; col++)
                                _cell(
                                  row * _board.width + col,
                                  colors,
                                  solved: solved && loop == null,
                                  height: height,
                                ),
                              if (abc != null)
                                _edge(
                                  abc.right[row],
                                  abc.lineCorrect(row, vertical: false),
                                  colors,
                                ),
                            ],
                          ),
                        if (abc != null) _columnClues(abc, colors, top: false),
                      ],
                    );
                    return loop != null && loop.width > 5
                        ? InteractiveViewer(maxScale: 2.4, child: board)
                        : board;
                  },
                ),
              ),
            ),
          ),
          if (equations != null) ...[
            const SizedBox(height: 8),
            _equationLine(equations, _row, colors, vertical: false),
            _equationLine(equations, _column, colors, vertical: true),
            if (_slotRejected)
              Text(
                ru
                    ? 'Эта костяшка не подходит к паре клеток.'
                    : 'This domino does not fit that pair.',
                style: TextStyle(color: colors.error),
              ),
            if (solved)
              Text(ru ? 'Все равенства верны' : 'All equations are correct'),
          ],
          if (equations != null) _tileControls(ru),
          Wrap(
            spacing: 8,
            children: [
              for (final entry in _board.remaining.entries)
                ChoiceChip(
                  key: ValueKey(
                    '$_prefix-tile-${entry.key.first}-${entry.key.second}',
                  ),
                  selected: _tile == entry.key,
                  backgroundColor:
                      equations != null &&
                          DominoEquations.specialTiles.contains(entry.key)
                      ? colors.tertiaryContainer
                      : null,
                  label: Text(
                    '${entry.key.first}|${entry.key.second} ×${entry.value}',
                  ),
                  onSelected: entry.value == 0
                      ? null
                      : (selected) => setState(() {
                          _tile = selected ? entry.key : null;
                          _first = null;
                          _reverse = false;
                          _slotRejected = false;
                        }),
                ),
            ],
          ),
          if (equations == null) _tileControls(ru),
          if (loop != null && loop.stockPlaced && !solved)
            Text(
              loop.validLoop
                  ? (ru
                        ? 'Петля собрана. Попробуй набрать больше.'
                        : 'The loop is valid. Try for a higher sum.')
                  : (ru
                        ? 'Проверь замыкание петли и пары половинок.'
                        : 'Check the loop and matching ends.'),
            ),
          if (solved && equations == null) ...[
            if (abc != null)
              Text(ru ? 'Все линии верны' : 'All lines are correct')
            else if (loop != null)
              Text(ru ? 'Цель достигнута' : 'Target reached')
            else ...[
              Text(ru ? 'Все суммы верны' : 'All sums are correct'),
              FilledButton(
                onPressed: () => setState(() => _restart(next: true)),
                child: Text(ru ? 'Следующая доска' : 'Next board'),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _tileControls(bool ru) => Wrap(
    spacing: 8,
    children: [
      OutlinedButton(
        key: ValueKey('$_prefix-flip'),
        onPressed: _tile == null || _tile!.first == _tile!.second
            ? null
            : () => setState(() => _reverse = !_reverse),
        child: Text(
          _tile == null
              ? (ru ? 'Поменять концы' : 'Swap ends')
              : _reverse
              ? '${_tile!.second} → ${_tile!.first}'
              : '${_tile!.first} → ${_tile!.second}',
        ),
      ),
      OutlinedButton(
        onPressed: () => setState(_restart),
        child: Text(L.t('restart')),
      ),
    ],
  );

  String _equationLabel(int index, bool vertical) =>
      vertical ? String.fromCharCode(65 + index) : '${index + 1}';

  Widget _equationHeader(
    DominoEquations board,
    int index,
    ColorScheme colors, {
    required bool vertical,
  }) {
    final selected = index == (vertical ? _column : _row);
    final status = board.lineCorrect(index, vertical: vertical);
    final label = _equationLabel(index, vertical);
    return TextButton(
      key: ValueKey(
        'domino-equations-header-${vertical ? 'column' : 'row'}-$index',
      ),
      style: TextButton.styleFrom(
        padding: EdgeInsets.zero,
        minimumSize: const Size(24, 36),
        foregroundColor: status == false ? colors.error : colors.onSurface,
        backgroundColor: selected ? colors.secondaryContainer : null,
      ),
      onPressed: () => setState(() {
        if (vertical) {
          _column = index;
        } else {
          _row = index;
        }
      }),
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
    );
  }

  Widget _equationLine(
    DominoEquations board,
    int index,
    ColorScheme colors, {
    required bool vertical,
  }) {
    final status = board.lineCorrect(index, vertical: vertical);
    final clue = board.expression(index, vertical: vertical);
    return Text(
      '${_equationLabel(index, vertical)}   $clue${status == true ? '  ✓' : ''}',
      key: ValueKey('domino-equations-line-${vertical ? 'column' : 'row'}'),
      style: TextStyle(color: status == false ? colors.error : null),
      textDirection: TextDirection.ltr,
    );
  }

  TableRow _columnClues(
    DominoAbc board,
    ColorScheme colors, {
    required bool top,
  }) {
    final clues = top ? board.top : board.bottom;
    return TableRow(
      children: [
        const SizedBox(height: 28),
        for (final (index, clue) in clues.indexed)
          _edge(clue, board.lineCorrect(index, vertical: true), colors),
        const SizedBox(height: 28),
      ],
    );
  }

  Widget _edge(int digit, bool? correct, ColorScheme colors) => Center(
    child: Text(
      '$digit',
      style: TextStyle(
        fontWeight: FontWeight.w600,
        color: correct == false ? colors.error : null,
      ),
    ),
  );

  Widget _cell(
    int cell,
    ColorScheme colors, {
    required bool solved,
    required double height,
  }) {
    final board = _board;
    final clue = board is DominoSums ? board.clues[cell] : null;
    final partner = board is DominoEquations
        ? board.slotPartner(cell)
        : board.partnerAt(cell);
    final value = _board.pipAt(cell);
    final status = board is DominoSums && clue != null
        ? board.clueCorrect(cell)
        : null;
    final bg = clue != null
        ? status == false
              ? colors.errorContainer
              : colors.tertiaryContainer
        : _first == cell
        ? colors.secondaryContainer
        : board is DominoEquations && board.specialSlot(cell)
        ? colors.tertiaryContainer
        : value != null
        ? board.locked(cell)
              ? colors.tertiaryContainer
              : colors.primaryContainer
        : colors.surfaceContainerHighest;
    return Material(
      color: bg,
      child: InkWell(
        key: ValueKey('$_prefix-cell-$cell'),
        onTap: !board.locked(cell) && !solved
            ? () => setState(() => _tap(cell))
            : null,
        child: Container(
          height: height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(
              right: BorderSide(
                color:
                    partner == cell + 1 &&
                        cell % _board.width != _board.width - 1
                    ? Colors.transparent
                    : colors.outlineVariant,
              ),
              bottom: BorderSide(
                color: partner == cell + _board.width
                    ? Colors.transparent
                    : colors.outlineVariant,
              ),
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              clue == null
                  ? value?.toString() ?? '·'
                  : '$clue${status == true ? ' ✓' : ''}',
              style: TextStyle(
                fontWeight: clue == null && board.locked(cell)
                    ? FontWeight.bold
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
