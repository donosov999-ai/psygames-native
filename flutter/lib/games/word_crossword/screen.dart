import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_sound_family.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/hub_screen.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/resume_store.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../spatial_hub/native_lesson.dart';
import '../word_puzzles/locale.dart';
import '../word_fill/screen.dart';
import 'bank.dart';
import 'fragment_crossword.dart';
import 'kropki_bank.dart';
import 'model.dart';
import 'shaded.dart';
import 'x_crossword.dart';

typedef _PlacedWord = ({CrosswordCell start, bool down});

enum WordCrosswordMode {
  diagramless(
    '/games/word-crossword?mode=diagramless',
    'diagramlessCrosswordTitle',
  ),
  scrabble('/games/word-crossword?mode=scrabble', 'scrabbleCrosswordTitle'),
  kropki('/games/word-crossword?mode=kropki', 'kropkiCrosswordTitle'),
  x('/games/word-crossword?mode=x', 'xCrosswordTitle'),
  fragments('/games/word-crossword?mode=fragments', 'fragmentCrosswordTitle');

  const WordCrosswordMode(this.route, this.title);
  final String route;
  final String title;

  String get rules => switch (this) {
    diagramless => 'diagramlessCrosswordRules',
    scrabble => 'scrabbleCrosswordRules',
    kropki => 'kropkiCrosswordRules',
    x => 'xCrosswordRules',
    fragments => 'fragmentCrosswordRules',
  };

  List<WordCrosswordBoard>? bank(String language) => switch (this) {
    diagramless => diagramlessBanks[language],
    scrabble => scrabbleBanks[language],
    kropki => kropkiCrosswordBanks[language],
    x => xCrosswordBanks[language],
    fragments => fragmentCrosswordBanks[language],
  };

  String progressId(String language) =>
      wordPuzzleProgressId('word_crossword_$name', language);

  HubCard card(String language) => HubCard(
    route: route,
    icon: 'grid',
    nameKey: title,
    descKey: rules,
    type: null,
    levelKey: progressId(language),
  );
}

HubModeGroup? wordCrosswordGroup(String language) {
  final modes = WordCrosswordMode.values
      .where((mode) => mode.bank(language) != null)
      .toList();
  final keyboardModes = [
    WordFillMode.jumping,
    WordFillMode.doubleCrossword,
    WordFillMode.scrabbleSnakes,
  ].where((mode) => mode.levelCount(language) != null).toList();
  if (modes.length + keyboardModes.length < 2) return null;
  return HubModeGroup(
    'wordCrosswordFamilyTitle',
    [
      for (final mode in modes) mode.route,
      for (final mode in keyboardModes) mode.route,
    ],
    nativeHomes: true,
    previewAboveModes: true,
    setupLevelLimits: {
      for (final mode in modes) mode.route: mode.bank(language)!.length,
      for (final mode in keyboardModes) mode.route: mode.levelCount(language)!,
    },
    modeExamples: {
      for (final mode in keyboardModes) mode.route: mode.preview(language),
      for (final mode in modes)
        mode.route: _CrosswordGrid(
          board: mode.bank(language)!.first,
          filled: mode.bank(language)!.first.givens,
        ),
    },
  );
}

class WordCrosswordScreen extends StatefulWidget {
  const WordCrosswordScreen({
    super.key,
    required this.state,
    required this.mode,
  });

  final SharedState state;
  final WordCrosswordMode mode;

  @override
  State<WordCrosswordScreen> createState() => _WordCrosswordState();
}

class _WordCrosswordState extends State<WordCrosswordScreen> {
  late final _bank = widget.mode.bank(widget.state.wordLanguage);
  late final _id = widget.mode.progressId(widget.state.wordLanguage);
  late final _ladder = LevelLadder(
    gameId: _id,
    store: SharedLevelStore(widget.state),
    maxLevel: _bank!.length,
  );
  late final _resume = ResumeStore(widget.state, _id, 1);
  late final _personal = !GamePreset.isTransit && !GamePreset.isWarmup;
  final _placed = <String, _PlacedWord>{};
  final _shaded = <CrosswordCell>{};
  bool _shadeTool = false;
  int _level = 1;
  bool _down = false;
  bool _playing = false;
  bool _ready = false;
  bool _busy = false;
  bool? _won;
  String? _active;
  CrosswordCell? _error;
  bool _failedLayout = false;

  WordCrosswordBoard get _board => _bank![_level - 1];
  ShadedCrosswordBoard? get _shadedBoard => switch (_board) {
    final ShadedCrosswordBoard board => board,
    _ => null,
  };

  Map<CrosswordCell, String> _tiles({String? without}) => {
    ..._board.givens,
    for (final entry in _placed.entries)
      if (entry.key != without)
        ..._board.placement(
          entry.key,
          entry.value.start,
          down: entry.value.down,
        ),
  };

  @override
  void initState() {
    super.initState();
    if (_bank != null) unawaited(_load());
  }

  Future<void> _load() async {
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      _ready = true;
      _playing = GamePreset.autostart || !_personal;
      _restore();
    });
  }

  bool _compatible(String word, _PlacedWord placement) {
    final occupied = _tiles(without: word);
    return _board
        .placement(word, placement.start, down: placement.down)
        .entries
        .every(
          (entry) =>
              _board.inside(entry.key) &&
              !_shaded.contains(entry.key) &&
              (occupied[entry.key] == null ||
                  occupied[entry.key] == entry.value),
        );
  }

  void _restore() {
    _level = _ladder.level.clamp(1, _bank!.length);
    _placed.clear();
    _shaded.clear();
    _shadeTool = false;
    _active = null;
    _error = null;
    _failedLayout = false;
    _down = false;
    final draft = _personal ? _resume.peek() : null;
    final placements = draft?['placed'];
    if (draft?['level'] != _level || placements is! Map) return;
    for (final word in _board.words) {
      if (placements[word] case [
        final int row,
        final int column,
        final bool down,
      ]) {
        final value = (start: (row: row, column: column), down: down);
        if (_compatible(word, value)) _placed[word] = value;
      }
    }
    if (_shadedBoard != null && draft?['shaded'] is List) {
      final shaded = draft!['shaded'] as List;
      final filled = _tiles();
      for (final coordinates in shaded) {
        if (coordinates case [final int row, final int column]) {
          final cell = (row: row, column: column);
          if (_board.inside(cell) && !filled.containsKey(cell)) {
            _shaded.add(cell);
          }
        }
      }
    }
    _failedLayout =
        _placed.length == _board.words.length && !_board.accepts(_tiles());
  }

  Future<void> _save() async {
    if (!_personal) return;
    if (_placed.isEmpty && _shaded.isEmpty) {
      await _resume.clear();
    } else {
      await _resume.save({
        'level': _level,
        if (_shadedBoard != null)
          'shaded': [
            for (final cell in _shaded) [cell.row, cell.column],
          ],
        'placed': {
          for (final entry in _placed.entries)
            entry.key: [
              entry.value.start.row,
              entry.value.start.column,
              entry.value.down,
            ],
        },
      });
    }
  }

  Future<void> _change(CrosswordCell? start) async {
    if (_busy || _won != null) return;
    final feedback = GameCues(widget.state);
    if (_shadeTool && start != null) {
      if (_tiles().containsKey(start)) {
        setState(() => _error = start);
        unawaited(feedback.miss());
        return;
      }
      setState(() {
        _busy = true;
        _error = null;
        if (!_shaded.remove(start)) _shaded.add(start);
      });
      await _completeMove(feedback, true);
      return;
    }
    final word = _active;
    if (word == null) return;
    if (start != null && !_compatible(word, (start: start, down: _down))) {
      setState(() => _error = start);
      unawaited(feedback.miss());
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      if (start == null) {
        _placed.remove(word);
      } else {
        _placed[word] = (start: start, down: _down);
        _active =
            _board.words
                .where((word) => !_placed.containsKey(word))
                .firstOrNull ??
            word;
      }
      _failedLayout =
          _placed.length == _board.words.length && !_board.accepts(_tiles());
    });
    await _completeMove(feedback, start != null);
  }

  Future<void> _completeMove(GameCues feedback, bool placed) async {
    try {
      final board = _shadedBoard;
      if (_placed.length == _board.words.length &&
          !_failedLayout &&
          (board == null || board.acceptsShading(_tiles(), _shaded))) {
        unawaited(feedback.win());
        final counted = await _ladder.win(stars: 3);
        if (_personal) await _resume.clear();
        if (mounted) setState(() => _won = counted);
      } else {
        if (_failedLayout) {
          unawaited(feedback.miss());
        } else if (placed) {
          unawaited(feedback.hit());
        }
        await _save();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _next() {
    if (_level == _bank!.length) {
      GameShell.leaveFrom(context);
    } else {
      setState(() {
        _won = null;
        _restore();
      });
    }
  }

  void _lesson() {
    final board = _bank!.first;
    final solved = board.solutions().single;
    final first = board.runs(solved).first;
    final visible = board.placement(first.text, first.start, down: first.down);
    NativeSpatialLesson([
      (
        explanation: L.f('wordCrosswordLessonFirst', {'word': first.text}),
        field: (_, side) => _CrosswordGrid(
          board: board,
          filled: board.givens,
          active: {first.start},
        ),
      ),
      (
        explanation: L.t('wordCrosswordLessonSecond'),
        field: (_, side) => _CrosswordGrid(
          board: board,
          filled: {...board.givens, ...visible},
          active: visible.keys.toSet(),
        ),
      ),
    ]).open(
      context,
      title: L.t(widget.mode.title),
      rule: L.t(widget.mode.rules),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_bank == null) {
      return Scaffold(body: Center(child: Text(L.t('diogenLoadError'))));
    }
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final guest = LevelResult.authoredBoardWin(context, _ladder);
    final placement = _placed[_active];
    final active = placement == null
        ? const <CrosswordCell>{}
        : _board
              .placement(_active!, placement.start, down: placement.down)
              .keys
              .toSet();
    final enabled = !_busy && _won == null;
    return GameShell(
      title: L.t(widget.mode.title),
      onLesson: _lesson,
      allowPause: _playing,
      setupLadder: _playing ? null : _ladder,
      onSetupLevelChanged: _playing ? null : () => setState(_restore),
      startAction: _playing
          ? null
          : GameStartAction(
              onTap: () => setState(() {
                _playing = true;
                _active ??= _board.words
                    .where((word) => !_placed.containsKey(word))
                    .firstOrNull;
              }),
            ),
      hud: [
        if (_shadedBoard?.expectedShades case final int count)
          HudItem(
            label: L.t('wordCrosswordShade'),
            value: '${_shaded.length}/$count',
            icon: Icons.square,
          ),
        HudItem(
          label: L.t('level'),
          value: '$_level',
          icon: Icons.flag_outlined,
        ),
        HudItem(
          label: L.t('commonLettersPlaced'),
          value: '${_placed.length}/${_board.words.length}',
          icon: Icons.grid_view,
        ),
      ],
      field: (_, height) => _playing
          ? CenteredGameField.list(
              padding: const EdgeInsets.all(12),
              children: [
                _CrosswordGrid(
                  board: _board,
                  filled: _tiles(),
                  shaded: _shaded,
                  active: _shadeTool ? const {} : active,
                  error: _error,
                  onCell: enabled ? _change : null,
                ),
                if (_board.clues.isNotEmpty) _ClueLengths(board: _board),
                if (_board case final FragmentCrosswordBoard fragments)
                  Text(
                    '│ = ${fragments.completions.map((value) => value ?? '■').join(' / ')}',
                    textAlign: TextAlign.center,
                  ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  children: [
                    for (final word in _board.words)
                      ChoiceChip(
                        key: ValueKey('word-crossword-word-$word'),
                        label: Text(word),
                        selected: !_shadeTool && _active == word,
                        onSelected: enabled
                            ? (_) => setState(() {
                                _active = word;
                                _shadeTool = false;
                                _down = _placed[word]?.down ?? _down;
                                _error = null;
                              })
                            : null,
                      ),
                  ],
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    if (_shadedBoard != null)
                      FilterChip(
                        key: const Key('word-crossword-shade'),
                        label: Text(L.t('wordCrosswordShade')),
                        selected: _shadeTool,
                        onSelected: enabled
                            ? (selected) => setState(() {
                                _shadeTool = selected;
                                _error = null;
                              })
                            : null,
                      ),
                    if (!_shadeTool)
                      TextButton.icon(
                        key: const Key('word-crossword-direction'),
                        onPressed: enabled
                            ? () => setState(() => _down = !_down)
                            : null,
                        icon: Icon(
                          _down ? Icons.arrow_downward : Icons.arrow_forward,
                        ),
                        label: Text(
                          L.t(
                            _down ? 'wordCrosswordDown' : 'wordCrosswordAcross',
                          ),
                        ),
                      ),
                    if (!_shadeTool && placement != null)
                      IconButton(
                        tooltip: L.t('a11yErase'),
                        onPressed: enabled ? () => _change(null) : null,
                        icon: const Icon(Icons.backspace_outlined),
                      ),
                  ],
                ),
                if (_failedLayout)
                  Text(L.t('wordCrosswordRetry'), textAlign: TextAlign.center),
              ],
            )
          : SetupScroll(
              height: height,
              shellOwnsStart: true,
              onStart: null,
              children: [
                GameSetupLead.ranked(
                  slug: _id,
                  icon: Icons.grid_on,
                  preview: CompactGameExample(
                    child: _CrosswordGrid(board: _board, filled: _board.givens),
                  ),
                  ladder: _ladder,
                  onPick: (level) => setState(() {
                    _ladder.selectForSetup(level);
                    _restore();
                  }),
                ),
                Text(L.t(widget.mode.rules), textAlign: TextAlign.center),
              ],
            ),
      toolbar: _won == null
          ? null
          : GamePreset.isTransit
          ? guest == null
                ? null
                : LevelResult.pendingBoard(authoredWin: guest)
          : LevelResult.rankedRound(
              layout: GameOutcomeLayout.inline,
              passed: true,
              countedWin: _won!,
              playedLevel: _level,
              ladder: _ladder,
              next: _next,
              nextLabel: _level == _bank.length ? L.t('done') : null,
            ),
    );
  }
}

class _ClueLengths extends StatelessWidget {
  const _ClueLengths({required this.board});

  final WordCrosswordBoard board;

  @override
  Widget build(BuildContext context) {
    final numbers = board.clueNumbers;
    final ordered = board.clues.toList()
      ..sort(
        (first, second) =>
            numbers[first.start]!.compareTo(numbers[second.start]!),
      );
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        children: [
          for (final down in [false, true])
            Text(
              '${L.t(down ? 'wordCrosswordDown' : 'wordCrosswordAcross')}: '
              '${ordered.where((clue) => clue.down == down).map((clue) => '${numbers[clue.start]} (${clue.length})').join(' · ')}',
              textAlign: TextAlign.center,
            ),
        ],
      ),
    );
  }
}

class _CrosswordGrid extends StatelessWidget {
  const _CrosswordGrid({
    required this.board,
    required this.filled,
    this.active = const {},
    this.shaded = const {},
    this.error,
    this.onCell,
  });

  final WordCrosswordBoard board;
  final Map<CrosswordCell, String> filled;
  final Set<CrosswordCell> active;
  final Set<CrosswordCell> shaded;
  final CrosswordCell? error;
  final ValueChanged<CrosswordCell>? onCell;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final clues = board.clueNumbers;
    final xBoard = board is XCrosswordBoard ? board as XCrosswordBoard : null;
    final fragmentBoard = board is FragmentCrosswordBoard
        ? board as FragmentCrosswordBoard
        : null;
    return Center(
      child: LayoutBuilder(
        builder: (context, bounds) {
          final gutter = xBoard == null ? 0.0 : .48;
          final side = math.min(
            math.min(bounds.maxWidth, 500) / (board.width + gutter),
            bounds.maxHeight / (board.height + gutter),
          );
          final offset = side * gutter;
          final width = side * board.width + offset;
          final dotSize = side * .23;
          return SizedBox(
            width: width,
            child: Stack(
              children: [
                Padding(
                  padding: EdgeInsets.only(left: offset, top: offset),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var row = 0; row < board.height; row++)
                        Row(
                          children: [
                            for (var column = 0; column < board.width; column++)
                              Expanded(
                                child: Builder(
                                  builder: (context) {
                                    final cell = (row: row, column: column);
                                    final selected = active.contains(cell);
                                    return AspectRatio(
                                      aspectRatio: 1,
                                      child: Material(
                                        color: cell == error
                                            ? colors.wrongFill
                                            : shaded.contains(cell)
                                            ? GameColors.auroraLight.onCell
                                            : selected
                                            ? colors.selected
                                            : board.givens.containsKey(cell)
                                            ? colors.cellAlt
                                            : colors.cell,
                                        shape: RoundedRectangleBorder(
                                          side: BorderSide(
                                            color: colors.boardLine,
                                          ),
                                        ),
                                        child: InkWell(
                                          key: ValueKey(
                                            'word-crossword-cell-$row-$column',
                                          ),
                                          onTap: onCell == null
                                              ? null
                                              : () => onCell!(cell),
                                          child: Stack(
                                            children: [
                                              if (clues[cell] != null)
                                                Positioned(
                                                  top: 3,
                                                  left: 4,
                                                  child: Text(
                                                    '${clues[cell]}',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      color: selected
                                                          ? colors.onStrong
                                                          : colors.onCell,
                                                    ),
                                                  ),
                                                ),
                                              if (fragmentBoard?.fragments
                                                      .contains(cell) ==
                                                  true)
                                                Positioned(
                                                  top: 2,
                                                  left: 4,
                                                  child: Text(
                                                    '│',
                                                    style: TextStyle(
                                                      color:
                                                          shaded.contains(cell)
                                                          ? GameColors
                                                                .auroraDark
                                                                .onCell
                                                          : selected
                                                          ? colors.onStrong
                                                          : colors.onCell,
                                                    ),
                                                  ),
                                                ),
                                              Center(
                                                child: Text(
                                                  filled[cell] ?? '',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    color: selected
                                                        ? colors.onStrong
                                                        : colors.onCell,
                                                  ),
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
                          ],
                        ),
                    ],
                  ),
                ),
                if (xBoard != null) ...[
                  for (final (column, count) in xBoard.columns.indexed)
                    Positioned(
                      left: offset + column * side,
                      width: side,
                      top: 0,
                      height: offset,
                      child: Center(child: Text('$count')),
                    ),
                  for (final (row, count) in xBoard.rows.indexed)
                    Positioned(
                      top: offset + row * side,
                      width: offset,
                      height: side,
                      left: 0,
                      child: Center(child: Text('$count')),
                    ),
                ],
                for (final dot in board.dots)
                  Positioned(
                    left:
                        (dot.before.column + (dot.down ? .5 : 1)) * side -
                        dotSize / 2,
                    top:
                        (dot.before.row + (dot.down ? 1 : .5)) * side -
                        dotSize / 2,
                    child: IgnorePointer(
                      child: Semantics(
                        label: L.t(
                          dot.dark ? 'kropkiDarkDot' : 'kropkiLightDot',
                        ),
                        child: Container(
                          width: dotSize,
                          height: dotSize,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: dot.dark
                                ? GameColors.auroraLight.onCell
                                : GameColors.auroraDark.onCell,
                            border: Border.all(
                              color: dot.dark
                                  ? GameColors.auroraDark.onCell
                                  : GameColors.auroraLight.onCell,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
