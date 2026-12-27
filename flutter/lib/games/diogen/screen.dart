import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shell/aux_action.dart';
import '../../shell/app_haptics.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_shell.dart';
import '../../shell/game_preset.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../sudoku/keypad.dart';
import '../sudoku/marks.dart';
import '../sudoku/mode_board.dart';
import '../sudoku/modes.dart';
import '../sudoku/screen.dart' show SudokuBoardView;
import 'bank.dart';
import 'boards.dart';
import 'entry_lessons.dart';
import 'game.dart';
import 'grid_puzzles.dart';
import 'logic_game.dart';
import 'logic_model.dart';
import 'logic_pieces.dart';
import 'logic_shapes.dart';
import 'logic_view.dart';
import 'robot_calculator.dart';
import 'rolling_maze.dart';
import 'segment_multiplication_screen.dart';
import 'spatial_fields.dart';

class DiogenScreen extends StatefulWidget {
  const DiogenScreen({
    super.key,
    required this.state,
    required DiogenGame this.game,
  }) : logicGame = null;

  const DiogenScreen.logic({
    super.key,
    required this.state,
    required DiogenLogicGame game,
  }) : game = null,
       logicGame = game;

  final SharedState state;
  final DiogenGame? game;
  final DiogenLogicGame? logicGame;

  @override
  State<DiogenScreen> createState() => _DiogenScreenState();
}

class _DiogenScreenState extends State<DiogenScreen>
    with WidgetsBindingObserver {
  DiogenGame? get game => widget.game;
  late final LogicPuzzle? _logic = widget.logicGame?.puzzle;
  String get _gameId => widget.logicGame?.gameId ?? game!.gameId;
  String get _nameKey => widget.logicGame?.nameKey ?? game!.nameKey;
  String get _ruleKey => widget.logicGame?.ruleKey ?? game!.ruleKey;
  bool get _hasEntryLesson => const {
    'abc_second',
    'honeycomb_differences',
    'nurikabe',
    'counting_circles',
    'broken_calculator',
  }.contains(_gameId);
  late final _haptics = AppHaptics(widget.state);
  int get _pencilSize =>
      _numbers?.n ??
      switch (_logic?.symbols) {
        LogicSymbols.digits ||
        LogicSymbols.gaps ||
        LogicSymbols.letters => _logic!.domain.length,
        _ => 0,
      };
  late final _profile = widget.state.activeProfile;
  late final bool _hosted;
  late final _store = SharedLevelStore(widget.state, profile: _profile);
  late final _resume = ResumeStore(widget.state, _gameId, 1, profile: _profile);
  late final _ladder = LevelLadder(
    gameId: _gameId,
    store: _store,
    maxLevel: _count,
  );
  late final _inputs = List.generate(3, (_) => TextEditingController());
  int _level = 1, _selected = -1, _mark = 1, _robotFrame = 0, _mazeFrame = 0;
  bool _ready = false, _won = false, _writingWin = false;
  bool _pairing = false, _pencil = false, _running = false;
  List<int> _values = [], _mates = [], _marks = [];
  final _undos = <({List<int> values, List<int> mates, List<int> marks})>[];
  List<List<Voxel>>? _mazePath;
  String? _feedback;
  Future<void> _writes = Future.value();
  GameTimer? _robotTimer;

  int get _count => switch (game) {
    DiogenGame.robot => robotBoards.length,
    DiogenGame.calculator => calculators.length,
    _ => 1,
  };
  DiogenNumbers? get _numbers => switch (game) {
    DiogenGame.towerProduct => multipliedTowers,
    DiogenGame.circles => countingCircles,
    DiogenGame.minimax => minimaxTowers,
    DiogenGame.creasing => creasingSudoku,
    DiogenGame.stripe => stripedSudoku,
    DiogenGame.flame => flameSudoku,
    DiogenGame.pinocchio => pinocchioSudoku,
    DiogenGame.clone => cloneSudoku,
    DiogenGame.antiClone => antiCloneSudoku,
    _ => null,
  };
  RobotPuzzle get _robot => robotBoards[_level - 1];
  Set<int> get _obstacles => _values.toSet();

  @override
  void initState() {
    super.initState();
    _hosted = GamePreset.isTransit || GamePreset.isWarmup;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_open());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _robotTimer?.cancel();
    for (final input in _inputs) {
      input.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_running && state != AppLifecycleState.resumed) setState(_stopRobot);
  }

  List<int> _initial() => switch (game) {
    null => [..._logic!.givens],
    DiogenGame.tentPairs => List.filled(25, 0),
    DiogenGame.coloredMines => List.filled(16, 0),
    DiogenGame.stripMagnets => List.filled(
      16,
      -1,
    )..[stripMagnets.givenNeutral] = 0,
    DiogenGame.robot || DiogenGame.rollingMaze => [],
    DiogenGame.calculator => List.filled(3, 0),
    _ => [..._numbers!.givens],
  };

  void _deal(int level) {
    _robotTimer?.cancel();
    _level = level;
    _values = _initial();
    _mates = game == DiogenGame.stripMagnets ? List.filled(16, -1) : [];
    _marks = List.filled(_pencilSize == 0 ? 0 : _values.length, 0);
    _undos.clear();
    _selected = -1;
    _mark = 1;
    _robotFrame = _mazeFrame = 0;
    _mazePath = null;
    _won = _writingWin = _pencil = _running = false;
    _pairing = game == DiogenGame.stripMagnets;
    _feedback = null;
    for (final input in _inputs) {
      input.clear();
    }
  }

  List<int>? _ints(Object? value) =>
      value is List && value.every((v) => v is int)
      ? value.cast<int>().toList()
      : null;

  bool _restore(Map<String, Object?>? data) {
    final values = _ints(data?['values']);
    final mates = _ints(data?['mates']);
    final marks = _ints(data?['marks']);
    final numbers = _numbers;
    if (values == null ||
        mates == null ||
        marks == null ||
        mates.length != _mates.length ||
        marks.length != _marks.length ||
        mates.indexed.any(
          (e) =>
              e.$2 != -1 &&
              (!stripMagnets.canPair(e.$1, e.$2) || mates[e.$2] != e.$1),
        ) ||
        !switch (game) {
          null => _logic!.canRestore(values),
          DiogenGame.robot =>
            values.length <= _robot.limit &&
                values.every((v) => v >= 0 && v < RobotMove.values.length),
          DiogenGame.rollingMaze =>
            values.length <= 5 &&
                values.toSet().length == values.length &&
                values.every(
                  (v) =>
                      v >= 0 &&
                      v < rollingMaze.size * rollingMaze.size &&
                      !rollingMaze.blockedCells.contains(v),
                ),
          _ =>
            values.length == _values.length &&
                values.indexed.every((e) {
                  final (i, v) = e;
                  return switch (game) {
                    DiogenGame.tentPairs =>
                      v >= 0 &&
                          v <= 2 &&
                          (!tentPairs.trees.contains(i) || v == 0),
                    DiogenGame.coloredMines =>
                      v >= 0 &&
                          v <= 3 &&
                          (!coloredMines.clues.containsKey(i) || v == 0),
                    DiogenGame.stripMagnets =>
                      v >= -1 &&
                          v <= 2 &&
                          (i != stripMagnets.givenNeutral || v == 0),
                    DiogenGame.calculator => v >= 0 && v <= 9999,
                    _ =>
                      v >= 0 &&
                          v <= numbers!.n &&
                          (numbers.givens[i] == 0 ||
                              values[i] == numbers.givens[i]),
                  };
                }),
        } ||
        marks.any((v) => v < 0 || v >= 1 << _pencilSize)) {
      return false;
    }
    _values = values;
    _mates = mates;
    _marks = marks;
    if (game == DiogenGame.calculator) {
      for (final (i, controller) in _inputs.indexed) {
        controller.text = _values[i] == 0 ? '' : '${_values[i]}';
      }
    }
    if (game == DiogenGame.robot) {
      final frame = data?['frame'];
      _robotFrame = frame is int
          ? frame.clamp(0, _robot.run(values).length - 1)
          : 0;
    }
    return true;
  }

  Future<void> _open() async {
    try {
      await _ladder.load();
      if (!mounted) return;
      if (_hosted) {
        final level = GamePreset.num('lvl', _ladder.level).clamp(1, _count);
        setState(() {
          _deal(level);
          _ready = true;
        });
        return;
      }
      final snapshot = _resume.peek();
      final stars = await _store.readStars(_gameId);
      if (!mounted) return;
      setState(() {
        final requested = int.tryParse(
          GamePreset.params['menuReplayLevel'] ?? '',
        );
        final saved = snapshot?['level'];
        final level =
            requested != null && requested >= 1 && requested <= _ladder.best
            ? requested
            : saved is int && saved >= 1 && saved <= _ladder.best
            ? saved
            : _ladder.level;
        _deal(level);
        if (snapshot?['level'] == level && _restore(snapshot)) {
          _won =
              stars.containsKey(level) &&
              snapshot?['checked'] == true &&
              _solved;
        }
        if (level != _ladder.level) _ladder.selectForSetup(level);
        _ready = true;
      });
      if (!_won &&
          snapshot?['level'] == _level &&
          snapshot?['checked'] == true &&
          _solved) {
        unawaited(_check());
      }
    } catch (_) {
      if (mounted) setState(() => _feedback = L.t('diogenLoadError'));
    }
  }

  Future<void> _save({bool checked = false}) {
    if (_hosted) return Future.value();
    final data = <String, Object?>{
      'level': _level,
      'values': [..._values],
      'mates': [..._mates],
      'marks': [..._marks],
      'frame': _robotFrame,
      'checked': checked,
    };
    final write = _writes.then((_) => _resume.save(data));
    _writes = write.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return write;
  }

  void _saveMove() {
    unawaited(
      _save().catchError((Object _) {
        if (mounted) setState(() => _feedback = L.t('diogenSaveError'));
      }),
    );
  }

  void _edit(VoidCallback change) {
    if (_won || _writingWin) return;
    _undos.add((values: [..._values], mates: [..._mates], marks: [..._marks]));
    setState(() {
      change();
      _feedback = null;
    });
    unawaited(_haptics.hit());
    _saveMove();
  }

  void _undo() {
    if (_undos.isEmpty || _won || _writingWin) return;
    final undo = _undos.removeLast();
    setState(() {
      _stopRobot();
      _robotFrame = _mazeFrame = 0;
      _mazePath = null;
      _feedback = null;
      _values = undo.values;
      _mates = undo.mates;
      _marks = undo.marks;
    });
    _saveMove();
  }

  bool get _solved => switch (game) {
    null => _logic!.won(_values),
    DiogenGame.tentPairs => tentPairs.won(_values),
    DiogenGame.coloredMines => coloredMines.won([
      for (final v in _values)
        if (v == 3) 0 else v,
    ]),
    DiogenGame.stripMagnets => stripMagnets.won(_values, _mates),
    DiogenGame.robot => _robot.run(_values)[_robotFrame] == _robot.finish,
    DiogenGame.calculator => calculators[_level - 1].won(_values),
    DiogenGame.rollingMaze =>
      _values.length == 5 &&
          rollingMaze.shortestPath(_obstacles)?.length == mazeTarget + 1,
    _ => _numbers!.won(_values),
  };

  Future<void> _check() async {
    if (_won || _writingWin) return;
    if (game == DiogenGame.rollingMaze) {
      final path = rollingMaze.shortestPath(_obstacles);
      setState(() {
        _mazeFrame = 0;
        _mazePath = path;
        _feedback = _values.length != 5
            ? L.t('diogenMazeFive')
            : path == null
            ? L.t('diogenNoPath')
            : L.f('diogenMazeDistance', {
                'steps': '${path.length - 1}',
                'goal': '$mazeTarget',
              });
      });
    }
    if (!_solved) {
      unawaited(_haptics.miss());
      if (game != DiogenGame.rollingMaze) {
        setState(() => _feedback = L.t('diogenTryAgain'));
      }
      return;
    }
    setState(() => _writingWin = true);
    try {
      if (_hosted) {
        // A trail/preset reports to its owner even though the personal ladder
        // correctly returns false and must not acquire stars for this board.
        await _ladder.win(stars: 3);
        unawaited(_haptics.win());
        if (mounted) {
          setState(() {
            _won = true;
            _feedback = null;
          });
        }
        return;
      }
      await _save(checked: true);
      final earned = (await _store.readStars(_gameId))[_level];
      if (earned == null) {
        if (_ladder.level != _level) _ladder.selectForSetup(_level);
        final ok = await _ladder.win(stars: 3);
        if (!ok && _ladder.lastSavedWin == null) {
          throw StateError('Win not saved');
        }
      }
      if (mounted) {
        if (earned == null) unawaited(_haptics.win());
        setState(() {
          _won = true;
          _feedback = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _feedback = L.t('diogenSaveError'));
    } finally {
      if (mounted) setState(() => _writingWin = false);
    }
  }

  Future<void> _start(int level) async {
    if (_writingWin) return;
    if (!_hosted) await _ladder.pick(level);
    if (!mounted) return;
    setState(() => _deal(_hosted ? _level : level));
    _saveMove();
  }

  Widget? _hostResult(BuildContext context) {
    final guestWin = LevelResult.authoredBoardWin(context, _ladder);
    return guestWin == null
        ? null
        : LevelResult.pendingBoard(authoredWin: guestWin);
  }

  void _showRules() {
    unawaited(
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          key: const Key('diogen-rules-dialog'),
          title: Text(L.t(_nameKey)),
          content: SingleChildScrollView(child: Text(L.t(_ruleKey))),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(L.t('close')),
            ),
          ],
        ),
      ),
    );
  }

  void _select(int i) {
    if (_won || _writingWin) return;
    switch (game) {
      case DiogenGame.tentPairs:
        if (tentPairs.trees.contains(i)) return;
        _edit(() => _values[i] = _values[i] == _mark ? 0 : _mark);
      case DiogenGame.coloredMines:
        if (coloredMines.clues.containsKey(i)) return;
        _edit(() => _values[i] = _values[i] == _mark ? 0 : _mark);
      case DiogenGame.stripMagnets:
        if (!_pairing) {
          if (i != stripMagnets.givenNeutral) _edit(() => _values[i] = _mark);
        } else if (stripMagnets.canPair(_selected, i)) {
          final previous = _selected;
          final wasPaired = _mates[previous] == i;
          _edit(() {
            for (final cell in [previous, i]) {
              final partner = _mates[cell];
              if (partner >= 0) _mates[partner] = -1;
              _mates[cell] = -1;
            }
            if (!wasPaired) {
              _mates[previous] = i;
              _mates[i] = previous;
            }
            _selected = -1;
          });
        } else {
          setState(() => _selected = _selected == i ? -1 : i);
        }
      case DiogenGame.rollingMaze:
        if (rollingMaze.blockedCells.contains(i)) return;
        if (!_values.contains(i) && _values.length >= 5) return;
        _edit(() {
          if (!_values.remove(i)) _values.add(i);
          _mazePath = null;
          _mazeFrame = 0;
        });
      default:
        setState(() => _selected = i);
    }
  }

  void _logicSelect(int i) {
    if (_won || _writingWin) return;
    if (_logic case final RibbonPuzzle ribbon) {
      if (_selected >= 0) {
        final placed = ribbon.place(_values, _selected, i);
        if (placed != null) {
          _edit(() {
            _values = placed;
            _selected = -1;
          });
          return;
        }
      }
    }
    setState(() => _selected = i);
  }

  void _logicInput(int value) {
    final puzzle = _logic!;
    if (_selected < 0) return;
    if (puzzle is RibbonPuzzle) {
      _edit(() => _values = puzzle.remove(_values, _selected));
      return;
    }
    if (puzzle.givens[_selected] != unentered) return;
    if (puzzle is MagicPiecesPuzzle &&
        value != unentered &&
        puzzle.remaining(_values, value) <= 0 &&
        _values[_selected] != value) {
      return;
    }
    _edit(() {
      if (_pencil && value != unentered) {
        _marks[_selected] ^= 1 << puzzle.domain.indexOf(value);
      } else {
        _values[_selected] = value;
        if (_marks.isNotEmpty) _marks[_selected] = 0;
      }
    });
  }

  void _digit(int v) {
    if (_selected < 0 || _numbers!.givens[_selected] != 0) return;
    _edit(() {
      if (_pencil && v != 0) {
        _marks[_selected] = pencilInput(_marks[_selected], v, max: _numbers!.n);
      } else {
        _values[_selected] = v;
      }
    });
    if (_solved) unawaited(_check());
  }

  void _addCommand(int move) {
    if (_running || _values.length >= _robot.limit) return;
    _edit(() {
      _values.add(move);
      _robotFrame = 0;
    });
  }

  void _stepRobot() {
    if (_won || _writingWin) return;
    if (ModalRoute.of(context)?.isCurrent == false) {
      setState(_stopRobot);
      return;
    }
    final path = _robot.run(_values);
    if (_robotFrame >= path.length - 1) {
      setState(() {
        _stopRobot();
        _feedback = L.t('diogenRobotLoop');
      });
      return;
    }
    setState(() => _robotFrame++);
    if (path[_robotFrame] == _robot.finish) {
      setState(_stopRobot);
      unawaited(_check());
    } else {
      _saveMove();
    }
  }

  void _stopRobot() {
    _robotTimer?.cancel();
    _running = false;
  }

  void _runRobot() {
    if (_running) {
      setState(_stopRobot);
      return;
    }
    if (_values.isEmpty) return;
    if (_robotFrame >= _robot.run(_values).length - 1) {
      setState(() {
        _robotFrame = 0;
        _feedback = null;
      });
    }
    setState(() => _running = true);
    _robotTimer = gameInterval(const Duration(milliseconds: 220), _stepRobot);
  }

  @override
  Widget build(BuildContext context) {
    final shell = _game(context);
    if (game?.hasNativeLesson != true && !_hasEntryLesson) return shell;
    return SpatialCourse(
      ladder: _ladder,
      ready: _ready,
      rule: L.t(_ruleKey),
      prepare: (level) => unawaited(_start(level)),
      game: shell,
      nativeLesson: _hasEntryLesson
          ? () => diogenEntryLesson(_gameId)
          : game == DiogenGame.robot
          ? robotLesson
          : mazeLesson,
    );
  }

  GameShell _game(BuildContext context) => GameShell(
    title: L.t(_nameKey),
    onRules: _showRules,
    onLesson: _hasEntryLesson || game?.hasNativeLesson == true
        ? null
        : () {
            final lesson = switch (_logic) {
              final puzzle? => diogenLogicComparison(puzzle, _ruleKey),
              _ when _numbers != null => _numberLesson(_numbers!),
              _ => diogenPatternLesson(game!),
            };
            lesson.open(context, title: L.t(_nameKey), rule: L.t(_ruleKey));
          },
    levelMap: !_hosted && _ready && _count > 1,
    playLevel: !_hosted && _ready ? _start : null,
    pauseActions: [
      PauseAction(
        label: L.t('restart'),
        icon: Icons.refresh,
        onPressed: () => unawaited(_start(_level)),
      ),
    ],
    field: (context, height) {
      if (!_ready) {
        return Center(
          child: _feedback == null
              ? const CircularProgressIndicator()
              : Text(_feedback!),
        );
      }
      final feedback = _feedback;
      return Column(
        children: [
          if (feedback != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(feedback, textAlign: TextAlign.center, maxLines: 2),
            ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, size) => _board(size.maxHeight),
            ),
          ),
        ],
      );
    },
    toolbar: !_ready
        ? null
        : _won
        ? _hosted
              ? _hostResult(context)
              : LevelResult.adapt(
                  LevelOutcomeAdapter(
                    passed: true,
                    playedLevel: _level,
                    earnedStars: 3,
                    advanceLadder: _ladder,
                    auto: _level < _count,
                    layout: GameOutcomeLayout.inline,
                    nextKey: const Key('diogen-next'),
                    nextLabel: _level < _count ? null : L.t('retry'),
                    playNext: () =>
                        _start(_level < _count ? _level + 1 : _level),
                  ),
                )
        : _controls(),
    auxRow: !_ready || _won
        ? null
        : AuxBar(
            children: [
              if (game == DiogenGame.calculator)
                AuxAction(
                  icon: Icons.calculate_outlined,
                  coverId: '098',
                  label: SegmentMultiplicationScreen.title,
                  onPressed: () => SegmentMultiplicationScreen.open(context),
                ),
              if (game != DiogenGame.calculator)
                AuxAction(
                  icon: Icons.undo,
                  label: L.t('btn_undo'),
                  onPressed: _undos.isEmpty ? null : _undo,
                ),
              if (_pencilSize > 0)
                AuxAction(
                  icon: Icons.edit_outlined,
                  label: L.t('sudokuPencilMode'),
                  active: _pencil,
                  onPressed: () => setState(() => _pencil = !_pencil),
                ),
            ],
          ),
  );

  Widget _board(double h) => switch (game) {
    null => LogicBoardView(
      puzzle: _logic!,
      values: _values,
      selected: _selected,
      marks: _marks,
      onTap: _logicSelect,
    ),
    DiogenGame.towerProduct ||
    DiogenGame.circles ||
    DiogenGame.minimax ||
    DiogenGame.creasing ||
    DiogenGame.stripe ||
    DiogenGame.flame ||
    DiogenGame.pinocchio ||
    DiogenGame.clone ||
    DiogenGame.antiClone => _numberBoard(h),
    DiogenGame.tentPairs => DiogenGrid(
      n: 5,
      height: h,
      onTap: _select,
      top: (i) => '${tentPairs.clues.cols[i]}',
      left: (i) => '${tentPairs.clues.rows[i]}',
      tile: (i) =>
          tentPairs.trees.contains(i) ? '♠' : ['', '▲', '×'][_values[i]],
      label: (i) => _gridLabel(
        i,
        5,
        tentPairs.trees.contains(i)
            ? L.t('diogenTree')
            : _values[i] == 1
            ? L.t('runnerTentsTent')
            : L.t('puzzleSecondEmpty'),
      ),
      color: (i, s) =>
          tentPairs.trees.contains(i) ? s.secondaryContainer : null,
    ),
    DiogenGame.coloredMines => DiogenGrid(
      n: 4,
      height: h,
      onTap: _select,
      tile: (i) {
        final clue = coloredMines.clues[i];
        return clue == null
            ? ['', '▲', '◆', '×'][_values[i]]
            : '▲${clue.a}\n◆${clue.b}';
      },
      color: (i, s) => switch (_values[i]) {
        1 => s.errorContainer,
        2 => s.secondaryContainer,
        _ =>
          coloredMines.clues.containsKey(i) ? s.surfaceContainerHighest : null,
      },
    ),
    DiogenGame.stripMagnets => DiogenGrid(
      n: 4,
      height: h,
      onTap: _select,
      selected: _selected,
      top: (i) =>
          '+${stripMagnets.plus.cols[i]} / −${stripMagnets.minus.cols[i]}',
      left: (i) =>
          '+${stripMagnets.plus.rows[i]} / −${stripMagnets.minus.rows[i]}',
      tile: (i) => ['', '×', '+', '−'][_values[i] + 1],
      color: (i, s) => i == stripMagnets.givenNeutral
          ? s.surfaceContainerHighest
          : _mates[i] >= 0
          ? (_mates[i] + i).isOdd && math.min(_mates[i], i).isEven
                ? s.secondaryContainer
                : s.tertiaryContainer
          : null,
      border: (i, s) {
        BorderSide edge(int j, bool exists) {
          if (!exists || stripMagnets.strip(i) != stripMagnets.strip(j)) {
            return BorderSide(color: s.outline, width: 2);
          }
          if (_mates[i] == j) return BorderSide.none;
          return BorderSide(color: s.outlineVariant, width: .7);
        }

        return Border(
          top: edge(i - 4, i >= 4),
          right: edge(i + 1, i % 4 < 3),
          bottom: edge(i + 4, i < 12),
          left: edge(i - 1, i % 4 > 0),
        );
      },
    ),
    DiogenGame.robot => _robotBoard(),
    DiogenGame.calculator => _calculatorBoard(),
    DiogenGame.rollingMaze => _rollingBoard(h),
  };

  String _gridLabel(int i, int n, String name) => L.f('diogenCell', {
    'row': '${i ~/ n + 1}',
    'col': '${i % n + 1}',
    'value': name,
  });

  NativeSpatialLesson _numberLesson(DiogenNumbers numbers) {
    final n = numbers.n;
    final cell = numbers.givens.indexOf(0);
    final focus = cell < 0 ? 0 : cell;
    final example = numbers.solution.expand((row) => row).toList();
    final invalid = [...example];
    final neighbor = focus ~/ n * n + (focus % n + 1) % n;
    invalid[focus] = example[neighbor];
    final coordinate = (r: focus ~/ n, c: focus % n);
    SpatialLessonFrame frame(String text, List<int> values) => (
      explanation: text,
      field: (_, height) =>
          _numberBoard(height, example: values, focus: coordinate),
    );
    return NativeSpatialLesson([
      frame('${L.t('teachDiogenNumberRepeat')} ${L.t(_ruleKey)}', invalid),
      frame(L.t('teachDiogenNumberCorrect'), example),
    ]);
  }

  Widget _numberBoard(double h, {List<int>? example, ({int r, int c})? focus}) {
    final numbers = _numbers!;
    final n = numbers.n;
    final selected =
        focus ?? (_selected < 0 ? null : (r: _selected ~/ n, c: _selected % n));
    final grid = square(example ?? _values, n);
    final given = [
      for (final row in numbers.puzzle) row.map((v) => v != 0).toList(),
    ];
    final notes = square(example == null ? _marks : List.filled(n * n, 0), n);
    final colors = List.generate(n, (_) => List.filled(n, noSudokuColor));
    void onTap(int r, int c) {
      if (example == null) _select(r * n + c);
    }

    if (game == DiogenGame.towerProduct || game == DiogenGame.minimax) {
      return ModeBoard(
        board: SideBoard(
          step: 1,
          n: n,
          br: 1,
          bc: n,
          puzzle: numbers.puzzle,
          solution: numbers.solution,
          geometry: numbers.geometry,
        ),
        mode: SideMode.towers,
        showZeroClues: game == DiogenGame.minimax,
        grid: grid,
        given: given,
        marks: notes,
        colors: colors,
        selected: selected,
        height: h,
        onTap: onTap,
      );
    }
    return SudokuBoardView(
      board: numbers.board,
      grid: grid,
      given: given,
      marks: notes,
      colors: colors,
      selected: selected,
      height: h,
      onTap: onTap,
    );
  }

  Widget _robotBoard() =>
      DiogenRobotField(puzzle: _robot, commands: _values, frame: _robotFrame);

  Widget _calculatorBoard() => Center(
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, row) in calculators[_level - 1].rows.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(width: 20, child: Text(['', '×', '='][i])),
                    for (final mask in row)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1),
                        child: SegmentDigit(mask),
                      ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: SizedBox(
                        width: 102,
                        child: TextField(
                          key: Key('diogen-number-$i'),
                          controller: _inputs[i],
                          keyboardType: TextInputType.number,
                          maxLength: 4,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          readOnly: _won || _writingWin,
                          decoration: const InputDecoration(counterText: ''),
                          onChanged: (s) {
                            final value = int.tryParse(s) ?? 0;
                            if (_values[i] != value) unawaited(_haptics.hit());
                            _values[i] = value;
                            _saveMove();
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );

  Widget _rollingBoard(double h) => DiogenMazeField(
    maze: rollingMaze,
    pose: _mazePath?[_mazeFrame] ?? rollingMaze.start,
    obstacles: _obstacles,
    height: h,
    onTap: _select,
  );

  Widget _checkButton() => FilledButton(
    key: const Key('diogen-check'),
    onPressed: _writingWin ? null : _check,
    child: Text(L.t('check')),
  );

  Widget _controls() {
    if (_logic case final puzzle?) return _logicControls(puzzle);
    if (_numbers case final game?) {
      return SudokuKeys(
        n: game.n,
        onDigit: _digit,
        onErase: () => _digit(0),
        onPaint: (_) {},
      );
    }
    final controls = switch (game) {
      DiogenGame.tentPairs => [
        _choice(1, '▲ ${L.t('runnerTentsTent')}'),
        _choice(2, '×'),
      ],
      DiogenGame.coloredMines => [
        _choice(1, '▲'),
        _choice(2, '◆'),
        _choice(3, '×'),
      ],
      DiogenGame.stripMagnets => [
        ChoiceChip(
          label: Text(L.t('diogenPair')),
          selected: _pairing,
          key: const Key('diogen-pair'),
          onSelected: (on) => setState(() {
            _pairing = on;
            _selected = -1;
          }),
        ),
        _choice(1, '+'),
        _choice(2, '−'),
        _choice(0, '×'),
      ],
      DiogenGame.robot => [
        for (final (i, move) in RobotMove.values.indexed)
          OutlinedButton(
            key: Key('diogen-command-$i'),
            onPressed: _running ? null : () => _addCommand(i),
            child: Text(move.arrow),
          ),
        TextButton(
          key: const Key('diogen-robot-step'),
          onPressed: _running ? null : _stepRobot,
          child: Text(L.t('hud_step')),
        ),
        FilledButton(
          key: const Key('diogen-robot-run'),
          onPressed: _runRobot,
          child: Text(_running ? L.t('voiceStop') : L.t('diogenRun')),
        ),
      ],
      DiogenGame.rollingMaze => [
        Text('${_values.length}/5'),
        if (_mazePath case final path? when path.length > 1)
          TextButton(
            onPressed: () => setState(() {
              _mazeFrame = (_mazeFrame + 1) % path.length;
            }),
            child: Text(L.t('hud_step')),
          ),
      ],
      _ => <Widget>[],
    };
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [...controls, if (game != DiogenGame.robot) _checkButton()],
      ),
    );
  }

  Widget _logicControls(LogicPuzzle puzzle) {
    final values = puzzle is RibbonPuzzle ? const <int>[] : puzzle.domain;
    final bulk = values.length > 12;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (puzzle is RibbonPuzzle)
          Text(L.t('diogenRibbonEnds'), textAlign: TextAlign.center),
        if (bulk)
          OutlinedButton.icon(
            key: const Key('diogen-logic-palette'),
            onPressed: _selected < 0 ? null : () => _pickLogicNumber(puzzle),
            icon: const Icon(Icons.dialpad_outlined),
            label: Text(L.t('diogenPickNumber')),
          ),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (!bulk)
              for (final v in values) _logicKey(puzzle, v),
            IconButton(
              key: const Key('diogen-logic-erase'),
              onPressed: _selected < 0 ? null : () => _logicInput(unentered),
              icon: const Icon(Icons.backspace_outlined),
              tooltip: L.t('puzzleSecondErase'),
            ),
            _checkButton(),
          ],
        ),
      ],
    );
  }

  void _pickLogicNumber(LogicPuzzle puzzle) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                for (final v in puzzle.domain)
                  _logicKey(puzzle, v, dismiss: context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _logicKey(LogicPuzzle puzzle, int value, {BuildContext? dismiss}) {
    final label = switch (puzzle.symbols) {
      LogicSymbols.land =>
        widget.logicGame!.id == '081'
            ? value == 0
                  ? L.t('diogenHouse')
                  : L.t('diogenRoad')
            : value == 0
            ? L.t('diogenSea')
            : L.t('diogenIsland'),
      LogicSymbols.clouds =>
        value == 0 ? L.t('diogenClearSky') : L.t('diogenCloud'),
      _ => logicSymbol(puzzle.symbols, value),
    };
    final enabled =
        _selected >= 0 &&
        (puzzle is! MagicPiecesPuzzle || puzzle.remaining(_values, value) > 0);
    return OutlinedButton(
      key: Key('diogen-logic-value-$value'),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(42, 42),
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      onPressed: enabled
          ? () {
              if (dismiss != null) Navigator.of(dismiss).pop();
              _logicInput(value);
            }
          : null,
      child: puzzle is MagicPiecesPuzzle
          ? _pieceIcon(puzzle, value)
          : Text(label),
    );
  }

  Widget _pieceIcon(MagicPiecesPuzzle puzzle, int value) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        width: 54,
        height: 54,
        child: Stack(
          children: [
            for (final (i, p) in MagicPiecesPuzzle.shape.indexed)
              Positioned(
                left: p.x * 13,
                top: p.y * 13,
                width: 13,
                height: 13,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      '${puzzle.pieces[value][i]}',
                      style: const TextStyle(fontSize: 10),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      Text('×${puzzle.remaining(_values, value)}'),
    ],
  );

  Widget _choice(int mark, String label) => ChoiceChip(
    key: Key('diogen-mark-$mark'),
    label: Text(label),
    selected: _mark == mark && !_pairing,
    onSelected: (_) => setState(() {
      _mark = mark;
      _pairing = false;
      _selected = -1;
    }),
  );
}
