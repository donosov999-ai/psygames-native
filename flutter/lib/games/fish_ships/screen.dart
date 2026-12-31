import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import '../logical_fleet/model.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../spatial_hub/spatial_hud.dart';
import 'board.dart';
import 'deals.dart';
import 'model.dart';

const fishShipsRoute = '/games/fish-ships';
const fishShipsGameId = 'fish_ships';

enum _Mode { assemble, fleets, lines }

class _Position {
  const _Position({
    this.origins = const [
      (row: 0, column: 0),
      (row: 0, column: 8),
      (row: 8, column: 0),
      (row: 8, column: 8),
    ],
    this.hulls = const {},
    this.lines = const [],
    this.draft = const [],
  });
  final List<FleetCell> origins;
  final Set<FishCell> hulls;
  final List<List<FishCell>> lines;
  final List<FishCell> draft;

  _Position copy({
    List<FleetCell>? origins,
    Set<FishCell>? hulls,
    List<List<FishCell>>? lines,
    List<FishCell>? draft,
  }) => _Position(
    origins: origins ?? this.origins,
    hulls: hulls ?? this.hulls,
    lines: lines ?? this.lines,
    draft: draft ?? this.draft,
  );

  static List<int> encodeCell(FishCell c) => [
    c.part,
    c.cell.row,
    c.cell.column,
  ];
  static FishCell decodeCell(Object? raw) {
    if (raw case [final int i, final int r, final int c]) {
      return (part: i, cell: (row: r, column: c));
    }
    throw const FormatException('Fish & Ships cell');
  }

  Map<String, Object> encode(int level) => {
    'level': level,
    'origins': [
      for (final p in origins) [p.row, p.column],
    ],
    'hulls': hulls.map(encodeCell).toList(),
    'lines': [for (final line in lines) line.map(encodeCell).toList()],
    'draft': draft.map(encodeCell).toList(),
  };

  static _Position decode(Map<String, dynamic> raw) {
    FleetCell origin(Object? value) {
      if (value case [final int r, final int c]) return (row: r, column: c);
      throw const FormatException('Fish & Ships origin');
    }

    return _Position(
      origins: (raw['origins'] as List).map(origin).toList(),
      hulls: (raw['hulls'] as List).map(decodeCell).toSet(),
      lines: (raw['lines'] as List)
          .map((path) => (path as List).map(decodeCell).toList())
          .toList(),
      draft: (raw['draft'] as List).map(decodeCell).toList(),
    );
  }
}

class FishShipsScreen extends StatefulWidget {
  const FishShipsScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<FishShipsScreen> createState() => _FishShipsScreenState();
}

class _FishShipsScreenState extends State<FishShipsScreen> {
  late final _personal = SpatialCourse.personal;
  late final _resume = ResumeStore(
    widget.state,
    fishShipsGameId,
    1,
    profile: widget.state.activeProfile,
  );
  late final _ladder = LevelLadder(
    gameId: fishShipsGameId,
    store: SharedLevelStore(widget.state),
    maxLevel: fishShipsCourse.length,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  final _undo = <_Position>[];
  final _transform = TransformationController();
  _Position _position = const _Position();
  _Mode _mode = _Mode.assemble;
  bool _focus = true;
  int _part = 1;
  var _level = 1;
  var _ready = false;
  var _won = false;
  String? _notice;
  FishCell? _rejected;
  Future<void> _writes = Future.value();

  FishShipsDeal get _deal => fishShipsCourse[_level - 1];
  String get _title => L.t('worldFishShips');
  String get _rule => L.t('worldFishShipsRule');

  bool _wonAt(_Position pos) =>
      _deal.solved(origins: pos.origins, hulls: pos.hulls, lines: pos.lines);

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    await _ladder.load();
    if (!mounted) return;
    final saved = _personal ? _resume.peek() : null;
    setState(() {
      _level = _completion.playingLevel;
      if (!GamePreset.params.containsKey('menuReplayLevel') &&
          saved?['level'] == _level &&
          saved != null) {
        try {
          final pos = _Position.decode(saved);
          if (_restoreAllowed(pos) && !_wonAt(pos)) {
            _position = pos;
            if (pos.draft.isNotEmpty) {
              _mode = _Mode.lines;
            } else if (pos.hulls.isNotEmpty) {
              _mode = _Mode.fleets;
            }
          }
        } on FormatException {
          _position = const _Position();
        } on TypeError {
          _position = const _Position();
        }
      }
      _ready = true;
    });
  }

  bool _restoreAllowed(_Position pos) {
    final occupied = <FishCell>{};
    return _deal.positions(pos.origins) != null &&
        pos.origins.first == (row: 0, column: 0) &&
        pos.origins.every((o) => o.row.abs() <= 18 && o.column.abs() <= 18) &&
        pos.hulls.every(
          (c) => _deal.inField(c) && _deal.parts[c.part].mayHoldHull(c.cell),
        ) &&
        pos.lines.every(
          (line) =>
              _deal.canLayLine(line, pos.origins, pos.hulls, complete: true) &&
              line.every(occupied.add),
        ) &&
        (pos.draft.isEmpty ||
            _deal.canLayLine(pos.draft, pos.origins, pos.hulls) &&
                pos.draft.every(occupied.add));
  }

  void _save() {
    if (!_personal) return;
    final snapshot = _position.encode(_level);
    final clear = _won;
    _writes = _writes
        .then((_) async {
          if (clear) {
            await _resume.clear();
          } else {
            await _resume.save(snapshot);
          }
        })
        .catchError((Object _) {});
  }

  void _start(int level) {
    _completion.reset();
    _transform.value = Matrix4.identity();
    setState(() {
      _level = level;
      _position = const _Position();
      _mode = _Mode.assemble;
      _part = 1;
      _focus = true;
      _undo.clear();
      _notice = null;
      _rejected = null;
      _won = false;
    });
    _save();
  }

  void _reject(String message, {FishCell? cell}) {
    setState(() {
      _notice = message;
      _rejected = cell;
    });
    unawaited(_completion.rejectBoard());
  }

  void _modeTo(_Mode mode) {
    _transform.value = Matrix4.identity();
    setState(() {
      _mode = mode;
      _notice = null;
      _rejected = null;
    });
  }

  void _move(FleetCell direction) {
    if (_part == 0) return;
    final next = fishOffset(_position.origins[_part], direction);
    final moved = _position.copy(
      origins: [..._position.origins]..[_part] = next,
    );
    if (!_restoreAllowed(moved)) {
      _reject(L.t('worldFishShipsMoveBlocked'));
      return;
    }
    _edit(moved);
  }

  void _tap(FishCell cell) {
    if (!_ready || _won) return;
    switch (_mode) {
      case _Mode.assemble:
        setState(() {
          _part = cell.part;
          _notice = cell.part == 0 ? L.t('worldFishShipsAnchor') : null;
        });
      case _Mode.fleets:
        _hull(cell);
      case _Mode.lines:
        _line(cell);
    }
  }

  void _hull(FishCell cell) {
    if (!_deal.parts[cell.part].mayHoldHull(cell.cell) ||
        _position.lines.any((line) => line.contains(cell)) ||
        _position.draft.contains(cell)) {
      _reject(L.t('worldFishShipsHullBlocked'), cell: cell);
      return;
    }
    final hulls = {..._position.hulls};
    if (!hulls.remove(cell)) hulls.add(cell);
    _edit(_position.copy(hulls: hulls));
  }

  void _line(FishCell cell) {
    final draft = _position.draft;
    if (draft.isEmpty) {
      if (!_deal.anglers.containsKey(cell)) return;
      final previous = _position.lines
          .where((line) => line.first == cell)
          .firstOrNull;
      _edit(
        _position.copy(
          lines: [
            for (final line in _position.lines)
              if (line != previous) line,
          ],
          draft: previous ?? [cell],
        ),
      );
      return;
    }
    final previous = draft.indexOf(cell);
    if (previous != -1) {
      if (previous == draft.length - 1 && _deal.fish.contains(cell)) {
        _edit(
          _position.copy(lines: [..._position.lines, draft], draft: const []),
        );
        return;
      }
      _edit(
        _position.copy(
          draft: previous == 0 ? [] : draft.sublist(0, previous + 1),
        ),
      );
      return;
    }
    final next = [...draft, cell];
    if (_position.lines.any((line) => line.contains(cell)) ||
        !_deal.canLayLine(next, _position.origins, _position.hulls)) {
      _reject(L.t('worldFishShipsLineBlocked'), cell: cell);
      return;
    }
    _edit(
      _deal.fish.contains(cell)
          ? _position.copy(lines: [..._position.lines, next], draft: const [])
          : _position.copy(draft: next),
    );
  }

  String? _issue(_Position pos) {
    final seams = _deal.seams(pos.origins);
    if (_mode == _Mode.lines && seams == null) {
      return L.t('worldFishShipsAssemblyMissing');
    }
    if (_mode == _Mode.fleets) {
      for (final hull in pos.hulls) {
        final at = _deal.global(hull, pos.origins);
        if (pos.hulls.any(
          (other) =>
              other.part != hull.part &&
              fishTouch(at, _deal.global(other, pos.origins)),
        )) {
          return L.t('worldFishShipsTouch');
        }
      }
    }
    if (pos.lines.length == _deal.anglers.length &&
        pos.draft.isEmpty &&
        pos.hulls.length ==
            _deal.parts
                .expand((p) => p.fleetLengths)
                .fold<int>(0, (n, length) => n + length) &&
        !_wonAt(pos)) {
      return L.t('worldFishShipsReview');
    }
    return null;
  }

  void _edit(_Position position) {
    setState(() {
      _undo.add(_position);
      _position = position;
      _rejected = null;
      _won = _wonAt(position);
      _notice = _won ? null : _issue(position);
    });
    _save();
    if (_won) {
      unawaited(_finish());
    } else if (_notice != null) {
      unawaited(_completion.rejectBoard());
    } else {
      _completion.editAccepted();
    }
  }

  void _rewind() {
    setState(() {
      _position = _undo.removeLast();
      _rejected = null;
      _notice = _issue(_position);
    });
    _completion.editAccepted();
    _save();
  }

  Future<void> _finish() async {
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() {});
  }

  String _modeLabel(_Mode mode) => switch (mode) {
    _Mode.assemble => L.t('worldFishShipsAssembly'),
    _Mode.fleets => L.t('worldFishShipsFleet'),
    _Mode.lines => L.t('worldFishShipsLines'),
  };

  String _prompt() =>
      _notice ??
      switch (_mode) {
        _Mode.assemble => L.t('worldFishShipsAssemblyPrompt'),
        _Mode.fleets => L.t('worldFishShipsFleetPrompt'),
        _Mode.lines => L.t('worldFishShipsLinePrompt'),
      };

  NativeSpatialLesson _lesson() {
    final deal = fishShipsCourse.first;
    const assembly = [
      (row: 0, column: 0),
      (row: 0, column: 6),
      (row: 6, column: 0),
      (row: 6, column: 6),
    ];
    final exchange = [
      for (final angler in deal.anglers.keys.where((c) => c.part < 2))
        for (final fish in deal.fish.where((c) => c.part == 1 - angler.part))
          if (fishAdjacent(
            deal.global(angler, assembly),
            deal.global(fish, assembly),
          ))
            [angler, fish],
    ];
    return NativeSpatialLesson([
      (
        explanation: L.t('worldFishShipsLesson'),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: FishShipsBoard(
            deal: deal,
            origins: const _Position().origins,
            selectedPart: 1,
          ),
        ),
      ),
      (
        explanation: L.t('worldFishShipsLessonSeam'),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: FishShipsBoard(deal: deal, origins: assembly, lines: exchange),
        ),
      ),
    ]);
  }

  Widget _controls() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 6,
        children: [
          for (final mode in _Mode.values)
            ChoiceChip(
              key: ValueKey('fish-ships-mode-${mode.name}'),
              label: Text(_modeLabel(mode)),
              selected: _mode == mode,
              onSelected: (_) => _modeTo(mode),
            ),
        ],
      ),
      if (_mode != _Mode.lines)
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 5,
          children: [
            for (var i = 0; i < _deal.parts.length; i++)
              ChoiceChip(
                key: ValueKey('fish-ships-part-$i'),
                label: Text(String.fromCharCode(65 + i)),
                selected: _part == i,
                onSelected: (_) => setState(() {
                  _part = i;
                  _notice = null;
                  _rejected = null;
                }),
              ),
            if (_mode == _Mode.fleets)
              IconButton(
                key: const Key('fish-ships-focus'),
                tooltip: L.t('worldFishShipsFocus'),
                icon: Icon(_focus ? Icons.grid_view_rounded : Icons.zoom_in),
                onPressed: () {
                  _transform.value = Matrix4.identity();
                  setState(() => _focus = !_focus);
                },
              ),
          ],
        ),
    ],
  );

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _ready,
    rule: _rule,
    route: fishShipsRoute,
    prepare: _start,
    nativeLesson: _lesson,
    levelPreview: (level) => SizedBox(
      height: 150,
      child: FishShipsBoard(
        deal: fishShipsCourse[level - 1],
        origins: const _Position().origins,
      ),
    ),
    game: GameShell(
      title: _title,
      onRules: () => showGameRules(context, title: _title, ruleText: _rule),
      hud: [
        spatialLevelHud(_level - 1, fishShipsCourse.length),
        HudItem(
          icon: Icons.set_meal_outlined,
          label: L.t('worldFishShipsLines'),
          widthSample: '88/88',
          value: '${_position.lines.length}/${_deal.anglers.length}',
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
      field: (_, _) => !_ready
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                children: [
                  if (!_won) _controls(),
                  Expanded(
                    child: InteractiveViewer(
                      transformationController: _transform,
                      maxScale: 3,
                      child: FishShipsBoard(
                        deal: _deal,
                        origins: _position.origins,
                        hulls: _position.hulls,
                        lines: _position.lines,
                        draft: _position.draft,
                        rejected: _rejected,
                        selectedPart: !_won && _mode == _Mode.assemble
                            ? _part
                            : null,
                        focusedPart: !_won && _mode == _Mode.fleets && _focus
                            ? _part
                            : null,
                        onCell: _won ? null : _tap,
                      ),
                    ),
                  ),
                  if (!_won)
                    Semantics(
                      liveRegion: true,
                      child: Text(_prompt(), textAlign: TextAlign.center),
                    ),
                ],
              ),
            ),
      auxRow: !_ready || _won
          ? null
          : AuxBar(
              children: [
                if (_mode == _Mode.assemble)
                  for (final (i, step) in fishSteps.indexed)
                    AuxAction(
                      key: ValueKey('fish-ships-move-$i'),
                      icon: const [
                        Icons.arrow_upward,
                        Icons.arrow_forward,
                        Icons.arrow_downward,
                        Icons.arrow_back,
                      ][i],
                      label: [
                        L.t('worldFishShipsUp'),
                        L.t('worldFishShipsRight'),
                        L.t('worldFishShipsDown'),
                        L.t('worldFishShipsLeft'),
                      ][i],
                      onPressed: _part == 0 ? null : () => _move(step),
                    ),
                if (_mode == _Mode.lines)
                  AuxAction(
                    key: const Key('fish-ships-erase-line'),
                    label: L.t('a11yErase'),
                    icon: Icons.backspace_outlined,
                    onPressed: _position.draft.isEmpty
                        ? null
                        : () => _edit(_position.copy(draft: const [])),
                  ),
                AuxAction(
                  label: L.t('btn_undo'),
                  icon: Icons.undo_rounded,
                  onPressed: _undo.isEmpty ? null : _rewind,
                ),
              ],
            ),
      toolbar: _won
          ? _completion.inlineResult(
              context,
              playNext: () {
                if (_level == fishShipsCourse.length) {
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

  @override
  void dispose() {
    _transform.dispose();
    _completion.dispose();
    super.dispose();
  }
}
