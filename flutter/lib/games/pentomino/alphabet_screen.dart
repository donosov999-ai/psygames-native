import 'dart:math';

import 'package:flutter/material.dart';

import '../spatial_hub/spatial_hud.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../sorting_hub/course_controls.dart';
import '../sorting_hub/ranked_course.dart';
import 'alphabet.dart';
import 'model.dart';

class AlphabetExercise extends StatefulWidget {
  const AlphabetExercise({
    super.key,
    required this.modePicker,
    required this.state,
    this.enterSetup = false,
  });
  final SharedState state;
  final bool enterSetup;
  final Widget modePicker;

  @override
  State<AlphabetExercise> createState() => _AlphabetExerciseState();
}

class _AlphabetExerciseState extends State<AlphabetExercise> {
  int _index = 0;
  bool _ready = false;
  bool _playing = false;
  int _sheet = 0;
  late AlphabetBoard _board = alphabetCourse.first.start();
  final _history = <AlphabetBoard>[];
  String? _letter;
  bool _rejected = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  late final _course = SortingRankedCourse(
    widget.state,
    ladder: LevelLadder(
      gameId: pentominoLevelKey(PlacementGoal.alphabet),
      store: SharedLevelStore(widget.state),
      maxLevel: alphabetCourse.length,
    ),
    cover: '100',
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
    _board = alphabetCourse[_index].start();
    final boards = SortingRankedCourse.restoreHistory(
      _course.readBoard(_index),
      _decode,
    );
    if (boards.isEmpty || boards.last.solved) return;
    _board = boards.removeLast();
    _history.addAll(boards);
  }

  AlphabetBoard? _decode(Object? data) {
    final rows = SortingRankedCourse.tuples(data, 4);
    if (rows == null) return null;
    var board = alphabetCourse[_index].start();
    for (final row in rows) {
      if (row[0] < 65 || row[0] > 90) return null;
      final next = board.place((
        letter: String.fromCharCode(row[0]),
        board: row[1],
        origin: Cell(row[2], row[3]),
      ));
      if (next == null) return null;
      board = next;
    }
    return board;
  }

  void _save() => _course.save(_index, [
    for (final board in [..._history, _board])
      [
        for (final move in board.moves.skip(board.level.givens))
          [move.letter.codeUnitAt(0), move.board, move.origin.x, move.origin.y],
      ],
  ]);

  void _start({bool restore = false}) {
    _course.completion.reset();
    setState(() {
      _index = _course.selectedIndex;
      _sheet = 0;
      _board = alphabetCourse[_index].start();
      _history.clear();
      _letter = null;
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
    _board = _history.removeLast();
    _letter = null;
    _rejected = false;
    _save();
  });

  Future<void> _tap(Cell cell) async {
    if (_board.solved) return;
    final letter = _letter;
    final target = letter == null
        ? _board
              .onBoard(_sheet)
              .where((move) => move.origin == cell)
              .firstOrNull
        : (letter: letter, board: _sheet, origin: cell);
    if (target == null) return;
    final next = letter == null ? _board.remove(target) : _board.place(target);
    setState(() {
      _rejected = next == null;
      if (next == null) return;
      _history.add(_board);
      _board = next;
      _letter = null;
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

  String get _rules =>
      L.f('pentoAlphabetRule', {'n': '${_board.level.perBoard}'});

  void _lesson() => _course.lesson(
    context,
    title: L.t('pentoAlphabet'),
    rule: _rules,
    move: L.t('pentoAlphabetMove'),
  );

  @override
  void dispose() {
    _course.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Center(child: CircularProgressIndicator());
    if (!_playing) {
      return _course.home(
        title: L.t('pentoAlphabet'),
        rule: _rules,
        modePicker: widget.modePicker,
        play: () => _start(restore: true),
        pick: (level) => setState(() {
          _course.ladder.selectForSetup(level);
          _index = _course.selectedIndex;
          _board = alphabetCourse[_index].start();
        }),
        lesson: _lesson,
      );
    }
    final level = _board.level;
    final solved = _board.solved;
    final used = _board.moves.map((move) => move.letter).toSet();
    final color = Theme.of(context).colorScheme;
    return GameShell(
      title: L.t('pentoAlphabet'),
      hud: [spatialLevelHud(_index, alphabetCourse.length)],
      onLesson: _lesson,
      toolbar: solved ? _course.completion.guestResult(context) : null,
      auxRow: AuxBar(
        children: [
          AuxAction(
            icon: Icons.undo,
            label: L.t('btn_undo'),
            onPressed: _history.isEmpty || solved ? null : _undo,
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
        maxWidth: 500,
        header: Column(
          children: [
            if (_course.personal) widget.modePicker,
            Text(
              L.f('pentoAlphabetRule', {'n': '${level.perBoard}'}),
              textAlign: TextAlign.center,
            ),
            if (level.rows.length > 1)
              Wrap(
                spacing: 5,
                alignment: WrapAlignment.center,
                children: [
                  for (var i = 0; i < level.rows.length; i++)
                    ChoiceChip(
                      key: ValueKey('alphabet-sheet-$i'),
                      label: Text(
                        L.f('pentoAlphabetSheet', {
                          'n': '${i + 1}',
                          'done': '${_board.onBoard(i).length}',
                          'total': '${level.perBoard}',
                        }),
                      ),
                      selected: _sheet == i,
                      onSelected: (_) => setState(() {
                        _sheet = i;
                        _rejected = false;
                      }),
                    ),
                ],
              ),
            const SizedBox(height: 8),
          ],
        ),
        board: LayoutBuilder(
          builder: (context, constraints) {
            final step = min(
              constraints.maxWidth / (level.width + 1),
              (height * .70).clamp(168.0, 500.0) / (level.height + 1),
            );
            return Center(
              child: SizedBox(
                width: (level.width + 1) * step,
                height: (level.height + 1) * step,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _AlphabetGrid(
                          step: step,
                          board: _board,
                          sheet: _sheet,
                          colors: color,
                          direction: Directionality.of(context),
                        ),
                      ),
                    ),
                    for (var y = 0; y < level.height; y++)
                      for (var x = 0; x < level.width; x++)
                        Positioned(
                          left: (x + 1) * step,
                          top: (y + 1) * step,
                          width: step,
                          height: step,
                          child: Semantics(
                            label: L.f('pentoCell', {
                              'x': '${x + 1}',
                              'y': '${y + 1}',
                            }),
                            child: GestureDetector(
                              key: ValueKey('alphabet-cell-$x-$y'),
                              behavior: HitTestBehavior.opaque,
                              onTap: solved ? null : () => _tap(Cell(x, y)),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            );
          },
        ),
        controls: Column(
          children: [
            const SizedBox(height: 8),
            Wrap(
              spacing: 4,
              alignment: WrapAlignment.center,
              children: [
                for (final letter in level.palette)
                  if (!used.contains(letter))
                    ChoiceChip(
                      key: ValueKey('alphabet-letter-$letter'),
                      label: Text(letter),
                      selected: letter == _letter,
                      onSelected: solved
                          ? null
                          : (selected) => setState(() {
                              _letter = selected ? letter : null;
                              _rejected = false;
                            }),
                    ),
              ],
            ),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                if (_letter case final letter?)
                  SizedBox(
                    width: 38,
                    height: 38,
                    child: CustomPaint(
                      painter: _AlphabetPreview(letter, color.primary),
                    ),
                  ),
              ],
            ),
            Semantics(
              liveRegion: true,
              child: Text(
                solved
                    ? L.t('pentoSolved')
                    : _rejected
                    ? L.t('pentoAlphabetRefused')
                    : L.t('pentoAlphabetMove'),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AlphabetGrid extends CustomPainter {
  _AlphabetGrid({
    required this.step,
    required this.board,
    required this.sheet,
    required this.colors,
    required this.direction,
  });
  final double step;
  final AlphabetBoard board;
  final int sheet;
  final ColorScheme colors;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final level = board.level;
    final grid = Paint()..color = colors.outlineVariant;
    final ray = Paint()..color = colors.outlineVariant.withValues(alpha: .55);
    for (var x = 0; x <= level.width; x++) {
      canvas.drawLine(
        Offset((x + 1) * step, step),
        Offset((x + 1) * step, size.height),
        grid,
      );
      if (x < level.width) {
        canvas.drawLine(
          Offset((x + 1.5) * step, step),
          Offset((x + 1.5) * step, size.height),
          ray,
        );
      }
    }
    for (var y = 0; y <= level.height; y++) {
      canvas.drawLine(
        Offset(step, (y + 1) * step),
        Offset(size.width, (y + 1) * step),
        grid,
      );
      if (y < level.height) {
        canvas.drawLine(
          Offset(step, (y + 1.5) * step),
          Offset(size.width, (y + 1.5) * step),
          ray,
        );
      }
    }
    final actualRows = board.projections(sheet, rows: true);
    final actualColumns = board.projections(sheet, rows: false);
    for (final (i, n) in level.rows[sheet].indexed) {
      _label(canvas, Offset(step / 2, (i + 1.5) * step), n, actualRows[i] == n);
    }
    for (final (i, n) in level.columns[sheet].indexed) {
      _label(
        canvas,
        Offset((i + 1.5) * step, step / 2),
        n,
        actualColumns[i] == n,
      );
    }
    for (final (index, move) in board.moves.indexed) {
      if (move.board != sheet) continue;
      canvas.drawCircle(
        Offset((move.origin.x + 1.24) * step, (move.origin.y + 1.24) * step),
        max(1.5, step * .09),
        Paint()..color = index < level.givens ? colors.outline : colors.primary,
      );
      _draw(
        canvas,
        placedStrokes(move),
        step,
        Offset(step, step),
        index < level.givens ? colors.outline : colors.primary,
      );
    }
  }

  void _label(Canvas canvas, Offset center, int value, bool correct) {
    final text = TextPainter(
      text: TextSpan(
        text: '$value',
        style: TextStyle(
          color: correct ? colors.primary : colors.onSurface,
          fontSize: min(14, step * .82),
        ),
      ),
      textDirection: direction,
    )..layout();
    text.paint(canvas, center - Offset(text.width / 2, text.height / 2));
    text.dispose();
  }

  @override
  bool shouldRepaint(_AlphabetGrid old) =>
      old.board != board ||
      old.sheet != sheet ||
      old.step != step ||
      old.colors != colors ||
      old.direction != direction;
}

class _AlphabetPreview extends CustomPainter {
  _AlphabetPreview(this.letter, this.color);
  final String letter;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => _draw(
    canvas,
    alphabetStrokes[letter]!,
    size.shortestSide / 5,
    Offset(size.width / 10, size.height / 10),
    color,
  );

  @override
  bool shouldRepaint(_AlphabetPreview oldDelegate) =>
      oldDelegate.letter != letter || oldDelegate.color != color;
}

void _draw(
  Canvas canvas,
  Iterable<Stroke> strokes,
  double step,
  Offset shift,
  Color color,
) {
  final pen = Paint()
    ..color = color
    ..strokeWidth = max(2, step * .14)
    ..strokeCap = StrokeCap.round;
  for (final s in strokes) {
    canvas.drawLine(
      shift + Offset(s.from.x * step, s.from.y * step),
      shift + Offset(s.to.x * step, s.to.y * step),
      pen,
    );
  }
}
