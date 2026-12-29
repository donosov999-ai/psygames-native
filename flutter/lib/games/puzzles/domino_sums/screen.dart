import 'package:flutter/material.dart';

import '../../../shell/puzzle_cover_art.dart';

import '../../../shell/aux_action.dart';
import '../../../shell/game_colors.dart';
import '../../../shell/game_play_surface.dart';
import '../../../shell/game_shell.dart';
import '../../../shell/l10n.dart';
import '../../diogen/modal_course.dart';
import '../domino_balance/screen.dart';
import '../domino_face.dart';
import '../domino_layout.dart' show DominoLayout;
import 'abc.dart';
import 'equations.dart';
import 'loop.dart';
import 'model.dart';
import '../../diogen/modal_routes.dart';
import '../../diogen/modal_entry.dart';
import '../../spatial_hub/native_lesson.dart';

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
                    openDiogenMode(context, 'domino_${mode.name}');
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
    final colors = GamePlaySurface.boardOf(context);
    final abc = _board is DominoAbc ? _board as DominoAbc : null;
    final loop = _board is DominoLoop ? _board as DominoLoop : null;
    final equations = _board is DominoEquations
        ? _board as DominoEquations
        : null;
    final solved = _board.solved;
    final game = GameShell(
      hud: [courseLevelHud],
      title: DominoSumsScreen._titleFor(widget.mode),
      levelMap: courseReady && coursePersonal,
      playLevel: courseReady && coursePersonal ? pickCourseLevel : null,
      toolbar: courseResult(context),
      auxRow: AuxBar(
        children: [
          AuxAction(
            key: ValueKey('$_prefix-flip'),
            icon: Icons.swap_horiz_rounded,
            label: _flipLabel,
            active: _tile != null && _reverse,
            onPressed: _tile == null || _tile!.first == _tile!.second
                ? null
                : () => setState(() => _reverse = !_reverse),
          ),
        ],
      ),
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: restartCourse,
        ),
      ],
      onBack: () => Navigator.of(context).pop(),
      field: (context, availableHeight) => CenteredGameField.list(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        padding: const EdgeInsets.all(16),
        children: [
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
                constraints: BoxConstraints(
                  maxWidth: _board.width <= 5 ? _board.width * 68.0 : 420,
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final inset = abc != null
                        ? 48
                        : equations != null
                        ? 32
                        : 0;
                    final cap = equations == null
                        ? 68.0
                        : ((availableHeight - 170) / equations.height).clamp(
                            24.0,
                            52.0,
                          );
                    final height =
                        ((constraints.maxWidth - inset) / _board.width).clamp(
                          0.0,
                          cap,
                        );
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
                style: TextStyle(color: colors.wrongInk),
              ),
            if (solved)
              Text(
                L.t(
                  'diogenUiMathSliderArithmeticGridScreenAllEquationsAreCorrect',
                ),
              ),
          ],
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final entry in _board.remaining.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 5),
                    child: _stockCard(
                      entry.key,
                      entry.value,
                      colors,
                      equations != null,
                    ),
                  ),
              ],
            ),
          ),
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
    return courseShell(
      context,
      game,
      rule: [
        L.t(
          abc != null
              ? 'diogenUiPuzzlesDominoSumsPlaceEveryDominoEachRow'
              : loop != null
              ? 'diogenUiPuzzlesDominoSumsMakeOneLoopUsingEvery'
              : equations != null
              ? 'diogenUiPuzzlesDominoSumsFillTheMarkedPairsOnly'
              : 'diogenUiPuzzlesDominoSumsPlaceAllDominoesEachClue',
        ),
        L.t(
          equations != null
              ? 'diogenUiPuzzlesDominoSumsPickADominoAndTap'
              : 'diogenUiPuzzlesDominoSumsPickADominoThenTwo',
        ),
      ].join('\n\n'),
      teaching: DiogenModeTeaching(
        preview: _fitDomino(_DominoField(board: _board, prefix: _prefix)),
        lesson: () => dominoPlacementLesson(widget.mode),
      ),
    );
  }

  String get _flipLabel => _tile == null
      ? L.t('diogenUiPuzzlesDominoBalanceSwapEnds')
      : _reverse
      ? '${_tile!.second} → ${_tile!.first}'
      : '${_tile!.first} → ${_tile!.second}';

  Widget _stockCard(
    DominoPips tile,
    int count,
    GameColors colors,
    bool equations,
  ) {
    final active = _tile == tile;
    final special = equations && DominoEquations.specialTiles.contains(tile);
    final ends = active && _reverse
        ? [tile.second, tile.first]
        : [tile.first, tile.second];
    return ChoiceChip(
      key: ValueKey('$_prefix-tile-${tile.first}-${tile.second}'),
      selected: active,
      showCheckmark: false,
      labelPadding: EdgeInsets.zero,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      selectedColor: colors.cellAlt,
      backgroundColor: colors.cellAlt,
      side: BorderSide(
        color: active ? colors.selected : colors.boardLine,
        width: active ? 2 : 1,
      ),
      label: Opacity(
        opacity: count == 0 ? .44 : 1,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: special
                    ? Color.lerp(colors.cell, colors.reward, .30)
                    : colors.cell,
                border: Border.all(color: colors.boardLineStrong),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox.square(
                    dimension: 22,
                    child: DominoFace(
                      value: ends[0],
                      colors: colors,
                      asDigit: equations,
                    ),
                  ),
                  SizedBox(
                    width: 1,
                    height: 22,
                    child: ColoredBox(color: colors.boardLineStrong),
                  ),
                  SizedBox.square(
                    dimension: 22,
                    child: DominoFace(
                      value: ends[1],
                      colors: colors,
                      asDigit: equations,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 3),
            Text(
              '×$count',
              style: TextStyle(
                color: colors.onCell,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
      onSelected: count == 0
          ? null
          : (selected) => setState(() {
              _tile = selected ? tile : null;
              _first = null;
              _reverse = false;
              _slotRejected = false;
            }),
    );
  }

  String _equationLabel(int index, bool vertical) =>
      vertical ? String.fromCharCode(65 + index) : '${index + 1}';

  Widget _equationHeader(
    DominoEquations board,
    int index,
    GameColors colors, {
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
        foregroundColor: status == false ? colors.wrongInk : colors.onCell,
        backgroundColor: selected ? colors.cellAlt : null,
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
    GameColors colors, {
    required bool vertical,
  }) {
    final status = board.lineCorrect(index, vertical: vertical);
    final clue = board.expression(index, vertical: vertical);
    return Text(
      '${_equationLabel(index, vertical)}   $clue${status == true ? '  ✓' : ''}',
      key: ValueKey('domino-equations-line-${vertical ? 'column' : 'row'}'),
      style: TextStyle(
        color: status == false ? colors.wrongInk : colors.onCell,
      ),
      textDirection: TextDirection.ltr,
    );
  }

  TableRow _columnClues(
    DominoAbc board,
    GameColors colors, {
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

  Widget _edge(int digit, bool? correct, GameColors colors) => Center(
    child: Text(
      '$digit',
      style: TextStyle(
        fontWeight: FontWeight.w600,
        color: correct == false ? colors.wrongInk : colors.onCell,
      ),
    ),
  );

  Widget _cell(
    int cell,
    GameColors colors, {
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
    final special = board is DominoEquations && board.specialSlot(cell);
    final slot = partner != null;
    final picked = _first == cell;
    final fixed = board.locked(cell);
    final bg = clue != null
        ? status == false
              ? colors.wrongFill
              : Color.lerp(colors.cellAlt, colors.link, .29)
        : picked
        ? Color.lerp(colors.cell, colors.selected, .30)
        : special
        ? Color.lerp(colors.cell, colors.reward, .33)
        : value != null
        ? fixed
              ? Color.lerp(colors.cell, colors.link, .22)
              : colors.cell
        : slot
        ? Color.lerp(colors.cell, colors.cellAlt, .42)
        : colors.cellAlt;
    final outside = BorderSide(
      color: picked
          ? colors.selected
          : slot
          ? colors.boardLineStrong
          : colors.boardLine,
      width: picked
          ? 1.5
          : slot
          ? 1
          : .45,
    );
    final seam = BorderSide(color: colors.boardLine, width: .65);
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
              left: partner == cell - 1 ? BorderSide.none : outside,
              top: partner == cell - board.width ? BorderSide.none : outside,
              right: partner == cell + 1 ? seam : outside,
              bottom: partner == cell + board.width ? seam : outside,
            ),
          ),
          child: clue != null
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$clue${status == true ? ' ✓' : ''}',
                    style: TextStyle(
                      color: status == false ? colors.wrongInk : colors.onCell,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                )
              : value != null
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    DominoFace(
                      value: value,
                      colors: colors,
                      asDigit: board is DominoEquations,
                    ),
                    if (board is DominoLoop)
                      Positioned(
                        right: 2,
                        top: 1,
                        child: ExcludeSemantics(
                          child: Text(
                            '$value',
                            style: TextStyle(
                              color: colors.onCell,
                              fontWeight: FontWeight.w700,
                              fontSize: height.clamp(0, 36) * .27,
                              height: 1,
                            ),
                          ),
                        ),
                      ),
                  ],
                )
              : Icon(Icons.circle, size: 3, color: colors.boardLineStrong),
        ),
      ),
    );
  }
}

String _equationLabel(int index, bool vertical) =>
    vertical ? String.fromCharCode(65 + index) : '${index + 1}';

Widget _fitDomino(Widget field) => FittedBox(
  fit: BoxFit.scaleDown,
  child: SizedBox(width: 360, child: field),
);

NativeSpatialLesson dominoPlacementLesson(DominoPlacementMode mode) {
  DominoLayout fresh() => switch (mode) {
    DominoPlacementMode.sums => DominoSums.levels().first,
    DominoPlacementMode.abc => DominoAbc.level(),
    DominoPlacementMode.loop => DominoLoop.levels().first,
    DominoPlacementMode.equations => DominoEquations(),
  };
  void put(DominoLayout board, (int, int, int, int) move) {
    final (a, b, x, y) = move;
    if (!board.place(a, b, (
      first: x <= y ? x : y,
      second: x <= y ? y : x,
    ), reverse: x > y)) {
      throw StateError('Invalid domino lesson move: $mode');
    }
  }

  final (base, addition, marked, captions) = switch (mode) {
    DominoPlacementMode.sums => (
      [(0, 1, 0, 1)],
      (4, 8, 0, 0),
      {1, 4, 5, 8},
      [L.t('diogenTeachDominoSumRead'), L.t('diogenTeachDominoSumMove')],
    ),
    DominoPlacementMode.abc => (
      <(int, int, int, int)>[],
      (4, 12, 4, 5),
      {0, 4, 8, 12},
      [L.t('diogenTeachDominoAbcRead'), L.t('diogenTeachDominoAbcMove')],
    ),
    DominoPlacementMode.loop => (
      [(0, 1, 2, 1)],
      (2, 3, 1, 1),
      {1, 2, 3},
      [L.t('diogenTeachDominoLoopRead'), L.t('diogenTeachDominoLoopMove')],
    ),
    DominoPlacementMode.equations => (
      <(int, int, int, int)>[],
      (0, 8, 7, 4),
      {0, 8},
      [
        L.t('diogenTeachDominoEquationRead'),
        L.t('diogenTeachDominoEquationMove'),
      ],
    ),
  };
  DominoLayout snapshot(bool placed) {
    final board = fresh();
    for (final move in base) {
      put(board, move);
    }
    if (placed) put(board, addition);
    return board;
  }

  return NativeSpatialLesson([
    for (final (i, board) in [snapshot(false), snapshot(true)].indexed)
      (
        explanation: captions[i],
        field: (_, _) => _fitDomino(
          _DominoField(
            board: board,
            prefix: 'domino-${mode.name}',
            marked: marked,
          ),
        ),
      ),
  ]);
}

class _DominoField extends StatelessWidget {
  const _DominoField({
    required this.board,
    required this.prefix,
    this.marked = const {},
  });
  final DominoLayout board;
  final String prefix;
  final Set<int> marked;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final abc = board is DominoAbc ? board as DominoAbc : null;
    final loop = board is DominoLoop ? board as DominoLoop : null;
    final equations = board is DominoEquations
        ? board as DominoEquations
        : null;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final height = loop == null
                  ? (abc != null ? 40.0 : 44.0)
                  : (constraints.maxWidth / loop.width).clamp(0.0, 48.0);
              final table = Table(
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                columnWidths: {
                  if (equations != null) 0: const FixedColumnWidth(32),
                  if (abc != null) ...{
                    0: const FixedColumnWidth(24),
                    board.width + 1: const FixedColumnWidth(24),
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
                  for (var row = 0; row < board.height; row++)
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
                        for (var col = 0; col < board.width; col++)
                          _cell(
                            row * board.width + col,
                            colors,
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
              return table;
            },
          ),
        ),
      ),
    );
  }

  Widget _equationHeader(
    DominoEquations board,
    int index,
    GameColors colors, {
    required bool vertical,
  }) {
    final label = _equationLabel(index, vertical);
    final correct = board.lineCorrect(index, vertical: vertical);
    return Center(
      child: Text(
        label,
        style: TextStyle(
          color: correct == false ? colors.wrongInk : colors.onCell,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  TableRow _columnClues(
    DominoAbc board,
    GameColors colors, {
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

  Widget _edge(int digit, bool? correct, GameColors colors) => Center(
    child: Text(
      '$digit',
      style: TextStyle(
        fontWeight: FontWeight.w600,
        color: correct == false ? colors.wrongInk : null,
      ),
    ),
  );

  Widget _cell(int cell, GameColors colors, {required double height}) {
    final board = this.board;
    final clue = board is DominoSums ? board.clues[cell] : null;
    final partner = board is DominoEquations
        ? board.slotPartner(cell)
        : board.partnerAt(cell);
    final value = board.pipAt(cell);
    final status = board is DominoSums && clue != null
        ? board.clueCorrect(cell)
        : null;
    final bg = clue != null
        ? status == false
              ? colors.wrongFill
              : colors.cellAlt
        : marked.contains(cell)
        ? colors.highlight
        : board is DominoEquations && board.specialSlot(cell)
        ? colors.cellAlt
        : value != null
        ? board.locked(cell)
              ? colors.cellAlt
              : colors.highlight
        : colors.cellAlt;
    return Material(
      color: bg,
      child: InkWell(
        key: ValueKey('$prefix-cell-$cell'),
        child: Container(
          height: height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(
              right: BorderSide(
                color:
                    partner == cell + 1 && cell % board.width != board.width - 1
                    ? Colors.transparent
                    : colors.boardLine,
              ),
              bottom: BorderSide(
                color: partner == cell + board.width
                    ? Colors.transparent
                    : colors.boardLine,
              ),
            ),
          ),
          child: clue != null
              ? Text(
                  '$clue${status == true ? ' ✓' : ''}',
                  style: TextStyle(color: colors.onCell),
                )
              : Padding(
                  padding: const EdgeInsets.all(6),
                  child: DominoFace(
                    value: value,
                    colors: colors,
                    asDigit: board is DominoEquations || board is DominoAbc,
                  ),
                ),
        ),
      ),
    );
  }
}
