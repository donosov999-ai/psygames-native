import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_rules.dart';
import '../../shell/puzzle_cover_art.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/lesson.dart' show LessonStep;
import '../../shell/lesson_player.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../sorting_hub/course_controls.dart';
import '../sorting_hub/ranked_course.dart';
import '../spatial_hub/spatial_hud.dart';
import 'placement_variants.dart';
import 'contact_view.dart';
import 'course.dart';
import 'alphabet_screen.dart';
import 'model.dart';
import 'letter_tiles.dart';
import 'piece_art.dart';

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
  const PentominoScreen({super.key, this.state, this.variant});

  final SharedState? state;
  final PlacementVariant? variant;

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
  List<PlacementLevel> get _levels =>
      widget.variant?.levels ?? placementCourse[_goal]!;

  String get _title => widget.variant == null
      ? _name(_goal)
      : L.t(widget.variant!.titleKey);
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
    if (widget.variant == null && PentominoLetterTiles.data == null) {
      await PentominoLetterTiles.load();
    }
    final state = widget.state ?? await SharedState.open();
    if (!mounted) return;
    _state = state;
    await _openGoal(
      widget.variant == null
          ? sortingCourseMode(state, 'pentomino', PlacementGoal.values)
          : PlacementGoal.packing,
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
        gameId: widget.variant?.gameId ?? pentominoLevelKey(goal),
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
      if (widget.variant != null && next.allPlaced && !next.solved) {
        _refused = true;
        _rejectedAnchor = cell;
      }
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
      _save();
      if (_refused) {
        await course.completion.rejectBoard();
      } else {
        course.completion.editAccepted();
      }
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

  void _lesson() {
    final level = _levels[_level];
    if (widget.variant != null) {
      final boards = <PlacementBoard>[PlacementBoard(level.puzzle)];
      for (final (i, move) in level.solution.indexed) {
        boards.add(boards.last.place(
          i, move.cell, turns: move.turns, mirror: move.mirror,
        )!);
      }
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: _title,
          rule: _instruction(),
          steps: [
            LessonStep(text: _instruction()),
            for (final move in level.solution)
              LessonStep(text: [
                if (move.mirror) L.t('pentoMirror'),
                if (move.turns > 0) '${L.t('pentoRotate')} × ${move.turns}',
                L.t('pentoAnchor'),
                L.f('pentoCell', {'x': '${move.cell.x + 1}', 'y': '${move.cell.y + 1}'}),
              ].join(' · ')),
          ],
          board: (_, size, step) => SizedBox.square(
            dimension: size,
            child: PlacementPreview(
              level.puzzle,
              placed: boards[step.clamp(0, boards.length - 1)].placed,
              highlight: step - 1,
            ),
          ),
        ),
      ));
      return;
    }
    _course!.lesson(context, title: _title, rule: _instruction(), move: L.t('pentoAnchor'));
  }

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
        title: _title,
        rule: _instruction(),
        modePicker: widget.variant == null ? _modePicker() : const SizedBox.shrink(),
        preview: widget.variant == null
            ? null
            : PlacementPreview(_board.puzzle, showPieces: true),
        play: () => _start(restore: true),
        pick: (level) => setState(() {
          course.ladder.selectForSetup(level);
          _restore();
        }),
        lesson: _lesson,
      );
    }
    final puzzle = _board.puzzle;
    final scored = switch (_goal) {
      PlacementGoal.maximal ||
      PlacementGoal.sieve ||
      PlacementGoal.letters ||
      PlacementGoal.packing ||
      PlacementGoal.drop => puzzle.target > 0,
      _ => false,
    };
    return GameShell(
      title: _title,
      hud: [
        spatialLevelHud(_level, _levels.length),
        if (widget.variant != null)
          HudItem(
            label: L.t('goalLabel'),
            value: '${_board.placed.length}/${puzzle.pieces.length}',
            widthSample: '8/8',
            icon: Icons.grid_view,
          ),
        if (scored)
          HudItem(
            label: L.t('goalLabel'),
            value: '${_board.score}/${puzzle.target}',
            widthSample: '88/88',
            icon: _goal == PlacementGoal.drop
                ? Icons.layers_outlined
                : Icons.grid_on,
          ),
      ],
      onRules: () =>
          showGameRules(context, title: _title, ruleText: _instruction()),
      allowFavorite: false,
      onLesson: _lesson,
      toolbar: _board.solved ? course.completion.guestResult(context) : null,
      auxRow: AuxBar(
        children: [
          AuxAction(
            key: const ValueKey('pento-rotate'),
            icon: Icons.rotate_right,
            label: L.t('pentoRotate'),
            onPressed: _selected == null || _board.solved
                ? null
                : () => setState(() {
                    _turns = (_turns + 1) % (_board.puzzle.hex ? 6 : 4);
                    _refused = false;
                    _rejectedAnchor = null;
                  }),
          ),
          if (_board.puzzle.canMirror)
            AuxAction(
              key: const ValueKey('pento-mirror'),
              icon: Icons.flip,
              label: L.t('pentoMirror'),
              onPressed: _selected == null || _board.solved
                  ? null
                  : () => setState(() {
                      _mirror = !_mirror;
                      _refused = false;
                      _rejectedAnchor = null;
                    }),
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
            if (course.personal && widget.variant == null) _modePicker(),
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
            final roles = GamePlaySurface.boardOf(context);
            final width =
                puzzle.width +
                (puzzle.hasProjections ? 1 : 0) +
                (puzzle.split ? -.55 : 0) +
                (puzzle.hex ? (puzzle.height - 1) / 2 : 0);
            final size = min(
              box.maxWidth / width,
              (height - 122).clamp(148.0, 530.0) /
                  (puzzle.height +
                      (puzzle.hasProjections || _goal == PlacementGoal.drop
                          ? .52
                          : 0)),
            );
            final solved = _board.solved;
            final counts = _letterShapes ? _board.projections : null;
            final owners = {
              for (final entry in _board.placed.entries)
                for (final cell in entry.value) cell: entry.key,
            };
            final values = puzzle.hasWeights
                ? _board.values
                : const <Cell, int>{};
            final frame =
                _goal == PlacementGoal.sieve || _goal == PlacementGoal.packing
                ? _board.occupiedRectangle
                : null;
            final grid = Column(
              children: [
                if (_goal == PlacementGoal.drop)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var x = 0; x < puzzle.width; x++)
                        SizedBox(
                          width: size,
                          height: size * .52,
                          child: InkWell(
                            key: ValueKey('pento-drop-column-$x'),
                            onTap: solved || _selected == null
                                ? null
                                : () => _place(Cell(x, 0)),
                            child: Icon(
                              Icons.arrow_downward_rounded,
                              color: roles.inkPlaced,
                              size: size * .29,
                            ),
                          ),
                        ),
                    ],
                  ),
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
                          SizedBox(
                            width: size * .45,
                            height: size,
                            child: Center(
                              child: Container(
                                width: 2,
                                color: roles.boardLine,
                              ),
                            ),
                          )
                        else
                          _cell(
                            roles,
                            Cell(x, y),
                            size,
                            solved,
                            owners: owners,
                            values: values,
                            frame: frame,
                          ),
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
            final contact = puzzle.contact;
            if (contact == null) return grid;
            return Stack(
              alignment: Alignment.topCenter,
              children: [grid, ContactClues(puzzle: contact, cellSize: size)],
            );
          },
        ),
        controls: _tray(),
      ),
    );
  }

  String _instruction() {
    if (widget.variant case final mode?) return L.t(mode.ruleKey);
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

  Widget _tray() => Builder(
    builder: (context) {
      final roles = GamePlaySurface.boardOf(context);
      final puzzle = _board.puzzle;
      final stock = [
        for (var i = 0; i < puzzle.pieces.length; i++)
          if (!_board.placed.containsKey(i) &&
              (_goal != PlacementGoal.drop || i == _board.placed.length))
            i,
      ];
      return Column(
        children: [
          if (stock.isNotEmpty && !_board.solved) ...[
            const SizedBox(height: 7),
            DecoratedBox(
              decoration: BoxDecoration(
                color: Color.lerp(
                  roles.cellAlt,
                  BlockMaterialPalette.boardWood,
                  .18,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: roles.boardLineStrong),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                child: Wrap(
                  spacing: 5,
                  runSpacing: 2,
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final i in stock)
                      ChoiceChip(
                        key: ValueKey('pento-piece-$i'),
                        label: Semantics(
                          label: L.f('pentoPiece', {'n': '${i + 1}'}),
                          child: _preview(i, roles, compact: stock.length > 4),
                        ),
                        showCheckmark: false,
                        labelPadding: EdgeInsets.zero,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4,
                        ),
                        selectedColor: roles.cell,
                        backgroundColor: roles.cellAlt,
                        side: BorderSide(
                          color: _selected == i
                              ? roles.selected
                              : roles.boardLine,
                          width: _selected == i ? 2 : 1,
                        ),
                        selected: _selected == i,
                        onSelected: (_) => setState(() => _select(i)),
                      ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 4),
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
              textAlign: TextAlign.center,
              style: TextStyle(color: _refused ? roles.wrongInk : roles.onCell),
            ),
          ),
        ],
      );
    },
  );

  Widget _clue(int value, double size, {int? current}) {
    final colors = GamePlaySurface.boardOf(context);
    final matched = current == value;
    final exceeded = current != null && current > value;
    return SizedBox(
      width: size,
      height: max(19, size * .50),
      child: Center(
        child: Container(
          width: size - 3,
          margin: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            color: exceeded ? colors.wrongFill : colors.cellAlt,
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
                  color: exceeded ? colors.wrongInk : colors.onCell,
                  decoration: matched ? TextDecoration.underline : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cell(
    GameColors palette,
    Cell cell,
    double size,
    bool solved, {
    required Map<Cell, int> owners,
    required Map<Cell, int> values,
    required ({int left, int top, int right, int bottom})? frame,
  }) {
    final puzzle = _board.puzzle;
    if (!puzzle.contains(cell)) {
      // A footprint's origin can be blocked even if its occupied cells fit.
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
            color: puzzle.encloseMarkedCells
                ? palette.stimulusField
                : palette.boardLine,
            borderRadius: BorderRadius.circular(5),
            child: InkWell(
              key: ValueKey('pento-cell-${cell.x}-${cell.y}'),
              onTap: anchor ? () => _place(cell) : null,
              child: anchor
                  ? Icon(Icons.add, size: size / 2, color: palette.onCell)
                  : puzzle.contact != null
                  ? Icon(Icons.close, size: size / 2, color: palette.onCell)
                  : null,
            ),
          ),
        ),
      );
    }
    final insideFrame =
        frame != null &&
        cell.x >= frame.left &&
        cell.x <= frame.right &&
        cell.y >= frame.top &&
        cell.y <= frame.bottom;
    final index = owners[cell];
    final rejected = cell == _rejectedAnchor;
    final letters = puzzle.letters;
    final weight = values[cell];
    final endpoint = puzzle.endpoints.contains(cell);
    final label =
        puzzle.sight?.clues[cell]?.toString() ??
        weight?.toString() ??
        (letters.isEmpty ? (endpoint ? '●' : '') : letters[cell.y][cell.x]);
    return Semantics(
      label: L.f('pentoCell', {'x': '${cell.x + 1}', 'y': '${cell.y + 1}'}),
      button: true,
      child: SizedBox.square(
        dimension: size,
        child: Material(
          color: puzzle.hex ? null : palette.cellAlt,
          type: puzzle.hex ? MaterialType.transparency : MaterialType.canvas,
          child: InkWell(
            key: ValueKey('pento-cell-${cell.x}-${cell.y}'),
            onTap: _selected == null || solved ? null : () => _place(cell),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (index != null)
                  CustomPaint(
                    key: ValueKey('pento-placed-${cell.x}-${cell.y}'),
                    painter: PlacementFace(
                      palette,
                      placementPieceColor(index),
                      joints: _joints(cell, (point) => owners[point] == index),
                      hex: puzzle.hex,
                    ),
                  )
                else
                  Padding(
                    padding: EdgeInsets.all(puzzle.hex ? 0 : 1.2),
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: rejected
                            ? palette.wrongFill
                            : Color.lerp(
                                palette.cell,
                                insideFrame
                                    ? palette.reward
                                    : puzzle.split
                                    ? placementPieceColor(
                                        cell.x < puzzle.divider ? 0 : 3,
                                      )
                                    : palette.boardLine,
                                insideFrame ? .24 : .13,
                              ),
                        shape: puzzle.hex
                            ? _HexBorder(
                                side: BorderSide(
                                  color: palette.boardLineStrong,
                                ),
                              )
                            : RoundedRectangleBorder(
                                side: BorderSide(
                                  color: rejected
                                      ? palette.wrong
                                      : palette.boardLine,
                                  width: rejected ? 2 : .8,
                                ),
                                borderRadius: BorderRadius.circular(4),
                              ),
                      ),
                    ),
                  ),
                if (insideFrame)
                  IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(
                          left: cell.x == frame.left
                              ? BorderSide(color: palette.hint, width: 1.4)
                              : BorderSide.none,
                          right: cell.x == frame.right
                              ? BorderSide(color: palette.hint, width: 1.4)
                              : BorderSide.none,
                          top: cell.y == frame.top
                              ? BorderSide(color: palette.hint, width: 1.4)
                              : BorderSide.none,
                          bottom: cell.y == frame.bottom
                              ? BorderSide(color: palette.hint, width: 1.4)
                              : BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                if (label.isNotEmpty)
                  Center(
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: size * .07),
                      decoration: index == null
                          ? null
                          : BoxDecoration(
                              color: palette.cell.withValues(alpha: .89),
                              borderRadius: BorderRadius.circular(4),
                            ),
                      child: Text(
                        label,
                        style: TextStyle(
                          color: palette.onCell,
                          fontWeight: FontWeight.w800,
                          fontSize: (size * .34).clamp(10, 24).toDouble(),
                        ),
                      ),
                    ),
                  ),
                if (rejected)
                  Align(
                    alignment: const Alignment(.88, -.88),
                    child: Icon(
                      Icons.close_rounded,
                      size: size * .25,
                      color: palette.wrongInk,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _preview(int index, GameColors roles, {required bool compact}) {
    final selected = index == _selected;
    final offsets = orient(
      _board.puzzle.pieces[index],
      turns: selected ? _turns : 0,
      mirror: selected && _mirror,
      hex: _board.puzzle.hex,
    );
    return _PieceSample(
      {
        for (final (i, cell) in offsets.indexed)
          cell: _board.puzzle.weight(index, i),
      },
      roles,
      placementPieceColor(index),
      hex: _board.puzzle.hex,
      weighted: _board.puzzle.hasWeights,
      maxSide: compact ? 54 : 81,
    );
  }
}

int _joints(Cell point, bool Function(Cell) same) =>
    (same(point + const Cell(0, -1)) ? pieceTop : 0) |
    (same(point + const Cell(1, 0)) ? pieceRight : 0) |
    (same(point + const Cell(0, 1)) ? pieceBottom : 0) |
    (same(point + const Cell(-1, 0)) ? pieceLeft : 0);

class _PieceSample extends StatelessWidget {
  const _PieceSample(
    this.cells,
    this.roles,
    this.color, {
    this.hex = false,
    this.weighted = false,
    this.maxSide = 78,
  });

  final Map<Cell, int> cells;
  final GameColors roles;
  final Color color;
  final bool hex, weighted;
  final double maxSide;

  @override
  Widget build(BuildContext context) {
    double x(Cell c) => c.x + (hex ? c.y * .5 : 0);
    final width = cells.keys.map(x).reduce(max) + 1;
    final height = cells.keys.map((c) => c.y).reduce(max) + 1;
    final unit = min(weighted ? 19.0 : 16.0, min(maxSide / width, 55 / height));
    return ExcludeSemantics(
      child: SizedBox(
        width: width * unit,
        height: max(27, height * unit),
        child: Stack(
          children: [
            for (final entry in cells.entries)
              Positioned(
                left: x(entry.key) * unit,
                top: entry.key.y * unit + max(0, (27 - height * unit) / 2),
                width: unit,
                height: unit,
                child: CustomPaint(
                  painter: PlacementFace(
                    roles,
                    color,
                    hex: hex,
                    joints: _joints(entry.key, cells.containsKey),
                  ),
                  child: weighted
                      ? Center(
                          child: Text(
                            '${entry.value}',
                            style: TextStyle(
                              color: roles.onCell,
                              fontSize: unit * .65,
                              height: 1,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        )
                      : const SizedBox.expand(),
                ),
              ),
          ],
        ),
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
    final roles = GamePlaySurface.boardOf(context);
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
                      color: roles.cellAlt,
                      border: Border.all(color: roles.boardLine),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, piece) in puzzle.pieces.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: _PieceSample(
                    {for (final cell in piece) cell: 1},
                    roles,
                    placementPieceColor(i),
                    maxSide: 64,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
