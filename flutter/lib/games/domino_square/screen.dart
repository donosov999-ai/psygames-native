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
import '../domino_construction/deals.dart';
import '../domino_construction/model.dart';
import '../puzzles/domino_face.dart';
import '../puzzles/domino_layout.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../spatial_hub/spatial_hud.dart';
import 'board.dart';
import 'deals.dart';
import 'model.dart';

const dominoSquareRoute = '/games/domino-square';
const dominoSquareGameId = 'domino_square';

const dominoConstructionRoute = '/games/domino-construction';
const dominoConstructionGameId = 'domino_construction';

class DominoPlacementScreen extends StatefulWidget {
  const DominoPlacementScreen({
    super.key,
    required this.state,
    this.construction = false,
  });
  final SharedState state;
  final bool construction;

  @override
  State<DominoPlacementScreen> createState() => _DominoPlacementScreenState();
}

class _DominoPlacementScreenState extends State<DominoPlacementScreen> {
  bool get _construction => widget.construction;
  String get _route =>
      _construction ? dominoConstructionRoute : dominoSquareRoute;
  String get _id =>
      _construction ? dominoConstructionGameId : dominoSquareGameId;
  String get _key => _construction ? 'domino-construction' : 'domino-square';
  int get _levelCount => _construction
      ? dominoConstructionCourse.length
      : dominoSquareCourse.length;

  DominoLayout _deal(int level) => _construction
      ? dominoConstructionCourse[level - 1].start()
      : dominoSquareCourse[level - 1].start();

  bool _place(DominoLayout board, SquarePlacement p) {
    final reverse = p.firstPip > p.secondPip;
    return board.place(p.first, p.second, (
      first: reverse ? p.secondPip : p.firstPip,
      second: reverse ? p.firstPip : p.secondPip,
    ), reverse: reverse);
  }

  late final _personal = SpatialCourse.personal;
  late final _resume = ResumeStore(
    widget.state,
    _id,
    1,
    profile: widget.state.activeProfile,
  );
  late final _ladder = LevelLadder(
    gameId: _id,
    store: SharedLevelStore(widget.state),
    maxLevel: _levelCount,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  final _undo = <List<SquarePlacement>>[];
  late DominoLayout _board = _deal(1);
  List<SquarePlacement> _placed = const [];
  DominoPips? _tile;
  int? _first;
  int _level = 1;
  bool _reverse = false;
  bool _ready = false;
  bool _won = false;
  bool _rejected = false;
  Future<void> _writes = Future.value();

  String get _title => (_construction
      ? L.t('worldDominoConstruction')
      : L.t('worldDominoSquare'));
  String get _rule => (_construction
      ? L.t('worldDominoConstructionRule')
      : L.t('worldDominoSquareRule'));

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    await _ladder.load();
    if (!mounted) return;
    final saved = _personal ? _resume.peek() : null;
    setState(() {
      _level = _completion.playingLevel;
      _board = _deal(_level);
      final items = saved?['placed'];
      if (!GamePreset.params.containsKey('menuReplayLevel') &&
          saved?['level'] == _level &&
          items is List) {
        final restored = _deal(_level);
        final placements = <SquarePlacement>[];
        for (final item in items) {
          if (item case [final int a, final int b, final int x, final int y]) {
            final piece = (first: a, second: b, firstPip: x, secondPip: y);
            if (!_place(restored, piece)) break;
            placements.add(piece);
          } else {
            break;
          }
        }
        if (placements.length == items.length && !restored.solved) {
          _board = restored;
          _placed = placements;
        }
      }
      _ready = true;
    });
  }

  void _save() {
    if (!_personal) return;
    final level = _level;
    final pieces = [
      for (final p in _placed) [p.first, p.second, p.firstPip, p.secondPip],
    ];
    final clear = _won || pieces.isEmpty;
    _writes = _writes
        .then((_) async {
          if (clear) {
            await _resume.clear();
          } else {
            await _resume.save({'level': level, 'placed': pieces});
          }
        })
        .catchError((Object _) {});
  }

  void _start(int level) {
    _completion.reset();
    setState(() {
      _level = level;
      _board = _deal(level);
      _placed = const [];
      _undo.clear();
      _tile = null;
      _first = null;
      _reverse = false;
      _won = false;
      _rejected = false;
    });
    _save();
  }

  void _select(DominoPips tile) => setState(() {
    _tile = _tile == tile ? null : tile;
    _first = null;
    _reverse = false;
    _rejected = false;
  });

  void _tap(int cell) {
    if (!_ready || _won || _board.locked(cell)) return;
    if (_board.partnerAt(cell) != null) {
      _board.remove(cell);
      _commit([
        for (final p in _placed)
          if (p.first != cell && p.second != cell) p,
      ]);
      return;
    }
    final tile = _tile;
    if (tile == null) return;
    final first = _first;
    if (first == null || cell == first) {
      setState(() {
        _first = first == cell ? null : cell;
        _rejected = false;
      });
      return;
    }
    final p = (
      first: first,
      second: cell,
      firstPip: _reverse ? tile.second : tile.first,
      secondPip: _reverse ? tile.first : tile.second,
    );
    if (!_place(_board, p)) {
      setState(() => _rejected = true);
      return;
    }
    _commit([..._placed, p]);
  }

  void _commit(List<SquarePlacement> placements) {
    setState(() {
      _undo.add(_placed);
      _placed = placements;
      _first = null;
      _tile = null;
      _reverse = false;
      _rejected = false;
      _won = _board.solved;
    });
    _save();
    if (_won) {
      unawaited(_finish());
    } else {
      _completion.editAccepted();
    }
  }

  void _rewind() {
    final placements = _undo.removeLast();
    final board = _deal(_level);
    for (final placement in placements) {
      _place(board, placement);
    }
    setState(() {
      _board = board;
      _placed = placements;
      _tile = null;
      _first = null;
      _reverse = false;
      _rejected = false;
    });
    _completion.editAccepted();
    _save();
  }

  Future<void> _finish() async {
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() {});
  }

  NativeSpatialLesson _lesson() {
    const sample = DominoSquareDeal(
      side: 3,
      singletons: {0: 1, 1: 2, 2: 3},
      givens: [(first: 3, second: 6, firstPip: 2, secondPip: 3)],
    );
    const constructionExample = DominoConstructionDeal(
      width: 5,
      height: 2,
      maxPip: 2,
      slots: [(1, 2), (3, 4), (5, 6)],
      clues: {6: 1, 4: 2},
    );
    return NativeSpatialLesson([
      (
        explanation: (_construction
            ? L.t('worldDominoConstructionLesson')
            : L.t('worldDominoSquareLesson')),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: WorldDominoBoard(
            board: _construction ? constructionExample.start() : sample.start(),
            keyPrefix: _key,
          ),
        ),
      ),
    ]);
  }

  Widget _stock(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    return Wrap(
      alignment: WrapAlignment.center,
      runSpacing: 4,
      spacing: 5,
      children: [
        for (final item in _board.remaining.entries)
          SizedBox(
            width: 49,
            height: 32,
            child: Material(
              color: item.value == 0
                  ? colors.cellAlt
                  : item.key == _tile
                  ? Color.lerp(colors.cell, colors.selected, .32)!
                  : colors.cell,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
                side: BorderSide(color: colors.boardLineStrong),
              ),
              child: InkWell(
                key: ValueKey(
                  '$_key-stock-${item.key.first}-${item.key.second}',
                ),
                onTap: item.value == 0 ? null : () => _select(item.key),
                child: Opacity(
                  opacity: item.value == 0 ? .38 : 1,
                  child: Row(
                    children: [
                      Expanded(
                        child: DominoFace(
                          value: item.key.first,
                          colors: colors,
                          asDigit: true,
                        ),
                      ),
                      SizedBox(
                        width: 1,
                        height: 22,
                        child: ColoredBox(color: colors.boardLineStrong),
                      ),
                      Expanded(
                        child: DominoFace(
                          value: item.key.second,
                          colors: colors,
                          asDigit: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _ready,
    rule: _rule,
    route: _route,
    prepare: _start,
    nativeLesson: _lesson,
    levelPreview: (level) => SizedBox(
      height: 150,
      child: WorldDominoBoard(board: _deal(level), keyPrefix: _key),
    ),
    game: GameShell(
      title: _title,
      onRules: () => showGameRules(context, title: _title, ruleText: _rule),
      hud: [spatialLevelHud(_level - 1, _levelCount)],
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
                  Expanded(
                    child: WorldDominoBoard(
                      keyPrefix: _key,
                      board: _board,
                      first: _first,
                      onCell: _won ? null : _tap,
                    ),
                  ),
                  if (!_won) _stock(context),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _rejected
                          ? (_construction
                                ? L.t('worldDominoConstructionInvalid')
                                : L.t('worldDominoSquareInvalid'))
                          : _board.stockPlaced && !_won
                          ? (_construction
                                ? L.t('worldDominoConstructionRepeat')
                                : L.t('worldDominoSquareRepeat'))
                          : (_construction
                                ? L.t('worldDominoConstructionPrompt')
                                : L.t('worldDominoSquarePrompt')),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
      auxRow: !_ready || _won
          ? null
          : AuxBar(
              children: [
                AuxAction(
                  key: Key('$_key-flip'),
                  icon: Icons.swap_horiz_rounded,
                  label: L.t('worldDominoSquareFlip'),
                  active: _reverse,
                  onPressed: _tile == null
                      ? null
                      : () => setState(() => _reverse = !_reverse),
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
                if (_level == _levelCount) {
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
    _completion.dispose();
    super.dispose();
  }
}
