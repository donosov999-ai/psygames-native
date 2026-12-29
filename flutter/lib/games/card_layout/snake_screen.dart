import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../sorting_hub/course_controls.dart';
import '../sorting_hub/ranked_course.dart';
import '../spatial_hub/spatial_hud.dart';
import 'model.dart';
import 'snake.dart';

class CardSnakeExercise extends StatefulWidget {
  const CardSnakeExercise({
    super.key,
    required this.state,
    this.enterSetup = false,
    required this.modePicker,
    required this.cardLabel,
  });
  final SharedState state;
  final bool enterSetup;
  final Widget modePicker;
  final String Function(LayoutCard) cardLabel;

  @override
  State<CardSnakeExercise> createState() => _CardSnakeExerciseState();
}

class _CardSnakeExerciseState extends State<CardSnakeExercise> {
  int _index = 0;
  bool _ready = false;
  bool _playing = false;
  late CardSnakeBoard _board = cardSnakeCourse.first.start();
  final _past = <CardSnakeBoard>[];
  LayoutCard? _selected;
  bool _vertical = false;
  bool _rejected = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  late final _course = SortingRankedCourse(
    widget.state,
    ladder: LevelLadder(
      gameId: cardLayoutLevelKey(CardLayoutMode.snake),
      store: SharedLevelStore(widget.state),
      maxLevel: cardSnakeCourse.length,
    ),
    cover: '085',
  );

  Future<void> _load() async {
    await _course.load();
    if (!mounted) return;
    setState(() {
      _ready = true;
      _playing =
          !widget.enterSetup && (GamePreset.autostart || GamePreset.isTransit);
      _restore();
    });
  }

  void _restore() {
    _index = _course.selectedIndex;
    _board = cardSnakeCourse[_index].start();
    final boards = SortingRankedCourse.restoreHistory(
      _course.readBoard(_index),
      _decode,
    );
    if (boards.isEmpty || boards.last.solved) return;
    _board = boards.removeLast();
    _past.addAll(boards);
  }

  CardSnakeBoard? _decode(Object? data) {
    final rows = SortingRankedCourse.tuples(data, 5);
    if (rows == null) return null;
    var board = cardSnakeCourse[_index].start();
    for (final row in rows) {
      if (row[4] != 0 && row[4] != 1) return null;
      final next = board.place((
        cell: SnakeCell(row[0], row[1]),
        card: (rank: row[2], suit: row[3]),
        vertical: row[4] == 1,
      ));
      if (next == null) return null;
      board = next;
    }
    return board;
  }

  void _save() => _course.save(_index, [
    for (final board in [..._past, _board])
      [
        for (final move in board.moves.skip(board.level.givens))
          [
            move.cell.x,
            move.cell.y,
            move.card.rank,
            move.card.suit,
            move.vertical ? 1 : 0,
          ],
      ],
  ]);

  void _start({bool restore = false}) {
    _course.completion.reset();
    setState(() {
      _index = _course.selectedIndex;
      _vertical = false;
      _board = cardSnakeCourse[_index].start();
      _past.clear();
      _selected = null;
      _rejected = false;
      _playing = true;
      if (restore) {
        _restore();
      } else {
        _save();
      }
    });
  }

  void _undo() => setState(() {
    _board = _past.removeLast();
    _selected = null;
    _rejected = false;
    _save();
  });

  Future<void> _tap(SnakeCell cell) async {
    if (_board.solved) return;
    final selected = _selected;
    final next = selected == null
        ? _board.remove(cell)
        : _board.place((cell: cell, card: selected, vertical: _vertical));
    setState(() {
      _rejected = next == null;
      if (next == null) return;
      _past.add(_board);
      _board = next;
      if (selected == snakeJoker) _selected = null;
    });
    if (next == null) {
      await _course.completion.rejectBoard();
    } else if (next.solved) {
      final advance = await _course.finish(context);
      if (!mounted) return;
      if (advance) {
        _start();
      } else {
        setState(() {});
      }
    } else {
      _course.completion.editAccepted();
      _save();
    }
  }

  String get _rules => L.t('layoutSnakeRule');

  void _lesson() => _course.lesson(
    context,
    title: L.t('layoutSnake'),
    rule: _rules,
    move: L.t('layoutSnakeMove'),
  );

  @override
  void dispose() {
    _course.dispose();
    super.dispose();
  }

  String _label(LayoutCard card) =>
      card == snakeJoker ? '★' : widget.cardLabel(card);

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Center(child: CircularProgressIndicator());
    if (!_playing) {
      return _course.home(
        title: L.t('layoutSnake'),
        rule: _rules,
        modePicker: widget.modePicker,
        play: () => _start(restore: true),
        pick: (level) => setState(() {
          _course.ladder.selectForSetup(level);
          _index = _course.selectedIndex;
          _board = cardSnakeCourse[_index].start();
        }),
        lesson: _lesson,
      );
    }
    final solved = _board.solved;
    return GameShell(
      title: L.t('layoutSnake'),
      hud: [spatialLevelHud(_index, cardSnakeCourse.length)],
      onRules: () =>
          showGameRules(context, title: L.t('layoutSnake'), ruleText: _rules),
      onLesson: _lesson,
      toolbar: solved ? _course.completion.guestResult(context) : null,
      auxRow: AuxBar(
        children: [
          AuxAction(
            icon: _vertical ? Icons.crop_portrait : Icons.crop_landscape,
            label: L.t('pentoRotate'),
            onPressed: solved
                ? null
                : () => setState(() => _vertical = !_vertical),
          ),
          AuxAction(
            icon: Icons.undo,
            label: L.t('btn_undo'),
            onPressed: _past.isEmpty || solved ? null : _undo,
          ),
          AuxAction(
            inPause: true,
            icon: Icons.refresh,
            label: L.t('restart'),
            onPressed: solved ? null : _start,
          ),
        ],
      ),
      allowFavorite: false,
      field: (context, height) => SortingCourseField(
        height: height,
        maxWidth: 480,
        header: Column(
          children: [
            if (_course.personal) widget.modePicker,
            const SizedBox(height: 8),
          ],
        ),
        board: _grid(context),
        controls: Column(
          children: [
            const SizedBox(height: 8),
            Wrap(
              spacing: 4,
              alignment: WrapAlignment.center,
              children: [
                for (var rank = 11; rank <= 14; rank++)
                  for (var suit = 1; suit <= 4; suit++)
                    _chip((rank: rank, suit: suit)),
                if (!_board.moves.any((move) => move.card == snakeJoker))
                  _chip(snakeJoker),
              ],
            ),
            Semantics(
              liveRegion: true,
              child: Text(
                solved
                    ? L.t('pentoSolved')
                    : _rejected
                    ? L.t('layoutSnakeRefused')
                    : L.t('layoutSnakeMove'),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(LayoutCard card) => ChoiceChip(
    key: ValueKey('snake-card-${card.rank}-${card.suit}'),
    label: Text('${_label(card)} · ${snakeWeight(card)}'),
    selected: _selected == card,
    onSelected: _board.solved
        ? null
        : (selected) => setState(() {
            _selected = selected ? card : null;
            _rejected = false;
          }),
  );

  Widget _grid(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final level = _board.level;
      final cellSize = min(66.0, box.maxWidth / (level.width + 2));
      final owners = _board.owners;
      final colors = GamePlaySurface.boardOf(context);
      Widget metric(int? value, [bool ok = false]) => SizedBox.square(
        dimension: cellSize,
        child: Center(
          child: Text(
            value == null ? '' : '$value',
            style: TextStyle(color: ok ? colors.correct : colors.onCell),
          ),
        ),
      );
      Widget columnClues(bool weights) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          metric(null),
          for (final (i, clue) in level.columns.indexed)
            metric(
              weights ? clue.weight : clue.cells,
              weights
                  ? _board.line(i, row: false).weight == clue.weight
                  : _board.line(i, row: false).cells == clue.cells,
            ),
          metric(null),
        ],
      );
      return Column(
        key: const Key('snake-grid'),
        children: [
          columnClues(false),
          for (var y = 0; y < level.height; y++)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                metric(
                  level.rows[y].cells,
                  _board.line(y, row: true).cells == level.rows[y].cells,
                ),
                for (var x = 0; x < level.width; x++)
                  _cell(context, SnakeCell(x, y), cellSize, owners),
                metric(
                  level.rows[y].weight,
                  _board.line(y, row: true).weight == level.rows[y].weight,
                ),
              ],
            ),
          columnClues(true),
        ],
      );
    },
  );

  Widget _cell(
    BuildContext context,
    SnakeCell cell,
    double size,
    Map<SnakeCell, int> owners,
  ) {
    final id = owners[cell];
    final move = id == null ? null : _board.moves[id];
    final colors = GamePlaySurface.boardOf(context);
    final color = id == null
        ? colors.cell
        : [
            Color.lerp(colors.cell, colors.correct, .23)!,
            Color.lerp(colors.cell, colors.correct, .36)!,
            Color.lerp(colors.cell, colors.correct, .49)!,
          ][id % 3];
    bool joined(SnakeCell d) => id != null && owners[cell + d] == id;
    final fixed = id != null && id < _board.level.givens;
    return SizedBox.square(
      dimension: size,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          joined(const SnakeCell(-1, 0)) ? 0 : 1,
          joined(const SnakeCell(0, -1)) ? 0 : 1,
          joined(const SnakeCell(1, 0)) ? 0 : 1,
          joined(const SnakeCell(0, 1)) ? 0 : 1,
        ),
        child: Material(
          color: color,
          child: InkWell(
            key: ValueKey('snake-cell-${cell.x}-${cell.y}'),
            onTap: _board.solved ? null : () => _tap(cell),
            child: Center(
              child: move == null
                  ? null
                  : move.cell == cell
                  ? FittedBox(
                      child: Text(
                        _label(move.card),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    )
                  : Icon(fixed ? Icons.lock_outline : Icons.link, size: 15),
            ),
          ),
        ),
      ),
    );
  }
}
