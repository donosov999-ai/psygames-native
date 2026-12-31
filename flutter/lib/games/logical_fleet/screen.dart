import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../../shell/aurora_scope.dart';
import '../../shell/aux_action.dart';
import '../../shell/puzzle_cover_art.dart';

import '../../shell/game_shell.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_preset.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import '../chess_common/board.dart' show ChessPieceImage;
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../spatial_hub/spatial_hud.dart';
import '../sudoku/keypad.dart';
import 'deals.dart';
import 'fleet_art.dart';
import 'garland.dart';
import 'garland_deals.dart';
import 'model.dart';
import 'retrograde.dart';
import 'retrograde_art.dart';
import 'observer_board.dart';

class LogicalFleetScreen extends StatefulWidget {
  const LogicalFleetScreen({
    super.key,
    required this.state,
    this.initialMode = FleetMode.classic,
  });

  final SharedState state;
  final FleetMode initialMode;

  @override
  State<LogicalFleetScreen> createState() => _LogicalFleetScreenState();
}

class _LogicalFleetScreenState extends State<LogicalFleetScreen> {
  FleetMode _mode = FleetMode.classic;
  late var _soloRound = _read(_mode);
  FleetGarlandRound? _pair;
  FleetRound get _round => _pair?.active ?? _soloRound;
  set _round(FleetRound value) => _soloRound = value;
  bool get _solved => _pair?.solved ?? _round.solved;
  bool get _boardDone =>
      _round.solved &&
      (_pair == null || !_pair!.minesweeperActive || _pair!.origin != null);
  bool _placingGarland = false;
  bool _garlandRejected = false;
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
  final _signalUndo = <(FleetCell, int)>[];
  bool get _signalMode =>
      _mode == FleetMode.lighthouse ||
      _mode == FleetMode.minesweeper ||
      _mode == FleetMode.garland ||
      _mode == FleetMode.shapes ||
      _mode == FleetMode.retrograde;

  @override
  void initState() {
    super.initState();
    unawaited(
      widget.initialMode == FleetMode.classic
          ? _loadClassic()
          : _choose(widget.initialMode, initial: true),
    );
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
    _pair = _mode == FleetMode.garland
        ? FleetGarlandRound(fleetGarlandDeals[_level])
        : null;
    _round = FleetRound(deals[_level]);
    _placingGarland = false;
    _garlandRejected = false;
    _signalUndo.clear();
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
        if (mode == FleetMode.garland) {
          final origin = switch (data['garland']) {
            [final int row, final int column] => (row: row, column: column),
            _ => null,
          };
          final pair = FleetGarlandRound(
            fleetGarlandDeals[_level],
            lamp: (data['cells'] as List).cast<int>(),
            radar: (data['radar'] as List).cast<int>(),
            origin: origin,
            minesweeperActive: data['radarActive'] == true,
          );
          _pair = pair;
          return pair.active;
        }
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
    if (mode == FleetMode.garland) {
      final pair = FleetGarlandRound(fleetGarlandDeals.first);
      _pair = pair;
      return pair.active;
    }
    return FleetRound(deals.first);
  }

  void _store() {
    if (_hosted) return;
    final key = _key(_mode);
    final state = widget.state;
    final value = jsonEncode({
      'level': _level,
      'cells': _pair?.lighthouse.cells ?? _round.cells,
      if (_pair case final pair?) ...{
        'radar': pair.radarMarks,
        'radarActive': pair.minesweeperActive,
        if (pair.origin case final origin?)
          'garland': [origin.row, origin.column],
      },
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

  Future<void> _choose(FleetMode mode, {bool initial = false}) async {
    if (!initial && (mode == _mode || !_ready)) return;
    if (!initial) {
      _modeBoards[_mode] = (
        round: _round,
        level: _level,
        completed: {..._completed},
      );
    }
    final cached = _modeBoards[mode];
    _mode = mode;
    _pair = null;
    _placingGarland = false;
    _garlandRejected = false;
    _signalUndo.clear();
    _ink = 1;
    _heading = null;
    _clearPhoto();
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
    await ladder.load(useGamePreset: _hosted);
    if (!mounted) return;
    if (_hosted) {
      setState(() {
        _loadLevel(GamePreset.num('lvl', ladder.level));
        _ready = true;
      });
      return;
    }
    if (cached == null) {
      _round = _read(mode);
    } else {
      _round = cached.round;
      _level = cached.level;
      _completed
        ..clear()
        ..addAll(cached.completed);
    }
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
    if (_solved) {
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
    FleetMode.lighthouse => L.t('worldFleetLighthouse'),
    FleetMode.minesweeper => L.t('worldFleetMinesweeper'),
    FleetMode.garland => L.t('worldFleetGarland'),
    FleetMode.shapes => L.t('worldFleetShapes'),
    FleetMode.retrograde => L.t('worldFleetRetrograde'),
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
    FleetMode.lighthouse => L.t('worldFleetLighthouseRule'),
    FleetMode.minesweeper => L.t('worldFleetMinesweeperRule'),
    FleetMode.garland => L.t('worldFleetGarlandRule'),
    FleetMode.shapes => L.t('worldFleetShapesRule'),
    FleetMode.retrograde => L.t('worldFleetRetrogradeRule'),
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
    if (_pair case final pair? when _placingGarland) {
      final accepted = pair.place(cell);
      setState(() {
        _garlandRejected = !accepted;
        if (accepted) {
          _placingGarland = false;
          _signalUndo.clear();
          if (_solved) _completed.add(_level);
        }
      });
      if (accepted) _roundChanged();
      return;
    }
    if (_boardDone) return;
    if (_signalMode) {
      final previous = _round.cells[_round.index(cell)];
      if ((previous == 0 && _ink == 0) || _round.puzzle.locked(cell)) return;
      _signalUndo.add((cell, previous));
    }
    setState(() {
      if (_heading case final direction?) {
        _round.point(cell, direction);
      } else {
        _round.mark(cell, _ink);
      }
      if (_solved) _completed.add(_level);
    });
    _roundChanged();
  }

  void _undoSignal() {
    if (_signalUndo.isEmpty || _boardDone) return;
    final (cell, previous) = _signalUndo.removeLast();
    setState(() => _round.mark(cell, previous));
    _roundChanged();
  }

  void _chooseSignalInk(int ink) => setState(() {
    _ink = ink;
    _placingGarland = false;
    _garlandRejected = false;
  });

  Widget _signalKeys(FleetRound round) => AuxBar(
    children: [
      AuxAction(
        icon: Icons.directions_boat_filled,
        label: L.t('diogenUiLogicalFleetShip'),
        active: _ink == 1,
        onPressed: () => _chooseSignalInk(1),
      ),
      AuxAction(
        icon: Icons.waves_rounded,
        label: L.t('diogenUiLogicalFleetWater'),
        active: _ink == round.water,
        onPressed: () => _chooseSignalInk(round.water),
      ),
      AuxAction(
        icon: Icons.backspace_outlined,
        label: L.t('a11yErase'),
        active: _ink == 0,
        onPressed: () => _chooseSignalInk(0),
      ),
      AuxAction(
        icon: Icons.undo_rounded,
        label: L.t('btn_undo'),
        onPressed: _signalUndo.isEmpty || _placingGarland || _boardDone
            ? null
            : _undoSignal,
      ),
    ],
  );

  void _roundChanged() {
    _store();
    final solved = _solved;
    if (!solved || !_signalMode) _completion.editAccepted();
    if (!solved) return;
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
    final colors = GamePlaySurface.boardOf(context);
    return Column(
      children: [
        Wrap(
          spacing: 5,
          runSpacing: 4,
          alignment: WrapAlignment.center,
          children: [
            for (final (i, photo) in photos.indexed)
              Builder(
                builder: (context) {
                  final used = _round.photoPlacements.containsKey(i);
                  final active = _photo == i;
                  return OutlinedButton(
                    key: ValueKey('fleet-photo-${photo.label}'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(42, 55),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 3,
                      ),
                      backgroundColor: active ? colors.cellAlt : colors.cell,
                      side: BorderSide(
                        color: active
                            ? colors.selected
                            : colors.boardLineStrong,
                        width: active ? 2 : 1,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(7),
                      ),
                    ),
                    onPressed: used || _round.solved
                        ? null
                        : () => setState(() {
                            _clearPhoto();
                            if (!active) _photo = i;
                          }),
                    child: Opacity(
                      opacity: used ? .45 : 1,
                      child: Semantics(
                        selected: active,
                        label: photo.label,
                        excludeSemantics: true,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _photoImage(photo.rows, colors, 10),
                            Text(
                              used ? '${photo.label} ✓' : photo.label,
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.onCell,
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
          ],
        ),
        if (selected != null) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              KeyedSubtree(
                key: const Key('fleet-photo-preview'),
                child: _photoImage(selected.atTurns(_turns), colors, 23),
              ),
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

  Widget _photoImage(List<String> rows, GameColors colors, double side) =>
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (row, cells) in rows.indexed)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var col = 0; col < cells.length; col++)
                    SizedBox.square(
                      dimension: side,
                      child: ColoredBox(
                        color: fleetOcean(colors, (row: row, column: col)),
                        child: cells[col] == '1'
                            ? CustomPaint(
                                painter: FleetHullPainter(
                                  joins: {
                                    for (final d in FleetHeading.values)
                                      if (row + d.dr >= 0 &&
                                          row + d.dr < rows.length &&
                                          col + d.dc >= 0 &&
                                          col + d.dc < cells.length &&
                                          rows[row + d.dr][col + d.dc] == '1')
                                        d,
                                  },
                                  body: colors.selected,
                                  light: colors.cell,
                                ),
                              )
                            : Center(
                                child: Icon(
                                  Icons.waves_rounded,
                                  size: side * .44,
                                  color: colors.inkPlaced,
                                ),
                              ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      );

  Widget _hullShapes(BuildContext context, FleetPuzzle puzzle) {
    final colors = GamePlaySurface.boardOf(context);
    return Wrap(
      key: const Key('fleet-shape-inventory'),
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 6,
      children: [
        for (final shape in puzzle.hullShapes)
          _photoImage(shape.split('/'), colors, 15),
      ],
    );
  }

  Widget _retrogradeRoster(RetrogradeFleet puzzle) => Text(
    '${L.t('worldFleetRetrogradeRoster')} ${puzzle.lengths.join(' · ')}',
    textAlign: TextAlign.center,
  );

  NativeSpatialLesson _retrogradeLesson() {
    final board = RetrogradeFleet(
      side: 4,
      lengths: const [1, 2],
      outlines: const [4, 0, 10, 0, 1, 2, 8, 0, 4, 0, 5, 0, 2, 1, 2, 4],
    );
    final puzzle = FleetPuzzle.retrograde(board);
    Widget preview(BuildContext context, double side, {required bool solved}) {
      final round = FleetRound(puzzle);
      if (solved) {
        for (final cell in board.forcedShip) {
          round.mark(cell, 1);
        }
      }
      return SizedBox.square(
        dimension: side,
        child: Column(
          children: [
            _retrogradeRoster(board),
            Expanded(child: _lessonGrid(round)),
          ],
        ),
      );
    }

    return NativeSpatialLesson([
      (
        explanation: L.t('worldFleetRetrogradeRule'),
        field: (context, side) => preview(context, side, solved: false),
      ),
      (
        explanation: L.t('worldFleetRetrogradeLesson'),
        field: (context, side) => preview(context, side, solved: true),
      ),
    ]);
  }

  Widget _lessonGrid(FleetRound round) => LayoutBuilder(
    builder: (context, bounds) => Center(
      child: SizedBox(
        width: bounds.maxHeight.clamp(0.0, bounds.maxWidth).toDouble(),
        child: _grid(context, round: round, done: true, attacked: const {}),
      ),
    ),
  );

  NativeSpatialLesson _signalLesson() {
    if (_mode == FleetMode.retrograde) return _retrogradeLesson();
    final puzzle = fleetDeals(_mode).first;
    final preview = FleetRound(puzzle);
    return NativeSpatialLesson([
      (
        explanation: _rules(_mode),
        field: (context, side) => SizedBox.square(
          dimension: side,
          child: Column(
            children: [
              if (puzzle.hullShapes.isNotEmpty) _hullShapes(context, puzzle),
              Expanded(child: _lessonGrid(preview)),
            ],
          ),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final signal = _signalMode;
    return SpatialCourse(
      ladder: _ready && signal ? _completion.ladder : _ladder,
      ready: _ready,
      rule: _rules(signal ? _mode : FleetMode.classic),
      prepare: _startClassic,
      game: _game(context),
      nativeLesson: signal ? _signalLesson : _classicLesson,
      route: signal ? '/games/logical-fleet?mode=${_mode.name}' : null,
      levelPreview: signal
          ? (level) => Builder(
              builder: (context) {
                if (_mode == FleetMode.garland) {
                  final pair = FleetGarlandRound(fleetGarlandDeals[level - 1]);
                  return Row(
                    children: [
                      for (final board in [pair.lighthouse, pair.minesweeper])
                        Expanded(
                          child: CompactGameExample(
                            child: _grid(
                              context,
                              round: board,
                              done: true,
                              attacked: const {},
                            ),
                          ),
                        ),
                    ],
                  );
                }
                final round = FleetRound(fleetDeals(_mode)[level - 1]);
                return CompactGameExample(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (round.puzzle.hullShapes.isNotEmpty)
                        _hullShapes(context, round.puzzle),
                      if (round.puzzle.retrograde case final retrograde?)
                        _retrogradeRoster(retrograde),
                      _grid(
                        context,
                        round: round,
                        done: true,
                        attacked: const {},
                      ),
                    ],
                  ),
                );
              },
            )
          : null,
    );
  }

  GameShell _game(BuildContext context) {
    if (!_ready) {
      return GameShell(
        title: _mode == FleetMode.classic ? L.t('logicalFleet') : _title(_mode),
        field: (_, _) => const Center(child: CircularProgressIndicator()),
      );
    }
    final round = _round;
    final puzzle = round.puzzle;
    final deals = fleetDeals(_mode);
    final done = _solved;
    final shapeError =
        _mode == FleetMode.shapes &&
            !done &&
            round.positions.length ==
                puzzle.fleets.single.fold<int>(0, (total, size) => total + size)
        ? puzzle.edgeTotalsMatch(round.positions)
              ? L.t('worldFleetShapesWrongHulls')
              : L.t('worldFleetShapesWrongTotals')
        : null;
    final boarding = _mode == FleetMode.boarding;
    final classic = _mode == FleetMode.classic;
    final seaBoard = classic || boarding;
    final useNavalKeys =
        puzzle.chessGoal == null &&
        puzzle.photos.isEmpty &&
        round.observerFleet == null;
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
      auxRow: _signalMode && !done ? _signalKeys(round) : null,
      toolbar: done && _hosted
          ? _completion.guestResult(context)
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
          if (!_hosted && !_signalMode)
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
          if (_pair case final pair?) _garlandControls(pair),
          const SizedBox(height: 8),
          if (puzzle.hullShapes.isNotEmpty)
            _hullShapes(context, puzzle)
          else if (puzzle.retrograde case final retrograde?)
            _retrogradeRoster(retrograde)
          else if (round.observerFleet == null)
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
                          color: _seaHull(palette, i + 1, mode: _mode),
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
                              color: _mode == FleetMode.colored && i == 1
                                  ? palette.onCell
                                  : palette.onStrong,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          if (!done &&
              (puzzle.retrograde?.hasCompleteOutlines(
                    round.positions.keys.toSet(),
                  ) ??
                  false))
            Semantics(
              liveRegion: true,
              child: Text(
                L.t('worldFleetRetrogradeWrong'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: GamePlaySurface.boardOf(context).wrongInk,
                ),
              ),
            ),
          if (shapeError != null)
            Semantics(
              liveRegion: true,
              child: Text(
                shapeError,
                textAlign: TextAlign.center,
                style: TextStyle(color: GamePlaySurface.boardOf(context).wrong),
              ),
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
                    done: _boardDone && !_placingGarland,
                    attacked: attacked,
                    overlay: _pair?.minesweeperActive == true
                        ? _pair!.overlay.keys.toSet()
                        : const {},
                    placingGarland: _placingGarland,
                  ),
                ),
              ),
            ),
          if (chessGoal != null) _chessPalette(),
          if (puzzle.photos.isNotEmpty)
            _photoPicker()
          else if (useNavalKeys && !seaBoard && !_signalMode && !done)
            _seaKeys(round, boarding: false)
          else if (chessGoal != null)
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  avatar: const Icon(Icons.directions_boat_filled),
                  label: Text(L.t('diogenUiLogicalFleetShip')),
                  selected: _ink == 1,
                  onSelected: (_) => setState(() => _ink = 1),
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

  Widget _garlandControls(FleetGarlandRound pair) => Column(
    children: [
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        children: [
          for (final radar in [false, true])
            ChoiceChip(
              key: ValueKey(radar ? 'fleet-pair-radar' : 'fleet-pair-lamp'),
              selected: pair.minesweeperActive == radar,
              showCheckmark: false,
              avatar:
                  (radar
                      ? pair.origin != null && pair.minesweeper.solved
                      : pair.lighthouse.solved)
                  ? const Icon(Icons.check_rounded)
                  : null,
              label: Text(
                _title(radar ? FleetMode.minesweeper : FleetMode.lighthouse),
              ),
              onSelected: (_) {
                setState(() {
                  pair.minesweeperActive = radar;
                  _placingGarland = false;
                  _garlandRejected = false;
                  _signalUndo.clear();
                });
                _store();
              },
            ),
        ],
      ),
      if (pair.minesweeperActive && !pair.solved)
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            _garlandShape(pair.deal),
            FilterChip(
              key: const Key('fleet-garland-place'),
              label: Text(L.t('worldFleetGarlandPlace')),
              selected: _placingGarland,
              onSelected: (placing) => setState(() {
                _placingGarland = placing;
                _garlandRejected = false;
              }),
            ),
            if (pair.origin != null)
              IconButton(
                key: const Key('fleet-garland-remove'),
                icon: const Icon(Icons.close_rounded),
                tooltip: L.t('worldFleetGarlandRemove'),
                onPressed: () {
                  setState(() {
                    pair.remove();
                    _placingGarland = false;
                    _garlandRejected = false;
                    _signalUndo.clear();
                  });
                  _roundChanged();
                },
              ),
          ],
        ),
      if (_garlandRejected) Text(L.t('worldFleetGarlandBlocked')),
    ],
  );

  Widget _garlandShape(FleetGarlandDeal deal) => Builder(
    builder: (context) {
      final palette = GamePlaySurface.boardOf(context);
      final width =
          1 +
          deal.shape.keys
              .map((cell) => cell.column)
              .reduce((a, b) => a > b ? a : b);
      final height =
          1 +
          deal.shape.keys
              .map((cell) => cell.row)
              .reduce((a, b) => a > b ? a : b);
      return Semantics(
        label: L.t('worldFleetGarland'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var row = 0; row < height; row++)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var column = 0; column < width; column++)
                    if (deal.shape.containsKey((row: row, column: column)))
                      Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: palette.cell,
                          border: Border.all(color: palette.highlight),
                        ),
                        child: Text(
                          '${deal.shape[(row: row, column: column)] ?? ''}',
                          style: TextStyle(color: palette.onCell),
                        ),
                      )
                    else
                      const SizedBox.square(dimension: 24),
                ],
              ),
          ],
        ),
      );
    },
  );

  Widget _grid(
    BuildContext context, {
    required FleetRound round,
    required bool done,
    required Set<FleetCell> attacked,
    Set<FleetCell> overlay = const {},
    bool placingGarland = false,
  }) {
    final puzzle = round.puzzle;
    final colors = GamePlaySurface.boardOf(context);
    final hasEdge =
        puzzle.retrograde == null &&
        puzzle.mode != FleetMode.distance &&
        puzzle.chessGoal == null &&
        puzzle.signals.isEmpty;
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
                        garlandCell: overlay.contains((row: row, column: col)),
                        placingGarland: placingGarland,
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }

  Color _seaHull(GameColors palette, int fleet, {FleetMode? mode}) =>
      switch (fleet) {
        2 =>
          mode == FleetMode.colored
              ? Color.lerp(palette.cell, palette.reward, .77)!
              : palette.wrong,
        3 => palette.correct,
        _ => palette.selected,
      };

  IconData _arrowIcon(FleetHeading direction) => switch (direction) {
    FleetHeading.up => Icons.arrow_upward_rounded,
    FleetHeading.right => Icons.arrow_forward_rounded,
    FleetHeading.down => Icons.arrow_downward_rounded,
    FleetHeading.left => Icons.arrow_back_rounded,
  };

  Widget _seaKeys(FleetRound round, {required bool boarding}) => Builder(
    builder: (context) => Theme(
      data: AuroraFrame.of(context) ?? Theme.of(context),
      child: SudokuKeys(
        values: [
          if (round.puzzle.mode == FleetMode.aiming)
            for (final direction in FleetHeading.values) -1 - direction.index,
          for (var i = 1; i <= round.puzzle.fleets.length; i++) i,
          round.water,
        ],
        firstRowCount: round.puzzle.mode == FleetMode.aiming ? 4 : null,
        selectedValues: {
          if (_heading case final direction?) -1 - direction.index else _ink,
        },
        eraseSelected: _ink == 0 && _heading == null,
        digitKey: (value) => value < 0
            ? ValueKey('fleet-heading-${FleetHeading.values[-value - 1].name}')
            : ValueKey('${boarding ? 'boarding' : 'fleet'}-tool-$value'),
        eraseKey: ValueKey(boarding ? 'boarding-erase' : 'fleet-erase'),
        onPaint: (_) {},
        onDigit: (value) => setState(() {
          if (value < 0) {
            final direction = FleetHeading.values[-value - 1];
            _heading = direction == _heading ? null : direction;
          } else {
            _ink = value;
            _heading = null;
          }
        }),
        onErase: () => setState(() {
          _ink = 0;
          _heading = null;
        }),
        icon: (value) {
          if (value < 0) {
            final direction = FleetHeading.values[-value - 1];
            return Icon(_arrowIcon(direction), semanticLabel: direction.symbol);
          }
          if (value == round.water) {
            return Icon(
              Icons.waves_rounded,
              semanticLabel: L.t('diogenUiLogicalFleetWater'),
            );
          }
          final colors = GamePlaySurface.boardOf(context);
          if (round.puzzle.fleets.length == 1) {
            return Icon(
              Icons.directions_boat_filled,
              semanticLabel: L.t('diogenUiLogicalFleetShip'),
            );
          }
          final fleet = String.fromCharCode(64 + value);
          final mode = round.puzzle.mode;
          final ink = mode == FleetMode.colored && value == 2
              ? colors.onCell
              : colors.onStrong;
          return Tooltip(
            message: '${L.t('subFleet')} $fleet',
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: _seaHull(colors, value, mode: mode),
                border: Border.all(color: colors.cell.withValues(alpha: .8)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.directions_boat_filled, size: 13, color: ink),
                    const SizedBox(width: 2),
                    Text(
                      fleet,
                      style: TextStyle(color: ink, fontWeight: FontWeight.w800),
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
    final ocean = fleetOcean(colors, point);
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
                      painter: FleetHullPainter(
                        joins: {
                          if (left) FleetHeading.left,
                          if (right) FleetHeading.right,
                          if (up) FleetHeading.up,
                          if (down) FleetHeading.down,
                        },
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
    required bool garlandCell,
    required bool placingGarland,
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
    final outline = puzzle.retrograde?.outlineAt(cell);
    final lighthouse = puzzle.signals.lighthouses[cell];
    final signal = lighthouse ?? puzzle.signals.minesweeper[cell];
    final distance = signal ?? puzzle.distances[cell];
    final water = value == round.water;
    final arrow = round.headingAt(cell);
    final photo = round.photoAt(cell);
    final chess = puzzle.chessGoal != null;
    final piece = chess ? FleetChessPiece.fromInk(value) : null;
    final underAttack = attacked.contains(cell);
    final clueConflict =
        signal != null &&
        puzzle.signals.conflicts(cell, round.positions.keys.toSet());
    final conflict = (underAttack && value != 0) || clueConflict;
    FleetCell neighbor(FleetHeading d) =>
        (row: cell.row + d.dr, column: cell.column + d.dc);
    final hull = value > 0 && value <= puzzle.fleets.length;
    final joins = {
      for (final d in FleetHeading.values)
        if (hull &&
            puzzle.contains(neighbor(d)) &&
            round.cells[round.index(neighbor(d))] == value)
          d,
    };
    final hullInk = puzzle.mode == FleetMode.colored && value == 2
        ? colors.onCell
        : colors.onStrong;
    final ocean = fleetOcean(colors, cell);
    final bg = conflict
        ? colors.wrongFill
        : chess
        ? (cell.row + cell.column).isEven
              ? colors.cell
              : Color.lerp(colors.cellAlt, colors.link, .17)!
        : photo != null
        ? Color.lerp(ocean, colors.highlight, .19)!
        : ocean;
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        side: BorderSide(
          color: garlandCell ? colors.highlight : colors.boardLine,
          width: garlandCell ? 2 : .6,
        ),
      ),
      child: InkWell(
        key: ValueKey('fleet-${cell.row}-${cell.column}'),
        onTap: done
            ? null
            : puzzle.photos.isNotEmpty
            ? () => _photoTap(cell)
            : locked && _heading == null && !placingGarland
            ? null
            : () => _paint(cell),
        child: LayoutBuilder(
          builder: (_, box) {
            final side = box.biggest.shortestSide;
            if (piece != null) return Center(child: _piece(piece, side * .76));
            return Stack(
              fit: StackFit.expand,
              children: [
                if (outline != null && !water)
                  CustomPaint(
                    key: ValueKey('fleet-outline-${cell.row}-${cell.column}'),
                    painter: RetrogradeSegmentPainter(
                      mask: outline,
                      foreground: hull ? colors.selected : colors.onCell,
                      filled: hull,
                    ),
                    child: Semantics(
                      selected: hull,
                      label: [
                        hull
                            ? L.t('diogenUiLogicalFleetShip')
                            : L.t('worldFleetRetrogradeOutline'),
                        if (outline == 0) '○',
                        if (outline & 1 != 0) '↑',
                        if (outline & 2 != 0) '→',
                        if (outline & 4 != 0) '↓',
                        if (outline & 8 != 0) '←',
                      ].join(' '),
                    ),
                  )
                else if (hull)
                  CustomPaint(
                    key: ValueKey('fleet-hull-${cell.row}-${cell.column}'),
                    painter: FleetHullPainter(
                      joins: joins,
                      body: _seaHull(colors, value, mode: puzzle.mode),
                      light: colors.cell,
                    ),
                    child: Semantics(label: L.t('diogenUiLogicalFleetShip')),
                  ),
                if (arrow != null)
                  Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.cell,
                        shape: BoxShape.circle,
                        border: Border.all(color: colors.boardLineStrong),
                      ),
                      child: SizedBox.square(
                        dimension: side * .57,
                        child: Icon(
                          _arrowIcon(arrow),
                          semanticLabel: arrow.symbol,
                          size: side * .46,
                          color: colors.onCell,
                        ),
                      ),
                    ),
                  )
                else if (hull && puzzle.fleets.length > 1)
                  Center(
                    child: Text(
                      String.fromCharCode(64 + value),
                      style: TextStyle(
                        color: hullInk,
                        fontSize: side * .29,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                if (distance != null)
                  Center(
                    child: Container(
                      key: ValueKey(
                        'fleet-distance-${cell.row}-${cell.column}',
                      ),
                      width: side * .70,
                      height: side * .70,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: clueConflict ? colors.wrongFill : colors.cell,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: clueConflict ? colors.wrongInk : colors.reward,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        lighthouse != null
                            ? '+$distance'
                            : signal != null
                            ? '·$distance'
                            : '$distance',
                        semanticsLabel: signal == null
                            ? null
                            : '${_title(puzzle.mode)} $signal',
                        style: TextStyle(
                          color: clueConflict ? colors.wrongInk : colors.onCell,
                          fontSize: side * .38,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  )
                else if (water)
                  Icon(
                    Icons.waves_rounded,
                    size: side * .38,
                    color: colors.inkPlaced,
                    semanticLabel: L.t('diogenUiLogicalFleetWater'),
                  ),
                if (chess && underAttack && value == 0)
                  Icon(
                    Icons.circle,
                    size: side * .15,
                    color: colors.boardLineStrong,
                  ),
                if (photo != null) ...[
                  IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(
                          top: _photoBorder(
                            colors,
                            photo,
                            round.photoAt(neighbor(FleetHeading.up)),
                          ),
                          right: _photoBorder(
                            colors,
                            photo,
                            round.photoAt(neighbor(FleetHeading.right)),
                          ),
                          bottom: _photoBorder(
                            colors,
                            photo,
                            round.photoAt(neighbor(FleetHeading.down)),
                          ),
                          left: _photoBorder(
                            colors,
                            photo,
                            round.photoAt(neighbor(FleetHeading.left)),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 2,
                    right: 3,
                    child: Text(
                      puzzle.photos[photo].label,
                      style: TextStyle(
                        color: colors.onCell,
                        height: 1,
                        fontSize: side * .23,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  BorderSide _photoBorder(GameColors colors, int current, int? next) =>
      next == current
      ? BorderSide.none
      : BorderSide(color: colors.selected, width: 1.4);
}
