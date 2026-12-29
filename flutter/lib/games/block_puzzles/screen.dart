import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/game_colors.dart';
import '../../shell/app_haptics.dart';
import '../../shell/aux_action.dart';
import '../../shell/daily_calendar.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail_checkpoint.dart';
import 'board.dart';
import 'challenges.dart';
import 'daily.dart';

String _name(BlockMode mode) => L.t('blockMode_${mode.name}');

class BlockPuzzlesScreen extends StatefulWidget {
  const BlockPuzzlesScreen({super.key, required this.state, this.initialMode});
  final SharedState state;
  final BlockMode? initialMode;
  @override
  State<BlockPuzzlesScreen> createState() => _BlockPuzzlesScreenState();
}

class _BlockPuzzlesScreenState extends State<BlockPuzzlesScreen> {
  late final _feedback = AnswerFeedback(widget.state);
  late final _haptics = AppHaptics(widget.state);
  late final _guest = GamePreset.isTransit || GamePreset.isWarmup;
  late final _trail = TrailCheckpoint.current(
    widget.state,
    host: 'sorting_hub_trail',
  );
  late final _ladder = LevelLadder(
    gameId: _mode.gameId,
    store: SharedLevelStore(widget.state),
    onEarnedVictoryCue: _feedback.victory,
    maxLevel: _mode.ranked
        ? _bank.length
        : _isDaily ? 1 : BlockMode.scoreGoals.length,
  );
  late final BlockMode _mode;
  late final _dailyStore = BlockDailyStore(widget.state);
  late final _bank = blockLevelBank(_mode);
  BlockDailyRound? _daily;
  bool _dailyDone = false;
  bool _dailySaveError = false;
  Timer? _midnight;
  BlockBoard? _board;
  var _level = 1;
  int? _selected;
  int _orientation = 0;
  BlockCell? _hover;
  Set<BlockCell> _flash = const {};
  GameTimer? _animation;
  Future<void> _writes = Future.value();
  bool _playing = false, _settled = false, _counted = false, _finishing = false;

  bool get _ranked => !_isDaily;
  bool get _authored => _mode.authored;
  bool get _isDaily => _mode == BlockMode.daily;
  BlockChallenge get _task => _daily?.task ?? _bank[_level - 1];
  ResumeStore _resume(BlockMode mode) =>
      ResumeStore(widget.state, mode.gameId, 1);
  String _record(BlockMode mode) =>
      SharedState.gamePreferenceKey('${mode.gameId}_record');
  int get _best => int.tryParse(widget.state.get(_record(_mode)) ?? '') ?? 0;
  bool get _won => _dailyDone || (_authored
      ? _task.won(_board!)
      : _board!.score >= _mode.scoreGoal(_level));
  bool get _over =>
      _won || (_authored ? _task.finished(_board!) : !_board!.hasMove);
  bool get _newDailyAvailable =>
      _daily != null && _daily!.day != BlockDailyRound.dayOf(currentPuzzleDay());

  @override
  void initState() {
    super.initState();
    final requested =
        widget.initialMode ??
        BlockMode.values
            .where((mode) => mode.name == GamePreset.str('mode'))
            .firstOrNull ??
        BlockMode.classic;
    _mode = requested;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_load());
    });
  }

  Future<void> _load() async {
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      _start(restore: true);
      _playing = _guest || GamePreset.autostart;
    });
    if (_isDaily) {
      _updateDailyAtMidnight();
      if (_playing && !_dailyDone && !_guest) _persist();
    }
  }

  void _updateDailyAtMidnight() {
    _midnight = nextPuzzleDay(() {
      if (!mounted) return;
      setState(() {});
      _updateDailyAtMidnight();
    });
  }

  void _deselect() {
    _selected = null;
    _orientation = 0;
    _hover = null;
  }

  void _select(int slot) {
    if (_selected != slot) _orientation = 0;
    _selected = slot;
  }

  void _start({bool restore = false}) {
    _animation?.cancel();
    _feedback.clear();
    _deselect();
    _flash = const {};
    _settled = _counted = _finishing = false;
    LessonUsed.reset();
    if (_isDaily) {
      _dailySaveError = false;
      final now = currentPuzzleDay();
      final round = _guest
          ? BlockDailyRound.today(now)
          : restore
          ? _dailyStore.open(now)
          : _daily != null && !_dailyDone && !_over
          ? _daily!.withBoard(_daily!.task.start(BlockMode.daily))
          : BlockDailyRound.today(now);
      _daily = round;
      _dailyDone = !_guest && _dailyStore.completed(round.day);
      _board = round.board;
      if (_guest && restore) {
        final draft = BlockDailyRound.restore(_trail?.read());
        if (draft != null) {
          _daily = draft;
          _board = draft.board;
        }
      }
      return;
    }
    if (_ranked) {
      _ladder.startIndependentAttempt();
      _level =
          (GamePreset.isPreset
                  ? GamePreset.num('lvl', _ladder.level)
                  : _ladder.level)
              .clamp(1, _ladder.maxLevel);
    }
    final saved = !restore
        ? null
        : _guest
        ? _trail?.read()
        : _resume(_mode).peek();
    _board = saved?['level'] == _level
        ? BlockBoard.restore(_mode, saved?['board'])
        : null;
    _board ??= _authored
        ? _task.start(_mode)
        : BlockBoard.endless(
            _mode,
            3421 + (_level - 1) * 7919,
          );
  }

  void _persist() {
    if (_isDaily) {
      final round = _daily!.withBoard(_board!);
      if (_guest) {
        unawaited(_trail?.save(round.toJson()));
        return;
      }
      _writes = _writes
          .then((_) async {
            final credited = await _dailyStore.save(round);
            if (!mounted || !round.task.won(round.board)) return;
            if (credited && !_dailyDone && !LessonUsed.inRound) {
              _feedback.victory();
            }
            setState(() {
              _dailyDone = credited || _dailyStore.completed(round.day);
              _finishing = false;
            });
          })
          .catchError((Object error) {
            debugPrint('Daily block draft write failed: ${error.runtimeType}');
            if (mounted) {
              setState(() {
                _dailySaveError = true;
                _finishing = false;
              });
            }
          });
      return;
    }
    final snapshot = {'level': _level, 'board': _board!.toJson()};
    if (_guest) {
      unawaited(_trail?.save(snapshot));
      return;
    }
    final mode = _mode;
    final state = widget.state;
    final score = _board!.score;
    final resume = _resume(mode);
    final clear = _ranked && _over;
    _writes = _writes
        .then((_) async {
          if (clear) {
            await resume.clear();
          } else {
            await resume.save(snapshot);
          }
          if (!mode.authored &&
              score > (int.tryParse(state.get(_record(mode)) ?? '') ?? 0)) {
            await state.set(_record(mode), '$score');
            if (mounted) setState(() {});
          }
        })
        .catchError((Object error) {
          debugPrint('Block draft write failed: ${error.runtimeType}');
        });
  }

  Future<void> _finishChallenge() async {
    final score = _board!.score;
    final won = _won;
    final counted = won
        ? await _ladder.win(score: score, stars: 3)
        : await _ladder.fail(score: score, advance: false).then((_) => false);
    if (won) await _trail?.clear();
    if (!mounted) return;
    setState(() {
      _counted = counted;
      _settled = true;
      _finishing = false;
    });
  }

  void _play(int slot, BlockCell anchor) {
    if (_finishing || _over) return;
    final board = _board!;
    final orientation = slot == _selected ? _orientation : 0;
    final placed = board.footprint(slot, anchor, orientation: orientation);
    if (placed == null) {
      unawaited(_feedback.show('block', null, right: false));
      return;
    }
    final next = _authored
        ? _task.play(board, slot, anchor, orientation: orientation)!
        : board.play(slot, anchor)!;
    final cleared = board.clearing(placed);
    setState(() {
      _board = next;
      _deselect();
      _flash = cleared.cells;
    });
    _animation?.cancel();
    if (cleared.groups > 0) {
      unawaited(_feedback.show('block', 'block'));
      _animation = gameTimeout(
        Duration(milliseconds: _mode == BlockMode.squares ? 350 : 210),
        () {
          if (mounted) setState(() => _flash = const {});
        },
      );
    } else {
      unawaited(_haptics.hit());
    }
    if (_isDaily && _won && !_guest) {
      _finishing = true;
      _persist();
    } else if ((_ranked || _guest) && _over) {
      _finishing = true;
      if (!_guest) _persist();
      unawaited(_finishChallenge());
    } else {
      _persist();
    }
  }

  void _restart() {
    if (_finishing || (_isDaily && _won && !_newDailyAvailable)) return;
    setState(_start);
    if (!_dailyDone) _persist();
  }

  @override
  void dispose() {
    _animation?.cancel();
    _midnight?.cancel();
    unawaited(_feedback.dispose());
    super.dispose();
  }

  void _lesson() {
    final zone = _mode == BlockMode.squares;
    final turning = _mode == BlockMode.rotate;
    final demonstration = switch (_mode) {
      BlockMode.rotate => blockRotationChallenges.first,
      BlockMode.daily => blockDailyV1.first,
      BlockMode.challenge => blockChallenges[_level >= 11 ? 10 : 0],
      _ => null,
    };
    final start =
        demonstration?.start(_mode) ??
        BlockBoard(
          mode: _mode,
          seed: 23,
          tray: const [0, 1, 2],
          occupied: {
            if (zone)
              for (var i = 0; i < 8; i++) Point(i % 3, i ~/ 3)
            else
              for (var i = 0; i < _mode.size - 1; i++) Point(i, 4),
          },
        );
    final move =
        demonstration?.solution.first ??
        (slot: 0, anchor: zone ? const Point(2, 2) : Point(_mode.size - 1, 4));
    final orientation = demonstration?.solutionOrientations[0] ?? 0;
    final placed = start.footprint(
      move.slot,
      move.anchor,
      orientation: orientation,
    )!;
    final clear = start.clearing(placed);
    final after = start.play(move.slot, move.anchor, orientation: orientation)!;
    final placedBoard = BlockBoard(
      mode: start.mode,
      occupied: {...start.occupied, ...placed},
      tray: start.tray,
      seed: start.seed,
      marks: start.marks,
      obstacles: start.obstacles,
    );
    if (_ranked) LessonUsed.mark();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: _name(_mode),
          rule: L.t('blockRule_${_mode.name}'),
          steps: [
            LessonStep(
              text: L.t(
                start.obstacles.isEmpty
                    ? 'blockTeachBefore'
                    : 'blockTeachObstacle',
              ),
            ),
            LessonStep(
              text: L.t(
                turning
                    ? 'blockTeachRotate'
                    : zone
                    ? 'blockTeachRegion'
                    : 'blockTeachLine',
              ),
            ),
            LessonStep(
              text: L.t(
                demonstration != null && !turning && start.obstacles.isEmpty
                    ? 'blockTeachGoal'
                    : 'blockTeachAfter',
              ),
            ),
          ],
          board: (context, side, shown) {
            final stage = shown.clamp(0, 2);
            final grid = _BlockGrid(
              board: stage >= 2
                  ? after
                  : stage == 1
                  ? placedBoard
                  : start,
              shape: stage < 2 && (!turning || stage == 1) ? placed : const {},
              clear: stage == 1 ? clear.cells : const {},
            );
            return SizedBox.square(
              dimension: side,
              child: turning
                  ? Column(
                      children: [
                        Expanded(
                          child: Center(
                            child: AspectRatio(aspectRatio: 1, child: grid),
                          ),
                        ),
                        if (stage < 2)
                          _Piece(
                            shape: start.tray[move.slot]!,
                            color: BlockMaterialPalette.challengePieces.first,
                            orientation: stage == 0 ? 0 : orientation,
                          ),
                      ],
                    )
                  : grid,
            );
          },
        ),
      ),
    );
  }

  String _goal(BlockBoard board) {
    final task = _task;
    final goals = [
      if (task.groups > 0)
        L.f('blockGroupsGoal', {
          'n': '${board.maxGroups}',
          'target': '${task.groups}',
        }),
      if (task.series > 0)
        L.f('blockSeriesGoal', {
          'n': '${board.bestSeries}',
          'target': '${task.series}',
        }),
      if (task.marks.isNotEmpty)
        L.f('blockMarksLeft', {'n': '${board.marks.length}'}),
      if (task.lines > 0)
        L.f('blockLinesLeft', {'n': '${max(0, task.lines - board.cleared)}'}),
      L.f('blockMovesLeft', {'n': '${max(0, task.limit - board.moves)}'}),
    ];
    return goals.join('  ·  ');
  }

  Widget _setup() => GameShell(
    title: L.t('blockPuzzles'),
    onLesson: _lesson,
    allowPause: false,
    levelMap: _ranked,
    setupLadder: _ranked ? _ladder : null,
    startAction: GameStartAction(
      key: const Key('block-start'),
      onTap: () {
        setState(() {
          if (_isDaily) _start(restore: true);
          _playing = true;
        });
        if (_isDaily && !_dailyDone) _persist();
      },
    ),
    field: (_, _) => CenteredGameField.list(
      padding: const EdgeInsets.all(16),
      children: [
        BlockPuzzlePreview(mode: _mode, level: _level, board: _daily?.board),
        const SizedBox(height: 12),
        Text(L.t('blockRule_${_mode.name}'), textAlign: TextAlign.center),
        TextButton.icon(
          onPressed: _lesson,
          icon: const Icon(Icons.school_outlined),
          label: Text(L.t('blockLesson')),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final board = _board;
    if (board == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!_playing) return _setup();
    final slot = _selected;
    final shape = slot == null || _hover == null
        ? null
        : board.footprint(slot, _hover!, orientation: _orientation);
    final preview = shape == null
        ? const <BlockCell>{}
        : board.clearing(shape).cells;
    final colors = Theme.of(context).colorScheme;
    final clearZones = _mode == BlockMode.squares;
    final squareField = clearZones || _mode == BlockMode.classic;
    final aspectRatio = squareField ? 1.0 : .76;
    final selectedShape = slot == null ? null : board.tray[slot];
    final canRotate =
        _mode == BlockMode.rotate &&
        selectedShape != null &&
        board.rotations > 0 &&
        blockOrientationCount(selectedShape) > 1 &&
        !_over;
    return GameShell(
      title: _name(_mode),
      levelMap: _ranked,
      onLesson: _lesson,
      pauseActions: [
        if (!_isDaily || !_won || _newDailyAvailable)
          PauseAction(
            label: L.t('restart'),
            icon: Icons.refresh,
            onPressed: _restart,
          ),
      ],
      hud: [
        HudItem(
          label: L.t('blockScore'),
          value: _authored ? '${board.score}' : '${board.score} / ${_mode.scoreGoal(_level)}',
          icon: Icons.stars_outlined,
        ),
        if (!_authored)
          HudItem(
            label: L.t('hud_best'),
            value: '$_best',
            icon: Icons.emoji_events_outlined,
          ),
        if (board.series > 1)
          HudItem(
            label: L.t('hud_streak'),
            value: '${board.series}',
            icon: Icons.bolt,
          ),
      ],
      auxRow: AuxBar(
        children: [
          if (_mode == BlockMode.rotate)
            AuxAction(
              key: const Key('block-rotate'),
              icon: Icons.rotate_right,
              label: L.t('diogenUiLogicalFleetRotate'),
              count: board.rotations,
              active: _orientation != 0,
              onPressed: canRotate
                  ? () => setState(() {
                      _orientation =
                          (_orientation + 1) %
                          blockOrientationCount(selectedShape);
                    })
                  : null,
            ),
          AuxAction(
            icon: Icons.close,
            label: L.t('blockCancel'),
            onPressed: slot == null ? null : () => setState(_deselect),
          ),
        ],
      ),
      toolbar: !_over
          ? null
          : _isDaily && _won && !_guest
          ? LevelResult.adapt(
              ReportOutcomeAdapter(
                layout: GameOutcomeLayout.inline,
                title: L.t(
                  _dailyDone
                      ? 'blockDailyWon'
                      : _dailySaveError
                      ? 'blockDailySaveError'
                      : 'blockDailySaving',
                ),
                goalMet: _dailyDone,
                awardStars: _dailyDone && !LessonUsed.inRound ? 3 : null,
                announceLoss: false,
                moreActions: [
                  if (_dailySaveError)
                    GameResultAction(
                      onTap: () {
                        setState(() {
                          _dailySaveError = false;
                          _finishing = true;
                        });
                        _persist();
                      },
                      icon: Icons.save_outlined,
                      label: L.t('retry'),
                    ),
                  if (_dailyDone && _newDailyAvailable)
                    GameResultAction(
                      onTap: _restart,
                      icon: Icons.today,
                      label: L.t('blockDailyToday'),
                    ),
                ],
              ),
            )
          : _won
          ? LevelResult.rankedRound(
              passed: true,
              countedWin: _counted,
              settled: _settled,
              playedLevel: _level,
              ladder: _ladder,
              layout: GameOutcomeLayout.inline,
              next: _restart,
            )
          : LevelResult.rankedRound(
              passed: false,
              countedWin: false,
              settled: _isDaily && !_guest || _settled,
              playedLevel: _level,
              ladder: _ladder,
              layout: GameOutcomeLayout.inline,
              next: _restart,
            ),
      field: (context, _) => Column(
        children: [
          if (_authored)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Column(
                children: [
                  if (_isDaily)
                    Text(
                      MaterialLocalizations.of(context)
                          .formatMediumDate(_daily!.date),
                    ),
                  if (!_dailyDone)
                    Text(
                      _goal(board),
                      key: const Key('block-goal'),
                      textAlign: TextAlign.center,
                    ),
                ],
              ),
            ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, area) {
                final boardWidth = min(
                  min(408.0, area.maxWidth - 24),
                  max(
                    228.0,
                    (area.maxHeight - (squareField ? 144 : 108)) * aspectRatio,
                  ),
                );
                final slotWidth = squareField ? (boardWidth - 24) / 3 : 74.0;
                final slotHeight = squareField
                    ? min(104.0, slotWidth + 8)
                    : 62.0;
                final boardCellSize = (boardWidth - 12) / board.size;
                return CenteredGameField.list(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: boardWidth),
                      child: AspectRatio(
                        key: const Key('block-playfield'),
                        aspectRatio: aspectRatio,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerHighest,
                            border: Border.all(color: colors.outlineVariant),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: _BlockGrid(
                                board: board,
                                shape: shape ?? const {},
                                clear: clearZones
                                    ? _flash
                                    : {...preview, ..._flash},
                                previewClear: clearZones ? preview : const {},
                                tap: _over
                                    ? null
                                    : (cell) {
                                        if (slot != null) _play(slot, cell);
                                      },
                                drag: _over
                                    ? null
                                    : (index, cell) => _play(index, cell),
                                hover: _over
                                    ? null
                                    : (index, cell) => setState(() {
                                        _select(index);
                                        _hover = cell;
                                      }),
                                point: _over
                                    ? null
                                    : (cell) => setState(() => _hover = cell),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Wrap(
                          spacing: 6,
                          alignment: WrapAlignment.center,
                          children: [
                            for (final (index, id) in board.tray.indexed)
                              if (id == null)
                                SizedBox(width: slotWidth, height: slotHeight)
                              else
                                Draggable<int>(
                                  data: index,
                                  maxSimultaneousDrags: _over ? 0 : 1,
                                  dragAnchorStrategy: pointerDragAnchorStrategy,
                                  onDragStarted: () =>
                                      setState(() => _select(index)),
                                  feedback: Material(
                                    type: MaterialType.transparency,
                                    child: squareField
                                        ? Transform.translate(
                                            offset: Offset(
                                              -boardCellSize / 2,
                                              -boardCellSize / 2,
                                            ),
                                            child: _Piece(
                                              shape: id,
                                              color: _trayColor(
                                                board,
                                                index,
                                              ).withValues(alpha: .86),
                                              width: boardCellSize * 5,
                                              height: boardCellSize * 5,
                                              maxUnit: boardCellSize,
                                              tight: true,
                                            ),
                                          )
                                        : _Piece(
                                            shape: id,
                                            color: _trayColor(board, index),
                                            orientation: slot == index
                                                ? _orientation
                                                : 0,
                                          ),
                                  ),
                                  onDragEnd: (_) {
                                    if (mounted) setState(_deselect);
                                  },
                                  child: OutlinedButton(
                                    key: ValueKey('block-piece-$index'),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: slot == index
                                          ? colors.primaryContainer
                                          : colors.surfaceContainerHighest,
                                      side: BorderSide(
                                        color: slot == index
                                            ? colors.primary
                                            : colors.outlineVariant,
                                        width: slot == index ? 2 : 1,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      padding: const EdgeInsets.all(4),
                                    ),
                                    onPressed: _over
                                        ? null
                                        : () => setState(() {
                                            _deselect();
                                            if (slot != index) _select(index);
                                          }),
                                    child: Semantics(
                                      label: L.f('blockPiece', {
                                        'n': '${index + 1}',
                                      }),
                                      child: _Piece(
                                        shape: id,
                                        orientation: slot == index
                                            ? _orientation
                                            : 0,
                                        color: _trayColor(board, index),
                                        width: slotWidth - 8,
                                        height: slotHeight - 8,
                                        maxUnit: squareField ? 26 : 14,
                                      ),
                                    ),
                                  ),
                                ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Piece extends StatelessWidget {
  const _Piece({
    required this.shape,
    required this.color,
    this.orientation = 0,
    this.width = 66,
    this.height = 54,
    this.maxUnit = 14,
    this.tight = false,
  });
  final int shape, orientation;
  final Color color;
  final double width, height, maxUnit;
  final bool tight;
  @override
  Widget build(BuildContext context) {
    final cells = blockOrientation(shape, orientation);
    final columns = cells.map((c) => c.x).reduce(max) + 1;
    final rows = cells.map((c) => c.y).reduce(max) + 1;
    final unit = min(maxUnit, min(width / columns, height / rows));
    return SizedBox(
      width: tight ? unit * columns : width,
      height: tight ? unit * rows : height,
      child: Center(
        child: SizedBox(
          width: unit * columns,
          height: unit * rows,
          child: Stack(
            children: [
              for (final c in cells)
                Positioned(
                  left: c.x * unit,
                  top: c.y * unit,
                  width: unit - 1,
                  height: unit - 1,
                  child: DecoratedBox(decoration: _blockFace(color)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}


Color _trayColor(BlockBoard board, int index) => board.mode == BlockMode.classic
    ? BlockMaterialPalette.classicPieces[board.colorForSlot(index)]
    : BlockMaterialPalette.challengePieces[index];


BoxDecoration _blockFace(Color color) => BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color.alphaBlend(Colors.white.withValues(alpha: .18), color),
      color,
    ],
  ),
  borderRadius: BorderRadius.circular(4),
  border: Border.all(color: Colors.black.withValues(alpha: .15)),
);

class _BlockGrid extends StatelessWidget {
  const _BlockGrid({
    required this.board,
    this.shape = const {},
    this.clear = const {},
    this.previewClear = const {},
    this.tap,
    this.drag,
    this.hover,
    this.point,
  });
  final BlockBoard board;
  final Set<BlockCell> shape, clear, previewClear;
  final ValueChanged<BlockCell>? tap;
  final void Function(int, BlockCell)? drag;
  final void Function(int, BlockCell?)? hover;
  final ValueChanged<BlockCell?>? point;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Column(
      children: [
        for (var y = 0; y < board.size; y++)
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var x = 0; x < board.size; x++)
                  Expanded(child: _cell(context, Point(x, y))),
              ],
            ),
          ),
      ],
    ),
  );

  Widget _cell(BuildContext context, BlockCell cell) {
    final colors = Theme.of(context).colorScheme;
    final marked = board.marks.contains(cell);
    final obstacle = board.obstacles.contains(cell);
    final filled = board.occupied.contains(cell);
    final clearing = clear.contains(cell), ghost = shape.contains(cell);
    final zone = board.mode == BlockMode.squares;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final alternate = ((cell.x ~/ 3) + (cell.y ~/ 3)).isOdd;
    final zoneTint = Color.alphaBlend(
      BlockMaterialPalette.boardWood.withValues(alpha: alternate ? .22 : .09),
      colors.surfaceContainerLow,
    );
    final gridLine = zone
        ? colors.onSurface.withValues(alpha: .22)
        : colors.outline;
    final divider = zone ? colors.onSurface.withValues(alpha: .48) : gridLine;
    final paint = board.painted[cell];
    final blockColor = zone
        ? dark
              ? BlockMaterialPalette.warmTargetLight
              : BlockMaterialPalette.warmTargetDark
        : paint == null
        ? BlockMaterialPalette.challengePieces.first
        : BlockMaterialPalette.classicPieces[paint];
    final previewing = previewClear.contains(cell);
    final accent = dark ? BlockMaterialPalette.clearInkOnDark : BlockMaterialPalette.clearInkOnLight;
    final zoneAccent = zone && (previewing || clearing);
    final edge = BorderSide(color: accent, width: 2);
    final softEdge = BorderSide(
      color: accent.withValues(alpha: .25),
      width: .4,
    );
    BorderSide outline(int dx, int dy) =>
        previewClear.contains(cell + Point(dx, dy)) ? softEdge : edge;
    final baseTile = Container(
      key: ValueKey('block-tile-${cell.x}-${cell.y}'),
      decoration: BoxDecoration(
        color: zone ? zoneTint : colors.surfaceContainerLowest,
        border: Border(
          top: BorderSide(
            color: zone && cell.y % 3 == 0 ? divider : gridLine,
            width: zone && cell.y % 3 == 0 ? 2 : .25,
          ),
          left: BorderSide(
            color: zone && cell.x % 3 == 0 ? divider : gridLine,
            width: zone && cell.x % 3 == 0 ? 2 : .25,
          ),
          bottom: BorderSide(
            color: gridLine,
            width: cell.y == board.size - 1 ? 1 : .25,
          ),
          right: BorderSide(
            color: gridLine,
            width: cell.x == board.size - 1 ? 1 : .25,
          ),
        ),
      ),
      child: obstacle
          ? FittedBox(
              fit: BoxFit.scaleDown,
              child: Icon(
                Icons.block,
                size: 20,
                color: colors.onSurfaceVariant,
              ),
            )
          : filled || ghost || (clearing && !zone)
          ? Padding(
              padding: const EdgeInsets.all(1.5),
              child: DecoratedBox(
                decoration: _blockFace(
                  ghost
                      ? colors.primaryContainer
                      : clearing
                      ? colors.tertiaryContainer
                      : blockColor,
                ),
                child: Center(
                  child: marked || ghost || clearing
                      ? Icon(
                          marked
                              ? Icons.radio_button_checked
                              : ghost
                              ? Icons.add
                              : Icons.close,
                          size: 13,
                          color: filled && !clearing && !ghost
                              ? Colors.white
                              : colors.onSurface,
                        )
                      : null,
                ),
              ),
            )
          : null,
    );
    final tile = zoneAccent
        ? Stack(
            fit: StackFit.expand,
            children: [
              baseTile,
              IgnorePointer(
                child: DecoratedBox(
                  key: ValueKey(
                    'block-${previewing ? 'clear-preview' : 'clear-flash'}-${cell.x}-${cell.y}',
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: clearing ? .62 : .27),
                    border: previewing
                        ? Border(
                            top: outline(0, -1),
                            bottom: outline(0, 1),
                            left: outline(-1, 0),
                            right: outline(1, 0),
                          )
                        : null,
                  ),
                ),
              ),
            ],
          )
        : baseTile;
    if (tap == null) return tile;
    return DragTarget<int>(
      onWillAcceptWithDetails: (data) => drag != null,
      onMove: (data) => hover?.call(data.data, cell),
      onLeave: (_) {
        if (point != null) point!(null);
      },
      onAcceptWithDetails: (data) => drag?.call(data.data, cell),
      builder: (context, _, _) => MouseRegion(
        onEnter: (_) => point?.call(cell),
        onExit: (_) => point?.call(null),
        child: Semantics(
          button: true,
          label: [
            L.f('pentoCell', {'x': '${cell.x + 1}', 'y': '${cell.y + 1}'}),
            if (obstacle) L.t('spatialMazeObstacle'),
          ].join(' · '),
          child: GestureDetector(
            key: ValueKey('block-cell-${cell.x}-${cell.y}'),
            behavior: HitTestBehavior.opaque,
            onTapDown: zone ? (_) => point?.call(cell) : null,
            onTapCancel: zone ? () => point?.call(null) : null,
            onTap: () => tap!(cell),
            child: tile,
          ),
        ),
      ),
    );
  }
}

/// Passive board for the catalogue entry. It never deals or writes a draft.
class BlockPuzzlePreview extends StatelessWidget {
  const BlockPuzzlePreview({
    super.key,
    this.mode = BlockMode.classic,
    this.level = 1,
    this.board,
  });

  final BlockMode mode;
  final int level;
  final BlockBoard? board;

  BlockBoard _sample() {
    if (mode == BlockMode.daily) {
      return BlockDailyRound.today(currentPuzzleDay()).board;
    }
    if (mode.ranked) return blockLevelBank(mode)[level - 1].start(mode);
    if (mode == BlockMode.classic) {
      final painted = <BlockCell, int>{
        Point(1, 5): 0,
        Point(2, 5): 0,
        Point(1, 6): 0,
        Point(2, 6): 0,
        Point(4, 4): 2,
        Point(5, 4): 2,
        Point(6, 4): 2,
        Point(6, 5): 2,
        Point(4, 6): 4,
        Point(5, 6): 4,
        Point(6, 6): 4,
      };
      return BlockBoard(
        mode: mode,
        seed: 0,
        tray: const [],
        occupied: painted.keys.toSet(),
        painted: painted,
      );
    }
    return BlockBoard(
      mode: mode,
      seed: 0,
      tray: const [],
      occupied: mode == BlockMode.squares
          ? {for (var i = 0; i < 8; i++) Point(i % 3 + 3, i ~/ 3 + 3)}
          : {
              for (var x = 1; x < 6; x++) Point(x, 5),
              const Point(4, 4),
              const Point(5, 4),
              const Point(6, 4),
              const Point(6, 5),
              const Point(6, 6),
              const Point(1, 6),
              const Point(2, 6),
            },
    );
  }

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 220, maxHeight: 220),
      child: AspectRatio(
        aspectRatio: 1,
        child: _BlockGrid(board: board ?? _sample()),
      ),
    ),
  );
}
