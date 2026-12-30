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
import 'model.dart';
import 'statue_park.dart';
import 'statue_park_course.dart';
import 'statue_park_view.dart';

const statueParkKeys = <String>[
  'wwDoubleStatuePark',
  'wwQuadStatuePark',
  'wwDoubleStatueParkRule',
  'wwQuadStatueParkRule',
];

enum StatueParkMode {
  doublePark(
    'double-statue-park',
    'wwDoubleStatuePark',
    'wwDoubleStatueParkRule',
  ),
  quad('quad-statue-park', 'wwQuadStatuePark', 'wwQuadStatueParkRule');

  const StatueParkMode(this.slug, this.titleKey, this.ruleKey);
  final String slug;
  final String titleKey;
  final String ruleKey;

  List<StatueParkLevel> get levels =>
      this == quad ? quadStatueParkCourse : doubleStatueParkCourse;
  String get route => '/games/pentomino?mode=$slug';
  String get gameId => 'pentomino_${slug.replaceAll('-', '_')}';
}

StatueParkField statueParkPreview(StatueParkMode mode, int index) {
  final puzzle = mode.levels[index].puzzle;
  return StatueParkField(puzzle: puzzle, areas: puzzle.quadrants ?? const []);
}

typedef _Attempt = ({List<Set<Cell>> areas, List<StatuePiece> placed});

class StatueParkScreen extends StatefulWidget {
  const StatueParkScreen({super.key, required this.state, required this.mode});
  final SharedState state;
  final StatueParkMode mode;

  @override
  State<StatueParkScreen> createState() => _StatueParkScreenState();
}

class _StatueParkScreenState extends State<StatueParkScreen> {
  late final SortingRankedCourse _course;
  final _moves = <List<int>>[];
  final _history = <_Attempt>[];
  var _index = 0;
  var _bank = 0;
  var _turns = 0;
  var _mirror = false;
  var _splitting = false;
  var _playing = false;
  var _rejected = false;
  int? _slot;

  StatueParkMode get _mode => widget.mode;
  StatueParkPuzzle get _puzzle => _mode.levels[_index].puzzle;
  _Attempt get _board => _history.last;
  String get _title => L.t(_mode.titleKey);
  String get _rule => L.t(_mode.ruleKey);
  bool get _full =>
      _board.placed.length ==
      _puzzle.banks.fold(0, (n, bank) => n + bank.length);
  bool get _solved => _full && _puzzle.solved(_board.areas, _board.placed);

  @override
  void initState() {
    super.initState();
    _course = SortingRankedCourse(
      widget.state,
      ladder: LevelLadder(
        gameId: _mode.gameId,
        store: SharedLevelStore(widget.state),
        maxLevel: _mode.levels.length,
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
      ..add((
        areas: _puzzle.quadrants ?? _puzzle.doubleSections({}),
        placed: const [],
      ));
    _splitting = _puzzle.quadrants == null;
    _chooseBank(0);
    _rejected = false;
  }

  void _restore() {
    _reset();
    final moves = SortingRankedCourse.tuples(_course.readBoard(_index), 7);
    for (final move in moves ?? const <List<int>>[]) {
      final next = _apply(move);
      if (next == null || _puzzle.solved(next.areas, next.placed)) {
        _reset();
        return;
      }
      _history.add(next);
      _moves.add(move);
      if (move[0] == 1) _splitting = false;
    }
    _chooseBank(0);
  }

  bool _used(int bank, int slot) =>
      _board.placed.any((piece) => piece.section == bank && piece.slot == slot);

  void _chooseSlot(int? index) {
    _slot = index;
    _turns = 0;
    _mirror = false;
    _rejected = false;
  }

  void _chooseBank(int bank) {
    _bank = bank;
    _chooseSlot(
      Iterable<int>.generate(_puzzle.banks[bank].length)
          .where((slot) => !_used(bank, slot))
          .firstOrNull,
    );
  }

  _Attempt? _apply(List<int> move) {
    final cell = Cell(move[3], move[4]);
    if (!_puzzle.contains(cell)) return null;
    if (move[0] == 0 && _puzzle.quadrants == null) {
      final second = _board.areas[1].toSet();
      if (!second.add(cell)) second.remove(cell);
      final areas = _puzzle.doubleSections(second);
      if (_board.placed.any(
        (piece) => !areas[piece.section].containsAll(piece.cells),
      )) {
        return null;
      }
      return (areas: areas, placed: _board.placed);
    }
    if (move[0] != 1 ||
        move[5] < 0 ||
        move[5] > 3 ||
        (move[6] != 0 && move[6] != 1)) {
      return null;
    }
    final piece = _puzzle.placement(
      _board.areas,
      _board.placed,
      section: move[1],
      slot: move[2],
      anchor: cell,
      turns: move[5],
      mirror: move[6] == 1,
    );
    return piece == null
        ? null
        : (areas: _board.areas, placed: [..._board.placed, piece]);
  }

  void _save() => _course.save(_index, _moves.map(List<int>.of).toList());

  Future<void> _tap(Cell cell) async {
    final slot = _slot;
    if (_solved || (!_splitting && slot == null)) return;
    final move = [
      _splitting ? 0 : 1,
      _bank,
      slot ?? 0,
      cell.x,
      cell.y,
      _turns,
      _mirror ? 1 : 0,
    ];
    final next = _apply(move);
    setState(() {
      _rejected = next == null;
      if (next == null) return;
      _history.add(next);
      _moves.add(move);
      if (!_splitting) _chooseBank(_bank);
    });
    if (next == null) {
      await _course.completion.rejectBoard();
    } else if (_solved) {
      final advance = await _course.finish(context);
      if (mounted && advance) _start();
    } else {
      _save();
      if (_full) {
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
    _chooseBank(_bank);
    _save();
  });

  void _lesson() {
    final level = _mode.levels[_index];
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: _title,
          rule: _rule,
          steps: [
            LessonStep(text: _rule),
            LessonStep(
              text: L.t(
                _mode == StatueParkMode.quad
                    ? 'wwStatueSeams'
                    : 'wwStatueSplit',
              ),
            ),
            for (final piece in level.pieces)
              LessonStep(
                text: L.f('wwStatuePlace', {'number': '${piece.section + 1}'}),
              ),
          ],
          board: (_, size, step) => SizedBox.square(
            dimension: size,
            child: StatueParkField(
              puzzle: level.puzzle,
              areas: step == 0
                  ? level.puzzle.quadrants ?? const []
                  : level.sections,
              pieces: level.pieces.take(step == 0 ? 0 : step - 1).toList(),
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
        preview: statueParkPreview(_mode, _index),
        play: () => _start(restore: true),
        pick: (level) => setState(() {
          _course.ladder.selectForSetup(level);
          _restore();
        }),
        lesson: _lesson,
      );
    }

    final solved = _solved;
    final colors = GamePlaySurface.boardOf(context);
    final selected = Color.lerp(colors.cell, colors.selected, .25);
    final bad = _rejected || (_full && !solved);
    final rotationEnabled = !solved && _slot != null && !_splitting;
    return GameShell(
      title: _title,
      hud: [
        spatialLevelHud(_index, _mode.levels.length),
        HudItem(
          label: L.t('goalLabel'),
          value:
              '${_board.placed.length}/${_puzzle.banks.fold(0, (n, bank) => n + bank.length)}',
          widthSample: '8/8',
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
            key: const ValueKey('statue-rotate'),
            icon: Icons.rotate_right,
            label: L.t('pentoRotate'),
            onPressed: rotationEnabled
                ? () => setState(() {
                    _turns = (_turns + 1) % 4;
                    _rejected = false;
                  })
                : null,
          ),
          AuxAction(
            key: const ValueKey('statue-mirror'),
            icon: Icons.flip,
            label: L.t('pentoMirror'),
            onPressed: rotationEnabled
                ? () => setState(() {
                    _mirror = !_mirror;
                    _rejected = false;
                  })
                : null,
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
        maxWidth: 450,
        header: Text(
          bad
              ? L.t('incorrect')
              : _splitting
              ? L.t('wwStatueSplit')
              : L.t('pentoAnchor'),
          textAlign: TextAlign.center,
          style: bad
              ? TextStyle(color: GamePlaySurface.boardOf(context).wrongInk)
              : null,
        ),
        board: StatueParkField(
          puzzle: _puzzle,
          areas: _board.areas,
          pieces: _board.placed,
          onCell: solved ? null : _tap,
        ),
        controls: Column(
          children: [
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 4,
              children: [
                if (_mode == StatueParkMode.doublePark)
                  ChoiceChip(
                    key: const ValueKey('statue-split'),
                    selectedColor: selected,
                    label: Text(L.t('wwStatueAreas')),
                    selected: _splitting,
                    onSelected: solved
                        ? null
                        : (selected) => setState(() {
                            _splitting = selected;
                            _rejected = false;
                          }),
                  ),
                for (var i = 0; i < _puzzle.banks.length; i++)
                  ChoiceChip(
                    key: ValueKey('statue-bank-$i'),
                    selectedColor: selected,
                    label: Text(L.f('wwStatueBank', {'number': '${i + 1}'})),
                    selected: !_splitting && _bank == i,
                    onSelected: solved
                        ? null
                        : (_) => setState(() {
                            _splitting = false;
                            _chooseBank(i);
                          }),
                  ),
              ],
            ),
            if (!_splitting)
              Wrap(
                spacing: 6,
                children: [
                  for (final (i, shape) in _puzzle.banks[_bank].indexed)
                    ChoiceChip(
                      key: ValueKey('statue-piece-$i'),
                      selectedColor: selected,
                      label: StatueShapeBadge(
                        i == _slot
                            ? orient(shape, turns: _turns, mirror: _mirror)
                            : shape,
                      ),
                      selected: _slot == i,
                      onSelected: solved || _used(_bank, i)
                          ? null
                          : (_) => setState(() => _chooseSlot(i)),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
