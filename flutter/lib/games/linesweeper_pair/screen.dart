import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import '../linesweeper/board.dart';
import '../linesweeper/model.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../spatial_hub/spatial_hud.dart';
import 'deals.dart';
import 'model.dart';

const linesweeperPairRoute = '/games/linesweeper-pair';
const linesweeperPairGameId = 'linesweeper_pair';

enum _BoardMode { loop, mines }

typedef _PairDraft = ({
  List<int> path,
  bool closed,
  Set<int> mines,
  int? origin,
});

const _blank = (path: <int>[], closed: false, mines: <int>{}, origin: null);

class LinesweeperPairScreen extends StatefulWidget {
  const LinesweeperPairScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<LinesweeperPairScreen> createState() => _LinesweeperPairScreenState();
}

class _LinesweeperPairScreenState extends State<LinesweeperPairScreen> {
  late final _personal = SpatialCourse.personal;
  late final _resume = ResumeStore(
    widget.state,
    linesweeperPairGameId,
    1,
    profile: widget.state.activeProfile,
  );
  late final _ladder = LevelLadder(
    gameId: linesweeperPairGameId,
    store: SharedLevelStore(widget.state),
    maxLevel: linesweeperPairCourse.length,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  final _undo = <_PairDraft>[];

  _PairDraft _draft = _blank;
  _BoardMode _mode = _BoardMode.loop;
  int _level = 1;
  bool _placing = false;
  bool _ready = false;
  bool _won = false;
  String? _warning;
  Future<void> _writes = Future.value();

  LinesweeperPair get _puzzle => linesweeperPairCourse[_level - 1];
  Map<int, int> get _overlay =>
      _puzzle.overlayAt(_draft.origin ?? -1) ?? const {};
  bool get _minesSolved =>
      _puzzle.acceptsMines(_draft.mines, _draft.origin ?? -1);
  String get _title => L.t('worldLinesweeperPair');
  String get _rule => L.t('worldLinesweeperPairRule');

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    await _ladder.load();
    if (!mounted) return;
    final level = _completion.playingLevel;
    final saved = _personal ? _resume.peek() : null;
    setState(() {
      _level = level;
      if (saved != null &&
          saved['level'] == level &&
          !GamePreset.params.containsKey('menuReplayLevel')) {
        _draft = _restore(saved);
        _mode = saved['minesMode'] == true ? _BoardMode.mines : _BoardMode.loop;
      }
      _ready = true;
    });
  }

  _PairDraft _restore(Map<String, Object?> saved) {
    final rawPath = saved['path'];
    final rawMines = saved['mines'];
    final rawOrigin = saved['origin'];
    if (rawPath is! List ||
        rawMines is! List ||
        rawPath.any((cell) => cell is! int) ||
        rawMines.any((cell) => cell is! int)) {
      return _blank;
    }
    final path = rawPath.cast<int>();
    final mines = rawMines.cast<int>().toSet();
    final origin = rawOrigin is int ? rawOrigin : null;
    final overlay = origin == null
        ? const <int, int>{}
        : _puzzle.overlayAt(origin);
    if (overlay == null ||
        !_puzzle.lines.canRestore(path) ||
        mines.any(
          (cell) => !_puzzle.lines.canUse(cell) || overlay.containsKey(cell),
        )) {
      return _blank;
    }
    final closed = saved['closed'] == true && _puzzle.lines.won(path);
    if (closed && _puzzle.acceptsMines(mines, origin ?? -1)) return _blank;
    return (
      path: List.unmodifiable(path),
      closed: closed,
      mines: mines,
      origin: origin,
    );
  }

  void _save() {
    if (!_personal) return;
    final clear =
        _won ||
        _draft.path.isEmpty && _draft.mines.isEmpty && _draft.origin == null;
    final data = {
      'level': _level,
      'path': _draft.path,
      'closed': _draft.closed,
      'mines': _draft.mines.toList()..sort(),
      'origin': _draft.origin,
      'minesMode': _mode == _BoardMode.mines,
    };
    _writes = _writes
        .then((_) async {
          if (clear) {
            await _resume.clear();
          } else {
            await _resume.save(data);
          }
        })
        .catchError((Object _) {});
  }

  void _start(int level) {
    _completion.reset();
    setState(() {
      _level = level;
      _draft = _blank;
      _mode = _BoardMode.loop;
      _placing = false;
      _won = false;
      _warning = null;
      _undo.clear();
    });
    _save();
  }

  void _change(_PairDraft next) {
    setState(() {
      _undo.add(_draft);
      _draft = next;
      _warning = null;
      _placing = false;
      _won = _draft.closed && _minesSolved;
    });
    _save();
    if (_won) {
      unawaited(_finish());
    } else {
      _completion.editAccepted();
    }
  }

  void _reject(String message) {
    setState(() => _warning = message);
    unawaited(_completion.rejectBoard());
  }

  void _tapLoop(int cell) {
    if (_draft.closed) return;
    final path = _draft.path;
    final puzzle = _puzzle.lines;
    if (path.isNotEmpty && cell == path.first && puzzle.canClose(path)) {
      if (puzzle.won(path)) {
        _change((
          path: path,
          closed: true,
          mines: _draft.mines,
          origin: _draft.origin,
        ));
      } else {
        _reject(L.t('worldLinesweeperWrong'));
      }
      return;
    }
    final retract = path.length > 1 && path[path.length - 2] == cell;
    final next = retract ? path.sublist(0, path.length - 1) : [...path, cell];
    if (puzzle.canRestore(next)) {
      _change((
        path: next,
        closed: false,
        mines: _draft.mines,
        origin: _draft.origin,
      ));
    }
  }

  void _tapMines(int cell) {
    if (_placing) {
      final overlay = _puzzle.overlayAt(cell);
      if (overlay == null || overlay.keys.any(_draft.mines.contains)) {
        _reject(L.t('worldLinesweeperPairInvalidOverlay'));
        return;
      }
      _change((
        path: _draft.path,
        closed: _draft.closed,
        mines: _draft.mines,
        origin: cell,
      ));
    } else {
      final mines = {..._draft.mines};
      if (!mines.remove(cell)) mines.add(cell);
      _change((
        path: _draft.path,
        closed: _draft.closed,
        mines: mines,
        origin: _draft.origin,
      ));
    }
  }

  void _switch(_BoardMode mode) {
    setState(() {
      _mode = mode;
      _placing = false;
      _warning = null;
    });
    _save();
  }

  void _rewind() {
    setState(() {
      final previous = _undo.removeLast();
      _mode = previous.path != _draft.path || previous.closed != _draft.closed
          ? _BoardMode.loop
          : _BoardMode.mines;
      _draft = previous;
      _placing = false;
      _warning = null;
    });
    _save();
  }

  Future<void> _finish() async {
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() {});
  }

  NativeSpatialLesson _lesson() {
    final example = LinesweeperPuzzle(side: 3, clues: {2: 2, 6: 2});
    return NativeSpatialLesson([
      (
        explanation: L.t('worldLinesweeperPairLoopLesson'),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: LinesweeperBoard(
            puzzle: example,
            path: const [0, 1, 4, 3],
            closed: true,
          ),
        ),
      ),
      (
        explanation: L.t('worldLinesweeperPairMineLesson'),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: LinesweeperBoard(
            puzzle: example,
            mines: const {1, 3, 4},
            extraClues: const {5: 2, 7: 2, 8: 1},
          ),
        ),
      ),
    ]);
  }

  Widget _garland(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final pieces = {
      for (final clue in _puzzle.garland) (clue.row, clue.column): clue.number,
    };
    final height = _puzzle.garland
        .map((clue) => clue.row + 1)
        .reduce((a, b) => a > b ? a : b);
    final width = _puzzle.garland
        .map((clue) => clue.column + 1)
        .reduce((a, b) => a > b ? a : b);
    return Semantics(
      label: L.t('kropkiPairGarland'),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var row = 0; row < height; row++)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var col = 0; col < width; col++)
                    SizedBox.square(
                      dimension: 25,
                      child: pieces.containsKey((row, col))
                          ? ColoredBox(
                              color: Color.lerp(
                                colors.cellAlt,
                                colors.highlight,
                                .25,
                              )!,
                              child: Center(
                                child: Text('${pieces[(row, col)]}'),
                              ),
                            )
                          : null,
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loop = _mode == _BoardMode.loop;
    final hint =
        _warning ??
        (loop
            ? _draft.closed
                  ? L.t('worldLinesweeperPairLoopDone')
                  : L.t('worldLinesweeperPrompt')
            : _placing
            ? L.t('worldLinesweeperPairChooseOrigin')
            : _draft.origin == null
            ? L.t('worldLinesweeperPairPlace')
            : L.t('worldLinesweeperPairMinePrompt'));
    return SpatialCourse(
      ladder: _ladder,
      ready: _ready,
      rule: _rule,
      route: linesweeperPairRoute,
      prepare: _start,
      nativeLesson: _lesson,
      levelPreview: (level) => SizedBox(
        height: 150,
        child: LinesweeperBoard(puzzle: linesweeperPairCourse[level - 1].lines),
      ),
      game: GameShell(
        title: _title,
        onRules: () => showGameRules(context, title: _title, ruleText: _rule),
        hud: [
          spatialLevelHud(_level - 1, linesweeperPairCourse.length),
          if (!loop)
            HudItem(
              label: L.t('diogenUiPuzzlesMineVariantsHexMineLoopScreenMines'),
              value: '${_draft.mines.length}/${_puzzle.mineCount}',
              widthSample: '88/88',
              priority: HudPriority.essential,
            ),
        ],
        levelMap: _ready && _personal,
        playLevel: _personal
            ? (level) => SpatialCourse.play(context, _ladder, level, _start)
            : null,
        pauseActions: [
          PauseAction(
            label: L.t('restart'),
            icon: Icons.refresh_rounded,
            onPressed: () {
              _ladder.restoreAttemptLevel(_level);
              _start(_level);
            },
          ),
        ],
        field: (context, _) => !_ready
            ? const Center(child: CircularProgressIndicator())
            : Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          key: const Key('linesweeper-pair-loop'),
                          label: Text(L.t('kropkiPairLoop')),
                          selected: loop,
                          showCheckmark: false,
                          avatar: _draft.closed
                              ? const Icon(Icons.check_rounded)
                              : null,
                          onSelected: (_) => _switch(_BoardMode.loop),
                        ),
                        ChoiceChip(
                          key: const Key('linesweeper-pair-mines'),
                          label: Text(L.t('diogenUiPuzzlesMineVariantsHexMineLoopScreenMines')),
                          selected: !loop,
                          showCheckmark: false,
                          avatar: _minesSolved
                              ? const Icon(Icons.check_rounded)
                              : null,
                          onSelected: (_) => _switch(_BoardMode.mines),
                        ),
                      ],
                    ),
                    if (!loop) _garland(context),
                    Expanded(
                      child: LinesweeperBoard(
                        puzzle: _puzzle.lines,
                        path: loop ? _draft.path : const [],
                        closed: loop && _draft.closed,
                        mines: loop ? const {} : _draft.mines,
                        extraClues: loop ? const {} : _overlay,
                        tapExtraClues: _placing,
                        showLimits:
                            _warning != null && loop ||
                            !loop && _draft.mines.length == _puzzle.mineCount,
                        onTap: _won
                            ? null
                            : loop
                            ? _tapLoop
                            : _tapMines,
                      ),
                    ),
                    Semantics(
                      liveRegion: true,
                      child: Text(hint, textAlign: TextAlign.center),
                    ),
                  ],
                ),
              ),
        auxRow: !_ready || _won
            ? null
            : AuxBar(
                children: [
                  if (!loop)
                    AuxAction(
                      key: const Key('linesweeper-pair-place'),
                      icon: Icons.add_location_alt_outlined,
                      label: L.t('kropkiPairGarland'),
                      active: _placing,
                      onPressed: () => setState(() {
                        _placing = !_placing;
                        _warning = null;
                      }),
                    ),
                  AuxAction(
                    icon: Icons.undo_rounded,
                    label: L.t('btn_undo'),
                    onPressed: _undo.isEmpty ? null : _rewind,
                  ),
                ],
              ),
        toolbar: _won
            ? _completion.inlineResult(
                context,
                playNext: () {
                  if (_level == linesweeperPairCourse.length) {
                    _ladder.restoreAttemptLevel(_level);
                    _start(_level);
                  } else {
                    unawaited(
                      SpatialCourse.play(context, _ladder, _level + 1, _start),
                    );
                  }
                },
              )
            : null,
      ),
    );
  }

  @override
  void dispose() {
    _completion.dispose();
    super.dispose();
  }
}
