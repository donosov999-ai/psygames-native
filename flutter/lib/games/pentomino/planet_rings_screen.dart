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
import 'neptune_course.dart';
import 'partition.dart';
import 'planet_rings.dart';
import 'planet_rings_view.dart';
import 'venus_course.dart';

const planetPuzzleKeys = <String>[
  'wwNeptune',
  'wwVenus',
  'wwNeptuneRule',
  'wwVenusRule',
];

enum PlanetMode {
  neptune('choco-banana-neptune', 'wwNeptune', 'wwNeptuneRule'),
  venus('pentominous-venus', 'wwVenus', 'wwVenusRule');

  const PlanetMode(this.slug, this.titleKey, this.ruleKey);
  final String slug;
  final String titleKey;
  final String ruleKey;
  String get route => '/games/pentomino?mode=$slug';
  String get gameId => 'pentomino_${slug.replaceAll('-', '_')}';
  int get length => this == neptune ? neptuneCourse.length : venusCourse.length;
}

PlanetRingsField planetPreview(PlanetMode mode, int index) =>
    mode == PlanetMode.neptune
    ? PlanetRingsField(
        rings: neptuneCourse[index].start,
        labels: _numberLabels(neptuneCourse[index]),
      )
    : PlanetRingsField(
        rings: venusCourse[index].start,
        labels: venusCourse[index].labels,
      );

Map<Cell, String> _numberLabels(NeptuneLevel level) =>
    level.clues.map((cell, number) => MapEntry(cell, '$number'));

typedef _Position = ({PlanetRings rings, Set<Cell> shaded, List<Cell> grouped});
typedef _Move = ({int kind, int first, int second});

class PlanetRingsScreen extends StatefulWidget {
  const PlanetRingsScreen({super.key, required this.state, required this.mode});
  final SharedState state;
  final PlanetMode mode;

  @override
  State<PlanetRingsScreen> createState() => _PlanetRingsScreenState();
}

class _PlanetRingsScreenState extends State<PlanetRingsScreen> {
  late final SortingRankedCourse _course;
  final _positions = <_Position>[];
  final _moves = <_Move>[];
  var _activeRing = 1;
  var _level = 0;
  var _playing = false;

  PlanetMode get _mode => widget.mode;
  bool get _neptune => _mode == PlanetMode.neptune;
  _Position get _current => _positions.last;
  String get _title => L.t(_mode.titleKey);
  String get _rule => L.t(_mode.ruleKey);
  Map<Cell, String> get _labels => _neptune
      ? _numberLabels(neptuneCourse[_level])
      : venusCourse[_level].labels;

  @override
  void initState() {
    super.initState();
    _course = SortingRankedCourse(
      widget.state,
      ladder: LevelLadder(
        gameId: _mode.gameId,
        store: SharedLevelStore(widget.state),
        maxLevel: _mode.length,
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
    _level = _course.selectedIndex;
    _moves.clear();
    _positions
      ..clear()
      ..add((
        rings: _neptune
            ? neptuneCourse[_level].start
            : venusCourse[_level].start,
        shaded: const {},
        grouped: const [],
      ));
  }

  void _restore() {
    _reset();
    final moves = SortingRankedCourse.tuples(_course.readBoard(_level), 3);
    for (final raw in moves ?? const <List<int>>[]) {
      final move = (kind: raw[0], first: raw[1], second: raw[2]);
      final next = _apply(move);
      if (next == null || _solved(next)) {
        _reset();
        return;
      }
      _moves.add(move);
      _positions.add(next);
    }
  }

  _Position? _apply(_Move move) {
    final current = _current;
    if (move.kind == 1) {
      if (move.first < 0 ||
          move.first > 2 ||
          move.second % current.rings.sectors == 0) {
        return null;
      }
      return (
        rings: current.rings.turn(move.first, move.second),
        shaded: current.shaded,
        grouped: current.grouped,
      );
    }
    final cell = Cell(move.first, move.second);
    if (move.kind != 0 || !current.rings.contains(cell)) return null;
    if (_neptune) {
      final shaded = current.shaded.toSet();
      if (!shaded.add(cell)) shaded.remove(cell);
      return (rings: current.rings, shaded: shaded, grouped: const []);
    }
    if (current.grouped.contains(cell)) return null;
    final part = current.grouped.skip(current.grouped.length ~/ 5 * 5);
    if (part.isNotEmpty &&
        !part.any((other) => current.rings.touches(other, cell))) {
      return null;
    }
    return (
      rings: current.rings,
      shaded: const {},
      grouped: [...current.grouped, cell],
    );
  }

  bool _solved(_Position board) => _neptune
      ? board.rings.neptuneSolved(board.shaded, neptuneCourse[_level].clues)
      : board.grouped.length == board.rings.sectors * 3 &&
            board.rings.venusSolved([
              for (var i = 0; i < board.grouped.length; i += 5)
                board.grouped.skip(i).take(5).toSet(),
            ], venusCourse[_level].labels);

  void _save() => _course.save(_level, [
    for (final move in _moves) [move.kind, move.first, move.second],
  ]);

  Future<void> _move(_Move move) async {
    if (_solved(_current)) return;
    final next = _apply(move);
    if (next == null) return;
    setState(() {
      _moves.add(move);
      _positions.add(next);
    });
    if (_solved(next)) {
      final advance = await _course.finish(context);
      if (mounted && advance) _start();
      return;
    }
    _save();
    if (!_neptune && next.grouped.length == next.rings.sectors * 3) {
      await _course.completion.rejectBoard();
    } else {
      _course.completion.editAccepted();
    }
  }

  void _turn(int ring, int steps) =>
      _move((kind: 1, first: ring, second: steps));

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
    _positions.removeLast();
    _save();
  });

  void _lesson() {
    final neptune = _neptune;
    final index = _level;
    final labels = _labels;
    final solution = neptune
        ? neptuneCourse[index].solution
        : venusCourse[index].solution;
    final preview = planetPreview(_mode, index);
    final groups = neptune
        ? {for (final cell in neptuneCourse[index].shaded) cell: -1}
        : {
            for (final (id, region) in venusCourse[index].regions.indexed)
              for (final cell in region) cell: id,
          };
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: _title,
          rule: _rule,
          steps: [
            LessonStep(text: L.t('wwPlanetTurn')),
            LessonStep(text: _rule),
            LessonStep(text: L.t('wwPlanetCompleted')),
          ],
          board: (_, size, step) => SizedBox.square(
            dimension: size,
            child: step == 0
                ? preview
                : PlanetRingsField(
                    rings: solution,
                    labels: labels,
                    groups: step == 2 ? groups : const {},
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
    if (_positions.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!_playing) {
      return _course.home(
        title: _title,
        rule: _rule,
        modePicker: const SizedBox.shrink(),
        preview: planetPreview(_mode, _level),
        play: () => _start(restore: true),
        pick: (level) => setState(() {
          _course.ladder.selectForSetup(level);
          _restore();
        }),
        lesson: _lesson,
      );
    }
    final current = _current;
    final solved = _solved(current);
    final colors = GamePlaySurface.boardOf(context);
    final groups = _neptune
        ? {for (final cell in current.shaded) cell: -1}
        : {
            for (final (index, cell) in current.grouped.indexed)
              cell: index ~/ 5,
          };
    return GameShell(
      title: _title,
      hud: [
        spatialLevelHud(_level, _mode.length),
        HudItem(
          label: L.t('goalLabel'),
          value: _neptune
              ? '${current.shaded.length}'
              : '${current.grouped.length ~/ 5}/${current.rings.sectors * 3 ~/ 5}',
          widthSample: _neptune ? '88' : '8/8',
          icon: Icons.grid_view,
        ),
      ],
      allowFavorite: false,
      onRules: () => showGameRules(context, title: _title, ruleText: _rule),
      onLesson: _lesson,
      toolbar: solved ? _course.completion.guestResult(context) : null,
      auxRow: AuxBar(
        children: [
          AuxAction(
            key: const ValueKey('planet-turn-left'),
            icon: Icons.rotate_left,
            label: L.t('wwPlanetLeft'),
            onPressed: solved ? null : () => _turn(_activeRing, -1),
          ),
          AuxAction(
            key: const ValueKey('planet-turn-right'),
            icon: Icons.rotate_right,
            label: L.t('wwPlanetRight'),
            onPressed: solved ? null : () => _turn(_activeRing, 1),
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
        maxWidth: 430,
        header: Text(
          !_neptune &&
                  current.grouped.length == current.rings.sectors * 3 &&
                  !solved
              ? L.t('incorrect')
              : L.t('wwPlanetTurn'),
          textAlign: TextAlign.center,
        ),
        board: PlanetRingsField(
          rings: current.rings,
          labels: _labels,
          groups: groups,
          onCell: solved
              ? null
              : (cell) => _move((kind: 0, first: cell.x, second: cell.y)),
          onTurn: solved ? null : _turn,
        ),
        controls: Column(
          children: [
            SegmentedButton<int>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                foregroundColor: colors.onCell,
                backgroundColor: colors.cell,
                selectedForegroundColor: colors.onCell,
                selectedBackgroundColor: Color.lerp(
                  colors.cell,
                  colors.selected,
                  .25,
                ),
                side: BorderSide(color: colors.boardLineStrong),
              ),
              segments: [
                ButtonSegment(
                  value: 0,
                  label: Text(
                    L.t('wwPlanetInner'),
                    maxLines: 1,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
                ButtonSegment(
                  value: 1,
                  label: Text(
                    L.t('wwPlanetMiddle'),
                    maxLines: 1,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
                ButtonSegment(
                  value: 2,
                  label: Text(
                    L.t('wwPlanetOuter'),
                    maxLines: 1,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
              selected: {_activeRing},
              onSelectionChanged: solved
                  ? null
                  : (value) => setState(() => _activeRing = value.single),
            ),
            if (!_neptune)
              DeshonShapeLegend(
                _labels.values.where(pentominoShapes.containsKey),
              ),
          ],
        ),
      ),
    );
  }
}
