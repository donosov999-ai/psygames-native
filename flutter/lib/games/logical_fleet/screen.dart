import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/aurora_scope.dart';
import '../../shell/puzzle_cover_art.dart';

import '../../shell/game_shell.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_preset.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import '../chess_common/board.dart' show ChessPieceImage;
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../spatial_hub/spatial_hud.dart';
import '../sudoku/keypad.dart';
import 'deals.dart';
import 'model.dart';
import 'observer_board.dart';

class LogicalFleetScreen extends StatefulWidget {
  const LogicalFleetScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<LogicalFleetScreen> createState() => _LogicalFleetScreenState();
}

class _LogicalFleetScreenState extends State<LogicalFleetScreen> {
  FleetMode _mode = FleetMode.classic;
  late var _round = _read(_mode);
  late final _profile = widget.state.activeProfile;
  var _level = 0;
  var _ink = 1;
  FleetHeading? _heading;
  int? _photo;
  var _turns = 0;
  var _photoRejected = false;
  Future<void> _pending = Future.value();
  var _saveFailed = false;
  final _completed = <int>{};
  late final _hosted = GamePreset.isTransit || GamePreset.isWarmup;
  late final _levelStore = SharedLevelStore(widget.state);
  late final _ladder = LevelLadder(
    gameId: 'logical_fleet',
    store: _levelStore,
    maxLevel: fleetDeals(FleetMode.classic).length,
  );
  late final _classicCompletion = DiogenBoardCompletion(widget.state, _ladder);
  late final _completions = {FleetMode.classic: _classicCompletion};
  DiogenBoardCompletion get _completion => _completions[_mode]!;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadClassic());
  }

  Future<void> _loadClassic() async {
    await _ladder.load();
    if (!mounted) return;
    if (_hosted) {
      _loadLevel(GamePreset.num('lvl', _ladder.level));
    } else {
      // Keep the old profile-specific board and migrate only recorded classic
      // wins, without touching saves belonging to the other nine modes.
      final saved = _round;
      final wins = await _levelStore.readStars(_ladder.gameId);
      if (!mounted) return;
      final migrated = {
        ...wins,
        for (final completed in _completed)
          if (!wins.containsKey(completed + 1)) completed + 1: 1,
      };
      if (migrated.length != wins.length) {
        await _levelStore.writeStars(_ladder.gameId, migrated);
      }
      if (!mounted) return;
      final unlocked = _completed
          .fold(_level + 1, (n, i) => i + 2 > n ? i + 2 : n)
          .clamp(1, _ladder.maxLevel);
      if (unlocked > _ladder.best) await _ladder.setLevel(unlocked);
      if (!mounted) return;
      if (saved.solved && _ladder.level > _level + 1) {
        _loadLevel(_ladder.level);
      } else {
        _ladder.restoreAttemptLevel(_level + 1);
      }
    }
    if (mounted) setState(() => _ready = true);
  }

  void _loadLevel(int level) {
    final deals = fleetDeals(_mode);
    _level = level.clamp(1, deals.length) - 1;
    _round = FleetRound(deals[_level]);
    _heading = null;
    _ink = 1;
    _clearPhoto();
    _completion.reset();
  }

  void _startClassic(int level) {
    setState(() => _loadLevel(level));
    _store();
  }

  @override
  void dispose() {
    for (final completion in _completions.values) {
      completion.dispose();
    }
    super.dispose();
  }

  String _key(FleetMode mode, {bool legacy = false}) =>
      'psygames_logical_fleet_v1_${legacy ? _profile : SharedState.progressProfile(_profile)}_${mode.id}';

  FleetRound _read(FleetMode mode) {
    final deals = fleetDeals(mode);
    _level = 0;
    final raw =
        widget.state.get(_key(mode)) ??
        widget.state.get(_key(mode, legacy: true));
    _completed.clear();
    if (raw != null) {
      try {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        _level = (data['level'] as int).clamp(0, deals.length - 1);
        _completed.addAll(
          (data['completed'] as List).whereType<int>().where(
            (i) => i >= 0 && i < deals.length,
          ),
        );
        final savedPhotos = <int, PhotoPlacement>{};
        if (data['photos'] case final List photos) {
          for (final value in photos) {
            if (value case [
              final int id,
              final int row,
              final int column,
              final int turns,
            ]) {
              savedPhotos[id] = (
                origin: (row: row, column: column),
                turns: turns,
              );
            }
          }
        }
        final directions = <FleetCell, FleetHeading>{};
        if (data['directions'] case final List savedDirections) {
          for (final value in savedDirections) {
            if (value
                case [final int row, final int column, final int direction]
                when direction >= 0 && direction < FleetHeading.values.length) {
              directions[(row: row, column: column)] =
                  FleetHeading.values[direction];
            }
          }
        }
        final observedShips = <ObservedShip>[];
        if (data['observedShips'] case final List encoded) {
          for (final value in encoded) {
            if (value
                case [
                  final int row,
                  final int column,
                  final int heading,
                  final int length,
                ]
                when heading >= 0 &&
                    heading < FleetHeading.values.length &&
                    length >= 1 &&
                    length <= 4) {
              observedShips.add(
                ObservedShip(
                  (row: row, column: column),
                  FleetHeading.values[heading],
                  length,
                ),
              );
            }
          }
        }
        return FleetRound(
          deals[_level],
          saved: (data['cells'] as List).cast<int>(),
          photos: savedPhotos,
          directions: directions,
          observedShips: observedShips,
        );
      } on Object {
        _level = 0;
        _completed.clear();
      }
    }
    return FleetRound(deals.first);
  }

  void _store() {
    if (_hosted) return;
    final key = _key(_mode);
    final state = widget.state;
    final value = jsonEncode({
      'level': _level,
      'cells': _round.cells,
      'completed': _completed.toList(),
      if (_round.observerFleet case final fleet?)
        'observedShips': [
          for (final ship in fleet.ships)
            [
              ship.origin.row,
              ship.origin.column,
              ship.heading.index,
              ship.length,
            ],
        ],
      if (_mode == FleetMode.aiming)
        'directions': [
          for (final entry in _round.directions.entries)
            [entry.key.row, entry.key.column, entry.value.index],
        ],
      if (_round.puzzle.photos.isNotEmpty)
        'photos': [
          for (final entry in _round.photoPlacements.entries)
            [
              entry.key,
              entry.value.origin.row,
              entry.value.origin.column,
              entry.value.turns,
            ],
        ],
    });
    _pending = _pending.then((_) async {
      try {
        await state.set(key, value);
        if (mounted && _saveFailed) setState(() => _saveFailed = false);
      } on Object {
        if (mounted && !_saveFailed) setState(() => _saveFailed = true);
      }
    });
    unawaited(_pending);
  }

  Future<void> _choose(FleetMode mode) async {
    if (mode == _mode || !_ready) return;
    // Preserve the current mode's in-memory board even if a disk write is queued.
    _modeBoards[_mode] = (
      round: _round,
      level: _level,
      completed: {..._completed},
    );
    final cached = _modeBoards[mode];
    _mode = mode;
    _ink = 1;
    _heading = null;
    _clearPhoto();
    if (cached == null) {
      _round = _read(mode);
    } else {
      _round = cached.round;
      _level = cached.level;
      _completed
        ..clear()
        ..addAll(cached.completed);
    }
    setState(() => _ready = false);
    final completion = _completions[mode] ??= DiogenBoardCompletion(
      widget.state,
      LevelLadder(
        gameId: 'logical_fleet_${mode.id}',
        store: _levelStore,
        maxLevel: fleetDeals(mode).length,
      ),
    );
    final ladder = completion.ladder;
    await ladder.load(useGamePreset: false);
    if (!mounted) return;
    final stars = await _levelStore.readStars(ladder.gameId);
    final migrated = {
      ...stars,
      for (final level in _completed)
        if (!stars.containsKey(level + 1)) level + 1: 1,
    };
    if (migrated.length != stars.length) {
      await _levelStore.writeStars(ladder.gameId, migrated);
    }
    final unlocked = _completed
        .fold(_level + 1, (n, i) => i + 2 > n ? i + 2 : n)
        .clamp(1, ladder.maxLevel);
    if (unlocked > ladder.best) await ladder.setLevel(unlocked);
    if (!mounted) return;
    completion.reset();
    if (_round.solved) {
      completion.restoreInlineWin(_level + 1, migrated[_level + 1] ?? 1);
    } else {
      ladder.restoreAttemptLevel(_level + 1);
    }
    setState(() => _ready = true);
  }

  final _modeBoards =
      <FleetMode, ({FleetRound round, int level, Set<int> completed})>{};

  String _title(FleetMode mode) => switch (mode) {
    FleetMode.classic => L.t('classicLabel'),
    FleetMode.doubleFleet => L.t('diogenUiLogicalFleetTwoFleets'),
    FleetMode.colored => L.t('diogenUiLogicalFleetColoredShips'),
    FleetMode.japanese => L.t('diogenUiLogicalFleetWaterRuns'),
    FleetMode.boarding => L.t('diogenUiLogicalFleetBoarding'),
    FleetMode.distance => L.t('spatialPointDistances'),
    FleetMode.aiming => L.t('diogenUiLogicalFleetAimingShips'),
    FleetMode.reconstruction => L.t('diogenUiLogicalFleetFleetPhotos'),
    FleetMode.chess => L.t('diogenUiLogicalFleetChessFleet'),
    FleetMode.observers => L.t('diogenUiLogicalFleetObservers'),
  };

  String _rules(FleetMode mode) => switch (mode) {
    FleetMode.classic => L.t('diogenUiLogicalFleetEdgeCluesCountShipSegments'),
    FleetMode.doubleFleet => L.t('diogenUiLogicalFleetEachClueCountsFleetsA'),
    FleetMode.colored => L.t('diogenUiLogicalFleetLengthThreeShipsMayBe'),
    FleetMode.japanese => L.t('diogenUiLogicalFleetEdgeCluesGiveLengthsOf'),
    FleetMode.boarding => L.t('diogenUiLogicalFleetShipsOfTheSameFleet'),
    FleetMode.distance => L.t('diogenUiLogicalFleetEachClueHasExactlyOne'),
    FleetMode.aiming => L.t('diogenUiLogicalFleetPlaceTheShipsAndSet'),
    FleetMode.observers => L.t('diogenUiLogicalFleetPlaceTheFleetOnGrid'),
    FleetMode.chess => L.t(
      'diogenUiLogicalFleetShipsCannotTouchEvenDiagonally',
    ),
    FleetMode.reconstruction => L.t('diogenUiLogicalFleetPickAPhotoAndTap'),
  };

  String _pieceName(FleetChessPiece piece) => switch (piece) {
    FleetChessPiece.king => L.t('diogenUiLogicalFleetKing'),
    FleetChessPiece.queen => L.t('diogenUiLogicalFleetQueen'),
    FleetChessPiece.rook => L.t('diogenUiLogicalFleetRook'),
    FleetChessPiece.bishop => L.t('diogenUiLogicalFleetBishop'),
    FleetChessPiece.knight => L.t('cosName_avatar_knight'),
  };

  Widget _piece(FleetChessPiece piece, double size) => Semantics(
    label: _pieceName(piece),
    child: ChessPieceImage(
      size: size,
      white: true,
      type: switch (piece) {
        FleetChessPiece.king => 'K',
        FleetChessPiece.queen => 'Q',
        FleetChessPiece.rook => 'R',
        FleetChessPiece.bishop => 'B',
        FleetChessPiece.knight => 'N',
      },
    ),
  );

  Widget _chessPalette() => Wrap(
    alignment: WrapAlignment.center,
    spacing: 6,
    children: [
      for (final piece in FleetChessPiece.values)
        Tooltip(
          message: _pieceName(piece),
          child: ChoiceChip(
            key: ValueKey('fleet-chess-${piece.name}'),
            label: _piece(piece, 23),
            selected: _ink == piece.ink,
            onSelected: (_) => setState(() => _ink = piece.ink),
          ),
        ),
    ],
  );

  void _restart() {
    _completion.ladder.restoreAttemptLevel(_level + 1);
    _startClassic(_level + 1);
  }

  Future<void> _playLevel(int level) async {
    final completion = _completion;
    await completion.ladder.pick(level);
    if (mounted && _completion == completion) _startClassic(level);
  }

  void _playNext() {
    final next = (_level + 2).clamp(1, _completion.ladder.maxLevel);
    unawaited(_playLevel(next));
  }

  void _paint(FleetCell cell) {
    if (_round.solved) return;
    setState(() {
      if (_heading case final direction?) {
        _round.point(cell, direction);
      } else {
        _round.mark(cell, _ink);
      }
      if (_round.solved) _completed.add(_level);
    });
    _roundChanged();
  }

  void _roundChanged() {
    _store();
    _completion.editAccepted();
    if (!_round.solved) return;
    if (_mode == FleetMode.classic) {
      unawaited(_classicWin(_round));
    } else {
      final completion = _completion;
      unawaited(
        completion.saveInlineWin(stars: 3).then((_) {
          if (mounted && _ready && _completion == completion) setState(() {});
        }),
      );
    }
  }

  Future<void> _classicWin(FleetRound played) async {
    final next = await _classicCompletion.win(context);
    if (!mounted || !next || _mode != FleetMode.classic || _round != played) {
      return;
    }
    _startClassic(_ladder.level);
  }

  NativeSpatialLesson _classicLesson() {
    final puzzle = FleetPuzzle(
      mode: FleetMode.classic,
      side: 4,
      authored: [FleetShip.line(1, 0, 0, 2), FleetShip.line(1, 3, 3, 1)],
    );
    SpatialLessonFrame frame(String explanation, List<FleetCell> water) {
      final example = FleetRound(puzzle)
        ..mark((row: 0, column: 0), 1)
        ..mark((row: 0, column: 1), 1);
      for (final cell in water) {
        example.mark(cell, example.water);
      }
      return (
        explanation: explanation,
        field: (context, side) => FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: side,
            child: _grid(
              context,
              round: example,
              done: true,
              attacked: const {},
            ),
          ),
        ),
      );
    }

    return NativeSpatialLesson([
      frame(L.t('diogenFleetLessonRow'), const []),
      frame(L.t('diogenFleetLessonWater'), const [
        (row: 1, column: 0),
        (row: 1, column: 1),
        (row: 1, column: 2),
      ]),
    ]);
  }

  void _clearPhoto() {
    _photo = null;
    _turns = 0;
    _photoRejected = false;
  }

  void _photoTap(FleetCell cell) {
    if (_round.solved) return;
    setState(() {
      if (_photo case final photo?) {
        if (_round.placePhoto(photo, cell, _turns)) {
          _clearPhoto();
        } else {
          _photoRejected = true;
        }
      } else if (_round.photoAt(cell) case final existing?) {
        _round.removePhoto(existing);
        _photo = existing;
        _photoRejected = false;
      }
      if (_round.solved) _completed.add(_level);
    });
    if (_photoRejected) {
      unawaited(_completion.rejectBoard());
    } else {
      _roundChanged();
    }
  }

  Widget _photoPicker() {
    final photos = _round.puzzle.photos;
    final selected = _photo == null ? null : photos[_photo!];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final (i, photo) in photos.indexed)
              ChoiceChip(
                key: ValueKey('fleet-photo-${photo.label}'),
                label: Text(photo.label),
                selected: _photo == i,
                onSelected:
                    _round.photoPlacements.containsKey(i) || _round.solved
                    ? null
                    : (chosen) => setState(() {
                        _clearPhoto();
                        if (chosen) _photo = i;
                      }),
              ),
          ],
        ),
        if (selected != null) ...[
          Row(
            children: [
              _photoPreview(selected),
              const SizedBox(width: 8),
              Flexible(
                child: OutlinedButton.icon(
                  key: const Key('fleet-rotate-photo'),
                  icon: const Icon(Icons.rotate_right),
                  onPressed: selected.fixedOrientation
                      ? null
                      : () => setState(() {
                          _turns = (_turns + 1) % 4;
                          _photoRejected = false;
                        }),
                  label: Text(L.t('diogenUiLogicalFleetRotate')),
                ),
              ),
            ],
          ),
          if (_photoRejected)
            Text(L.t('diogenUiLogicalFleetThePhotoDoesNotFit')),
        ] else if (_round.photoPlacements.isNotEmpty && !_round.solved)
          Text(L.t('diogenUiLogicalFleetTapAPlacedPhotoTo')),
      ],
    );
  }

  Widget _photoPreview(FleetPhoto photo) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      key: const Key('fleet-photo-preview'),
      children: [
        for (final row in photo.atTurns(_turns))
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final value in row.split(''))
                Container(
                  width: 21,
                  height: 21,
                  margin: const EdgeInsets.all(1),
                  color: value == '1'
                      ? colors.primaryContainer
                      : colors.surfaceContainerHighest,
                  alignment: Alignment.center,
                  child: Text(value == '1' ? '●' : '·'),
                ),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _ready,
    rule: _rules(FleetMode.classic),
    prepare: _startClassic,
    game: _game(context),
    nativeLesson: _classicLesson,
  );

  GameShell _game(BuildContext context) {
    if (!_ready) {
      return GameShell(
        title: L.t('logicalFleet'),
        field: (_, _) => const Center(child: CircularProgressIndicator()),
      );
    }
    final round = _round;
    final puzzle = round.puzzle;
    final deals = fleetDeals(_mode);
    final done = round.solved;
    final boarding = _mode == FleetMode.boarding;
    final classic = _mode == FleetMode.classic;
    final seaBoard = classic || boarding;
    final chessGoal = puzzle.chessGoal;
    final positions = chessGoal == null
        ? const <FleetCell, int>{}
        : round.positions;
    final attacked = chessGoal == null
        ? const <FleetCell>{}
        : puzzle.attacked(positions);
    return GameShell(
      title: classic ? L.t('logicalFleet') : _title(_mode),
      hud: [spatialLevelHud(_level, deals.length)],
      onRules: () => showGameRules(
        context,
        title: classic ? L.t('logicalFleet') : _title(_mode),
        ruleText: _rules(_mode),
      ),
      levelMap: !_hosted,
      playLevel: _hosted ? null : _playLevel,
      toolbar: _mode == FleetMode.classic && done && _hosted
          ? _classicCompletion.guestResult(context)
          : _completion.inlineResult(context, playNext: _playNext) ??
                (seaBoard && !done
                    ? _seaKeys(round, boarding: boarding)
                    : null),
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: _restart,
        ),
      ],
      field: (context, height) => CenteredGameField.list(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        padding: const EdgeInsets.all(12),
        children: [
          if (!_hosted)
            DropdownButton<FleetMode>(
              isExpanded: true,
              value: _mode,
              items: [
                for (final mode in FleetMode.values)
                  DropdownMenuItem(
                    value: mode,
                    child: PuzzleCoverLabel(mode.id, _title(mode)),
                  ),
              ],
              onChanged: (mode) {
                if (mode != null) unawaited(_choose(mode));
              },
            ),
          if (chessGoal != null)
            Text(
              '${chessGoal == FleetChessGoal.minimum ? (L.t('diogenUiLogicalFleetMinimum')) : (L.t('diogenUiLogicalFleetMaximum'))}'
              ' · ${L.t('diogenUiLogicalFleetPieces')}: '
              '${positions.values.where((ink) => FleetChessPiece.fromInk(ink) != null).length}/${chessGoal.pieces}',
              key: const Key('fleet-chess-goal'),
            ),
          const SizedBox(height: 8),
          if (round.observerFleet == null)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 4,
              children: [
                for (final (i, lengths) in puzzle.fleets.indexed)
                  Builder(
                    builder: (context) {
                      final palette = GamePlaySurface.boardOf(context);
                      return DecoratedBox(
                        decoration: BoxDecoration(
                          color: seaBoard
                              ? _seaHull(palette, i + 1)
                              : _shipFill(i + 1, palette),
                          border: Border.all(color: palette.boardLine),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: Text(
                            '${String.fromCharCode(65 + i)}: ${lengths.reversed.join(' · ')}',
                            style: TextStyle(
                              color: seaBoard
                                  ? palette.onStrong
                                  : palette.onCell,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          const SizedBox(height: 8),
          if (round.observerFleet case final fleet?)
            ObserverFleetBoard(
              fleet: fleet,
              maxBoardWidth: (height - (height < 460 ? 205 : 155)).clamp(
                fleet.puzzle.side * 27.0,
                420.0,
              ),
              onChanged: () {
                setState(() {
                  if (round.solved) _completed.add(_level);
                });
                _roundChanged();
              },
            )
          else
            Directionality(
              textDirection: TextDirection.ltr,
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: (height - (_mode == FleetMode.aiming ? 200 : 156))
                        .clamp(round.puzzle.side * 32.0, 520.0),
                  ),
                  child: _grid(
                    context,
                    round: round,
                    done: done,
                    attacked: attacked,
                  ),
                ),
              ),
            ),
          if (chessGoal != null) _chessPalette(),
          if (puzzle.photos.isNotEmpty)
            _photoPicker()
          else if (round.observerFleet == null && !seaBoard)
            Wrap(
              spacing: 8,
              children: [
                for (var color = 1; color <= puzzle.fleets.length; color++)
                  ChoiceChip(
                    label: Text(
                      chessGoal != null
                          ? (L.t('diogenUiLogicalFleetShip'))
                          : '${L.t('subFleet')} ${String.fromCharCode(64 + color)}',
                    ),
                    selected: _heading == null && _ink == color,
                    onSelected: (_) => setState(() {
                      _ink = color;
                      _heading = null;
                    }),
                  ),
                if (chessGoal == null)
                  ChoiceChip(
                    label: Text(L.t('diogenUiLogicalFleetWater')),
                    selected: _heading == null && _ink == round.water,
                    onSelected: (_) => setState(() {
                      _ink = round.water;
                      _heading = null;
                    }),
                  ),
                ChoiceChip(
                  label: Text(L.t('a11yErase')),
                  selected: _heading == null && _ink == 0,
                  onSelected: (_) => setState(() {
                    _ink = 0;
                    _heading = null;
                  }),
                ),
              ],
            ),
          if (_mode == FleetMode.aiming)
            Wrap(
              spacing: 8,
              children: [
                for (final direction in FleetHeading.values)
                  ChoiceChip(
                    key: ValueKey('fleet-heading-${direction.name}'),
                    label: Text(direction.symbol),
                    selected: _heading == direction,
                    onSelected: (selected) =>
                        setState(() => _heading = selected ? direction : null),
                  ),
              ],
            ),
          if (_saveFailed)
            Text(L.t('diogenUiLogicalFleetCouldNotSaveThePuzzle')),
          if (done && _mode != FleetMode.classic)
            Text(
              L.f('diogenUiLogicalFleetFleetFound', {
                'v0': '${_completed.length}',
                'v1': '${deals.length}',
              }),
            ),
        ],
      ),
    );
  }

  Widget _grid(
    BuildContext context, {
    required FleetRound round,
    required bool done,
    required Set<FleetCell> attacked,
  }) {
    final puzzle = round.puzzle;
    final colors = GamePlaySurface.boardOf(context);
    final hasEdge =
        puzzle.mode != FleetMode.distance && puzzle.chessGoal == null;
    Widget clue(int index, double side, {required bool column}) {
      final values = puzzle.clue(index, column: column);
      final separate =
          puzzle.mode == FleetMode.doubleFleet ||
          puzzle.mode == FleetMode.colored;
      return SizedBox(
        height: side,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.center,
          child: separate
              ? Column(
                  children: [
                    for (final (i, value) in values.indexed)
                      Text(
                        '${String.fromCharCode(65 + i)}$value',
                        style: TextStyle(
                          fontSize: 13,
                          height: .98,
                          fontWeight: FontWeight.w600,
                          color: colors.onCell,
                        ),
                      ),
                  ],
                )
              : Text(values.isEmpty ? '–' : values.join('·')),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, bounds) {
        final side = bounds.maxWidth / (puzzle.side + (hasEdge ? 1 : 0));
        return Table(
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            if (hasEdge)
              TableRow(
                children: [
                  const SizedBox(height: 30),
                  for (var col = 0; col < puzzle.side; col++)
                    clue(col, side, column: true),
                ],
              ),
            for (var row = 0; row < puzzle.side; row++)
              TableRow(
                children: [
                  if (hasEdge) clue(row, side, column: false),
                  for (var col = 0; col < puzzle.side; col++)
                    AspectRatio(
                      aspectRatio: 1,
                      child: _cell(
                        (row: row, column: col),
                        colors,
                        round,
                        done: done,
                        attacked: attacked,
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }

  Color _shipFill(int fleet, GameColors palette) =>
      Color.lerp(palette.cell, switch (fleet) {
        2 => palette.highlight,
        3 => palette.correct,
        _ => palette.inkPlaced,
      }, .28)!;

  Color _seaHull(GameColors palette, int fleet) =>
      fleet == 1 ? palette.selected : palette.wrong;

  Widget _seaKeys(FleetRound round, {required bool boarding}) => Builder(
    builder: (context) => Theme(
      data: AuroraFrame.of(context) ?? Theme.of(context),
      child: SudokuKeys(
        values: [1, if (boarding) 2, round.water],
        selectedValues: {_ink},
        eraseSelected: _ink == 0,
        digitKey: (value) =>
            ValueKey('${boarding ? 'boarding' : 'fleet'}-tool-$value'),
        eraseKey: ValueKey(boarding ? 'boarding-erase' : 'fleet-erase'),
        onPaint: (_) {},
        onDigit: (value) => setState(() => _ink = value),
        onErase: () => setState(() => _ink = 0),
        icon: (value) {
          if (value == round.water) {
            return Icon(
              Icons.waves_rounded,
              semanticLabel: L.t('diogenUiLogicalFleetWater'),
            );
          }
          final colors = GamePlaySurface.boardOf(context);
          if (!boarding) {
            return Icon(
              Icons.directions_boat_filled,
              semanticLabel: L.t('diogenUiLogicalFleetShip'),
            );
          }
          final fleet = String.fromCharCode(64 + value);
          return Tooltip(
            message: '${L.t('subFleet')} $fleet',
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: _seaHull(colors, value),
                border: Border.all(color: colors.cell.withValues(alpha: .8)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.directions_boat_filled,
                      size: 13,
                      color: colors.onStrong,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      fleet,
                      style: TextStyle(
                        color: colors.onStrong,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _seaCell(
    FleetCell point,
    GameColors colors,
    FleetRound round,
    bool done, {
    required bool boarding,
  }) {
    final puzzle = round.puzzle;
    final value = round.cells[round.index(point)];
    final water = value == round.water;
    final hull = value >= 1 && !water;
    final contact = puzzle.crosses.contains(point);
    final hullColor = _seaHull(colors, value);
    final ocean = Color.lerp(
      colors.cell,
      colors.link,
      (point.row + point.column).isEven ? .13 : .21,
    )!;
    bool connected(FleetHeading heading) {
      final near = (
        row: point.row + heading.dr,
        column: point.column + heading.dc,
      );
      return puzzle.contains(near) && round.cells[round.index(near)] == value;
    }

    return Material(
      color: ocean,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.boardLine, width: .6),
      ),
      child: InkWell(
        key: ValueKey('fleet-${point.row}-${point.column}'),
        onTap: done || puzzle.locked(point) ? null : () => _paint(point),
        child: LayoutBuilder(
          builder: (context, bounds) {
            final edge = bounds.biggest.shortestSide;
            final inset = edge * .19;
            final radius = Radius.circular(edge * .23);
            final left = hull && connected(FleetHeading.left);
            final right = hull && connected(FleetHeading.right);
            final up = hull && connected(FleetHeading.up);
            final down = hull && connected(FleetHeading.down);
            return Stack(
              fit: StackFit.expand,
              children: [
                if (hull && !boarding)
                  IgnorePointer(
                    child: CustomPaint(
                      key: ValueKey('fleet-hull-${point.row}-${point.column}'),
                      painter: _DeckHull(
                        joinedLeft: left,
                        joinedRight: right,
                        joinedUp: up,
                        joinedDown: down,
                        body: hullColor,
                        light: colors.cell,
                      ),
                      child: Semantics(label: L.t('diogenUiLogicalFleetShip')),
                    ),
                  ),
                if (hull && boarding)
                  Positioned(
                    left: left ? 0 : inset,
                    right: right ? 0 : inset,
                    top: up ? 0 : inset,
                    bottom: down ? 0 : inset,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color.lerp(hullColor, colors.cell, .17)!,
                            hullColor,
                          ],
                        ),
                        borderRadius: BorderRadius.only(
                          topLeft: left || up ? Radius.zero : radius,
                          topRight: right || up ? Radius.zero : radius,
                          bottomLeft: left || down ? Radius.zero : radius,
                          bottomRight: right || down ? Radius.zero : radius,
                        ),
                      ),
                    ),
                  ),
                if (!hull || boarding)
                  Center(
                    child: contact
                        ? Icon(
                            Icons.close_rounded,
                            size: edge * .38,
                            color: colors.onStrong,
                          )
                        : hull
                        ? Text(
                            String.fromCharCode(64 + value),
                            style: TextStyle(
                              color: colors.onStrong,
                              fontSize: edge * .28,
                              fontWeight: FontWeight.w800,
                            ),
                          )
                        : water
                        ? Icon(
                            Icons.waves_rounded,
                            size: edge * .43,
                            color: colors.inkPlaced,
                            semanticLabel: L.t('diogenUiLogicalFleetWater'),
                          )
                        : Icon(
                            Icons.circle,
                            size: edge * .085,
                            color: colors.boardLine,
                          ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _cell(
    FleetCell cell,
    GameColors colors,
    FleetRound round, {
    required bool done,
    required Set<FleetCell> attacked,
  }) {
    final puzzle = round.puzzle;
    if (puzzle.mode == FleetMode.boarding || puzzle.mode == FleetMode.classic) {
      return _seaCell(
        cell,
        colors,
        round,
        done,
        boarding: puzzle.mode == FleetMode.boarding,
      );
    }
    final value = round.cells[round.index(cell)];
    final locked = puzzle.locked(cell);
    final distance = puzzle.distances[cell];
    final water = value == round.water;
    final arrow = round.headingAt(cell);
    final photo = round.photoAt(cell);
    final chess = puzzle.chessGoal != null;
    final piece = chess ? FleetChessPiece.fromInk(value) : null;
    final underAttack = attacked.contains(cell);
    final conflict = underAttack && value != 0;
    final symbol =
        piece?.symbol ??
        (chess && underAttack && value == 0
            ? '·'
            : chess && value == 1
            ? '■'
            : distance != null
            ? '$distance'
            : puzzle.crosses.contains(cell)
            ? '×'
            : arrow != null
            ? arrow.symbol
            : photo != null
            ? '${value == 1 ? '●' : '·'}${puzzle.photos[photo].label}'
            : water
            ? '·'
            : value == 0
            ? ''
            : String.fromCharCode(64 + value));
    final bg = conflict
        ? colors.wrongFill
        : chess && value == 0
        ? (cell.row + cell.column).isEven
              ? colors.cell
              : Color.lerp(colors.cellAlt, colors.link, .17)!
        : distance != null
        ? Color.lerp(colors.cell, colors.highlight, .22)!
        : photo != null
        ? value == 1
              ? _shipFill(1, colors)
              : colors.cellAlt
        : water
        ? Color.lerp(colors.cell, colors.link, .10)!
        : value >= 1 && value <= puzzle.fleets.length
        ? _shipFill(value, colors)
        : colors.cellAlt;
    return Padding(
      padding: const EdgeInsets.all(1),
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(chess ? 0 : 4),
          side: BorderSide(color: colors.boardLine),
        ),
        child: InkWell(
          key: ValueKey('fleet-${cell.row}-${cell.column}'),
          onTap: done
              ? null
              : puzzle.photos.isNotEmpty
              ? () => _photoTap(cell)
              : locked && _heading == null
              ? null
              : () => _paint(cell),
          child: Center(
            child: piece != null
                ? LayoutBuilder(
                    builder: (_, box) =>
                        _piece(piece, box.biggest.shortestSide * .76),
                  )
                : Text(
                    symbol,
                    style: TextStyle(
                      fontWeight: locked ? FontWeight.bold : null,
                      color: conflict
                          ? colors.wrongInk
                          : water
                          ? colors.inkPlaced
                          : colors.onCell,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Only joins segments actually present on the player's board. The painted
/// bow is an illustration; its direction does not encode a rule or a guess.
class _DeckHull extends CustomPainter {
  const _DeckHull({
    required this.joinedLeft,
    required this.joinedRight,
    required this.joinedUp,
    required this.joinedDown,
    required this.body,
    required this.light,
  });

  final bool joinedLeft, joinedRight, joinedUp, joinedDown;
  final Color body, light;

  @override
  void paint(Canvas canvas, Size size) {
    final edge = size.shortestSide;
    if (edge <= 0) return;
    final vertical = (joinedUp || joinedDown) && !joinedLeft && !joinedRight;
    final sternJoint = vertical ? joinedDown : joinedLeft;
    final bowJoint = vertical ? joinedUp : joinedRight;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    if (vertical) canvas.rotate(-math.pi / 2);
    canvas.scale(edge, edge);
    canvas.translate(-.5, -.5);
    final stern = sternJoint ? 0.0 : .13;
    final bow = bowJoint ? 1.0 : .93;
    final hull = Path()
      ..moveTo(stern, .28)
      ..lineTo(bowJoint ? 1 : .68, .28);
    if (bowJoint) {
      hull.lineTo(1, .72);
    } else {
      hull.quadraticBezierTo(.85, .30, bow, .50);
      hull.quadraticBezierTo(.85, .70, .68, .72);
    }
    hull
      ..lineTo(stern, .72)
      ..quadraticBezierTo(sternJoint ? stern : .07, .50, stern, .28)
      ..close();
    canvas.drawPath(hull, Paint()..color = body);
    canvas.save();
    canvas.clipPath(hull);
    final ink = Paint()..color = light.withValues(alpha: .45);
    canvas.drawLine(
      Offset(stern, .38),
      Offset(bow, .38),
      ink..strokeWidth = .023,
    );
    canvas.drawLine(Offset(stern, .62), Offset(bow, .62), ink);
    if (!sternJoint) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(.23, .42, .24, .16),
          const Radius.circular(.035),
        ),
        ink..color = light.withValues(alpha: .84),
      );
    } else {
      canvas.drawCircle(const Offset(.54, .50), .045, ink);
    }
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DeckHull oldDelegate) =>
      body != oldDelegate.body ||
      light != oldDelegate.light ||
      joinedLeft != oldDelegate.joinedLeft ||
      joinedRight != oldDelegate.joinedRight ||
      joinedUp != oldDelegate.joinedUp ||
      joinedDown != oldDelegate.joinedDown;
}
