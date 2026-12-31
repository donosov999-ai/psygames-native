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
import 'deshon_course.dart';
import 'deshon_view.dart';
import 'model.dart';
import 'partition.dart';

const deshonRoute = '/games/pentomino?mode=pentominous-deshon';
const deshonGameId = 'pentomino_pentominous_deshon';

class DeshonScreen extends StatefulWidget {
  const DeshonScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<DeshonScreen> createState() => _DeshonScreenState();
}

class _DeshonScreenState extends State<DeshonScreen> {
  late final SortingRankedCourse _course;
  late DeshonBoard _board;
  var _ready = false;
  var _playing = false;
  var _index = 0;

  String get _title => L.t('wwPentominousDeshon');
  String get _rule => L.t('wwPentominousDeshonRule');

  @override
  void initState() {
    super.initState();
    final state = widget.state;
    _course = SortingRankedCourse(
      state,
      ladder: LevelLadder(
        gameId: deshonGameId,
        store: SharedLevelStore(state),
        maxLevel: deshonCourse.length,
      ),
      cover: '128',
    );
    _load();
  }

  Future<void> _load() async {
    await _course.load();
    if (!mounted) return;
    setState(() {
      _ready = true;
      _playing = GamePreset.autostart || GamePreset.isTransit;
      _restore();
    });
  }

  void _restore() {
    _index = _course.selectedIndex;
    final puzzle = deshonCourse[_index].puzzle;
    var board = DeshonBoard(puzzle);
    final moves = SortingRankedCourse.tuples(_course.readBoard(_index), 2);
    for (final move in moves ?? const <List<int>>[]) {
      final next = board.select(Cell(move[0], move[1]));
      if (next == null) {
        board = DeshonBoard(puzzle);
        break;
      }
      board = next;
    }
    _board = board.solved ? DeshonBoard(puzzle) : board;
  }

  void _save() => _course.save(_index, [
    for (final cell in _board.moves) [cell.x, cell.y],
  ]);

  void _start({bool restore = false}) {
    _course.completion.reset();
    setState(() {
      _playing = true;
      if (restore) {
        _restore();
      } else {
        _index = _course.selectedIndex;
        _board = DeshonBoard(deshonCourse[_index].puzzle);
        _save();
      }
    });
  }

  Future<void> _select(Cell cell) async {
    final next = _board.select(cell);
    if (next == null) return;
    setState(() => _board = next);
    if (next.solved) {
      final advance = await _course.finish(context);
      if (!mounted) return;
      if (advance) _start();
      return;
    }
    _save();
    if (next.filled) {
      await _course.completion.rejectBoard();
    } else {
      _course.completion.editAccepted();
    }
  }

  void _undo() => setState(() {
    _board = _board.undo();
    _save();
  });

  void _lesson() {
    final level = deshonCourse[_index];
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: _title,
          rule: _rule,
          steps: [
            LessonStep(text: _rule),
            for (final region in level.solution)
              LessonStep(
                text: L.f('wwDeshonLessonRegion', {
                  'shape': pentominoType(region)!,
                }),
              ),
          ],
          board: (_, size, step) => SizedBox.square(
            dimension: size,
            child: DeshonField(
              DeshonBoard(
                level.puzzle,
                level.solution.take(step).expand((region) => region).toList(),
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
    if (!_ready) return const Center(child: CircularProgressIndicator());
    if (!_playing) {
      return _course.home(
        title: _title,
        rule: _rule,
        modePicker: const SizedBox.shrink(),
        preview: DeshonField(DeshonBoard(_board.puzzle)),
        play: () => _start(restore: true),
        pick: (level) => setState(() {
          _course.ladder.selectForSetup(level);
          _restore();
        }),
        lesson: _lesson,
      );
    }
    final puzzle = _board.puzzle;
    final solved = _board.solved;
    return GameShell(
      title: _title,
      hud: [
        spatialLevelHud(_index, deshonCourse.length),
        HudItem(
          label: L.t('goalLabel'),
          value:
              '${_board.completedRegions}/${puzzle.width * puzzle.height ~/ 5}',
          widthSample: '5/5',
          icon: Icons.grid_view,
        ),
      ],
      onRules: () => showGameRules(context, title: _title, ruleText: _rule),
      onLesson: _lesson,
      allowFavorite: false,
      toolbar: solved ? _course.completion.guestResult(context) : null,
      auxRow: AuxBar(
        children: [
          AuxAction(
            icon: Icons.undo,
            label: L.t('btn_undo'),
            onPressed: solved || _board.moves.isEmpty ? null : _undo,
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
        header: _board.filled && !solved
            ? Text(
                L.t('incorrect'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: GamePlaySurface.boardOf(context).wrongInk,
                ),
              )
            : const SizedBox.shrink(),
        board: DeshonField(_board, onCell: solved ? null : _select),
        controls: DeshonShapeLegend(puzzle.letters.values),
      ),
    );
  }
}
