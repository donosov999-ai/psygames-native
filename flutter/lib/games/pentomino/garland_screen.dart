import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../sorting_hub/course_controls.dart';
import '../sorting_hub/ranked_course.dart';
import '../spatial_hub/spatial_hud.dart';
import 'garland.dart';
import 'garland_course.dart';
import 'garland_view.dart';
import 'model.dart';
import 'statue_park_view.dart';

const garlandRoute = '/games/pentomino?mode=pentasight-tetrasight';
const garlandGameId = 'pentomino_pentasight_tetrasight';

GarlandField garlandPreview(int index) =>
    GarlandField(GarlandRound(garlandCourse[index]), GarlandSide.penta);

class GarlandScreen extends StatefulWidget {
  const GarlandScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<GarlandScreen> createState() => _GarlandScreenState();
}

class _GarlandScreenState extends State<GarlandScreen> {
  late final SortingRankedCourse _course;
  final _history = <GarlandRound>[];
  final _moves = <List<int>>[];
  var _side = GarlandSide.penta;
  var _index = 0;
  var _turns = 0;
  var _mirror = false;
  var _placingGarland = false;
  var _playing = false;
  var _rejected = false;
  int? _piece;

  GarlandRound get _round => _history.last;
  String get _title => L.t('wwGarlandPair');
  String get _rule => L.t('wwGarlandPairRule');
  String _label(GarlandSide side) =>
      side == GarlandSide.penta ? L.t('wwPentasight') : L.t('wwTetrasight');

  @override
  void initState() {
    super.initState();
    _course = SortingRankedCourse(
      widget.state,
      ladder: LevelLadder(
        gameId: garlandGameId,
        store: SharedLevelStore(widget.state),
        maxLevel: garlandCourse.length,
      ),
      cover: '128',
    );
    _load();
  }

  Future<void> _load() async {
    await _course.load();
    if (!mounted) return;
    setState(() {
      _playing = GamePreset.autostart || GamePreset.isTransit;
      _restore();
    });
  }

  void _reset() {
    _index = _course.selectedIndex;
    _moves.clear();
    _history
      ..clear()
      ..add(GarlandRound(garlandCourse[_index]));
    _side = GarlandSide.penta;
    _placingGarland = false;
    _chooseNext();
  }

  void _restore() {
    _reset();
    final saved = SortingRankedCourse.tuples(_course.readBoard(_index), 7);
    for (final move in saved ?? const <List<int>>[]) {
      final next = _apply(move);
      if (next == null || next.solved) {
        _reset();
        return;
      }
      _history.add(next);
      _moves.add(move);
      _side = GarlandSide.values[move[1]];
    }
    _chooseNext();
  }

  GarlandRound? _apply(List<int> move) {
    if (move[1] < 0 || move[1] >= GarlandSide.values.length) return null;
    final side = GarlandSide.values[move[1]];
    final cell = Cell(move[3], move[4]);
    if (move[0] == 0) return _round.applyGarland(side, cell);
    if (move[0] != 1 ||
        move[5] < 0 ||
        move[5] > 3 ||
        (move[6] != 0 && move[6] != 1)) {
      return null;
    }
    return _round.place(side, (
      piece: move[2],
      anchor: cell,
      turns: move[5],
      mirror: move[6] == 1,
    ));
  }

  void _save() => _course.save(_index, _moves.map(List<int>.of).toList());

  void _choosePiece(int? piece) {
    _piece = piece;
    _turns = 0;
    _mirror = false;
    _rejected = false;
  }

  void _chooseNext() {
    final board = _round.board(_side);
    _choosePiece(
      Iterable<int>.generate(board.puzzle.pieces.length)
          .where((piece) => !board.placed.containsKey(piece))
          .firstOrNull,
    );
  }

  Future<void> _tap(Cell cell) async {
    final piece = _piece;
    if (!_placingGarland && piece == null) return;
    final move = [
      _placingGarland ? 0 : 1,
      _side.index,
      piece ?? 0,
      cell.x,
      cell.y,
      _turns,
      _mirror ? 1 : 0,
    ];
    final next = _apply(move);
    setState(() {
      _rejected = next == null;
      if (next == null) return;
      _moves.add(move);
      _history.add(next);
      _placingGarland = false;
      _chooseNext();
    });
    if (next == null) {
      await _course.completion.rejectBoard();
    } else if (next.solved) {
      final advance = await _course.finish(context);
      if (mounted && advance) _start();
    } else {
      _save();
      if (next.filled && next.anchor != null) {
        await _course.completion.rejectBoard();
      } else {
        _course.completion.editAccepted();
      }
    }
  }

  void _start({bool restore = false}) {
    _course.completion.reset();
    setState(() {
      _playing = true;
      if (restore) {
        _restore();
      } else {
        _reset();
        _save();
      }
    });
  }

  void _undo() => setState(() {
    _moves.removeLast();
    _history.removeLast();
    _placingGarland = false;
    _chooseNext();
    _save();
  });

  GarlandRound _example(GarlandLevel level, bool solved) {
    var round = GarlandRound(level)
        .applyGarland(level.needsGarland, level.exampleAnchor)!;
    if (!solved) return round;
    for (final side in GarlandSide.values) {
      for (final (index, shape) in level.solution[side]!.indexed) {
        final anchor = Cell(
          shape.map((cell) => cell.x).reduce((a, b) => a < b ? a : b),
          shape.map((cell) => cell.y).reduce((a, b) => a < b ? a : b),
        );
        final piece = level.pieces[side]![index];
        final options = [
          for (var turn = 0; turn < 4; turn++)
            for (final mirror in [false, true])
              (piece: index, anchor: anchor, turns: turn, mirror: mirror),
        ];
        final move = options.firstWhere(
          (option) => shape.containsAll(
            orient(
              piece,
              turns: option.turns,
              mirror: option.mirror,
            ).map((offset) => offset + anchor),
          ),
        );
        round = round.place(side, move)!;
      }
    }
    return round;
  }

  void _lesson() {
    final level = _round.level;
    final placed = _example(level, false);
    final finished = _example(level, true);
    final other = GarlandSide.values.firstWhere(
      (side) => side != level.needsGarland,
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: _title,
          rule: _rule,
          steps: [
            LessonStep(text: _rule),
            LessonStep(text: L.t('wwGarlandSelect')),
            LessonStep(
              text: L.f('wwGarlandSolvedSide', {
                'side': _label(level.needsGarland),
              }),
            ),
            LessonStep(
              text: L.f('wwGarlandSolvedSide', {'side': _label(other)}),
            ),
          ],
          board: (_, size, step) => SizedBox.square(
            dimension: size,
            child: switch (step) {
              0 => GarlandField(GarlandRound(level), level.needsGarland),
              1 => GarlandField(placed, level.needsGarland),
              2 => GarlandField(finished, level.needsGarland),
              _ => GarlandField(finished, other),
            },
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _course.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_history.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!_playing) {
      return _course.home(
        title: _title,
        rule: _rule,
        modePicker: const SizedBox.shrink(),
        preview: garlandPreview(_index),
        play: () => _start(restore: true),
        pick: (level) => setState(() {
          _course.ladder.selectForSetup(level);
          _restore();
        }),
        lesson: _lesson,
      );
    }
    final solved = _round.solved;
    final colors = GamePlaySurface.boardOf(context);
    final selected = Color.lerp(colors.cell, colors.selected, .25);
    final bad =
        _rejected || (_round.filled && _round.anchor != null && !solved);
    final board = _round.board(_side);
    final total = _round.level.pieces.values.fold(
      0,
      (n, pieces) => n + pieces.length,
    );
    final placed = _round.boards.values.fold(0, (n, moves) => n + moves.length);
    final rotate = _piece != null && !solved && !_placingGarland;
    return GameShell(
      title: _title,
      hud: [
        spatialLevelHud(_index, garlandCourse.length),
        HudItem(
          label: L.t('goalLabel'),
          value: '$placed/$total',
          widthSample: '6/6',
          icon: Icons.grid_view,
        ),
      ],
      onRules: () => showGameRules(context, title: _title, ruleText: _rule),
      allowFavorite: false,
      onLesson: _lesson,
      toolbar: solved ? _course.completion.guestResult(context) : null,
      auxRow: AuxBar(
        children: [
          AuxAction(
            key: const ValueKey('garland-rotate'),
            icon: Icons.rotate_right,
            label: L.t('pentoRotate'),
            onPressed: rotate
                ? () => setState(() => _turns = (_turns + 1) % 4)
                : null,
          ),
          AuxAction(
            key: const ValueKey('garland-mirror'),
            icon: Icons.flip,
            label: L.t('pentoMirror'),
            onPressed: rotate ? () => setState(() => _mirror = !_mirror) : null,
          ),
          AuxAction(
            icon: Icons.undo,
            label: L.t('btn_undo'),
            onPressed: solved || _moves.isEmpty ? null : _undo,
          ),
          AuxAction(
            inPause: true,
            icon: Icons.refresh,
            label: L.t('restart'),
            onPressed: solved ? null : _start,
          ),
        ],
      ),
      field: (context, height) => SortingCourseField(
        height: height,
        maxWidth: 440,
        header: Column(
          children: [
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              children: [
                for (final side in GarlandSide.values)
                  ChoiceChip(
                    key: ValueKey('garland-side-${side.name}'),
                    selectedColor: selected,
                    label: Text(_label(side)),
                    selected: _side == side,
                    onSelected: (_) => setState(() {
                      _side = side;
                      _chooseNext();
                    }),
                  ),
              ],
            ),
            Text(
              bad
                  ? L.t('incorrect')
                  : _placingGarland
                  ? L.t('wwGarlandSelect')
                  : L.t('pentoAnchor'),
              textAlign: TextAlign.center,
              style: bad
                  ? TextStyle(color: GamePlaySurface.boardOf(context).wrongInk)
                  : null,
            ),
          ],
        ),
        board: GarlandField(_round, _side, onCell: solved ? null : _tap),
        controls: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 5,
          children: [
            for (final (i, shape) in board.puzzle.pieces.indexed)
              ChoiceChip(
                key: ValueKey('garland-piece-$i'),
                selectedColor: selected,
                label: StatueShapeBadge(
                  i == _piece
                      ? orient(shape, turns: _turns, mirror: _mirror)
                      : shape,
                ),
                selected: !_placingGarland && i == _piece,
                onSelected: solved || board.placed.containsKey(i)
                    ? null
                    : (_) => setState(() {
                        _placingGarland = false;
                        _choosePiece(i);
                      }),
              ),
            ChoiceChip(
              key: const ValueKey('garland-overlay'),
              selectedColor: selected,
              tooltip: L.t('wwGarlandSelect'),
              label: GarlandClueBadge(_round.level.garland),
              selected: _placingGarland || _round.target == _side,
              onSelected: solved
                  ? null
                  : (_) => setState(() {
                      _placingGarland = !_placingGarland;
                      _rejected = false;
                    }),
            ),
          ],
        ),
      ),
    );
  }
}
