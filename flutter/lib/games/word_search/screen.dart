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
import '../spatial_hub/native_lesson.dart';
import '../word_puzzles/locale.dart';
import 'board.dart';
import 'restore_word_search.dart';
import 'skip_word_search.dart';

const skipWordSearchRoute = '/games/word-search?mode=skip';
const restoreWordSearchRoute = '/games/word-search?mode=restore';

enum WordSearchMode {
  skip(
    skipWordSearchRoute,
    'word_search_skip',
    'skipWordSearchTitle',
    'skipWordSearchRules',
  ),
  restore(
    restoreWordSearchRoute,
    'word_search_restore',
    'restoreWordSearchTitle',
    'restoreWordSearchRules',
  );

  const WordSearchMode(this.route, this.id, this.title, this.rules);
  final String route;
  final String id;
  final String title;
  final String rules;

  List<WordSearchBoard>? bank(String language) => switch (this) {
    skip => skipWordSearchBanks[language],
    restore => restoreWordSearchBanks[language],
  };

  String progressId(String language) => wordPuzzleProgressId(id, language);

  HubCard card(String language) => HubCard(
    route: route,
    icon: 'text',
    nameKey: title,
    descKey: rules,
    type: null,
    levelKey: progressId(language),
  );
}

HubModeGroup? wordSearchHubGroup(String language) {
  final modes = WordSearchMode.values
      .where((mode) => mode.bank(language) != null)
      .toList();
  if (modes.length < 2) return null;
  return HubModeGroup(
    'wordSearchFamilyTitle',
    [for (final mode in modes.reversed) mode.route],
    nativeHomes: true,
    previewAboveModes: true,
    setupLevelLimits: {
      for (final mode in modes) mode.route: mode.bank(language)!.length,
    },
    modeExamples: {
      for (final mode in modes)
        mode.route: _SearchGrid(board: mode.bank(language)!.first),
    },
  );
}

class WordSearchScreen extends StatefulWidget {
  const WordSearchScreen({super.key, required this.state, required this.mode});

  final SharedState state;
  final WordSearchMode mode;

  @override
  State<WordSearchScreen> createState() => _WordSearchState();
}

class _WordSearchState extends State<WordSearchScreen> {
  late final _bank = widget.mode.bank(widget.state.wordLanguage);
  late final _id = widget.mode.progressId(widget.state.wordLanguage);
  late final _ladder = LevelLadder(
    gameId: _id,
    store: SharedLevelStore(widget.state),
    maxLevel: _bank!.length,
  );
  late final _resume = ResumeStore(widget.state, _id, 1);
  late final _personal = !GamePreset.isTransit && !GamePreset.isWarmup;
  final _found = <String>{};
  final _filled = <int, String>{};
  int? _editing;
  int _level = 1;
  int? _start;
  int? _error;
  bool _ready = false;
  bool _playing = false;
  bool _busy = false;
  bool? _won;

  WordSearchBoard get _board => _bank![_level - 1];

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
    _start = null;
    _error = null;
    _found.clear();
    _filled.clear();
    _editing = null;
    final draft = _personal ? _resume.peek() : null;
    if (draft?['level'] != _level) return;
    final letters = draft?['letters'];
    if (letters is Map) {
      final allowed = _board.letterChoices.toSet();
      for (final entry in letters.entries) {
        final key = entry.key;
        final cell = key is String ? int.tryParse(key) : null;
        final letter = entry.value;
        if (cell != null &&
            cell >= 0 &&
            cell < _board.cellCount &&
            _board.isBlank(cell) &&
            letter is String &&
            allowed.contains(letter)) {
          _filled[cell] = letter;
        }
      }
    }
    final words = draft?['found'];
    if (words is List) {
      _found.addAll(
        _board.words.where(
          (word) =>
              words.contains(word) &&
              _board.pathsWith(word, _filled).isNotEmpty,
        ),
      );
    }
  }

  Future<void> _saveDraft() async {
    if (!_personal) return;
    if (_found.isEmpty && _filled.isEmpty) {
      await _resume.clear();
      return;
    }
    await _resume.save({
      'level': _level,
      'found': _found.toList(),
      if (_filled.isNotEmpty)
        'letters': {
          for (final entry in _filled.entries) '${entry.key}': entry.value,
        },
    });
  }

  Future<void> _fill(String? letter) async {
    final cell = _editing;
    if (cell == null || _busy || _won != null) return;
    setState(() {
      if (letter == null) {
        _filled.remove(cell);
      } else {
        _filled[cell] = letter;
      }
      _found.removeWhere((word) => _board.pathsWith(word, _filled).isEmpty);
      _editing = null;
      _start = null;
      _error = null;
      _busy = true;
    });
    try {
      await _saveDraft();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _select(int cell) async {
    if (_busy || _won != null) return;
    final start = _start;
    if (start == null || start == cell) {
      setState(() {
        _editing = _board.isBlank(cell) && _editing != cell ? cell : null;
        _start =
            start == cell ||
                (_board.isBlank(cell) && !_filled.containsKey(cell))
            ? null
            : cell;
        _error = null;
      });
      return;
    }
    final path = _board.path(start, cell);
    final missing = path
        .where((i) => _board.isBlank(i) && !_filled.containsKey(i))
        .firstOrNull;
    if (missing != null) {
      setState(() {
        _editing = missing;
        _start = null;
        _error = null;
      });
      return;
    }
    final word =
        _board.wordAt(start, cell, filled: _filled) ??
        _board.wordAt(cell, start, filled: _filled);
    final fresh = word != null && !_found.contains(word);
    setState(() {
      _start = null;
      _editing = null;
      _error = word == null ? cell : null;
      if (fresh) {
        _found.add(word);
        _busy = true;
      }
    });
    final feedback = GameCues(widget.state);
    if (word == null) {
      unawaited(feedback.miss());
    } else if (fresh) {
      try {
        if (_found.length == _board.words.length) {
          unawaited(feedback.win());
          final counted = await _ladder.win(stars: 3);
          if (_personal) await _resume.clear();
          if (mounted) setState(() => _won = counted);
        } else {
          unawaited(feedback.hit());
          await _saveDraft();
        }
      } finally {
        if (mounted) setState(() => _busy = false);
      }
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
    final example = _bank!.first;
    final restored = example is RestoreWordSearchBoard
        ? example.solutions().single
        : const <int, String>{};
    final path = example.pathsWith(example.words.first, restored).single;
    final empty = restored.keys.firstOrNull;
    NativeSpatialLesson([
      if (empty != null)
        (
          explanation: L.f('restoreWordSearchLessonFill', {
            'letter': restored[empty]!,
          }),
          field: (_, side) => _SearchGrid(board: example, selected: empty),
        ),
      (
        explanation: L.t('skipWordSearchLessonStart'),
        field: (_, side) =>
            _SearchGrid(board: example, selected: path.first, filled: restored),
      ),
      (
        explanation: L.t(
          empty == null
              ? 'skipWordSearchLessonEnd'
              : 'restoreWordSearchLessonEnd',
        ),
        field: (_, side) => _SearchGrid(
          board: example,
          highlighted: path.toSet(),
          filled: restored,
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
    final guestWin = LevelResult.authoredBoardWin(context, _ladder);
    final last = _level == _bank.length;
    return GameShell(
      title: L.t(widget.mode.title),
      onLesson: _lesson,
      allowPause: _playing,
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
          label: L.t('skipWordSearchFound'),
          value: '${_found.length}/${_board.words.length}',
          icon: Icons.text_fields,
        ),
      ],
      field: (_, height) => _playing
          ? CenteredGameField.list(
              padding: const EdgeInsets.all(10),
              children: [
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  children: [
                    for (final word in _board.words)
                      Text(
                        word,
                        style: TextStyle(
                          decoration: _found.contains(word)
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                _SearchGrid(
                  board: _board,
                  selected: _editing ?? _start,
                  filled: _filled,
                  error: _error,
                  highlighted: {
                    for (final word in _found)
                      ..._board.pathsWith(word, _filled).single,
                  },
                  onCell: _won != null || _busy ? null : _select,
                ),
                if (_editing != null && _won == null) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 4,
                    children: [
                      for (final letter in _board.letterChoices)
                        TextButton(
                          key: ValueKey('word-search-letter-$letter'),
                          onPressed: _busy ? null : () => _fill(letter),
                          child: Text(letter),
                        ),
                      if (_filled.containsKey(_editing))
                        IconButton(
                          key: const Key('word-search-erase-letter'),
                          tooltip: L.t('a11yErase'),
                          onPressed: _busy ? null : () => _fill(null),
                          icon: const Icon(Icons.backspace_outlined),
                        ),
                    ],
                  ),
                ],
              ],
            )
          : SetupScroll(
              height: height,
              shellOwnsStart: true,
              onStart: null,
              children: [
                GameSetupLead.ranked(
                  slug: _id,
                  icon: Icons.text_fields,
                  preview: CompactGameExample(
                    child: _SearchGrid(board: _board),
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
          ? guestWin == null
                ? null
                : LevelResult.pendingBoard(authoredWin: guestWin)
          : LevelResult.rankedRound(
              layout: GameOutcomeLayout.inline,
              passed: true,
              countedWin: _won!,
              playedLevel: _level,
              ladder: _ladder,
              next: _next,
              nextLabel: last ? L.t('done') : null,
            ),
    );
  }
}

class _SearchGrid extends StatelessWidget {
  const _SearchGrid({
    required this.board,
    this.selected,
    this.error,
    this.highlighted = const {},
    this.filled = const {},
    this.onCell,
  });

  final WordSearchBoard board;
  final Map<int, String> filled;
  final int? selected;
  final int? error;
  final Set<int> highlighted;
  final ValueChanged<int>? onCell;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    return Center(
      child: LayoutBuilder(
        builder: (context, bounds) {
          final width = math
              .min(
                math.min(bounds.maxWidth, 520),
                bounds.maxHeight * board.width / board.rows.length,
              )
              .toDouble();
          return SizedBox(
            width: width,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var row = 0; row < board.rows.length; row++)
                  Row(
                    children: [
                      for (var column = 0; column < board.width; column++)
                        Expanded(
                          child: _cell(row * board.width + column, colors),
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

  Widget _cell(int cell, GameColors colors) {
    final blank = board.isBlank(cell);
    final letter = filled[cell] ?? (blank ? '…' : board.letter(cell));
    final fill = cell == error
        ? colors.wrongFill
        : cell == selected
        ? colors.selected
        : highlighted.contains(cell)
        ? colors.cellAlt
        : blank
        ? colors.cellAlt
        : colors.cell;
    return AspectRatio(
      aspectRatio: 1,
      child: Semantics(
        button: onCell != null,
        selected: cell == selected || highlighted.contains(cell),
        child: Material(
          color: fill,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: colors.boardLine),
          ),
          child: InkWell(
            key: ValueKey(
              board.stride == 2
                  ? 'skip-word-cell-$cell'
                  : 'restore-word-cell-$cell',
            ),
            onTap: onCell == null ? null : () => onCell!(cell),
            child: Center(
              key: cell == error
                  ? Key(
                      board.stride == 2
                          ? 'skip-word-error'
                          : 'restore-word-error',
                    )
                  : null,
              child: Text(
                letter,
                style: TextStyle(
                  color: cell == error
                      ? colors.wrongInk
                      : cell == selected
                      ? colors.onStrong
                      : colors.onCell,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
