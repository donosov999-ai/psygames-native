import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_play_surface.dart';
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
import 'deshon_view.dart';
import 'model.dart';
import 'pento_paint.dart';
import 'pento_paint_course.dart';
import 'pento_paint_view.dart';
import 'partition.dart';
import 'pentonuri.dart';
import 'pentonuri_course.dart';

const pentoPaintRoute = '/games/pentomino?mode=pento-paint';
const pentoPaintGameId = 'pentomino_pento_paint';
const pentonuriRoute = '/games/pentomino?mode=pentonuri-romanis';
const pentonuriGameId = 'pentomino_pentonuri_romanis';

class PentoPaintScreen extends StatefulWidget {
  const PentoPaintScreen({
    super.key,
    required this.state,
    this.romanis = false,
  });
  final SharedState state;
  final bool romanis;

  @override
  State<PentoPaintScreen> createState() => _PentoPaintScreenState();
}

class _PentoPaintScreenState extends State<PentoPaintScreen> {
  late final SortingRankedCourse _course;
  final _history = <PentoPaintBoard>[];
  final _taps = <Cell>[];
  var _playing = false;
  var _index = 0;

  PentoPaintBoard get _board => _history.last;
  List<ShadePartitionLevel> get _levels =>
      widget.romanis ? pentonuriCourse : pentoPaintCourse;
  String get _title =>
      widget.romanis ? L.t('wwPentonuri') : L.t('wwPentoPaint');
  String get _rule =>
      widget.romanis ? L.t('wwPentonuriRule') : L.t('wwPentoPaintRule');
  String get _shade =>
      widget.romanis ? L.t('wwPentonuriShade') : L.t('wwPentoPaintShade');
  String get _divide => L.t('wwPentoPaintDivide');

  @override
  void initState() {
    super.initState();
    final state = widget.state;
    _course = SortingRankedCourse(
      state,
      ladder: LevelLadder(
        gameId: widget.romanis ? pentonuriGameId : pentoPaintGameId,
        store: SharedLevelStore(state),
        maxLevel: _levels.length,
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
    _taps.clear();
    _history
      ..clear()
      ..add(PentoPaintBoard(_levels[_index].puzzle));
  }

  void _restore() {
    _reset();
    final saved = SortingRankedCourse.tuples(_course.readBoard(_index), 2);
    for (final point in saved ?? const <List<int>>[]) {
      final cell = Cell(point[0], point[1]);
      final next = _board.tap(cell);
      if (next == null || next.solved) {
        _reset();
        return;
      }
      _history.add(next);
      _taps.add(cell);
    }
  }

  void _save() => _course.save(_index, [
    for (final cell in _taps) [cell.x, cell.y],
  ]);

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

  Future<void> _select(Cell cell) async {
    final next = _board.tap(cell);
    if (next == null) return;
    setState(() {
      _history.add(next);
      _taps.add(cell);
    });
    if (next.solved) {
      final advance = await _course.finish(context);
      if (mounted && advance) _start();
      return;
    }
    _save();
    if (next.filled ||
        (!next.dividing &&
            next.marks.length == next.puzzle.width * next.puzzle.height)) {
      await _course.completion.rejectBoard();
    } else {
      _course.completion.editAccepted();
    }
  }

  void _undo() => setState(() {
    _history.removeLast();
    _taps.removeLast();
    _save();
  });

  void _lesson() {
    final level = _levels[_index];
    final marks = {for (final cell in level.painted) cell: true};
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: _title,
          rule: _rule,
          steps: [
            LessonStep(text: _shade),
            LessonStep(text: _divide),
            for (final region in level.solution)
              LessonStep(
                text: L.f('wwDeshonLessonRegion', {
                  'shape': pentominoType(region)!,
                }),
              ),
          ],
          board: (_, size, step) => SizedBox.square(
            dimension: size,
            child: PentoPaintField(
              PentoPaintBoard(
                level.puzzle,
                marks: step == 0 ? const {} : marks,
                moves: level.solution
                    .take(step - 1 < 0 ? 0 : step - 1)
                    .expand((region) => region)
                    .toList(),
              ),
            ),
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
        preview: PentoPaintField(PentoPaintBoard(_board.puzzle)),
        play: () => _start(restore: true),
        pick: (level) => setState(() {
          _course.ladder.selectForSetup(level);
          _restore();
        }),
        lesson: _lesson,
      );
    }
    final dividing = _board.dividing;
    final solved = _board.solved;
    final puzzle = _board.puzzle;
    final invalid =
        !solved &&
        (_board.filled ||
            (!dividing &&
                _board.marks.length ==
                    _board.puzzle.width * _board.puzzle.height));
    return GameShell(
      title: _title,
      hud: [
        spatialLevelHud(_index, _levels.length),
        HudItem(
          label: dividing ? _divide : _shade,
          value: dividing ? '2/2' : '1/2',
          widthSample: '2/2',
          icon: dividing ? Icons.grid_view : Icons.brush_outlined,
        ),
      ],
      allowFavorite: false,
      onRules: () => showGameRules(context, title: _title, ruleText: _rule),
      onLesson: _lesson,
      toolbar: solved ? _course.completion.guestResult(context) : null,
      auxRow: AuxBar(
        children: [
          AuxAction(
            icon: Icons.undo,
            label: L.t('btn_undo'),
            onPressed: solved || _taps.isEmpty ? null : _undo,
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
        maxWidth: 460,
        header: Text(
          invalid ? L.t('incorrect') : (dividing ? _divide : _shade),
          textAlign: TextAlign.center,
          style: invalid
              ? TextStyle(color: GamePlaySurface.boardOf(context).wrongInk)
              : null,
        ),
        board: PentoPaintField(_board, onCell: solved ? null : _select),
        controls: DeshonShapeLegend(switch (puzzle) {
          final PentoPaintPuzzle paint => paint.inventory.keys,
          final PentonuriPuzzle romanis => romanis.labels.values.where(
            pentominoShapes.containsKey,
          ),
          _ => const [],
        }),
      ),
    );
  }
}
