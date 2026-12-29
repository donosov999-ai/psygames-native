import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_rules.dart';
import '../../shell/puzzle_cover_art.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../sorting_hub/course_controls.dart';
import '../sorting_hub/ranked_course.dart';
import '../spatial_hub/spatial_hud.dart';
import 'course.dart';
import 'alphabet_screen.dart';
import 'model.dart';
import 'letter_tiles.dart';

String _name(PlacementGoal goal) => switch (goal) {
  PlacementGoal.maximal => L.t('pentomino'),
  PlacementGoal.sieve => L.t('pentoSieve'),
  PlacementGoal.snake => L.t('pentoSnake'),
  PlacementGoal.letters => L.t('pentoLetters'),
  PlacementGoal.packing => L.t('pentoPacking'),
  PlacementGoal.sums => L.t('pentoSums'),
  PlacementGoal.diogen => L.t('pentoDiogen'),
  PlacementGoal.rhombi => L.t('pentoRhombi'),
  PlacementGoal.drop => L.t('pentoDrop'),
  PlacementGoal.halves => L.t('pentoHalves'),
  PlacementGoal.alphabet => L.t('pentoAlphabet'),
};

String _rule(PlacementGoal goal) => switch (goal) {
  PlacementGoal.maximal => L.t('pentominoDesc'),
  PlacementGoal.sieve => L.t('pentoSieveRule'),
  PlacementGoal.snake => L.t('pentoSnakeRule'),
  PlacementGoal.letters => L.t('pentoLettersRule'),
  PlacementGoal.packing => L.t('pentoPackingRule'),
  PlacementGoal.sums => L.t('pentoSumsRule'),
  PlacementGoal.diogen => L.t('pentoDiogenRule'),
  PlacementGoal.rhombi => L.t('pentoRhombiRule'),
  PlacementGoal.drop => L.t('pentoDropRule'),
  PlacementGoal.halves => L.t('pentoHalvesRule'),
  PlacementGoal.alphabet => L.t('pentoAlphabet'),
};

class PentominoScreen extends StatefulWidget {
  const PentominoScreen({super.key, this.state});

  final SharedState? state;

  @override
  State<PentominoScreen> createState() => _PentominoScreenState();
}

class _PentominoScreenState extends State<PentominoScreen> {
  SharedState? _state;
  SortingRankedCourse? _course;
  bool _playing = false;
  bool _loading = true;
  bool _modeSelected = false;
  PlacementGoal _goal = PlacementGoal.maximal;
  int _level = 0;
  List<PlacementLevel> get _levels => placementCourse[_goal]!;
  late PlacementBoard _board = PlacementBoard(_levels.first.puzzle);
  final _history = <PlacementBoard>[];
  int? _selected = 0;
  int _turns = 0;
  bool _mirror = false;
  bool _refused = false;
  Cell? _rejectedAnchor;
  bool get _letterShapes => _goal == PlacementGoal.diogen;
  bool get _versionedBoard => _letterShapes && _level >= 9;
  static const _shapeRevision = 'letter-shapes-v1';

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    if (PentominoLetterTiles.data == null) await PentominoLetterTiles.load();
    final state = widget.state ?? await SharedState.open();
    if (!mounted) return;
    _state = state;
    await _openGoal(
      sortingCourseMode(state, 'pentomino', PlacementGoal.values),
    );
  }

  final _moves = <List<int>>[];

  String _idFor(PlacementGoal goal) => switch (goal) {
    PlacementGoal.maximal => '009',
    PlacementGoal.sieve => '032',
    PlacementGoal.snake => '040',
    PlacementGoal.rhombi => '048',
    PlacementGoal.halves => '101',
    PlacementGoal.drop => '114',
    PlacementGoal.sums => '123',
    PlacementGoal.letters => '127',
    PlacementGoal.packing => '128',
    PlacementGoal.diogen => '129',
    PlacementGoal.alphabet => '100',
  };

  Future<void> _openGoal(PlacementGoal goal) async {
    _course?.dispose();
    _course = null;
    setState(() {
      _goal = goal;
      _loading = goal != PlacementGoal.alphabet;
    });
    if (goal == PlacementGoal.alphabet) return;
    final course = SortingRankedCourse(
      _state!,
      ladder: LevelLadder(
        gameId: pentominoLevelKey(goal),
        store: SharedLevelStore(_state!),
        maxLevel: _levels.length,
      ),
      cover: _idFor(goal),
    );
    _course = course;
    await course.load();
    if (!mounted || _course != course) return;
    setState(() {
      _loading = false;
      _playing =
          !_modeSelected && (GamePreset.autostart || GamePreset.isTransit);
      _restore();
    });
  }

  void _restore() {
    final course = _course!;
    _level = course.selectedIndex;
    _reset();
    final draft = course.readBoard(_level);
    // A move from the retired level 10 can still fit the new geometry by
    // coincidence. Only replay drafts recorded against the new layouts.
    if (_versionedBoard && draft.firstOrNull != _shapeRevision) return;
    final moves = SortingRankedCourse.tuples(
      _versionedBoard ? draft.skip(1).toList() : draft,
      5,
    );
    if (moves == null) return;
    for (final move in moves) {
      final next = _board.place(
        move[0],
        Cell(move[1], move[2]),
        turns: move[3],
        mirror: move[4] == 1,
      );
      if (next == null ||
          move[3] < 0 ||
          move[3] >= (_board.puzzle.hex ? 6 : 4) ||
          (move[4] != 0 && move[4] != 1)) {
        _reset();
        return;
      }
      _history.add(_board);
      _board = next;
      _moves.add(move);
    }
    if (_board.solved) {
      _reset();
      return;
    }
    _selectNext();
  }

  void _save() => _course!.save(
    _level,
    _versionedBoard && _moves.isNotEmpty ? [_shapeRevision, ..._moves] : _moves,
  );

  void _reset() {
    _board = PlacementBoard(_levels[_level].puzzle);
    _history.clear();
    _moves.clear();
    _select(0);
  }

  void _select(int? piece) {
    _selected = piece;
    _turns = 0;
    _mirror = false;
    _refused = false;
    _rejectedAnchor = null;
  }

  Future<void> _place(Cell cell) async {
    final piece = _selected;
    if (piece == null || _board.solved) return;
    final next = _board.place(piece, cell, turns: _turns, mirror: _mirror);
    setState(() {
      if (next == null) {
        _refused = true;
        _rejectedAnchor = cell;
        return;
      }
      _history.add(_board);
      _board = next;
      _moves.add([piece, cell.x, cell.y, _turns, _mirror ? 1 : 0]);
      _selectNext();
    });
    final course = _course!;
    if (next == null) {
      await course.completion.rejectBoard();
    } else if (next.solved) {
      final advance = await course.finish(context);
      if (!mounted || _course != course) return;
      if (advance) {
        _start();
      } else {
        setState(() {});
      }
    } else {
      course.completion.editAccepted();
      _save();
    }
  }

  void _selectNext() => _select(
    Iterable<int>.generate(_board.puzzle.pieces.length)
        .where((i) => !_board.placed.containsKey(i))
        .firstOrNull,
  );

  void _undo() => setState(() {
    final before = _history.removeLast();
    _select(
      _board.placed.keys.firstWhere((i) => !before.placed.containsKey(i)),
    );
    _board = before;
    _moves.removeLast();
    _save();
  });

  void _start({bool restore = false}) {
    final course = _course!;
    course.completion.reset();
    setState(() {
      _level = course.selectedIndex;
      _playing = true;
      if (restore) {
        _restore();
      } else {
        _reset();
        _save();
      }
    });
  }

  void _lesson() => _course!.lesson(
    context,
    title: _name(_goal),
    rule: _instruction(),
    move: L.t('pentoAnchor'),
  );

  @override
  void dispose() {
    _course?.dispose();
    super.dispose();
  }

  Widget _modePicker() => DropdownButton<PlacementGoal>(
    value: _goal,
    isExpanded: true,
    items: [
      for (final goal in PlacementGoal.values)
        DropdownMenuItem(
          value: goal,
          child: PuzzleCoverLabel(_idFor(goal), _name(goal)),
        ),
    ],
    onChanged: (goal) {
      if (goal == null || goal == _goal) return;
      _modeSelected = true;
      selectSortingCourseMode(_state, 'pentomino', goal);
      _openGoal(goal);
    },
  );

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_goal == PlacementGoal.alphabet) {
      return AlphabetExercise(
        modePicker: _modePicker(),
        state: _state!,
        enterSetup: _modeSelected,
      );
    }
    final course = _course!;
    if (!_playing) {
      return course.home(
        title: _name(_goal),
        rule: _instruction(),
        modePicker: _modePicker(),
        play: () => _start(restore: true),
        pick: (level) => setState(() {
          course.ladder.selectForSetup(level);
          _restore();
        }),
        lesson: _lesson,
      );
    }
    return GameShell(
      title: _name(_goal),
      hud: [spatialLevelHud(_level, _levels.length)],
      onRules: () =>
          showGameRules(context, title: _name(_goal), ruleText: _instruction()),
      allowFavorite: false,
      onLesson: _lesson,
      toolbar: _board.solved ? course.completion.guestResult(context) : null,
      auxRow: AuxBar(
        children: [
          AuxAction(
            icon: Icons.rotate_right,
            label: L.t('pentoRotate'),
            onPressed: _selected == null || _board.solved
                ? null
                : () => setState(
                    () => _turns = (_turns + 1) % (_board.puzzle.hex ? 6 : 4),
                  ),
          ),
          if (_board.puzzle.canMirror)
            AuxAction(
              icon: Icons.flip,
              label: L.t('pentoMirror'),
              onPressed: _selected == null || _board.solved
                  ? null
                  : () => setState(() => _mirror = !_mirror),
            ),
          AuxAction(
            icon: Icons.undo,
            label: L.t('btn_undo'),
            onPressed: _history.isEmpty || _board.solved ? null : _undo,
          ),
          AuxAction(
            inPause: true,
            icon: Icons.refresh,
            label: L.t('restart'),
            onPressed: _board.solved ? null : _start,
          ),
        ],
      ),
      field: (context, height) => SortingCourseField(
        height: height,
        maxWidth: 460,
        header: Column(
          children: [
            if (course.personal) _modePicker(),
            if (_levels[_level].caption case final caption?)
              Text(
                caption,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            const SizedBox(height: 8),
          ],
        ),
        board: LayoutBuilder(
          builder: (context, box) {
            final puzzle = _board.puzzle;
            final width =
                puzzle.width +
                (puzzle.hasProjections ? 1 : 0) +
                (puzzle.hex ? (puzzle.height - 1) / 2 : 0);
            final size = min(
              box.maxWidth / width,
              (height * .66).clamp(200.0, 520.0) /
                  (puzzle.height + (puzzle.hasProjections ? 1 : 0)),
            );
            final solved = _board.solved;
            final counts = _letterShapes ? _board.projections : null;
            return Column(
              children: [
                if (puzzle.hasProjections)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(width: size),
                      for (final (x, target) in puzzle.columnTargets.indexed)
                        _clue(target, size, current: counts?.columns[x]),
                      if (puzzle.hex)
                        SizedBox(width: (puzzle.height - 1) * size / 2),
                    ],
                  ),
                for (var y = 0; y < puzzle.height; y++)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (puzzle.hasProjections)
                        _clue(
                          puzzle.rowTargets[y],
                          size,
                          current: counts?.rows[y],
                        ),
                      if (puzzle.hex) SizedBox(width: y * size / 2),
                      for (var x = 0; x < puzzle.width; x++)
                        if (puzzle.split && x == puzzle.divider)
                          SizedBox(width: size)
                        else
                          _cell(context, Cell(x, y), size, solved),
                      if (puzzle.hex)
                        SizedBox(width: (puzzle.height - 1 - y) * size / 2),
                    ],
                  ),
                if (puzzle.split)
                  Text(
                    L.f('pentoHalfClues', {
                      for (final (side, line) in puzzle.halfDistances.indexed)
                        '$side': line.join(' · '),
                    }),
                    textAlign: TextAlign.center,
                  ),
                if (puzzle.hex)
                  Text(
                    L.f('pentoHexDiagonals', {
                      'n': puzzle.diagonalTargets.join(' · '),
                    }),
                  ),
                if (puzzle.antiDiagonalTargets.isNotEmpty) ...[
                  Text(
                    '↗  ${puzzle.diagonalTargets.join(' · ')}',
                    textAlign: TextAlign.center,
                  ),
                  Text(
                    '↖  ${puzzle.antiDiagonalTargets.join(' · ')}',
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            );
          },
        ),
        controls: Column(
          children: [
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                for (var i = 0; i < _board.puzzle.pieces.length; i++)
                  if (!_board.placed.containsKey(i) &&
                      (_goal != PlacementGoal.drop ||
                          i == _board.placed.length))
                    ChoiceChip(
                      key: ValueKey('pento-piece-$i'),
                      label: Semantics(
                        label: L.f('pentoPiece', {'n': '${i + 1}'}),
                        child: _preview(i),
                      ),
                      selected: _selected == i,
                      onSelected: _board.solved
                          ? null
                          : (_) => setState(() => _select(i)),
                    ),
              ],
            ),
            Semantics(
              liveRegion: true,
              child: Text(
                _board.solved
                    ? L.t('pentoSolved')
                    : _refused
                    ? L.t('pentoDoesNotFit')
                    : _goal == PlacementGoal.drop
                    ? L.t('pentoDropAnchor')
                    : L.t('pentoAnchor'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _instruction() {
    final target = '${_board.puzzle.target}';
    return switch (_goal) {
      PlacementGoal.maximal => L.f('pentoGoalMaximal', {'n': target}),
      PlacementGoal.sieve => L.f('pentoGoalSieve', {'n': target}),
      PlacementGoal.letters => L.f('pentoGoalLetters', {'n': target}),
      PlacementGoal.packing => L.f('pentoGoalPacking', {'n': target}),
      PlacementGoal.drop => L.f('pentoGoalDrop', {'n': target}),
      _ => _rule(_goal),
    };
  }

  Color _color(int index) =>
      [Colors.teal, Colors.deepOrange, Colors.indigo][index % 3];

  Widget _clue(int value, double size, {int? current}) {
    if (current == null) {
      return SizedBox(
        width: size,
        height: size / 2,
        child: Center(child: Text('$value')),
      );
    }
    final colors = Theme.of(context).colorScheme;
    final matched = current == value;
    final exceeded = current > value;
    return SizedBox(
      width: size,
      height: max(24, size / 2),
      child: Center(
        child: Container(
          width: size - 3,
          margin: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            color: exceeded
                ? colors.errorContainer
                : colors.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(5),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Text(
                '$value',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: exceeded ? colors.onErrorContainer : colors.onSurface,
                  decoration: matched ? TextDecoration.underline : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Color _letterShapeColor(ColorScheme colors, int index) => switch (index % 3) {
    0 => colors.primaryContainer,
    1 => colors.tertiaryContainer,
    _ => colors.secondaryContainer,
  };

  Widget _letterShapeCell(
    BuildContext context,
    Cell cell,
    double size,
    int? piece,
    bool solved,
  ) {
    final colors = Theme.of(context).colorScheme;
    final rejected = cell == _rejectedAnchor;
    return Semantics(
      label: L.f('pentoCell', {'x': '${cell.x + 1}', 'y': '${cell.y + 1}'}),
      button: true,
      child: SizedBox.square(
        dimension: size,
        child: Material(
          color: rejected
              ? colors.errorContainer
              : piece == null
              ? colors.surfaceContainerLowest
              : _letterShapeColor(colors, piece),
          shape: RoundedRectangleBorder(
            side: BorderSide(
              color: rejected ? colors.error : colors.outlineVariant,
              width: rejected ? 1.5 : 0.6,
            ),
            borderRadius: BorderRadius.circular(3),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('pento-cell-${cell.x}-${cell.y}'),
            onTap: _selected == null || solved ? null : () => _place(cell),
            child: rejected
                ? Icon(
                    Icons.close,
                    size: size / 2,
                    color: colors.onErrorContainer,
                  )
                : null,
          ),
        ),
      ),
    );
  }

  Widget _cell(BuildContext context, Cell cell, double size, bool solved) {
    final palette = GamePlaySurface.boardOf(context);
    if (!_board.puzzle.contains(cell)) {
      // The origin of an L-shaped footprint can fall on a blocked square
      // even when every square occupied by the piece is open.
      final selected = _selected;
      final anchor =
          !solved &&
          selected != null &&
          _board.place(selected, cell, turns: _turns, mirror: _mirror) != null;
      return SizedBox.square(
        dimension: size,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Material(
            color: palette.boardLine,
            borderRadius: BorderRadius.circular(5),
            child: InkWell(
              key: ValueKey('pento-cell-${cell.x}-${cell.y}'),
              onTap: anchor ? () => _place(cell) : null,
              child: anchor
                  ? Icon(Icons.add, size: size / 2, color: palette.onCell)
                  : null,
            ),
          ),
        ),
      );
    }
    final box = _goal == PlacementGoal.sieve ? _board.occupiedRectangle : null;
    final insideSieve =
        box != null &&
        cell.x >= box.left &&
        cell.x <= box.right &&
        cell.y >= box.top &&
        cell.y <= box.bottom;
    final index = _board.placed.entries
        .where((piece) => piece.value.contains(cell))
        .firstOrNull
        ?.key;
    if (_letterShapes) {
      return _letterShapeCell(context, cell, size, index, solved);
    }
    final letters = _board.puzzle.letters;
    final weight = _board.puzzle.hasWeights ? _board.values[cell] : null;
    final endpoint = _board.puzzle.endpoints.contains(cell);
    final label =
        weight?.toString() ??
        (letters.isEmpty ? (endpoint ? '●' : '') : letters[cell.y][cell.x]);
    return Semantics(
      label: L.f('pentoCell', {'x': '${cell.x + 1}', 'y': '${cell.y + 1}'}),
      button: true,
      child: SizedBox.square(
        dimension: size,
        child: Padding(
          padding: const EdgeInsets.all(1),
          child: Material(
            color: index == null
                ? insideSieve
                      ? palette.cellAlt
                      : palette.cell
                : _color(index),
            clipBehavior: Clip.antiAlias,
            shape: _board.puzzle.hex
                ? _HexBorder(side: BorderSide(color: palette.boardLine))
                : RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                    side: BorderSide(color: palette.boardLine),
                  ),
            child: InkWell(
              key: ValueKey('pento-cell-${cell.x}-${cell.y}'),
              onTap: _selected == null || solved ? null : () => _place(cell),
              child: Center(
                child: Text(
                  label,
                  style: index == null
                      ? null
                      : const TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _preview(int index) {
    final selected = index == _selected;
    final colors = Theme.of(context).colorScheme;
    final tile = !_letterShapes
        ? _color(index)
        : selected
        ? colors.onSecondaryContainer
        : switch (index % 3) {
            0 => colors.primary,
            1 => colors.tertiary,
            _ => colors.secondary,
          };
    final offsets = orient(
      _board.puzzle.pieces[index],
      turns: selected ? _turns : 0,
      mirror: selected && _mirror,
      hex: _board.puzzle.hex,
    );
    final cells = {
      for (final (i, cell) in offsets.indexed)
        cell: _board.puzzle.weight(index, i),
    };
    final width = cells.keys.map((c) => c.x).reduce(max) + 1;
    final height = cells.keys.map((c) => c.y).reduce(max) + 1;
    return ExcludeSemantics(
      child: Column(
        children: [
          for (var y = 0; y < height; y++)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var x = 0; x < width; x++)
                  Container(
                    width: _board.puzzle.hasWeights ? 13 : 9,
                    height: _board.puzzle.hasWeights ? 13 : 9,
                    margin: const EdgeInsets.all(0.5),
                    color: cells.containsKey(Cell(x, y))
                        ? tile
                        : Colors.transparent,
                    child:
                        _board.puzzle.hasWeights &&
                            cells.containsKey(Cell(x, y))
                        ? Center(
                            child: Text(
                              '${cells[Cell(x, y)]}',
                              style: const TextStyle(
                                fontSize: 9,
                                color: Colors.white,
                              ),
                            ),
                          )
                        : null,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _HexBorder extends ShapeBorder {
  const _HexBorder({required this.side});

  final BorderSide side;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => Path()
    ..moveTo(rect.center.dx, rect.top)
    ..lineTo(rect.right, rect.top + rect.height / 4)
    ..lineTo(rect.right, rect.bottom - rect.height / 4)
    ..lineTo(rect.center.dx, rect.bottom)
    ..lineTo(rect.left, rect.bottom - rect.height / 4)
    ..lineTo(rect.left, rect.top + rect.height / 4)
    ..close();

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    canvas.drawPath(getOuterPath(rect.deflate(side.width / 2)), side.toPaint());
  }

  @override
  ShapeBorder scale(double t) => _HexBorder(side: side.scale(t));
}

class PentominoPreview extends StatelessWidget {
  const PentominoPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final puzzle = placementLessons[PlacementGoal.maximal]!;
    final colors = Theme.of(context).colorScheme;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var y = 0; y < puzzle.height; y++)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var x = 0; x < puzzle.width; x++)
                  Container(
                    width: 28,
                    height: 28,
                    margin: const EdgeInsets.all(1),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final piece in puzzle.pieces)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(
                    children: [
                      for (
                        var y = 0;
                        y <= piece.map((c) => c.y).reduce(max);
                        y++
                      )
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (
                              var x = 0;
                              x <= piece.map((c) => c.x).reduce(max);
                              x++
                            )
                              Container(
                                width: 9,
                                height: 9,
                                margin: const EdgeInsets.all(.5),
                                color: piece.contains(Cell(x, y))
                                    ? colors.primary
                                    : Colors.transparent,
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
