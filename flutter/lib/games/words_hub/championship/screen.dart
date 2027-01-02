import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shell/app_haptics.dart';
import '../../../shell/aux_action.dart';
import '../../../shell/game_colors.dart';
import '../../../shell/game_play_surface.dart';
import '../../../shell/game_preset.dart';
import '../../../shell/game_rules.dart' show GameRuleText;
import '../../../shell/game_shell.dart';
import '../../../shell/hub_screen.dart';
import '../../../shell/l10n.dart';
import '../../../shell/level_ladder.dart';
import '../../../shell/level_result.dart';
import '../../../shell/lesson.dart' show LessonStep;
import '../../../shell/lesson_player.dart';
import '../../../shell/resume_store.dart';
import '../../../shell/setup_scroll.dart';
import '../../../shell/shared_level_store.dart';
import '../../../shell/shared_state.dart';
import '../../anagrams/guess/model.dart';
import 'bank.dart';
import 'model.dart';
import 'solution.dart';

HubCard championshipWordCard(WordChampionshipMode mode, String language) =>
    HubCard(
      route: mode.route,
      icon: 'text',
      nameKey: mode.title,
      descKey: mode.rule,
      type: null,
      levelKey: mode.progressId(language),
    );

Widget championshipWordPreview(WordChampionshipMode mode, String language) =>
    FutureBuilder<ChampionshipWordBank?>(
      future: ChampionshipWordBank.load(language),
      builder: (_, snapshot) {
        final bank = snapshot.data;
        if (bank == null) {
          return const Center(child: Icon(Icons.text_fields));
        }
        return CompactGameExample(
          child: _RoundBody(
            board: bank.levels(mode).first,
            history: const [],
            input: const [],
            wrong: false,
          ),
        );
      },
    );

HubModeGroup? championshipWordGroup(String language) {
  if (!WordChampionshipMode.supports(language)) return null;
  final modes = WordChampionshipMode.values;
  return HubModeGroup(
    'wordsGroup',
    [for (final mode in modes) mode.route],
    nativeHomes: true,
    previewAboveModes: true,
    extras: [for (final mode in modes) championshipWordCard(mode, language)],
    setupLevelLimits: {for (final mode in modes) mode.route: mode.levelCount},
    modeExamples: {
      for (final mode in modes)
        mode.route: championshipWordPreview(mode, language),
    },
  );
}

class ChampionshipWordScreen extends StatefulWidget {
  const ChampionshipWordScreen({
    super.key,
    required this.state,
    required this.mode,
  });
  final SharedState state;
  final WordChampionshipMode mode;

  @override
  State<ChampionshipWordScreen> createState() => _ChampionshipWordScreenState();
}

class _ChampionshipWordScreenState extends State<ChampionshipWordScreen> {
  late final _language = widget.state.wordLanguage;
  late final List<ChampionshipBoard> _bank;
  late final _progressId = widget.mode.progressId(_language);
  late final _ladder = LevelLadder(
    gameId: _progressId,
    store: SharedLevelStore(widget.state),
    maxLevel: widget.mode.levelCount,
  );
  late final _draft = ResumeStore(widget.state, _progressId, 1);
  late final _haptics = AppHaptics(widget.state);
  late final _personal = !GamePreset.isTransit && !GamePreset.isWarmup;
  bool _ready = false;
  bool _loadFailed = false;
  bool _playing = false;
  bool _busy = false;
  bool _wrong = false;
  bool _lost = false;
  bool? _counted;
  int _level = 1;
  List<int> _input = [];
  final _history = <List<int>>[];

  ChampionshipBoard get _board => _bank[_level - 1];
  bool get _editable => _playing && !_busy && !_lost && _counted == null;

  @override
  void initState() {
    super.initState();
    if (WordChampionshipMode.supports(_language)) unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final bank = await ChampionshipWordBank.load(_language);
      if (!mounted) return;
      _bank = bank!.levels(widget.mode);
      await _ladder.load();
    } on FormatException {
      if (mounted) setState(() => _loadFailed = true);
      return;
    } on TypeError {
      if (mounted) setState(() => _loadFailed = true);
      return;
    } on FlutterError {
      if (mounted) setState(() => _loadFailed = true);
      return;
    }
    if (!mounted) return;
    setState(() {
      _ready = true;
      _playing = GamePreset.autostart || !_personal;
      _restore();
    });
  }

  List<int>? _indices(Object? value) =>
      value is List && value.every((item) => item is int)
      ? List<int>.of(value.cast<int>())
      : null;

  void _restore() {
    _level = _ladder.level.clamp(1, _bank.length);
    _clear();
    final draft = _personal ? _draft.peek() : null;
    if (draft?['level'] != _level) return;
    if (draft?['history'] case final List saved) {
      for (final raw in saved) {
        final turn = _indices(raw);
        if (turn == null) return;
        final move = _board.move(_history, turn);
        if (move != ChampionshipMove.accepted &&
            move != ChampionshipMove.exhausted) {
          return;
        }
        _history.add(turn);
        if (move == ChampionshipMove.exhausted) {
          _lost = true;
          return;
        }
      }
    }
    final input = _indices(draft?['input']);
    if (input != null &&
        _board.move(_history, input) == ChampionshipMove.drafting) {
      _input = input;
    }
  }

  void _clear() {
    _history.clear();
    _input = [];
    _wrong = false;
    _lost = false;
    _counted = null;
  }

  Future<void> _persist() async {
    if (!_personal) return;
    if (_input.isEmpty && _history.isEmpty) {
      await _draft.clear();
    } else {
      await _draft.save({
        'level': _level,
        'history': _history,
        'input': _input,
      });
    }
  }

  Future<void> _play(List<int> input) async {
    if (!_editable) return;
    final move = _board.move(_history, input);
    setState(() {
      _busy = true;
      _wrong = move == ChampionshipMove.wrong;
      if (_wrong || move == ChampionshipMove.drafting) {
        _input = input;
      } else {
        _history.add(input);
        _input = [];
      }
      _lost = move == ChampionshipMove.exhausted;
    });

    try {
      if (move == ChampionshipMove.victory) {
        // A completed turn is never saved as a resumable draft. Restoring
        // earlier accepted moves cannot replay a credited win or its haptic.
        final counted = await _ladder.win(stars: 3);
        if (_personal) await _draft.clear();
        unawaited(_haptics.win());
        if (mounted) setState(() => _counted = counted);
        return;
      }
      if (_wrong || _lost) unawaited(_haptics.miss());
      if (move == ChampionshipMove.accepted) unawaited(_haptics.hit());
      await _persist();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _undo() async {
    if (!_editable) return;
    setState(() {
      _busy = true;
      _wrong = false;
      if (_input.isNotEmpty) {
        _input = [];
      } else if (_history.isNotEmpty && _board is! TwinGuessBoard) {
        _history.removeLast();
      }
    });
    try {
      await _persist();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _retry() async {
    if (_busy) return;
    setState(() {
      _clear();
      _busy = true;
    });
    try {
      _ladder.startIndependentAttempt();
      await _persist();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _next() {
    if (_level == _bank.length) {
      GameShell.leaveFrom(context);
    } else {
      setState(_restore);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loadFailed || !WordChampionshipMode.supports(_language)) {
      return Scaffold(body: Center(child: Text(L.t('diogenLoadError'))));
    }
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final replayOrUndo =
        _input.isNotEmpty || (_history.isNotEmpty && _board is! TwinGuessBoard);
    final title = L.t(widget.mode.title);
    final rule = L.t(widget.mode.rule);
    final guest = LevelResult.authoredBoardWin(context, _ladder);
    return GameRuleText(
      text: rule,
      child: GameShell(
        title: title,
        onLesson: !_playing ? _openLesson : null,
        allowPause: _playing,
        setupLadder: _playing ? null : _ladder,
        onSetupLevelChanged: _playing ? null : () => setState(_restore),
        startAction: _playing
            ? null
            : GameStartAction(onTap: () => setState(() => _playing = true)),
        pauseActions: [
          if (_counted == null && !_busy)
            PauseAction(
              icon: Icons.restart_alt,
              label: L.t('restart'),
              onPressed: _retry,
            ),
        ],
        hud: [
          if (_playing)
            HudItem(
              label: L.t('level'),
              value: '$_level',
              icon: Icons.flag_outlined,
            ),
          if (_playing)
            if (_board case TwinGuessBoard board)
              HudItem(
                label: L.t('wordChampionshipAttempts'),
                value: '${_history.length}/${board.maxTries}',
                icon: Icons.grid_view,
              ),
        ],
        field: (context, height) => _playing
            ? CenteredGameField.list(
                padding: const EdgeInsets.all(10),
                children: [
                  _Zoomed(
                    board: _board,
                    child: _RoundBody(
                      key: const Key('championship-playing-field'),
                      board: _board,
                      history: _history,
                      input: _input,
                      wrong: _wrong,
                      play: _editable ? _play : null,
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 36,
                    child: Center(
                      child: Text(
                        _lost
                            ? L.t('wordChampionshipNoAttempts')
                            : _wrong
                            ? L.t('wordChampionshipWrong')
                            : '',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: GameColors.of(context).wrongInk,
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : SetupScroll(
                height: height,
                shellOwnsStart: true,
                onStart: null,
                children: [
                  GameSetupLead.ranked(
                    slug: _progressId,
                    icon: Icons.text_fields,
                    preview: CompactGameExample(
                      child: _RoundBody(
                        board: _board,
                        history: const [],
                        input: const [],
                        wrong: false,
                      ),
                    ),
                    ladder: _ladder,
                    onPick: (level) => setState(() {
                      _ladder.selectForSetup(level);
                      _restore();
                    }),
                  ),
                  Text(rule, textAlign: TextAlign.center),
                ],
              ),
        toolbar: _wonToolbar(guest),
        auxRow: _playing
            ? AuxBar(
                children: [
                  AuxAction(
                    key: const Key('championship-undo'),
                    icon: Icons.undo,
                    label: L.t('btn_undo'),
                    onPressed: _editable && replayOrUndo ? _undo : null,
                  ),
                ],
              )
            : null,
      ),
    );
  }

  Future<void> _openLesson() async {
    final bank = _bank;
    // Show a separate exercise. This does not spend a try, play a move or write progress.
    final sample = bank[_level % bank.length];
    final solution = championshipSolution(sample);
    if (solution.isEmpty) return;
    final rule = L.t(widget.mode.rule);
    final title = L.t(widget.mode.title);
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => LessonPlayerScreen(
          title: title,
          rule: rule,
          steps: [
            for (var step = 0; step < solution.length; step++)
              LessonStep(
                text: '${L.t('round')} ${step + 1}/${solution.length}',
              ),
          ],
          board: (_, _, shown) => CompactGameExample(
            child: _RoundBody(
              board: sample,
              history: solution.take(shown).toList(growable: false),
              input: solution[shown],
              wrong: false,
            ),
          ),
        ),
      ),
    );
  }

  Widget? _wonToolbar(SavedLevelWin? guest) {
    if (_counted == null) return null;
    if (GamePreset.isTransit) {
      return guest == null
          ? null
          : LevelResult.pendingBoard(authoredWin: guest);
    }
    return LevelResult.rankedRound(
      layout: GameOutcomeLayout.inline,
      passed: true,
      countedWin: _counted!,
      playedLevel: _level,
      ladder: _ladder,
      next: _next,
      nextLabel: _level == _bank.length ? L.t('done') : null,
    );
  }
}

/// Короткое задание занимало четверть экрана. Поле крупнее на треть, строка букв — в полтора раза; длинным полям (кроссворд столбцом,
/// два слова с банком) ширины и так едва хватает, их не трогаем.
class _Zoomed extends StatelessWidget {
  const _Zoomed({required this.board, required this.child});

  final ChampionshipBoard board;
  final Widget child;

  @override
  Widget build(BuildContext context) => switch (board) {
    TwinGuessBoard() || CrosswordBuildBoard() || RebusCrosswordBoard() => child,
    _ => LayoutBuilder(
      builder: (_, box) => FittedBox(
        fit: BoxFit.fitWidth,
        child: SizedBox(
          width:
              box.maxWidth /
              (board is PathChampionshipBoard || board is CrosswordLoopBoard
                  ? 1.3
                  : 1.55),
          child: child,
        ),
      ),
    ),
  };
}

class _RoundBody extends StatefulWidget {
  const _RoundBody({
    super.key,
    required this.board,
    required this.history,
    required this.input,
    required this.wrong,
    this.play,
  });
  final ChampionshipBoard board;
  final List<List<int>> history;
  final List<int> input;
  final bool wrong;
  final ValueChanged<List<int>>? play;

  @override
  State<_RoundBody> createState() => _RoundBodyState();
}

class _RoundBodyState extends State<_RoundBody> {
  int? _crosswordTarget;
  List<List<int>> get history => widget.history;
  List<int> get input => widget.input;
  bool get wrong => widget.wrong;
  bool get enabled => widget.play != null;

  @override
  void didUpdateWidget(covariant _RoundBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.board != oldWidget.board) _crosswordTarget = null;
  }

  void _append(int index, bool selected) =>
      widget.play?.call([if (!wrong && !selected) ...input, index]);

  @override
  Widget build(BuildContext context) => switch (widget.board) {
    RackChampionshipBoard board => _rack(board),
    PathChampionshipBoard board => _paths(board),
    CrosswordLoopBoard board => _loop(board),
    CrosswordBuildBoard board => _buildClue(board),
    RebusCrosswordBoard board => _rebus(board),
    CategoryChampionshipBoard board => _categories(board),
    TwinGuessBoard board => _guesses(board),
    WordChainBoard board => _chain(board),
    TrimPhraseBoard board =>
      history.isEmpty
          ? _choices(board.tokens, selected: input.firstOrNull)
          : Text(board.restored, textAlign: TextAlign.center),
    OverlapWordBoard board => _overlap(board),
    RepeatWordEditBoard board => _repeat(board),
    DirectedPairBoard board => _directed(board),
    _ => const SizedBox.shrink(),
  };

  Widget _choices(
    List<String> options, {
    int? selected,
    String keyPrefix = 'championship-option',
    bool armed = true,
    ValueChanged<int>? tap,
  }) => _wrap([
    for (final (i, option) in options.indexed)
      _WordTile(
        key: ValueKey('$keyPrefix-$i'),
        text: option,
        selected: selected == i,
        error: wrong && selected == i,
        tap: enabled && armed
            ? () => (tap ?? (index) => widget.play?.call([index]))(i)
            : null,
      ),
  ]);

  Widget _rack(RackChampionshipBoard board) {
    final used = history.expand((move) => move).toSet();
    final active = history.length;
    return _column([
      for (final (i, clue) in board.clues.indexed) ...[
        Text(clue.clue, textAlign: TextAlign.center),
        _spelling(
          clue.answer.length,
          i < active
              ? clue.answer
              : i == active
              ? input.map((j) => board.tiles[j]).join()
              : '',
          error: i == active && wrong,
        ),
      ],
      _wrap([
        for (final (i, tile) in board.tiles.indexed)
          _WordTile(
            key: ValueKey('championship-rack-$i'),
            text: tile,
            selected: input.contains(i),
            marked: used.contains(i),
            tap: enabled && !used.contains(i) && (wrong || !input.contains(i))
                ? () => _append(i, false)
                : null,
          ),
      ]),
    ]);
  }

  Widget _paths(PathChampionshipBoard board) {
    final placing = board.placementTurns != 0 && history.isEmpty;
    final placements = input.length == board.blanks.length
        ? input
        : List<int>.filled(board.blanks.length, -1);
    final values = placing
        ? board.placedLetters(placements)
        : board.fieldLetters(history);
    final afterSearch = history.length >= board.pathFinish;
    final used = history
        .skip(board.placementTurns)
        .take(board.words.length)
        .expand((move) => move)
        .toSet();
    final i = history.length - board.pathFinish;
    return _column([
      _grid(
        board.columns,
        values,
        chosen: placing
            ? [?_crosswordTarget]
            : afterSearch
            ? const []
            : input,
        marked: used,
        inner: board.inner,
        choose: enabled && !afterSearch
            ? (index) {
                if (!placing) {
                  _append(index, input.contains(index));
                } else if (board.blanks.contains(index)) {
                  setState(() => _crosswordTarget = index);
                }
              }
            : null,
      ),
      if (placing) ...[
        Text(L.t('wordChampionshipFillBlanks'), textAlign: TextAlign.center),
        _choices(
          board.placementTiles,
          armed: board.blanks.contains(_crosswordTarget),
          tap: (tile) {
            final slot = board.blanks.indexOf(_crosswordTarget!);
            widget.play?.call(placements.toList()..[slot] = tile);
          },
        ),
      ],
      if (board.spanWord != null)
        Text('${L.t('wordChampionshipSpans')} · ${board.spanWord}'),
      if (board.inner.isNotEmpty)
        Text(
          '${L.t('wordChampionshipInner')} · ${_pathWords(board, onlyInner: true)}',
          textAlign: TextAlign.center,
        ),
      Text(
        (board.inner.isEmpty ? '' : '${L.t('wordChampionshipAnywhere')} · ') +
            _pathWords(board, onlyInner: false),
        textAlign: TextAlign.center,
      ),
      if (afterSearch && board.deletions.isNotEmpty)
        _spelling(
          board.deletions.length,
          [
            for (final (j, turn) in history.skip(board.pathFinish).indexed)
              board.deletions[j][turn.single],
          ].join(),
        ),
      if (afterSearch && i < board.deletions.length) ...[
        Text(L.t('wordChampionshipRemoveLetter')),
        _choices(board.deletions[i].split(''), selected: input.firstOrNull),
      ],
    ]);
  }

  String _pathWords(PathChampionshipBoard board, {required bool onlyInner}) {
    final found = board.found(history);
    return [
      for (final entry in board.words)
        if ((entry.area != null) == onlyInner)
          found.contains(entry.word) ? '✓ ${entry.word}' : entry.word,
    ].join('   ');
  }

  Widget _loop(CrosswordLoopBoard board) {
    final moves = history.skip(board.clues.length);
    final active = history.length - board.clues.length;
    return _column([
      _grid(
        board.columns,
        [
          for (final (i, clue) in board.clues.indexed)
            ...(i < history.length
                ? clue.answer.split('')
                : List.filled(board.columns, '')),
        ],
        marked: moves.expand((path) => path).toSet(),
        chosen: active < 0 ? const [] : input,
        choose: enabled && active >= 0
            ? (index) => _append(index, input.contains(index))
            : null,
      ),
      if (active < 0) ...[
        Text(board.clues[history.length].clue, textAlign: TextAlign.center),
        _choices(board.options, selected: input.firstOrNull),
      ],
      if (active >= 0)
        Text(board.readings.join('  →  '), textAlign: TextAlign.center),
    ]);
  }

  Widget _buildClue(CrosswordBuildBoard board) {
    final next = history.length;
    final fragment = input.firstOrNull;
    return _column([
      _crossArms(
        aLength: board.answers[board.solutions[0].answer].length,
        bLength: board.answers[board.solutions[1].answer].length,
        aCross: board.joinAt.$1,
        bCross: board.joinAt.$2,
        label: (isAcross, index) {
          final row = isAcross ? 0 : 1;
          if (row < history.length) {
            return board.answers[history[row][1]][index];
          }
          if (!isAcross && index == board.joinAt.$2 && history.isNotEmpty) {
            return board.answers[history[0][1]][board.joinAt.$1];
          }
          return '';
        },
      ),
      if (next < board.starts.length) ...[
        Text(
          board.starts[next] +
              (fragment == null ? ' …' : ' ${board.ends[fragment]}'),
          textAlign: TextAlign.center,
        ),
        _choices(
          board.ends,
          keyPrefix: 'championship-clue-ending',
          selected: fragment,
          tap: (index) => widget.play?.call([index]),
        ),
        if (fragment != null)
          _choices(
            board.answers,
            keyPrefix: 'championship-clue-answer',
            selected: input.length == 2 ? input.last : null,
            tap: (index) => widget.play?.call([fragment, index]),
          ),
      ],
    ]);
  }

  Widget _rebus(RebusCrosswordBoard board) {
    final current = input.length == board.cellCount
        ? input
        : history.isNotEmpty
        ? history.last
        : List<int>.filled(board.cellCount, -1);
    final aCells = board.armCells(
      board.across.answer,
      board.acrossPair,
      across: true,
    );
    final bCells = board.armCells(
      board.down.answer,
      board.downPair,
      across: false,
    );
    return _column([
      Text('→ ${board.across.clue}', textAlign: TextAlign.center),
      Text('↓ ${board.down.clue}', textAlign: TextAlign.center),
      _crossArms(
        aLength: aCells.length,
        bLength: bCells.length,
        aCross: board.acrossPair,
        bCross: board.downPair,
        label: (horizontal, index) {
          final location = (horizontal ? aCells : bCells)[index];
          return current[location] == -1 ? '' : board.tiles[current[location]];
        },
        target: (horizontal, index) => (horizontal ? aCells : bCells)[index],
        choose: enabled
            ? (cell) => setState(() => _crosswordTarget = cell)
            : null,
      ),
      _choices(
        board.tiles,
        armed: _crosswordTarget != null,
        tap: (tile) {
          final target = _crosswordTarget;
          if (target == null) return;
          widget.play?.call(current.toList()..[target] = tile);
        },
      ),
    ]);
  }

  Widget _categories(CategoryChampionshipBoard board) => _column([
    _wrap([
      for (final title in board.titles) _WordTile(text: title, marked: true),
    ]),
    _choices(board.options, selected: input.firstOrNull),
  ]);

  Widget _guesses(TwinGuessBoard board) {
    final attempts = history.map((move) => move.single).toList();
    final preview = !enabled && history.isEmpty;
    return _column([
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < board.answers.length; i++)
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${i + 1}'),
                  for (var row = 0; row < (preview ? 2 : board.maxTries); row++)
                    _guessLine(
                      row >= attempts.length
                          ? ''
                          : board.vocabulary[attempts[row]],
                      row >= attempts.length
                          ? null
                          : board.marks(i, attempts[row]),
                    ),
                ],
              ),
            ),
        ],
      ),
      if (!preview)
        _wrap([
          for (final (i, word) in board.vocabulary.indexed)
            _WordTile(
              key: ValueKey('championship-option-$i'),
              text: word,
              marked: attempts.contains(i),
              tap: enabled && !attempts.contains(i)
                  ? () => widget.play?.call([i])
                  : null,
            ),
        ]),
    ]);
  }

  Widget _chain(WordChainBoard board) => _column([
    Text(
      [
        board.start,
        for (final turn in history) board.choices[turn.single],
      ].join(' → '),
    ),
    if (history.length < board.clues.length) ...[
      Text(
        history.length.isEven
            ? L.t('anagramLinksSame')
            : L.t('anagramLinksReplace'),
      ),
      Text(board.clues[history.length].clue, textAlign: TextAlign.center),
      _choices(board.choices, selected: input.firstOrNull),
    ],
  ]);

  Widget _overlap(OverlapWordBoard board) => _column([
    Text(board.left.clue, textAlign: TextAlign.center),
    Text(board.right.clue, textAlign: TextAlign.center),
    Text('${board.prefix} + □  /  □ + ${board.suffix}'),
    _choices(board.choices, selected: input.firstOrNull),
  ]);

  Widget _repeat(RepeatWordEditBoard board) => _column([
    for (final (source, result) in board.examples) Text('$source → $result'),
    Text('${board.testWord} → □'),
    _choices(board.choices, selected: input.firstOrNull),
  ]);

  Widget _directed(DirectedPairBoard board) => _column([
    Text(board.clue.clue, textAlign: TextAlign.center),
    _wrap([
      for (final (from, to) in board.edges)
        _WordTile(text: '$from → $to', marked: true),
    ]),
    _spelling(
      board.clue.answer.length,
      (history.isEmpty ? input : history.last)
          .map((i) => board.tiles[i])
          .join(),
      error: wrong,
    ),
    _wrap([
      for (final (i, tile) in board.tiles.indexed)
        _WordTile(
          key: ValueKey('championship-rack-$i'),
          text: tile,
          selected: input.contains(i),
          tap: enabled && (wrong || !input.contains(i))
              ? () => _append(i, false)
              : null,
        ),
    ]),
  ]);

  Widget _grid(
    int columns,
    List<String> values, {
    List<int> chosen = const [],
    Set<int> marked = const {},
    Set<int> inner = const {},
    ValueChanged<int>? choose,
  }) => LayoutBuilder(
    builder: (_, box) {
      final side = math.min((box.maxWidth - 4 * (columns - 1)) / columns, 54.0);
      return _column([
        for (var r = 0; r < values.length ~/ columns; r++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var c = 0; c < columns; c++) ...[
                if (c > 0) const SizedBox(width: 4),
                _WordTile(
                  key: ValueKey('championship-cell-${r * columns + c}'),
                  text: values[r * columns + c],
                  side: side,
                  marked: marked.contains(r * columns + c),
                  selected: chosen.contains(r * columns + c),
                  inside: inner.contains(r * columns + c),
                  error: wrong && chosen.contains(r * columns + c),
                  tap: choose == null ? null : () => choose(r * columns + c),
                ),
              ],
            ],
          ),
      ], gap: 4);
    },
  );

  Widget _crossArms({
    required int aLength,
    required int bLength,
    required int aCross,
    required int bCross,
    required String Function(bool, int) label,
    int Function(bool, int)? target,
    ValueChanged<int>? choose,
  }) => LayoutBuilder(
    builder: (_, box) {
      final side = math.min((box.maxWidth - 3 * (aLength - 1)) / aLength, 46.0);
      return _column([
        for (var r = 0; r < bLength; r++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var c = 0; c < aLength; c++) ...[
                if (c > 0) const SizedBox(width: 3),
                if (r != bCross && c != aCross)
                  SizedBox(width: side, height: side)
                else
                  _WordTile(
                    key: ValueKey('championship-cross-$r-$c'),
                    side: side,
                    text: label(r == bCross, r == bCross ? c : r),
                    inside: r == bCross && c == aCross,
                    selected:
                        target != null &&
                        _crosswordTarget ==
                            target(r == bCross, r == bCross ? c : r),
                    error: wrong,
                    tap: choose == null || target == null
                        ? null
                        : () =>
                              choose(target(r == bCross, r == bCross ? c : r)),
                  ),
              ],
            ],
          ),
      ], gap: 3);
    },
  );

  Widget _guessLine(String text, List<LetterMark>? marks) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 5; i++)
          Padding(
            padding: const EdgeInsets.all(1),
            child: _WordTile(
              side: 24,
              text: i < text.length ? text[i] : '',
              marked: marks?[i] == LetterMark.exact,
              inside: marks?[i] == LetterMark.present,
            ),
          ),
      ],
    ),
  );

  Widget _spelling(int length, String text, {bool error = false}) => _wrap([
    for (var i = 0; i < length; i++)
      _WordTile(side: 33, text: i < text.length ? text[i] : '', error: error),
  ]);

  Widget _wrap(List<Widget> children) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 5,
    runSpacing: 5,
    children: children,
  );

  Widget _column(List<Widget> children, {double gap = 8}) =>
      Column(mainAxisSize: MainAxisSize.min, spacing: gap, children: children);
}

class _WordTile extends StatelessWidget {
  const _WordTile({
    super.key,
    required this.text,
    this.side,
    this.selected = false,
    this.marked = false,
    this.inside = false,
    this.error = false,
    this.tap,
  });
  final String text;
  final double? side;
  final bool selected;
  final bool marked;
  final bool inside;
  final bool error;
  final VoidCallback? tap;

  @override
  Widget build(BuildContext context) {
    final palette = GamePlaySurface.boardOf(context);
    final radius = BorderRadius.circular(9);
    final strong = selected || marked;
    return Semantics(
      button: tap != null,
      selected: strong,
      child: Material(
        color: error
            ? palette.wrongFill
            : selected
            ? palette.selected
            : marked
            ? palette.correct
            : palette.cell,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: inside ? palette.link : palette.boardLine,
            width: inside ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: tap,
          child: ConstrainedBox(
            constraints: side == null
                ? const BoxConstraints(minHeight: 44)
                : BoxConstraints.tightFor(width: side, height: side),
            child: Padding(
              padding: side == null
                  ? const EdgeInsets.symmetric(horizontal: 10, vertical: 12)
                  : const EdgeInsets.all(2),
              child: Text(
                text,
                textAlign: TextAlign.center,
                maxLines: side == null ? null : 1,
                style: TextStyle(
                  color: error
                      ? palette.wrongInk
                      : strong
                      ? palette.onStrong
                      : palette.onCell,
                  fontWeight: FontWeight.w700,
                  fontSize: side == null ? null : side! * .40,
                  height: side == null ? null : (side! - 4) / (side! * .40),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
