import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_sound_family.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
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
import '../double_crossword/bank.dart';
import '../double_crossword/model.dart';
import '../jump_crossword/bank.dart';
import '../jump_crossword/model.dart';
import '../spatial_hub/native_lesson.dart';
import '../word_crossword/model.dart';
import '../word_labyrinth/bank.dart';
import '../word_labyrinth/model.dart';
import '../word_puzzles/locale.dart';
import '../word_snakes/bank.dart';
import '../word_snakes/model.dart';

enum WordFillMode {
  jumping('/games/word-crossword?mode=jumping', 'jumpingCrossword'),
  doubleCrossword('/games/word-crossword?mode=double', 'doubleCrossword'),
  labyrinth('/games/word-labyrinth', 'wordLabyrinth'),
  scrabbleSnakes('/games/word-crossword?mode=snakes', 'scrabbleSnakes');

  const WordFillMode(this.route, this.key);
  final String route;
  final String key;

  String get title => '${key}Title';
  String get rules => '${key}Rules';

  List<_WordFillLevel>? _bank(String language) => switch (this) {
    jumping =>
      jumpingCrosswordBanks[language]?.map(_WordFillLevel.jumping).toList(),
    doubleCrossword =>
      doubleCrosswordBanks[language]?.map(_WordFillLevel.doubleGrid).toList(),
    labyrinth =>
      wordLabyrinthBanks[language]?.map(_WordFillLevel.labyrinth).toList(),
    scrabbleSnakes =>
      scrabbleSnakesBanks[language]
          ?.map(_WordFillLevel.scrabbleSnakes)
          .toList(),
  };

  String progressId(String language) =>
      wordPuzzleProgressId('word_fill_$name', language);

  HubCard card(String language) => HubCard(
    route: route,
    icon: 'grid',
    nameKey: title,
    descKey: rules,
    type: null,
    levelKey: progressId(language),
  );

  int? levelCount(String language) => _bank(language)?.length;

  Widget preview(String language) =>
      _WordFillGrid(board: _bank(language)!.first);
}

class _WordFillLevel {
  _WordFillLevel.jumping(JumpCrosswordBoard board)
    : this(
        width: board.width,
        height: board.height,
        unavailable: board.walls,
        editable: board.open.toSet(),
        givens: board.givens,
        hint: null,
        words: [for (final item in board.words) '${item.text} (${item.span})'],
        alphabet: [...board.keypad, JumpCrosswordBoard.jump],
        target: board.open.length,
        accepts: board.accepts,
        solve: board.solutions,
        arrows: const {},
      );

  _WordFillLevel.doubleGrid(DoubleCrosswordBoard board)
    : this(
        width: board.width,
        height: board.height,
        unavailable: board.black,
        editable: board.open.toSet(),
        givens: board.givens,
        words: board.words,
        hint: L.f('doubleCrosswordShown', {
          'letters': board.shownLetters.join(', '),
        }),
        alphabet: _letters(board.words),
        target: board.open.length,
        accepts: board.accepts,
        solve: board.solutions,
        arrows: const {},
      );

  _WordFillLevel.labyrinth(WordLabyrinthBoard board)
    : this(
        width: board.width,
        height: board.height,
        unavailable: board.blocked,
        editable: board.visibleCells.difference(board.blocked),
        hint: null,
        givens: board.givens,
        words: board.words,
        alphabet: _letters(board.words),
        target: board.words.fold(
          0,
          (sum, word) => sum + word.characters.length,
        ),
        accepts: board.accepts,
        solve: board.solutions,
        arrows: {
          for (final spiral in board.spirals)
            for (var i = 0; i < spiral.length - 1; i++)
              spiral[i]: _arrow(spiral[i], spiral[i + 1]),
        },
      );

  _WordFillLevel.scrabbleSnakes(ScrabbleSnakesBoard board)
    : this(
        width: board.width,
        height: board.height,
        unavailable: const {},
        editable: board.cells.toSet(),
        givens: board.starts,
        words: board.words,
        hint: L.t('scrabbleSnakesMarks'),
        alphabet: [
          ..._letters(board.words),
          ScrabbleSnakesBoard.empty,
          ScrabbleSnakesBoard.shade,
        ],
        target: board.cells.length,
        accepts: board.accepts,
        solve: board.solutions,
        arrows: const {},
      );

  const _WordFillLevel({
    required this.width,
    required this.height,
    required this.unavailable,
    required this.editable,
    required this.givens,
    required this.words,
    required this.alphabet,
    required this.target,
    required this.accepts,
    required this.solve,
    required this.arrows,
    required this.hint,
  });

  final int width;
  final int height;
  final Set<CrosswordCell> unavailable;
  final Set<CrosswordCell> editable;
  final Map<CrosswordCell, String> givens;
  final List<String> words;
  final List<String> alphabet;
  final int target;
  final bool Function(Map<CrosswordCell, String>) accepts;
  final Iterable<Map<CrosswordCell, String>> Function() solve;
  final Map<CrosswordCell, IconData> arrows;
  final String? hint;

  static List<String> _letters(List<String> words) =>
      {for (final word in words) ...word.characters}.toList()..sort();

  static IconData _arrow(CrosswordCell from, CrosswordCell to) {
    if (to.column > from.column) return Icons.chevron_right;
    if (to.column < from.column) return Icons.chevron_left;
    return to.row > from.row ? Icons.expand_more : Icons.expand_less;
  }
}

class WordFillScreen extends StatefulWidget {
  const WordFillScreen({super.key, required this.state, required this.mode});

  final SharedState state;
  final WordFillMode mode;

  @override
  State<WordFillScreen> createState() => _WordFillState();
}

class _WordFillState extends State<WordFillScreen> {
  late final _locale = widget.state.wordLanguage;
  late final _bank = widget.mode._bank(_locale);
  late final _id = widget.mode.progressId(_locale);
  late final _ladder = LevelLadder(
    gameId: _id,
    store: SharedLevelStore(widget.state),
    maxLevel: _bank!.length,
  );
  late final _personal = !GamePreset.isTransit && !GamePreset.isWarmup;
  late final _resume = ResumeStore(widget.state, _id, 1);
  late final _haptics = GameCues(widget.state);

  final _filled = <CrosswordCell, String>{};
  CrosswordCell? _selected;
  bool _ready = false, _playing = false, _busy = false, _wrong = false;
  bool? _won;
  int _level = 1;

  _WordFillLevel get _board => _bank![_level - 1];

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

  void _restore() {
    _level = _ladder.level.clamp(1, _bank!.length);
    _wrong = false;
    _filled
      ..clear()
      ..addAll(_board.givens);
    final draft = _personal ? _resume.peek() : null;
    if (draft?['level'] == _level && draft?['cells'] is List) {
      for (final entry in (draft!['cells'] as List)) {
        if (entry case [final int row, final int column, final String value]) {
          final cell = (row: row, column: column);
          if (_board.editable.contains(cell) &&
              !_board.givens.containsKey(cell) &&
              _board.alphabet.contains(value)) {
            _filled[cell] = value;
          }
        }
      }
    }
    _selected = _board.editable
        .where((cell) => !_filled.containsKey(cell))
        .firstOrNull;
  }

  Future<void> _enter(String? value) async {
    final cell = _selected;
    if (cell == null || _busy || _won != null || _filled[cell] == value) return;
    setState(() {
      _busy = true;
      if (value == null) {
        _filled.remove(cell);
      } else {
        _filled[cell] = value;
      }
    });
    try {
      final accepted = _board.accepts(_filled);
      if (accepted) {
        final won = await _ladder.win(stars: 3);
        if (_personal) await _resume.clear();
        unawaited(_haptics.win());
        if (mounted) {
          setState(() {
            _wrong = false;
            _won = won;
          });
        }
      } else {
        final wrong = _filled.length >= _board.target;
        if (value != null) unawaited(wrong ? _haptics.miss() : _haptics.hit());
        if (mounted) setState(() => _wrong = wrong);
        if (_personal) {
          await _resume.save({
            'level': _level,
            'cells': [
              for (final entry in _filled.entries)
                if (!_board.givens.containsKey(entry.key))
                  [entry.key.row, entry.key.column, entry.value],
            ],
          });
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _next() {
    if (_level == _bank!.length) {
      GameShell.leaveFrom(context);
      return;
    }
    setState(() {
      _won = null;
      _restore();
    });
  }

  void _lesson() {
    final sample = _bank!.first;
    final answer = sample.solve().single;
    final first = answer.keys.firstWhere(
      (cell) => !sample.givens.containsKey(cell),
    );
    final value = answer[first]!;
    NativeSpatialLesson([
      (
        explanation: L.f('wordFillLesson', {'letter': value}),
        field: (_, side) => _WordFillGrid(board: sample, selected: first),
      ),
      (
        explanation: L.t(widget.mode.rules),
        field: (_, side) =>
            _WordFillGrid(board: sample, filled: answer, selected: first),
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
    final playable = !_busy && _won == null;
    final colors = GamePlaySurface.boardOf(context);
    return GameShell(
      title: L.t(widget.mode.title),
      allowPause: _playing,
      onLesson: _lesson,
      setupLadder: _playing ? null : _ladder,
      onSetupLevelChanged: _playing ? null : () => setState(_restore),
      startAction: _playing
          ? null
          : GameStartAction(onTap: () => setState(() => _playing = true)),
      hud: [
        HudItem(
          label: L.t('level'),
          value: '$_level',
          icon: Icons.flag_outlined,
        ),
        HudItem(
          label: L.t('wordFillTiles'),
          value: '${_filled.length}/${_board.target}',
          icon: Icons.grid_view,
        ),
      ],
      field: (context, height) => _playing
          ? CenteredGameField.list(
              padding: const EdgeInsets.all(12),
              children: [
                Text(_board.words.join('  ·  '), textAlign: TextAlign.center),
                if (_board.hint case final String hint)
                  Text(hint, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: math.max(100, height - 140),
                  ),
                  child: _WordFillGrid(
                    board: _board,
                    filled: _filled,
                    selected: _won == null ? _selected : null,
                    onCell: playable
                        ? (cell) => setState(() => _selected = cell)
                        : null,
                  ),
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    for (final letter in _board.alphabet)
                      TextButton(
                        key: ValueKey('word-fill-letter-$letter'),
                        onPressed: playable ? () => _enter(letter) : null,
                        child: Text(letter),
                      ),
                    IconButton(
                      onPressed: playable ? () => _enter(null) : null,
                      tooltip: L.t('a11yErase'),
                      icon: const Icon(Icons.backspace_outlined),
                    ),
                  ],
                ),
                if (_wrong)
                  Text(
                    L.t('wordCrosswordRetry'),
                    style: TextStyle(color: colors.wrongInk),
                  ),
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
                    child: _WordFillGrid(board: _board),
                  ),
                  ladder: _ladder,
                  onPick: (step) => setState(() {
                    _ladder.selectForSetup(step);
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

class _WordFillGrid extends StatelessWidget {
  const _WordFillGrid({
    required this.board,
    this.filled = const {},
    this.selected,
    this.onCell,
  });

  final _WordFillLevel board;
  final Map<CrosswordCell, String> filled;
  final CrosswordCell? selected;
  final ValueChanged<CrosswordCell>? onCell;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    return Center(
      child: LayoutBuilder(
        builder: (context, bounds) {
          final width = math.min(
            math.min(bounds.maxWidth, 430.0),
            bounds.maxHeight * board.width / board.height,
          );
          return SizedBox(
            width: width,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var row = 0; row < board.height; row++)
                  Row(
                    children: [
                      for (var column = 0; column < board.width; column++)
                        Expanded(
                          child: _tile(colors, (row: row, column: column)),
                        ),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _tile(GameColors colors, CrosswordCell cell) {
    final shaded = filled[cell] == ScrabbleSnakesBoard.shade;
    final wall = board.unavailable.contains(cell) || shaded;
    final given = board.givens[cell];
    final chosen = cell == selected;
    final arrow = board.arrows[cell];
    final usable = board.editable.contains(cell);
    return AspectRatio(
      aspectRatio: 1,
      child: Material(
        color: wall
            ? GameColors.auroraLight.onCell
            : chosen
            ? colors.selected
            : !usable
            ? Colors.transparent
            : given != null
            ? colors.cellAlt
            : colors.cell,
        shape: RoundedRectangleBorder(
          side: usable || wall
              ? BorderSide(color: colors.boardLine)
              : BorderSide.none,
          borderRadius: BorderRadius.circular(4),
        ),
        child: InkWell(
          key: ValueKey('word-fill-cell-${cell.row}-${cell.column}'),
          onTap: usable && given == null && onCell != null
              ? () => onCell!(cell)
              : null,
          child: Stack(
            children: [
              Center(
                child: Text(
                  filled[cell] ?? given ?? '',
                  style: TextStyle(
                    color: shaded
                        ? GameColors.auroraDark.onCell
                        : chosen
                        ? colors.onStrong
                        : colors.onCell,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (arrow != null)
                Positioned(
                  top: 1,
                  right: 1,
                  child: Icon(
                    arrow,
                    size: 14,
                    color: wall
                        ? GameColors.auroraDark.onCell
                        : chosen
                        ? colors.onStrong
                        : colors.notesInk,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
