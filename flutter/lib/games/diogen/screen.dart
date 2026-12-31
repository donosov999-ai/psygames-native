import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/app_haptics.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_colors.dart';
import '../../shell/aurora_scope.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_shell.dart';
import '../../shell/game_preset.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../darts/board.dart';
import '../darts/model.dart';
import '../kakuro/board.dart';
import '../kakuro/model.dart';
import '../largest_number/model.dart';
import '../products/model.dart';
import '../summon/model.dart';
import '../tomtom/model.dart';
import '../dice_poker/model.dart';
import '../numeric_pyramid/board.dart';
import '../numeric_pyramid/lesson.dart';
import '../numeric_pyramid/model.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../spatial_hub/spatial_hud.dart';
import '../sudoku/keypad.dart';
import '../sudoku/marks.dart';
import '../sudoku/mode_board.dart';
import '../sudoku/modes.dart';
import '../sudoku/screen.dart' show SudokuBoardView;
import 'bank.dart';
import 'boards.dart';
import 'colored_mines/board.dart';
import 'colored_mines/deals.dart';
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
import 'rolling_maze_levels.dart';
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
  LogicPuzzle? get _logic => widget.logicGame?.puzzleAt(_level);
  String get _gameId => widget.logicGame?.gameId ?? game!.gameId;
  String get _nameKey => widget.logicGame?.nameKey ?? game!.nameKey;
  String get _ruleKey => widget.logicGame?.ruleKey ?? game!.ruleKey;
  bool get _hasWorldCourse => const {
    'kakurasu',
    'arithmetic_square',
    'darts',
    'dice_poker',
    'products',
    'kakuro',
    'largest_number',
    'summon',
    'tomtom',
    'balanced_parity',
    'number_pyramid',
  }.contains(_gameId);
  bool get _hasEntryLesson =>
      _hasWorldCourse ||
      game == DiogenGame.coloredMines ||
      const {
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
  int _level = 1, _selected = -1, _mark = 1, _robotFrame = 0, _mazeFrame = 0;
  bool _ready = false, _won = false, _writingWin = false;
  bool _pairing = false, _pencil = false, _running = false;
  List<int> _values = [], _mates = [], _marks = [];
  final _undos = <({List<int> values, List<int> mates, List<int> marks})>[];
  List<List<Voxel>>? _mazePath;
  String? _feedback;
  int? _logicNumberDraft;
  Future<void> _writes = Future.value();
  GameTimer? _robotTimer;

  int get _count =>
      widget.logicGame?.levelCount ??
      switch (game) {
        DiogenGame.robot => robotBoards.length,
        DiogenGame.calculator => calculators.length,
        DiogenGame.tentPairs => tentCourse.length,
        DiogenGame.stripMagnets => magnetCourse.length,
        DiogenGame.coloredMines => coloredMineDeals.length,
        DiogenGame.rollingMaze => rollingMazeLevels.length,
        _ => diogenNumbersLevelCount(game!),
      };

  DiogenNumbers? get _numbers => switch (game) {
    DiogenGame.towerProduct ||
    DiogenGame.circles ||
    DiogenGame.minimax ||
    DiogenGame.creasing ||
    DiogenGame.stripe ||
    DiogenGame.flame ||
    DiogenGame.pinocchio ||
    DiogenGame.clone ||
    DiogenGame.antiClone => diogenNumbersAt(game!, _level),
    _ => null,
  };
  MinePuzzle get _mineDeal => coloredMineDeals[_level - 1];
  TentPuzzle get _tent => tentCourse[_level - 1];
  MagnetPuzzle get _magnet => magnetCourse[_level - 1];
  RobotPuzzle get _robot => robotBoards[_level - 1];
  RollingMazeLevel get _mazeLevel => rollingMazeLevels[_level - 1];
  RollingMaze get _maze => _mazeLevel.maze;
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
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_running && state != AppLifecycleState.resumed) setState(_stopRobot);
  }

  List<int> _initial() => switch (game) {
    null => [..._logic!.givens],
    DiogenGame.tentPairs => List.filled(_tent.n * _tent.n, 0),
    DiogenGame.coloredMines => List.filled(_mineDeal.n * _mineDeal.n, 0),
    DiogenGame.stripMagnets => List.filled(
      _magnet.n * _magnet.n,
      -1,
    )..[_magnet.givenNeutral] = 0,
    DiogenGame.robot || DiogenGame.rollingMaze => [],
    DiogenGame.calculator => List.filled(3, 0),
    _ => [..._numbers!.givens],
  };

  void _deal(int level) {
    _robotTimer?.cancel();
    _level = level;
    _values = _initial();
    _mates = game == DiogenGame.stripMagnets
        ? List.filled(_magnet.n * _magnet.n, -1)
        : [];
    _marks = List.filled(_pencilSize == 0 ? 0 : _values.length, 0);
    _undos.clear();
    _logicNumberDraft = null;
    _selected = switch (game) {
      DiogenGame.calculator => 0,
      DiogenGame.towerProduct => _values.indexOf(0),
      _ => -1,
    };
    _mark = 1;
    _robotFrame = _mazeFrame = 0;
    _mazePath = null;
    _won = _writingWin = _pencil = _running = false;
    _pairing = game == DiogenGame.stripMagnets;
    _feedback = null;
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
              (!_magnet.canPair(e.$1, e.$2) || mates[e.$2] != e.$1),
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
                      v < _maze.size * _maze.size &&
                      !_maze.blockedCells.contains(v),
                ),
          _ =>
            values.length == _values.length &&
                values.indexed.every((e) {
                  final (i, v) = e;
                  return switch (game) {
                    DiogenGame.tentPairs =>
                      v >= 0 && v <= 2 && (!_tent.trees.contains(i) || v == 0),
                    DiogenGame.coloredMines =>
                      v >= 0 &&
                          v <= 3 &&
                          (!_mineDeal.clues.containsKey(i) || v == 0),
                    DiogenGame.stripMagnets =>
                      v >= -1 &&
                          v <= 2 &&
                          (i != _magnet.givenNeutral || v == 0),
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
      var restoredWin = false;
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
          restoredWin =
              (_automaticWin || snapshot?['checked'] == true) && _solved;
          _won = restoredWin && stars.containsKey(level);
        }
        if (level != _ladder.level) _ladder.selectForSetup(level);
        _ready = true;
      });
      if (restoredWin && !_won) {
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

  void _edit(VoidCallback change, {bool Function()? mistake}) {
    if (_won || _writingWin) return;
    _undos.add((values: [..._values], mates: [..._mates], marks: [..._marks]));
    var wrong = false;
    setState(() {
      change();
      wrong = mistake?.call() ?? false;
      _feedback = wrong ? L.t('a11yWrong') : null;
    });
    unawaited(wrong ? _haptics.miss() : _haptics.hit());
    _saveMove();
  }

  void _undo() {
    if (_won || _writingWin) return;
    if (_logicNumberDraft != null) {
      setState(() => _logicNumberDraft = null);
      return;
    }
    if (_undos.isEmpty) return;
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

  bool get _automaticWin =>
      widget.logicGame != null ||
      _numbers != null ||
      game == DiogenGame.tentPairs ||
      game == DiogenGame.stripMagnets ||
      game == DiogenGame.coloredMines ||
      game == DiogenGame.calculator;

  void _confirmSolvedBoard({bool complete = false}) {
    if (_solved) {
      unawaited(_check());
    } else if (complete && _feedback == null) {
      setState(() => _feedback = L.t('diogenTryAgain'));
    }
  }

  bool get _solved => switch (game) {
    null => _logic!.won(_values),
    DiogenGame.tentPairs => _tent.won(_values),
    DiogenGame.coloredMines => _mineDeal.won([
      for (final v in _values)
        if (v == 3) 0 else v,
    ]),
    DiogenGame.stripMagnets => _magnet.won(_values, _mates),
    DiogenGame.robot => _robot.run(_values)[_robotFrame] == _robot.finish,
    DiogenGame.calculator => calculators[_level - 1].won(_values),
    DiogenGame.rollingMaze =>
      _values.length == 5 &&
          _maze.shortestPath(_obstacles)?.length == _mazeLevel.target + 1,
    _ => _numbers!.won(_values),
  };

  Future<void> _check() async {
    if (_won || _writingWin) return;
    if (game == DiogenGame.rollingMaze) {
      final path = _maze.shortestPath(_obstacles);
      setState(() {
        _mazeFrame = 0;
        _mazePath = path;
        _feedback = _values.length != 5
            ? L.t('diogenMazeFive')
            : path == null
            ? L.t('diogenNoPath')
            : L.f('diogenMazeDistance', {
                'steps': '${path.length - 1}',
                'goal': '${_mazeLevel.target}',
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
        if (_tent.trees.contains(i)) return;
        _edit(
          () => _values[i] = _values[i] == _mark ? 0 : _mark,
          mistake: () => _tent.conflictsAt(i, _values),
        );
        _confirmSolvedBoard(
          complete:
              _values.where((v) => v == 1).length >= _tent.trees.length * 2,
        );
      case DiogenGame.coloredMines:
        if (_mineDeal.clues.containsKey(i)) return;
        _edit(
          () => _values[i] = _values[i] == _mark ? 0 : _mark,
          mistake: () => _mineDeal.conflictsAt(i, _values),
        );
        _confirmSolvedBoard();
      case DiogenGame.stripMagnets:
        if (!_pairing) {
          if (i == _magnet.givenNeutral) return;
          _edit(
            () => _values[i] = _mark,
            mistake: () => _magnet.conflictsAt(i, _values, _mates),
          );
          _confirmSolvedBoard(
            complete: !_values.contains(-1) && !_mates.contains(-1),
          );
        } else if (_magnet.canPair(_selected, i)) {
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
          }, mistake: () => _magnet.conflictsAt(i, _values, _mates));
          _confirmSolvedBoard(
            complete: !_values.contains(-1) && !_mates.contains(-1),
          );
        } else {
          setState(() => _selected = _selected == i ? -1 : i);
        }
      case DiogenGame.rollingMaze:
        if (_maze.blockedCells.contains(i)) return;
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
    _finishLogicNumber();
    if (_won || _writingWin) return;
    if (_logic case final DartsPuzzle darts) {
      if (!darts.canToggle(_values, i)) return;
      _edit(() {
        _values[i] = _values[i] == 1 ? unentered : 1;
      }, mistake: () => darts.complete(_values) && !darts.won(_values));
      _confirmSolvedBoard();
      return;
    }
    if (_logic case final puzzle? when puzzle.symbols == LogicSymbols.shading) {
      _edit(() {
        _values[i] = _values[i] == 1 ? unentered : 1;
        _selected = i;
      }, mistake: () => _values[i] == 1 && puzzle.conflicts(i, _values));
      _confirmSolvedBoard();
      return;
    }
    if (_logic case final RibbonPuzzle ribbon) {
      if (_selected >= 0) {
        final placed = ribbon.place(_values, _selected, i);
        if (placed != null) {
          _edit(() {
            _values = placed;
            _selected = -1;
          }, mistake: () => placed[i] != ribbon.solution[i]);
          if (!placed.contains(unentered)) _confirmSolvedBoard(complete: true);
          return;
        }
      }
    }
    setState(() => _selected = i);
  }

  void _composeLogicNumber(int digit) {
    final puzzle = _logic!;
    if (_won ||
        _writingWin ||
        _selected < 0 ||
        puzzle.givens[_selected] != unentered) {
      return;
    }
    final number = (_logicNumberDraft ?? 0) * 10 + digit;
    if (puzzle.hasLongerNumberStartingWith(number)) {
      if (!_pencil &&
          puzzle is ProductsPuzzle &&
          puzzle.won([..._values]..[_selected] = number)) {
        _submitLogicNumber(number);
        return;
      }
      setState(() {
        _logicNumberDraft = number;
        _feedback = null;
      });
      return;
    }
    _submitLogicNumber(number);
  }

  void _finishLogicNumber() {
    if (_logicNumberDraft case final number?) _submitLogicNumber(number);
  }

  void _submitLogicNumber(int number) {
    if (_logic!.domain.contains(number)) {
      _logicNumberDraft = null;
      _logicInput(number);
    } else {
      setState(() {
        _logicNumberDraft = null;
        _feedback = L.t('a11yWrong');
      });
      unawaited(_haptics.miss());
    }
  }

  void _eraseLogicInput() {
    if (_logicNumberDraft case final number?) {
      setState(() => _logicNumberDraft = number < 10 ? null : number ~/ 10);
    } else {
      _logicInput(unentered);
    }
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
    final writesValue = !_pencil || value == unentered;
    _edit(
      () {
        if (_pencil && value != unentered) {
          _marks[_selected] ^= 1 << puzzle.domain.indexOf(value);
        } else {
          _values[_selected] = value;
          if (_marks.isNotEmpty) _marks[_selected] = 0;
        }
      },
      mistake: () =>
          writesValue &&
          value != unentered &&
          (puzzle is ProductsPuzzle ||
                  puzzle is KakuroPuzzle ||
                  puzzle is LargestNumberPuzzle ||
                  puzzle is SummonPuzzle ||
                  puzzle is TomTomPuzzle ||
                  puzzle is DicePokerPuzzle ||
                  puzzle is NumericPyramidPuzzle
              ? puzzle.localConflict(_selected, _values)
              : value != puzzle.solution[_selected]),
    );
    if (writesValue && puzzle is ProductsPuzzle) {
      _confirmSolvedBoard(
        complete: _values.where((value) => value > 0).length >= puzzle.size * 2,
      );
    } else if (writesValue && puzzle is SummonPuzzle) {
      _confirmSolvedBoard(
        complete:
            _values.where((value) => value > 0).length >= puzzle.digitCount,
      );
    } else if (writesValue && !_values.contains(unentered)) {
      _confirmSolvedBoard(complete: true);
    }
  }

  void _digit(int v) {
    final numbers = _numbers!;
    if (_selected < 0 || numbers.givens[_selected] != 0) return;
    _edit(
      () {
        if (_pencil && v != 0) {
          _marks[_selected] = pencilInput(
            _marks[_selected],
            v,
            max: _numbers!.n,
          );
        } else {
          _values[_selected] = v;
        }
      },
      mistake: () =>
          !_pencil &&
          v != 0 &&
          v != numbers.solution[_selected ~/ numbers.n][_selected % numbers.n],
    );
    if (!_pencil && !_values.contains(0)) _confirmSolvedBoard(complete: true);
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
    if (game?.hasNativeLesson != true && !_hasEntryLesson) {
      final lesson = shell.onLesson;
      return !_hosted &&
              _ready &&
              _count > 1 &&
              _ladder.best > 1 &&
              lesson != null
          ? GameLessonScope(open: lesson, child: shell)
          : shell;
    }
    return SpatialCourse(
      ladder: _ladder,
      ready: _ready,
      levelPreview: _hasWorldCourse
          ? (level) => Builder(
              builder: (context) {
                final puzzle = widget.logicGame!.puzzleAt(level);
                final example = puzzle is DartsPuzzle
                    ? DartsBoard(puzzle: puzzle, marks: puzzle.givens)
                    : puzzle is KakuroPuzzle
                    ? KakuroBoard(puzzle: puzzle, values: puzzle.givens)
                    : puzzle is NumericPyramidPuzzle
                    ? NumericPyramidBoard(puzzle: puzzle, values: puzzle.givens)
                    : LogicBoardView(
                        puzzle: puzzle,
                        values: puzzle.givens,
                        selected: -1,
                        marks: const [],
                        onTap: (_) {},
                      );
                return SizedBox(
                  height: 145,
                  child: puzzle is SummonPuzzle
                      ? Column(
                          children: [
                            Text(
                              '${L.t('worldSummonDigits')} ${puzzle.digitRange}',
                            ),
                            Expanded(child: example),
                          ],
                        )
                      : example,
                );
              },
            )
          : game == DiogenGame.coloredMines
          ? (level) {
              final deal = coloredMineDeals[level - 1];
              return ColoredMineBoard(
                deal: deal,
                values: List.filled(deal.n * deal.n, 0),
                height: 145,
                onTap: (_) {},
              );
            }
          : null,
      rule: L.t(_ruleKey),
      prepare: (level) => unawaited(_start(level)),
      game: shell,
      nativeLesson: _logic is DartsPuzzle
          ? _dartsLesson
          : _logic is KakuroPuzzle
          ? _kakuroLesson
          : _logic is NumericPyramidPuzzle
          ? () => numericPyramidLesson((_logic! as NumericPyramidPuzzle).mode)
          : _hasWorldCourse
          ? () => diogenLogicComparison(widget.logicGame!.puzzle, _ruleKey)
          : game == DiogenGame.coloredMines
          ? () => diogenPatternLesson(DiogenGame.coloredMines)
          : _hasEntryLesson
          ? () => diogenEntryLesson(_gameId)
          : game == DiogenGame.robot
          ? robotLesson
          : mazeLesson,
    );
  }

  NativeSpatialLesson _dartsLesson() {
    final first = widget.logicGame!.puzzle as DartsPuzzle;
    return NativeSpatialLesson([
      (
        explanation: L.t(_ruleKey),
        field: (context, side) => SizedBox.square(
          dimension: side,
          child: DartsBoard(puzzle: first, marks: first.givens),
        ),
      ),
      (
        explanation: L.f('worldDartsLesson', {
          'count': '${first.throws}',
          'target': '${first.target}',
        }),
        field: (context, side) => SizedBox.square(
          dimension: side,
          child: DartsBoard(puzzle: first, marks: first.solution),
        ),
      ),
    ]);
  }

  NativeSpatialLesson _kakuroLesson() {
    final sheet = KakuroPuzzle(
      shape: const ['###', '#..', '#..'],
      across: const {3: 4, 6: 3},
      down: const {1: 3, 2: 4},
      solution: const [0, 0, 0, 0, 1, 3, 0, 2, 1],
    );
    return NativeSpatialLesson([
      (
        explanation: L.t(_ruleKey),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: KakuroBoard(puzzle: sheet, values: sheet.givens),
        ),
      ),
      (
        explanation: L.t('worldKakuroLesson'),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: KakuroBoard(
            puzzle: sheet,
            values: sheet.solution,
            selected: 4,
          ),
        ),
      ),
    ]);
  }

  GameShell _game(BuildContext context) => GameShell(
    title: L.t(_nameKey),
    onRules: _showRules,
    hud: [
      if (_ready &&
          (_hasWorldCourse ||
              game == DiogenGame.towerProduct ||
              game == DiogenGame.minimax ||
              game == DiogenGame.stripMagnets))
        spatialLevelHud(_level - 1, _count),
      if (_logic case final SummonPuzzle summon when _ready)
        HudItem(
          label: L.t('worldSummonDigits'),
          value: summon.digitRange,
          widthSample: '9–9',
          priority: HudPriority.essential,
        ),
      if (_logic case final DartsPuzzle darts when _ready) ...[
        HudItem(
          label: L.t('worldDartsScore'),
          value: '${darts.points(_values)}/${darts.target}',
          widthSample: '888/888',
          priority: HudPriority.essential,
          icon: Icons.adjust_rounded,
        ),
        HudItem(
          label: L.t('worldDartsThrows'),
          value: '${darts.hits(_values)}/${darts.throws}',
          widthSample: '8/8',
          priority: HudPriority.essential,
          icon: Icons.near_me_rounded,
        ),
      ],
      if (_ready && game == DiogenGame.stripMagnets)
        HudItem(
          key: const ValueKey('strip-magnets-pairs'),
          label: L.t('diogenPair'),
          value:
              '${_mates.where((cell) => cell >= 0).length ~/ 2}/${_mates.length ~/ 2}',
          widthSample: '88/88',
          icon: Icons.link_rounded,
        ),
    ],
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
          if (_automaticWin || feedback != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Semantics(
                liveRegion: true,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: _automaticWin ? 24 : 0,
                  ),
                  child: Text(
                    feedback ?? '',
                    textAlign: TextAlign.center,
                    maxLines: 2,
                  ),
                ),
              ),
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
                  onPressed: _undos.isEmpty && _logicNumberDraft == null
                      ? null
                      : _undo,
                ),
              if (_pencilSize > 0)
                AuxAction(
                  icon: Icons.edit_outlined,
                  label: L.t('sudokuPencilMode'),
                  active: _pencil,
                  onPressed: () {
                    _finishLogicNumber();
                    if (!_won && !_writingWin) {
                      setState(() => _pencil = !_pencil);
                    }
                  },
                ),
            ],
          ),
  );

  Widget _board(double h) => switch (game) {
    null when _logic is KakuroPuzzle => KakuroBoard(
      puzzle: _logic! as KakuroPuzzle,
      values: _values,
      marks: _marks,
      selected: _selected,
      onTap: _won ? null : _logicSelect,
    ),
    null when _logic is DartsPuzzle => DartsBoard(
      puzzle: _logic! as DartsPuzzle,
      marks: _values,
      onTap: _won ? null : _logicSelect,
    ),
    null when _logic is NumericPyramidPuzzle => NumericPyramidBoard(
      puzzle: _logic! as NumericPyramidPuzzle,
      values: _values,
      marks: _marks,
      selected: _selected,
      onTap: _won ? null : _logicSelect,
    ),
    null => LogicBoardView(
      puzzle: _logic!,
      values: _values,
      selected: _selected,
      marks: _marks,
      onTap: _logicSelect,
      showMistakes:
          _logic!.symbols != LogicSymbols.shading &&
          _logic is! ProductsPuzzle &&
          _logic is! LargestNumberPuzzle &&
          _logic is! SummonPuzzle &&
          _logic is! TomTomPuzzle &&
          _logic is! DicePokerPuzzle,
      showConstraintMistakes:
          _logic is ProductsPuzzle ||
          _logic is LargestNumberPuzzle ||
          _logic is SummonPuzzle ||
          _logic is TomTomPuzzle || _logic is DicePokerPuzzle,
      draft: _logicNumberDraft,
      pencilDraft: _pencil,
      streetMap: widget.logicGame?.id == '081',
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
    DiogenGame.tentPairs => IconTheme.merge(
      data: IconThemeData(color: GameColors.of(context).correct),
      child: DiogenGrid(
        n: _tent.n,
        polish: true,
        height: h,
        onTap: _select,
        top: (i) => '${_tent.clues.cols[i]}',
        left: (i) => '${_tent.clues.rows[i]}',
        tile: (i) => _values[i] == 2 ? '×' : '',
        cellIcon: (i) => _tent.trees.contains(i) ? Icons.park_rounded : null,
        cellArt: (i, size) => _values[i] == 1 ? _tentArt(size) : null,
        mistakeAt: (i) => _tent.conflictsAt(i, _values),
        label: (i) => _gridLabel(
          i,
          _tent.n,
          _tent.trees.contains(i)
              ? L.t('diogenTree')
              : _values[i] == 1
              ? L.t('runnerTentsTent')
              : L.t('puzzleSecondEmpty'),
        ),
        color: (i, s) => _tent.trees.contains(i) ? s.secondaryContainer : null,
      ),
    ),
    DiogenGame.coloredMines => ColoredMineBoard(
      deal: _mineDeal,
      values: _values,
      height: h,
      onTap: _select,
    ),
    DiogenGame.stripMagnets => _stripMagnetsBoard(h),
    DiogenGame.robot => _robotBoard(),
    DiogenGame.calculator => _calculatorBoard(),
    DiogenGame.rollingMaze => _rollingBoard(h),
  };

  Widget _stripMagnetsBoard(double height) {
    final colors = GamePlaySurface.boardOf(context);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: DiogenGrid(
        n: _magnet.n,
        polish: true,
        height: height,
        onTap: _select,
        selected: _selected,
        clueTextDirection: TextDirection.ltr,
        top: (i) => '+${_magnet.plus.cols[i]}\n−${_magnet.minus.cols[i]}',
        left: (i) => '+${_magnet.plus.rows[i]}\n−${_magnet.minus.rows[i]}',
        clueLineColors: [
          Color.lerp(colors.onCell, MagnetPolePalette.positive, .55)!,
          Color.lerp(colors.onCell, MagnetPolePalette.negative, .55)!,
        ],
        tile: (i) => ['', '×', '+', '−'][_values[i] + 1],
        color: (i, _) => _magnet.strip(i).isEven ? colors.cell : colors.cellAlt,
        cellArtScale: 1,
        cellArt: (i, size) {
          final value = _values[i];
          final mate = _mates[i];
          if (value < 0 && mate < 0) return null;
          final charged = value > 0;
          final mistake = _magnet.conflictsAt(i, _values, _mates);
          final shell =
              MagnetPolePalette.charge(value) ??
              Color.lerp(colors.cell, colors.muted, .16)!;
          final ink = mistake
              ? (charged ? MagnetPolePalette.conflictSignInk : colors.wrongInk)
              : (charged ? MagnetPolePalette.signInk : colors.onCell);
          final left = mate >= 0 && mate == i - 1;
          final right = mate >= 0 && mate == i + 1;
          final up = mate >= 0 && mate == i - _magnet.n;
          final down = mate >= 0 && mate == i + _magnet.n;
          final vertical = up || down;
          final radius = Radius.circular(size * .19);
          final shape = BorderRadius.only(
            topLeft: left || up ? Radius.zero : radius,
            topRight: right || up ? Radius.zero : radius,
            bottomLeft: left || down ? Radius.zero : radius,
            bottomRight: right || down ? Radius.zero : radius,
          );
          return SizedBox.square(
            dimension: size,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                left ? 0 : size * (vertical ? .20 : .13),
                up ? 0 : size * (vertical ? .13 : .20),
                right ? 0 : size * (vertical ? .20 : .13),
                down ? 0 : size * (vertical ? .13 : .20),
              ),
              child: Material(
                color: shell,
                borderRadius: shape,
                clipBehavior: Clip.antiAlias,
                child: DecoratedBox(
                  key: ValueKey('strip-magnet-sign-$i'),
                  decoration: BoxDecoration(
                    borderRadius: shape,
                    gradient: LinearGradient(
                      begin: vertical
                          ? Alignment.centerLeft
                          : Alignment.topCenter,
                      end: vertical
                          ? Alignment.centerRight
                          : Alignment.bottomCenter,
                      colors: [
                        Colors.white.withValues(alpha: charged ? .25 : .31),
                        Colors.transparent,
                        Colors.black.withValues(alpha: .16),
                      ],
                    ),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (value >= 0)
                        Center(
                          child: Icon(
                            switch (value) {
                              1 => Icons.add_rounded,
                              2 => Icons.remove_rounded,
                              _ => Icons.close_rounded,
                            },
                            color: ink,
                            size: size * .45,
                          ),
                        ),
                      if (i == _magnet.givenNeutral || mistake)
                        Positioned(
                          bottom: 2,
                          right: 2,
                          child: Icon(
                            mistake
                                ? Icons.error_outline_rounded
                                : Icons.lock_outline,
                            color: ink,
                            size: size * .22,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
        border: (i, _) {
          BorderSide edge(int j, bool exists) {
            if (!exists || _magnet.strip(i) != _magnet.strip(j)) {
              return BorderSide(color: colors.boardLineStrong, width: 2);
            }
            if (_mates[i] == j) return BorderSide.none;
            return BorderSide(color: colors.boardLine, width: .8);
          }

          return Border(
            top: edge(i - _magnet.n, i >= _magnet.n),
            right: edge(i + 1, i % _magnet.n < _magnet.n - 1),
            bottom: edge(i + _magnet.n, i < _magnet.n * (_magnet.n - 1)),
            left: edge(i - 1, i % _magnet.n > 0),
          );
        },
      ),
    );
  }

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
        polishedClues: true,
        towerArtwork: true,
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
      polishedVariantClues: true,
    );
  }

  Widget _robotBoard() =>
      DiogenRobotField(puzzle: _robot, commands: _values, frame: _robotFrame);

  int _calculatorPlaces(int i) =>
      calculators[_level - 1].rows[i].where((mask) => mask != 0).length;

  void _calculatorInput(int? digit) {
    if (_selected < 0 || _won || _writingWin) return;
    final line = _selected;
    final current = _values[line];
    final places = _calculatorPlaces(line);
    if (digit != null &&
        ((digit == 0 && current == 0) ||
            (current != 0 && '$current'.length >= places))) {
      return;
    }
    final next = digit == null
        ? ('$current'.length >= places ? 0 : current ~/ 10)
        : current * 10 + digit;
    if (next == current) return;
    _edit(() => _values[line] = next);
    _confirmSolvedBoard(
      complete: _values.indexed.every(
        (entry) =>
            entry.$2 > 0 && '${entry.$2}'.length == _calculatorPlaces(entry.$1),
      ),
    );
  }

  Widget _calculatorBoard() {
    final colors = GamePlaySurface.boardOf(context);
    return CenteredGameField(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 448),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          decoration: BoxDecoration(
            color: colors.cellAlt,
            border: Border.all(color: colors.boardLineStrong),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, row) in calculators[_level - 1].rows.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 23,
                        child: Text(
                          ['', '×', '='][i],
                          style: TextStyle(
                            color: colors.onCell,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Flexible(
                        flex: 3,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final mask in row)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 1,
                                  ),
                                  child: SegmentDigit(
                                    mask,
                                    ink: colors.inkPlaced,
                                    inactive: colors.boardLine,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        flex: 2,
                        child: SizedBox(
                          width: 102,
                          child: Semantics(
                            selected: _selected == i,
                            label: "${L.t('matchstickNumber')} ${i + 1}",
                            child: OutlinedButton(
                              key: ValueKey('diogen-calculator-row-$i'),
                              onPressed: _won || _writingWin
                                  ? null
                                  : () => _select(i),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                minimumSize: const Size(0, 48),
                                foregroundColor: _selected == i
                                    ? colors.onStrong
                                    : colors.onCell,
                                backgroundColor: _selected == i
                                    ? colors.selected
                                    : colors.cell,
                                side: BorderSide(
                                  color: _selected == i
                                      ? colors.selected
                                      : colors.boardLine,
                                ),
                              ),
                              child: Text(
                                _values[i] == 0 ? '—' : '${_values[i]}',
                              ),
                            ),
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
  }

  Widget _rollingBoard(double h) => DiogenMazeField(
    maze: _maze,
    pose: _mazePath?[_mazeFrame] ?? _maze.start,
    obstacles: _obstacles,
    height: h,
    onTap: _select,
  );

  Widget _runMazeButton() => FilledButton(
    key: const Key('diogen-check'),
    onPressed: _writingWin ? null : _check,
    child: Text(L.t('diogenRun')),
  );

  Widget _controls() {
    if (_logic case final puzzle?) return _logicControls(puzzle);
    if (game == DiogenGame.calculator) {
      return SudokuKeys(
        values: sudokuDecimalDigits,
        firstRowCount: 5,
        enabled: _selected >= 0 && !_won && !_writingWin,
        onDigit: _calculatorInput,
        onErase: () => _calculatorInput(null),
        onPaint: (_) {},
      );
    }
    if (_numbers case final numbers?) {
      final towerProduct = game == DiogenGame.towerProduct;
      return SudokuKeys(
        n: numbers.n,
        maxRows: 2,
        enabled:
            !towerProduct ||
            (_selected >= 0 && numbers.givens[_selected] == 0 && !_writingWin),
        onDigit: _digit,
        onErase: () => _digit(0),
        onPaint: (_) {},
      );
    }
    if (game == DiogenGame.stripMagnets) return _stripMagnetControls();
    final controls = switch (game) {
      DiogenGame.tentPairs => [
        _choice(1, L.t('runnerTentsTent'), pictogram: _tentArt(32)),
        _choice(
          2,
          L.t('puzzleSecondEmpty'),
          pictogram: const Icon(Icons.close_rounded),
        ),
      ],
      DiogenGame.coloredMines => [
        _choice(1, '▲'),
        _choice(2, '◆'),
        _choice(3, '×'),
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
        children: [
          ...controls,
          if (game == DiogenGame.rollingMaze) _runMazeButton(),
        ],
      ),
    );
  }

  Widget _logicControls(LogicPuzzle puzzle) {
    if (puzzle.symbols == LogicSymbols.shading) return const SizedBox.shrink();
    final values = puzzle is RibbonPuzzle ? const <int>[] : puzzle.domain;
    if (puzzle.symbols.usesSudokuKeys) {
      final decimal = puzzle.usesDecimalEntry;
      final hasZero =
          puzzle.symbols == LogicSymbols.digits && values.contains(0);
      final buttons = decimal
          ? const [1, 2, 3, 4, 5, 6, 7, 8, 9, 0]
          : puzzle is ProductsPuzzle || puzzle is KakuroPuzzle
          ? values.where((value) => value > 0).toList()
          : hasZero
          ? [
              for (final value in values)
                if (value != 0) value,
              0,
            ]
          : values;
      return SudokuKeys(
        values: buttons,
        label: decimal ? null : (value) => logicSymbol(puzzle.symbols, value),
        digitKey: (value) => Key('diogen-logic-value-$value'),
        eraseKey: const Key('diogen-logic-erase'),
        enabled:
            _selected >= 0 &&
            !_won &&
            !_writingWin &&
            puzzle.givens[_selected] == unentered,
        maxRows: 2,
        firstRowCount: buttons.length == 10 && (decimal || hasZero) ? 5 : null,
        onDigit: decimal ? _composeLogicNumber : _logicInput,
        onErase: _eraseLogicInput,
        onPaint: (_) {},
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (puzzle is RibbonPuzzle)
          Text(L.t('diogenRibbonEnds'), textAlign: TextAlign.center),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final v in values) _logicKey(puzzle, v),
            IconButton(
              key: const Key('diogen-logic-erase'),
              onPressed: _selected < 0 ? null : () => _logicInput(unentered),
              icon: const Icon(Icons.backspace_outlined),
              tooltip: L.t('puzzleSecondErase'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _logicKey(LogicPuzzle puzzle, int value) {
    final pictogram = switch (puzzle.symbols) {
      LogicSymbols.land when widget.logicGame!.id == '081' =>
        value == 0
            ? (Icons.home_rounded, L.t('diogenHouse'))
            : (Icons.route_rounded, L.t('diogenRoad')),
      LogicSymbols.land =>
        value == 0
            ? (Icons.waves_rounded, L.t('diogenSea'))
            : (Icons.landscape_rounded, L.t('diogenIsland')),
      LogicSymbols.clouds =>
        value == 0
            ? (Icons.wb_sunny_outlined, L.t('diogenClearSky'))
            : (Icons.cloud_outlined, L.t('diogenCloud')),
      _ => null,
    };
    final enabled =
        _selected >= 0 &&
        (puzzle is! MagicPiecesPuzzle || puzzle.remaining(_values, value) > 0);
    final button = OutlinedButton(
      key: Key('diogen-logic-value-$value'),
      style: OutlinedButton.styleFrom(
        minimumSize: pictogram == null
            ? const Size(42, 42)
            : const Size(48, 48),
        padding: pictogram == null
            ? const EdgeInsets.symmetric(horizontal: 8)
            : EdgeInsets.zero,
      ),
      onPressed: enabled ? () => _logicInput(value) : null,
      child: puzzle is MagicPiecesPuzzle
          ? _pieceIcon(puzzle, value)
          : pictogram == null
          ? Text(logicSymbol(puzzle.symbols, value))
          : Icon(pictogram.$1, size: 26),
    );
    return pictogram == null
        ? button
        : Tooltip(message: pictogram.$2, child: button);
  }

  Widget _tentArt(double size) =>
      Image.asset('assets/puzzle_pieces/tent.png', width: size, height: size);

  Widget _pieceIcon(MagicPiecesPuzzle puzzle, int value) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        width: 54,
        height: 54,
        child: Stack(
          children: [
            for (final (i, p) in puzzle.shape.indexed)
              Positioned(
                left: p.x * 13,
                top: p.y * 13,
                width: 13,
                height: 13,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: MagicPuzzlePalette.fill(
                      GamePlaySurface.boardOf(context),
                      value,
                      placed: true,
                    ),
                    border: Border.all(
                      color: MagicPuzzlePalette.stroke(
                        GamePlaySurface.boardOf(context),
                        value,
                      ),
                    ),
                  ),
                  child: Center(
                    child: Text(
                      '${puzzle.pieces[value][i]}',
                      style: TextStyle(
                        fontSize: 10,
                        color: GamePlaySurface.boardOf(context).onCell,
                        fontWeight: FontWeight.w800,
                      ),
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

  Widget _poleChip(int pole, String label) => Container(
    width: 24,
    height: 24,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: MagnetPolePalette.charge(pole),
      borderRadius: BorderRadius.circular(5),
    ),
    child: Text(
      label,
      style: const TextStyle(
        color: MagnetPolePalette.signInk,
        fontSize: 17,
        fontWeight: FontWeight.w800,
        height: 1,
      ),
    ),
  );

  Widget _stripMagnetControls() => Builder(
    builder: (context) => Theme(
      data: AuroraFrame.of(context) ?? Theme.of(context),
      child: SudokuKeys(
        values: const [-1, 1, 2, 0],
        selectedValues: {_pairing ? -1 : _mark},
        digitKey: (value) =>
            Key(value == -1 ? 'diogen-pair' : 'diogen-mark-$value'),
        onErase: null,
        onPaint: (_) {},
        onDigit: (value) => setState(() {
          _pairing = value == -1 ? !_pairing : false;
          if (value >= 0) _mark = value;
          _selected = -1;
        }),
        icon: (value) => switch (value) {
          -1 => Tooltip(
            message: L.t('diogenPair'),
            child: SizedBox(
              width: 32,
              height: 17,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Row(
                  children: [
                    for (final (sign, charge) in [
                      ('+', MagnetPolePalette.positive),
                      ('−', MagnetPolePalette.negative),
                    ])
                      Expanded(
                        child: ColoredBox(
                          color: charge,
                          child: Center(
                            child: Text(
                              sign,
                              style: const TextStyle(
                                color: MagnetPolePalette.signInk,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          1 => _poleChip(1, '+'),
          2 => _poleChip(2, '−'),
          _ => const Icon(Icons.close_rounded),
        },
      ),
    ),
  );

  Widget _choice(int mark, String label, {Widget? pictogram}) => ChoiceChip(
    key: Key('diogen-mark-$mark'),
    label: pictogram ?? Text(label),
    tooltip: pictogram == null ? null : label,
    selected: _mark == mark && !_pairing,
    onSelected: (_) => setState(() {
      _mark = mark;
      _pairing = false;
      _selected = -1;
    }),
  );
}
