import 'package:flutter/material.dart';

import '../../../shell/puzzle_cover_art.dart';

import '../../../shell/game_shell.dart';
import '../../../shell/l10n.dart';
import '../../diogen/modal_course.dart';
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

  static String get title => L.t('diogenUiPuzzlesDominoSumsDominoSums');

  static String get abcTitle => L.t('diogenUiPuzzlesDominoSumsABCDominoes');

  static String get loopTitle =>
      L.t('diogenUiPuzzlesDominoSumsOptimumDominoes');

  static String get equationsTitle =>
      L.t('diogenUiPuzzlesDominoSumsDominoEquations');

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

class _DominoSumsScreenState extends State<DominoSumsScreen>
    with DiogenModalCourse<DominoSumsScreen> {
  var _level = 0;
  late final _boards = _newBoards();
  DominoLayout get _board => _boards[_level];
  String get _prefix => 'domino-${widget.mode.name}';
  @override
  String get courseId => 'domino_${widget.mode.name}';
  @override
  int get courseLevelCount => _boards.length;
  @override
  bool get courseBoardSolved => _board.solved;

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

  @override
  void resetCourseBoard(int index) {
    _level = index;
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
    final colors = Theme.of(context).colorScheme;
    final abc = _board is DominoAbc ? _board as DominoAbc : null;
    final loop = _board is DominoLoop ? _board as DominoLoop : null;
    final equations = _board is DominoEquations
        ? _board as DominoEquations
        : null;
    final solved = _board.solved;
    final game = GameShell(
      title: DominoSumsScreen._titleFor(widget.mode),
      levelMap: courseReady && coursePersonal,
      playLevel: courseReady && coursePersonal ? pickCourseLevel : null,
      toolbar: courseResult(context),
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: restartCourse,
        ),
      ],
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            abc != null
                ? L.t('diogenUiPuzzlesDominoSumsPlaceEveryDominoEachRow')
                : loop != null
                ? L.t('diogenUiPuzzlesDominoSumsMakeOneLoopUsingEvery')
                : equations != null
                ? L.t('diogenUiPuzzlesDominoSumsFillTheMarkedPairsOnly')
                : L.t('diogenUiPuzzlesDominoSumsPlaceAllDominoesEachClue'),
          ),
          const SizedBox(height: 8),
          Text(
            equations != null
                ? L.t('diogenUiPuzzlesDominoSumsPickADominoAndTap')
                : L.t('diogenUiPuzzlesDominoSumsPickADominoThenTwo'),
          ),
          const SizedBox(height: 12),
          if (loop != null) ...[
            Text(
              '${L.t('navigatorJumpSumsScore')}: ${loop.score}  ·  '
              '${L.t('runnerCounterTarget')}: ${loop.target}',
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
                L.t('diogenUiPuzzlesDominoSumsThisDominoDoesNotFit'),
                style: TextStyle(color: colors.error),
              ),
            if (solved)
              Text(L.t('diogenUiMathSliderArithmeticGridScreenAllEquationsAreCorrect')),
          ],
          if (equations != null) _tileControls(),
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
          if (equations == null) _tileControls(),
          if (loop != null && loop.stockPlaced && !solved)
            Text(
              loop.validLoop
                  ? (L.t('diogenUiPuzzlesDominoSumsTheLoopIsValidTry'))
                  : (L.t('diogenUiPuzzlesDominoSumsCheckTheLoopAndMatching')),
            ),
          if (solved && equations == null) ...[
            if (abc != null)
              Text(L.t('diogenUiPuzzlesDominoSumsAllLinesAreCorrect'))
            else if (loop != null)
              Text(L.t('diogenUiPuzzlesDominoSumsTargetReached'))
            else
              Text(L.t('diogenUiPuzzlesDominoSumsAllSumsAreCorrect')),
          ],
        ],
      ),
    );
    return courseShell(context, game);
  }

  Widget _tileControls() => Wrap(
    spacing: 8,
    children: [
      OutlinedButton(
        key: ValueKey('$_prefix-flip'),
        onPressed: _tile == null || _tile!.first == _tile!.second
            ? null
            : () => setState(() => _reverse = !_reverse),
        child: Text(
          _tile == null
              ? (L.t('diogenUiPuzzlesDominoBalanceSwapEnds'))
              : _reverse
              ? '${_tile!.second} → ${_tile!.first}'
              : '${_tile!.first} → ${_tile!.second}',
        ),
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
        onTap: courseReady && !board.locked(cell) && !solved
            ? () => editCourseBoard(() => _tap(cell))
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
