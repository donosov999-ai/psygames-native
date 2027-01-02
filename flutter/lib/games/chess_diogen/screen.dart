import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/game_sound_family.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import '../diogen/modal_entry.dart';
import '../chess_common/board.dart' show ChessPieceImage;
import '../spatial_hub/spatial_hud.dart';
import 'board.dart';
import 'course_progress.dart';
import '../diogen/modal_routes.dart';
import '../spatial_hub/native_lesson.dart';

String chessDiogenTitle(ChessDiogen mode) => switch (mode) {
  ChessDiogen.knight => L.t('diogenUiChessDiogenKnightRoute'),
  ChessDiogen.chain => L.t('diogenUiChessDiogenAttackChainLesson'),
  ChessDiogen.queens => L.t('diogenUiChessDiogenQueenClues'),
  ChessDiogen.arrows => L.t('diogenUiChessDiogenArrowNumbers'),
};

String _rule(ChessDiogen mode, DiogenBoard board) => switch (mode) {
  ChessDiogen.knight => L.f('diogenUiChessDiogenStartOnTheKnightSquare', {
    'v0': '${board.goal}',
  }),
  ChessDiogen.chain => L.t('diogenUiChessDiogenThisLessonUsesFourPieces'),
  ChessDiogen.queens => L.t('diogenUiChessDiogenPlaceQueensOnEmptyCells'),
  ChessDiogen.arrows =>
    board.legacyArrows
        ? L.t('diogenUiChessDiogenPreviousBoardEachArrowMust')
        : L.t('diogenUiChessDiogenEdgeArrowsPointIntoThe'),
};

Future<void> openChessDiogen(
  BuildContext context,
  SharedState state,
  ChessDiogen mode,
) async {
  final release = holdGame();
  final parent = LevelLadder.current;
  try {
    await openDiogenMode(context, switch (mode) {
      ChessDiogen.knight => 'chess_diogen_018',
      ChessDiogen.queens => 'chess_diogen_071',
      ChessDiogen.chain => 'chess_diogen_044',
      ChessDiogen.arrows => 'chess_diogen_111',
    });
  } finally {
    parent?.activateForCurrentScreen();
    release();
  }
}

class ChessDiogenScreen extends StatefulWidget {
  const ChessDiogenScreen({super.key, required this.state, required this.mode});
  final SharedState state;
  final ChessDiogen mode;

  @override
  State<ChessDiogenScreen> createState() => _ChessDiogenScreenState();
}

class _ChessDiogenScreenState extends State<ChessDiogenScreen> {
  late final String _profile = widget.state.activeProfile;
  late int _level;
  late DiogenBoard _board;
  late ResumeStore _store;

  List<DiogenBoard> get _levels => widget.mode.levels;
  bool _legacy = false;

  String _roundId(int level, {bool legacy = false}) {
    final levelId = widget.mode.levelId(level);
    // The corrected fields have different geometry. The original storage stays
    // available under the old key and is never interpreted as a new position.
    return widget.mode == ChessDiogen.arrows && !legacy
        ? '${levelId}_rings'
        : levelId;
  }

  ResumeStore _resume(int level, {bool legacy = false}) => ResumeStore(
    widget.state,
    _roundId(level, legacy: legacy),
    1,
    profile: _profile,
  );
  String _winKey(int level, {bool legacy = false}) =>
      '${SharedState.prefix}${_roundId(level, legacy: legacy)}_won_${SharedState.progressProfile(_profile)}';
  bool _won(int level, {bool legacy = false}) =>
      widget.state.get(_winKey(level, legacy: legacy)) == '1';

  bool _hasLegacy(int level) =>
      widget.mode == ChessDiogen.arrows &&
      (_won(level, legacy: true) ||
          _resume(level, legacy: true).peek() != null);

  final _moves = <int>[];
  late final _haptics = GameCues(widget.state);
  final _cells = <int, int>{};
  Future<void> _pending = Future.value();
  var _selected = 0;
  var _invalid = false;
  var _saving = false;
  var _saveFailed = false;
  DiogenBoardCompletion? _completion;
  bool get _guest => GamePreset.isTransit || GamePreset.isWarmup;

  @override
  void initState() {
    super.initState();
    unawaited(_openLadder());
  }

  Future<void> _openLadder() async {
    final ladder = await loadChessDiogenLadder(
      widget.state,
      gameId: 'chess_diogen_${widget.mode.id}',
      count: _levels.length,
      alreadyWon: (level) => _won(level),
    );
    if (!mounted) return;
    setState(() {
      _completion = DiogenBoardCompletion(widget.state, ladder);
      _loadLevel(_completion!.playingLevel);
    });
  }

  @override
  void dispose() {
    _completion?.dispose();
    super.dispose();
  }

  void _loadLevel(int level, {bool legacy = false}) {
    _level = level;
    _legacy = legacy;
    _board = legacy ? legacyArrowLevels[level - 1] : _levels[level - 1];
    _store = _resume(level, legacy: legacy);
    _moves.clear();
    _cells
      ..clear()
      ..addAll(_board.given);
    _selected = widget.mode == ChessDiogen.chain
        ? Iterable<int>.generate(chainPieces.length)
              .firstWhere((piece) => !_board.given.containsValue(piece))
        : 0;
    _invalid = false;
    _saveFailed = false;
    final saved = _guest ? null : _store.peek();
    final moves = saved?['moves'];
    if (moves is List) {
      for (final move in moves) {
        if (move is int &&
            _moves.length < _board.goal &&
            _board.canExtendKnight(_moves, move)) {
          _moves.add(move);
        }
      }
    }
    final cells = saved?['cells'];
    if (cells is Map) {
      for (final entry in cells.entries) {
        final cell = int.tryParse(entry.key.toString());
        final value = entry.value;
        if (cell != null &&
            _board.contains(cell) &&
            value is int &&
            _validValue(cell, value) &&
            (widget.mode != ChessDiogen.chain ||
                (value < chainPieces.length && !_cells.containsValue(value)))) {
          _cells[cell] = value;
        }
      }
    }
    if (_solved && !_won(_level, legacy: _legacy)) _save();
  }

  void _changeLevel(int level, {bool legacy = false}) {
    if (_saving || _profile != widget.state.activeProfile) return;
    setState(() => _loadLevel(level, legacy: legacy));
  }

  Future<void> _playLevel(int level) async {
    if (_saving || _profile != widget.state.activeProfile) return;
    final completion = _completion!;
    completion.reset();
    await completion.ladder.pick(level);
    if (!mounted) return;
    _changeLevel(level);
  }

  void _next() {
    if (_level == _levels.length) {
      _restart();
    } else {
      unawaited(_playLevel(_level + 1));
    }
  }

  bool _validValue(int cell, int value) => switch (widget.mode) {
    ChessDiogen.knight => false,
    ChessDiogen.chain =>
      !_locked(cell) &&
          value >= 0 &&
          value <= chainPieces.length &&
          !_board.given.containsValue(value) &&
          (value != 3 || cell >= _board.size),
    ChessDiogen.queens => !_board.clues.containsKey(cell) && value == 1,
    ChessDiogen.arrows =>
      _board.arrowCells.contains(cell) &&
          !_board.given.containsKey(cell) &&
          value >= 0 &&
          value < directions.length &&
          _board.arrowTargets(cell, value).isNotEmpty,
  };

  bool get _solved => switch (widget.mode) {
    ChessDiogen.knight => _moves.length == _board.goal,
    ChessDiogen.chain => _board.chainSolved(_cells),
    ChessDiogen.queens => _board.queensSolved(_cells.keys.toSet()),
    ChessDiogen.arrows => _board.arrowsSolved(_cells),
  };

  void _save() {
    final draft = <String, Object?>{
      'moves': List<int>.of(_moves),
      'cells': {for (final e in _cells.entries) '${e.key}': e.value},
    };
    final won = _solved;
    final winKey = _winKey(_level, legacy: _legacy);
    final store = _store;
    final completion = _completion;
    final currentGeometry = !_legacy;
    final guest = _guest;
    _saving = true;
    _saveFailed = false;
    _pending = _pending.then((_) async {
      try {
        if (!guest) await store.save(draft);
        if (won) {
          if (currentGeometry && completion != null) {
            await completion.saveInlineWin(stars: 3);
          }
          if (!guest) await widget.state.set(winKey, '1');
        }
        if (mounted) setState(() => _saving = false);
      } catch (_) {
        if (mounted) {
          setState(() {
            _saving = false;
            _saveFailed = true;
          });
        }
      }
    });
    unawaited(_pending);
  }

  void _tap(int cell) {
    if (_saving || _solved || _profile != widget.state.activeProfile) return;
    final valid = switch (widget.mode) {
      ChessDiogen.knight => _board.canExtendKnight(_moves, cell),
      ChessDiogen.chain => _validValue(cell, _selected),
      ChessDiogen.queens => _validValue(cell, 1),
      ChessDiogen.arrows => _board.arrowCells.contains(cell),
    };
    setState(() {
      _invalid = !valid;
      if (!valid) return;
      switch (widget.mode) {
        case ChessDiogen.knight:
          _moves.add(cell);
        case ChessDiogen.chain:
          if (_selected == chainPieces.length || _cells[cell] == _selected) {
            _cells.remove(cell);
          } else {
            _cells.removeWhere((_, value) => value == _selected);
            _cells[cell] = _selected;
          }
        case ChessDiogen.queens:
          if (_cells.remove(cell) == null) _cells[cell] = 1;
        case ChessDiogen.arrows:
          final options = [
            for (var d = 0; d < directions.length; d++)
              if (_board.arrowTargets(cell, d).isNotEmpty) d,
          ];
          final index = options.indexOf(_cells[cell] ?? -1) + 1;
          if (index == options.length) {
            _cells.remove(cell);
          } else {
            _cells[cell] = options[index];
          }
      }
      _save();
    });
    unawaited(
      !valid
          ? _haptics.miss()
          : _solved && !_legacy
          ? Future<void>.value()
          : _solved
          ? _haptics.win()
          : _haptics.hit(),
    );
  }

  void _restart() {
    if (_saving || _profile != widget.state.activeProfile) return;
    _completion?.reset();
    if (!_legacy) _completion?.ladder.restoreAttemptLevel(_level);
    setState(() {
      _moves.clear();
      _cells
        ..clear()
        ..addAll(_board.given);
      _invalid = false;
      _save();
    });
  }

  String _cell(int index) {
    if (_board.blocked.contains(index)) {
      return widget.mode == ChessDiogen.arrows ? '■' : '×';
    }
    return switch (widget.mode) {
      ChessDiogen.knight =>
        _moves.contains(index)
            ? '${_moves.indexOf(index) + 1}'
            : index == _board.start
            ? '♘'
            : '',
      ChessDiogen.chain =>
        _cells.containsKey(index) ? chainPieces[_cells[index]!] : '',
      ChessDiogen.queens =>
        _board.clues[index]?.toString() ??
            (_cells.containsKey(index) ? '♕' : ''),
      ChessDiogen.arrows =>
        _board.clues[index]?.toString() ??
            (_cells.containsKey(index) ? arrowGlyphs[_cells[index]!] : ''),
    };
  }

  bool _locked(int cell) =>
      _board.blocked.contains(cell) ||
      switch (widget.mode) {
        ChessDiogen.knight => false,
        ChessDiogen.chain => _board.given.containsKey(cell),
        ChessDiogen.queens => _board.clues.containsKey(cell),
        ChessDiogen.arrows =>
          !_board.arrowCells.contains(cell) || _board.given.containsKey(cell),
      };

  Color _background(int cell, GameColors colors) {
    if (widget.mode == ChessDiogen.arrows && !_legacy) {
      if (_board.blocked.contains(cell)) return colors.stimulusField;
      if (_board.given.containsKey(cell)) {
        return Color.lerp(colors.cell, colors.selected, .22)!;
      }
      if (_board.arrowCells.contains(cell)) {
        return Color.lerp(colors.cell, colors.highlight, .18)!;
      }
      if (_board.isArrowCore(cell)) {
        return Color.lerp(colors.cell, colors.link, .16)!;
      }
      return colors.cellAlt;
    }
    if (_board.given.containsKey(cell)) {
      return Color.lerp(colors.cell, colors.highlight, .24)!;
    }
    if (widget.mode == ChessDiogen.knight &&
        _moves.isNotEmpty &&
        _moves.last == cell) {
      return Color.lerp(colors.cell, colors.selected, .25)!;
    }
    final size = _board.size;
    return (cell ~/ size + cell % size).isEven
        ? colors.cell
        : Color.lerp(colors.cellAlt, colors.link, .16)!;
  }

  Widget _cellContent(String content, GameColors colors, double maxSize) {
    final piece = switch (content) {
      '♔' => 'K',
      '♕' => 'Q',
      '♖' => 'R',
      '♗' => 'B',
      '♘' => 'N',
      '♙' => 'P',
      _ => null,
    };
    if (piece != null) {
      return Semantics(
        label: content,
        child: ChessPieceImage(type: piece, white: true, size: maxSize),
      );
    }
    return Text(
      content,
      style: TextStyle(
        fontSize: maxSize * .64,
        fontWeight: FontWeight.w700,
        color: content == '■' ? colors.reward : colors.onCell,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_completion == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final title = chessDiogenTitle(widget.mode);
    final size = _board.size;
    final result = _saving || _saveFailed || !_solved
        ? null
        : _legacy
        ? LevelResult.adapt(
            ReportOutcomeAdapter(
              layout: GameOutcomeLayout.inline,
              title: L.t('done'),
              titleKey: const Key('chess-diogen-win'),
              goalMet: true,
            ),
          )
        : _completion!.inlineResult(
            context,
            playNext: _next,
            titleKey: const Key('chess-diogen-win'),
          );
    final legacyLevels = [
      for (var level = 1; level <= _levels.length; level++)
        if (!_guest && _hasLegacy(level)) level,
    ];
    final game = GameShell(
      title: title,
      hud: [spatialLevelHud(_level - 1, _levels.length)],
      levelMap: !_legacy && !_guest,
      playLevel: !_legacy && !_guest ? _playLevel : null,
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: _restart,
        ),
      ],
      allowFavorite: false,
      toolbar: result,
      onBack: () => Navigator.of(context).pop(),
      field: (context, height) {
        final colors = GamePlaySurface.boardOf(context);
        return CenteredGameField.list(
          padding: const EdgeInsets.all(16),
          children: [
            if (legacyLevels.isNotEmpty)
              DropdownButton<int>(
                key: const Key('chess-diogen-legacy-boards'),
                value: _legacy ? _level : null,
                hint: Text(L.t('diogenUiChessDiogenPreviousBoard')),
                onChanged: _saving
                    ? null
                    : (level) {
                        if (level == null) return;
                        if (level == 0) {
                          _changeLevel(_completion!.ladder.level);
                        } else {
                          _changeLevel(level, legacy: true);
                        }
                      },
                items: [
                  if (_legacy) DropdownMenuItem(value: 0, child: Text(title)),
                  for (final level in legacyLevels)
                    DropdownMenuItem(
                      value: level,
                      child: Text(
                        "${L.t('diogenUiChessDiogenPreviousBoard')} $level${_won(level, legacy: true) ? ' ✓' : ''}",
                      ),
                    ),
                ],
              ),
            if (widget.mode == ChessDiogen.knight)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  '${_moves.length}/${_board.goal}',
                  textAlign: TextAlign.center,
                ),
              ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: AspectRatio(
                aspectRatio: 1,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    GridView.count(
                      padding: EdgeInsets.zero,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: size,
                      children: [
                        for (var i = 0; i < _board.cellCount; i++)
                          Material(
                            color: _background(i, colors),
                            child: InkWell(
                              key: Key('chess-diogen-cell-$i'),
                              onTap: _locked(i) || _saving || _solved
                                  ? null
                                  : () => _tap(i),
                              child: Semantics(
                                label:
                                    '${String.fromCharCode(97 + i % size)}${size - i ~/ size}',
                                child: Center(
                                  child: LayoutBuilder(
                                    builder: (_, box) => _cellContent(
                                      _cell(i),
                                      colors,
                                      box.maxWidth * .72,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (widget.mode == ChessDiogen.knight && _moves.length > 1)
                      IgnorePointer(
                        child: CustomPaint(
                          painter: _KnightLines(
                            List.of(_moves),
                            colors.inkPlaced,
                            size,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (widget.mode == ChessDiogen.chain)
              Wrap(
                spacing: 6,
                children: [
                  for (var i = 0; i <= chainPieces.length; i++)
                    ChoiceChip(
                      key: Key('chess-diogen-piece-$i'),
                      label: i == chainPieces.length
                          ? Text(L.t('a11yErase'))
                          : _cellContent(chainPieces[i], colors, 27),
                      selected: _selected == i,
                      onSelected: _solved || _board.given.containsValue(i)
                          ? null
                          : (_) => setState(() => _selected = i),
                    ),
                ],
              ),
            if (_invalid)
              Text(
                L.t('diogenUiChessDiogenMoveUnavailable'),
                style: TextStyle(color: colors.wrongInk),
              ),
            if (_saveFailed)
              TextButton(
                onPressed: () => setState(_save),
                child: Text(
                  L.t('diogenUiChessDiogenChainChallengeScreenRetrySaving'),
                ),
              ),
            if (!_solved)
              Wrap(
                children: [
                  if (widget.mode == ChessDiogen.knight && _moves.isNotEmpty)
                    TextButton(
                      onPressed: _saving
                          ? null
                          : () => setState(() {
                              _moves.removeLast();
                              _invalid = false;
                              _save();
                            }),
                      child: Text(
                        L.t('diogenUiChessDiogenChainChallengeScreenUndoMove'),
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    );
    return diogenModeEntry(
      context,
      id: 'chess_diogen_${widget.mode.id}',
      ladder: _completion?.ladder,
      prepare: (level) {
        _completion!.reset();
        _loadLevel(level);
      },
      rule: _rule(widget.mode, _board),
      game: game,
      teaching: DiogenModeTeaching(
        preview: Center(
          child: _DiogenChessField(
            board: _board,
            mode: widget.mode,
            moves: _moves,
            cells: _cells,
            legacy: _legacy,
          ),
        ),
        lesson: () => chessDiogenLesson(widget.mode),
      ),
    );
  }
}

class _KnightLines extends CustomPainter {
  _KnightLines(this.path, this.color, this.size);
  final List<int> path;
  final Color color;
  final int size;

  @override
  void paint(Canvas canvas, Size bounds) {
    Offset point(int i) => Offset(
      (i % size + .5) * bounds.width / size,
      (i ~/ size + .5) * bounds.height / size,
    );
    final paint = Paint()
      ..color = color.withValues(alpha: .55)
      ..strokeWidth = 3;
    for (var i = 1; i < path.length; i++) {
      canvas.drawLine(point(path[i - 1]), point(path[i]), paint);
    }
  }

  @override
  bool shouldRepaint(_KnightLines oldDelegate) =>
      oldDelegate.path != path ||
      oldDelegate.color != color ||
      oldDelegate.size != size;
}

NativeSpatialLesson chessDiogenLesson(ChessDiogen mode) {
  final board = mode.levels.first;
  SpatialLessonFrame frame(
    String explanation, {
    List<int> moves = const [],
    Map<int, int> cells = const {},
    Set<int> marked = const {},
  }) => (
    explanation: explanation,
    field: (_, side) => Center(
      child: SizedBox(
        width: side,
        child: _DiogenChessField(
          board: board,
          mode: mode,
          moves: moves,
          cells: cells,
          marked: marked,
        ),
      ),
    ),
  );
  return NativeSpatialLesson(switch (mode) {
    ChessDiogen.knight => [
      frame(L.t('diogenTeachKnightStart'), moves: [0], marked: {0, 6}),
      frame(L.t('diogenTeachKnightMove'), moves: [0, 6], marked: {0, 6}),
    ],
    ChessDiogen.queens => [
      frame(
        L.t('diogenTeachQueenColumn'),
        cells: {12: 0},
        marked: {0, 4, 8, 12},
      ),
      frame(
        L.t('diogenTeachQueenDiagonal'),
        cells: {12: 0, 15: 0},
        marked: {0, 5, 10, 15},
      ),
    ],
    ChessDiogen.chain => [
      frame(L.t('diogenTeachChainRook'), cells: {0: 0, 1: 1}, marked: {0, 1}),
      frame(
        L.t('diogenTeachChainBishop'),
        cells: {0: 0, 1: 1, 11: 2},
        marked: {1, 6, 11},
      ),
    ],
    ChessDiogen.arrows => [
      frame(L.t('diogenTeachArrowsEdge'), cells: {3: 4}, marked: {3, 4}),
      frame(
        L.t('diogenTeachArrowsInward'),
        cells: {3: 6},
        marked: {3, ...board.arrowTargets(3, 6)},
      ),
    ],
  });
}

class _DiogenChessField extends StatelessWidget {
  const _DiogenChessField({
    required this.board,
    required this.mode,
    required this.moves,
    required this.cells,
    this.legacy = false,
    this.marked = const {},
  });
  final DiogenBoard board;
  final ChessDiogen mode;
  final List<int> moves;
  final Map<int, int> cells;
  final bool legacy;
  final Set<int> marked;

  String _cell(int index) {
    if (board.blocked.contains(index)) {
      return mode == ChessDiogen.arrows ? '■' : '×';
    }
    return switch (mode) {
      ChessDiogen.knight =>
        moves.contains(index)
            ? '${moves.indexOf(index) + 1}'
            : index == board.start
            ? '♘'
            : '',
      ChessDiogen.chain =>
        cells.containsKey(index) ? chainPieces[cells[index]!] : '',
      ChessDiogen.queens =>
        board.clues[index]?.toString() ?? (cells.containsKey(index) ? '♕' : ''),
      ChessDiogen.arrows =>
        board.clues[index]?.toString() ??
            (cells.containsKey(index) ? arrowGlyphs[cells[index]!] : ''),
    };
  }

  Color _background(int cell, GameColors colors) {
    if (mode == ChessDiogen.arrows && !legacy) {
      if (board.blocked.contains(cell)) return colors.onCell;
      if (board.given.containsKey(cell)) return colors.highlight;
      if (board.arrowCells.contains(cell)) return colors.cellAlt;
      if (board.isArrowCore(cell)) return colors.highlight;
      return colors.cellAlt;
    }
    if (board.given.containsKey(cell)) return colors.cellAlt;
    final size = board.size;
    return (cell ~/ size + cell % size).isEven
        ? colors.cellAlt
        : colors.highlight;
  }

  @override
  Widget build(BuildContext context) {
    final size = board.size;
    final colors = GamePlaySurface.boardOf(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: size > 6 ? 560 : 320),
      child: AspectRatio(
        aspectRatio: 1,
        child: Stack(
          fit: StackFit.expand,
          children: [
            GridView.count(
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: size,
              children: [
                for (var i = 0; i < board.cellCount; i++)
                  Material(
                    color: marked.contains(i)
                        ? colors.highlight
                        : _background(i, colors),
                    child: InkWell(
                      key: Key('chess-diogen-cell-$i'),
                      child: Semantics(
                        label:
                            '${String.fromCharCode(97 + i % size)}${size - i ~/ size}',
                        child: Center(
                          child: Text(
                            _cell(i),
                            style: TextStyle(
                              fontSize: size > 6 ? 18 : 25,
                              color:
                                  mode == ChessDiogen.arrows &&
                                      !legacy &&
                                      board.blocked.contains(i)
                                  ? colors.cell
                                  : null,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (mode == ChessDiogen.knight && moves.length > 1)
              IgnorePointer(
                child: CustomPaint(
                  painter: _TeachingKnightLines(
                    List.of(moves),
                    colors.selected,
                    size,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TeachingKnightLines extends CustomPainter {
  _TeachingKnightLines(this.path, this.color, this.size);
  final List<int> path;
  final Color color;
  final int size;

  @override
  void paint(Canvas canvas, Size bounds) {
    Offset point(int i) => Offset(
      (i % size + .5) * bounds.width / size,
      (i ~/ size + .5) * bounds.height / size,
    );
    final paint = Paint()
      ..color = color.withValues(alpha: .55)
      ..strokeWidth = 3;
    for (var i = 1; i < path.length; i++) {
      canvas.drawLine(point(path[i - 1]), point(path[i]), paint);
    }
  }

  @override
  bool shouldRepaint(_TeachingKnightLines oldDelegate) =>
      oldDelegate.path != path ||
      oldDelegate.color != color ||
      oldDelegate.size != size;
}
