import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../../shell/puzzle_cover_art.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/shared_state.dart';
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

  String _key(FleetMode mode) =>
      'psygames_logical_fleet_v1_${_profile}_${mode.id}';

  FleetRound _read(FleetMode mode) {
    final deals = fleetDeals(mode);
    _level = 0;
    final raw = widget.state.get(_key(mode));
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

  void _choose(FleetMode mode) {
    if (mode == _mode) return;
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
  }

  final _modeBoards =
      <FleetMode, ({FleetRound round, int level, Set<int> completed})>{};

  bool get _ru => L.locale == 'ru';

  String _title(FleetMode mode) => switch (mode) {
    FleetMode.classic => _ru ? 'Классика' : 'Classic',
    FleetMode.doubleFleet => _ru ? 'Два флота' : 'Two fleets',
    FleetMode.colored => _ru ? 'Цветные корабли' : 'Colored ships',
    FleetMode.japanese => _ru ? 'Водные группы' : 'Water runs',
    FleetMode.boarding => _ru ? 'Абордаж' : 'Boarding',
    FleetMode.distance => _ru ? 'Расстояния' : 'Distances',
    FleetMode.aiming => _ru ? 'Корабли с целями' : 'Aiming ships',
    FleetMode.reconstruction => _ru ? 'Снимки флота' : 'Fleet photos',
    FleetMode.chess => _ru ? 'Шахматный флот' : 'Chess fleet',
    FleetMode.observers => _ru ? 'Наблюдатели' : 'Observers',
  };

  String _rules(FleetMode mode) => switch (mode) {
    FleetMode.classic =>
      _ru
          ? 'Число у края показывает, сколько частей кораблей в линии. Корабли идут по прямой и не соприкасаются даже углами.'
          : 'Edge clues count ship segments in each line. Ships are straight and never touch, even diagonally.',
    FleetMode.doubleFleet =>
      _ru
          ? 'Каждая подсказка отдельно считает части флотов A и B. Корабли двух флотов тоже не соприкасаются.'
          : 'Each clue counts fleets A and B separately. Ships never touch, even across fleets.',
    FleetMode.colored =>
      _ru
          ? 'Трёхпалубные корабли можно ставить по диагонали. Не соприкасаются только корабли одного флота. Подсказки считают части каждого флота отдельно.'
          : 'Length-three ships may be diagonal. Ships of the same fleet cannot touch. Edge clues count fleets separately.',
    FleetMode.japanese =>
      _ru
          ? 'У края указаны длины групп воды по порядку. Между группами есть хотя бы одна часть корабля. Корабли не соприкасаются.'
          : 'Edge clues give lengths of water runs in order, separated by ships. Ships cannot touch.',
    FleetMode.boarding =>
      _ru
          ? 'Корабли своего флота не соприкасаются. Каждый пират B касается стороной одного торговца A той же длины в одной клетке. × отмечает торговца при абордаже.'
          : 'Ships of the same fleet cannot touch. Each pirate B boards exactly one trader A of its length along one trader cell marked ×.',
    FleetMode.distance =>
      _ru
          ? 'У каждой цифры ровно одна часть корабля на указанном расстоянии по строке или столбцу. На цифрах кораблей нет.'
          : 'Each clue has exactly one ship segment at its distance along the row or column. Clue cells are water.',
    FleetMode.aiming =>
      _ru
          ? 'Расставь корабли и поставь стрелку на носу каждого. Цель — ближайший корабль по стрелке. Каждый корабль должен быть целью ровно одного другого корабля.'
          : 'Place the ships and set an arrow on each bow. Aim at the nearest ship in that direction. Every ship must be targeted by exactly one other ship.',
    FleetMode.observers =>
      _ru
          ? 'Поставь весь флот на узлы сетки так, чтобы наблюдатели видели как можно меньше точек. Корабль закрывает точки за ним. Общих узлов быть не должно. Нажми на букву, чтобы увидеть обзор одного наблюдателя.'
          : 'Place the fleet on grid points to hide as many points as possible from the observers. Ships block points behind them and cannot share a point. Tap a letter to inspect its view.',
    FleetMode.chess =>
      _ru
          ? 'Корабли не касаются даже углами. Фигуры бьют все пустые клетки, но ни корабли, ни другие фигуры. Точка показывает клетку под боем.'
          : 'Ships cannot touch, even diagonally. Chess pieces attack every empty square and no ship or other piece. A dot marks an attacked square.',
    FleetMode.reconstruction =>
      _ru
          ? 'Выбери снимок и нажми на левую верхнюю клетку его места. Снимок A уже ориентирован. Остальные можно вращать. Помести все снимки и проверь флот по числам у края.'
          : 'Pick a photo and tap its top-left cell. Photo A is already oriented. Rotate the others as needed. Place all photos and check the fleet against the edge clues.',
  };

  String _pieceName(FleetChessPiece piece) => switch (piece) {
    FleetChessPiece.king => _ru ? 'Король' : 'King',
    FleetChessPiece.queen => _ru ? 'Ферзь' : 'Queen',
    FleetChessPiece.rook => _ru ? 'Ладья' : 'Rook',
    FleetChessPiece.bishop => _ru ? 'Слон' : 'Bishop',
    FleetChessPiece.knight => _ru ? 'Конь' : 'Knight',
  };

  Widget _chessPalette() => Wrap(
    spacing: 6,
    children: [
      for (final piece in FleetChessPiece.values)
        Tooltip(
          message: _pieceName(piece),
          child: ChoiceChip(
            key: ValueKey('fleet-chess-${piece.name}'),
            label: Text(piece.symbol, style: const TextStyle(fontSize: 23)),
            selected: _ink == piece.ink,
            onSelected: (_) => setState(() => _ink = piece.ink),
          ),
        ),
    ],
  );

  void _restart({bool next = false}) {
    final deals = fleetDeals(_mode);
    if (next) _level = (_level + 1) % deals.length;
    _round = FleetRound(deals[_level]);
    if (_mode == FleetMode.chess) _ink = 1;
    _heading = null;
    _clearPhoto();
    _store();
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
    _store();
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
    _store();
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
                  label: Text(_ru ? 'Повернуть' : 'Rotate'),
                ),
              ),
            ],
          ),
          if (_photoRejected)
            Text(
              _ru
                  ? 'Снимок здесь не помещается или закрывает подсказку.'
                  : 'The photo does not fit here or conflicts with a clue.',
            ),
        ] else if (_round.photoPlacements.isNotEmpty && !_round.solved)
          Text(
            _ru
                ? 'Нажми на уложенный снимок, чтобы снять его.'
                : 'Tap a placed photo to lift it.',
          ),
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
  Widget build(BuildContext context) {
    final round = _round;
    final puzzle = round.puzzle;
    final deals = fleetDeals(_mode);
    final done = round.solved;
    final chessGoal = puzzle.chessGoal;
    final positions = chessGoal == null
        ? const <FleetCell, int>{}
        : round.positions;
    final attacked = chessGoal == null
        ? const <FleetCell>{}
        : puzzle.attacked(positions);
    return GameShell(
      title: L.t('logicalFleet'),
      allowPause: false,
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(12),
        children: [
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
              if (mode != null) setState(() => _choose(mode));
            },
          ),
          Text(_rules(_mode)),
          if (chessGoal != null)
            Text(
              '${chessGoal == FleetChessGoal.minimum ? (_ru ? 'Минимум' : 'Minimum') : (_ru ? 'Максимум' : 'Maximum')}'
              ' · ${_ru ? 'Фигуры' : 'Pieces'}: '
              '${positions.values.where((ink) => FleetChessPiece.fromInk(ink) != null).length}/${chessGoal.pieces}',
              key: const Key('fleet-chess-goal'),
            ),
          const SizedBox(height: 8),
          for (final (i, lengths) in puzzle.fleets.indexed)
            Text(
              '${String.fromCharCode(65 + i)}: ${lengths.reversed.join(' · ')}',
            ),
          const SizedBox(height: 8),
          if (round.observerFleet case final fleet?)
            ObserverFleetBoard(
              fleet: fleet,
              russian: _ru,
              onChanged: () {
                setState(() {
                  if (round.solved) _completed.add(_level);
                });
                _store();
              },
            )
          else
            Directionality(
              textDirection: TextDirection.ltr,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: _grid(context, done: done, attacked: attacked),
                ),
              ),
            ),
          if (chessGoal != null) _chessPalette(),
          if (puzzle.photos.isNotEmpty)
            _photoPicker()
          else if (round.observerFleet == null)
            Wrap(
              spacing: 8,
              children: [
                for (var color = 1; color <= puzzle.fleets.length; color++)
                  ChoiceChip(
                    label: Text(
                      chessGoal != null
                          ? (_ru ? 'Корабль' : 'Ship')
                          : '${_ru ? 'Флот' : 'Fleet'} ${String.fromCharCode(64 + color)}',
                    ),
                    selected: _heading == null && _ink == color,
                    onSelected: (_) => setState(() {
                      _ink = color;
                      _heading = null;
                    }),
                  ),
                if (chessGoal == null)
                  ChoiceChip(
                    label: Text(_ru ? 'Вода' : 'Water'),
                    selected: _heading == null && _ink == round.water,
                    onSelected: (_) => setState(() {
                      _ink = round.water;
                      _heading = null;
                    }),
                  ),
                ChoiceChip(
                  label: Text(_ru ? 'Стереть' : 'Erase'),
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
            Text(_ru ? 'Партия не сохранилась' : 'Could not save the puzzle'),
          if (done)
            Text(
              _ru
                  ? 'Флот найден · ${_completed.length}/${deals.length}'
                  : 'Fleet found · ${_completed.length}/${deals.length}',
            ),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => setState(_restart),
                child: Text(L.t('restart')),
              ),
              if (done && deals.length > 1)
                FilledButton(
                  onPressed: () => setState(() => _restart(next: true)),
                  child: Text(_ru ? 'Следующая доска' : 'Next board'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _grid(
    BuildContext context, {
    required bool done,
    required Set<FleetCell> attacked,
  }) {
    final puzzle = _round.puzzle;
    final colors = Theme.of(context).colorScheme;
    final hasEdge =
        puzzle.mode != FleetMode.distance && puzzle.chessGoal == null;
    Widget clue(int index, {required bool column}) {
      final values = puzzle.clue(index, column: column);
      final separate =
          puzzle.mode == FleetMode.doubleFleet ||
          puzzle.mode == FleetMode.colored;
      return Padding(
        padding: const EdgeInsets.all(1),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: separate
              ? Column(
                  children: [
                    for (final (i, value) in values.indexed)
                      Text('${String.fromCharCode(65 + i)}$value'),
                  ],
                )
              : Text(values.isEmpty ? '–' : values.join('·')),
        ),
      );
    }

    return Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        if (hasEdge)
          TableRow(
            children: [
              const SizedBox(height: 30),
              for (var col = 0; col < puzzle.side; col++)
                clue(col, column: true),
            ],
          ),
        for (var row = 0; row < puzzle.side; row++)
          TableRow(
            children: [
              if (hasEdge) clue(row, column: false),
              for (var col = 0; col < puzzle.side; col++)
                _cell(
                  (row: row, column: col),
                  colors,
                  done: done,
                  attacked: attacked,
                ),
            ],
          ),
      ],
    );
  }

  Widget _cell(
    FleetCell cell,
    ColorScheme colors, {
    required bool done,
    required Set<FleetCell> attacked,
  }) {
    final puzzle = _round.puzzle;
    final value = _round.cells[_round.index(cell)];
    final locked = puzzle.locked(cell);
    final distance = puzzle.distances[cell];
    final water = value == _round.water;
    final arrow = _round.headingAt(cell);
    final photo = _round.photoAt(cell);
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
        ? colors.errorContainer
        : chess && value == 0
        ? (cell.row + cell.column).isEven
              ? colors.surface
              : colors.surfaceContainerHighest
        : distance != null
        ? colors.tertiaryContainer
        : photo != null
        ? value == 1
              ? colors.primaryContainer
              : colors.secondaryContainer
        : switch (value) {
            1 => colors.primaryContainer,
            2 when !water => colors.secondaryContainer,
            3 when !water => colors.tertiaryContainer,
            _ => colors.surfaceContainerHighest,
          };
    return Padding(
      padding: const EdgeInsets.all(1),
      child: Material(
        color: bg,
        child: InkWell(
          key: ValueKey('fleet-${cell.row}-${cell.column}'),
          onTap: done
              ? null
              : puzzle.photos.isNotEmpty
              ? () => _photoTap(cell)
              : locked && _heading == null
              ? null
              : () => _paint(cell),
          child: SizedBox(
            height: 39,
            child: Center(
              child: Text(
                symbol,
                semanticsLabel: piece == null ? null : _pieceName(piece),
                style: TextStyle(
                  fontSize: piece != null ? 22 : null,
                  fontWeight: locked ? FontWeight.bold : null,
                  color: conflict ? colors.onErrorContainer : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
