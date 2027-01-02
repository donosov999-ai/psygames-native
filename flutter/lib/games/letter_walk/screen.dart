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
import 'model.dart';
import 'tangled.dart';

enum LetterWalkMode {
  boggle('/games/letter-walk?mode=boggle', 'boggleWordTitle'),
  cocktail('/games/letter-walk?mode=cocktail', 'letterCocktailTitle'),
  tangled('/games/letter-walk?mode=tangled', 'tangledWordsTitle');

  const LetterWalkMode(this.route, this.title);
  final String route;
  final String title;

  String get rules => this == tangled ? 'tangledWordsRules' : 'letterWalkRules';

  List<LetterWalkBoard>? bank(String language) => this == tangled
      ? tangledWordsBanks[language]
      : letterWalkBanks[name]?[language];

  String progressId(String language) =>
      wordPuzzleProgressId('letter_walk_$name', language);

  HubCard card(String language) => HubCard(
    route: route,
    icon: 'text',
    nameKey: title,
    descKey: rules,
    type: null,
    levelKey: progressId(language),
  );
}

HubModeGroup? letterWalkGroup(String language) {
  final modes = LetterWalkMode.values
      .where((mode) => mode.bank(language) != null)
      .toList();
  if (modes.length < 2) return null;
  return HubModeGroup(
    'letterWalkFamilyTitle',
    [for (final mode in modes) mode.route],
    nativeHomes: true,
    previewAboveModes: true,
    setupLevelLimits: {
      for (final mode in modes) mode.route: mode.bank(language)!.length,
    },
    modeExamples: {
      for (final mode in modes)
        mode.route: _WalkGrid(board: mode.bank(language)!.first),
    },
  );
}

class LetterWalkScreen extends StatefulWidget {
  const LetterWalkScreen({super.key, required this.state, required this.mode});

  final SharedState state;
  final LetterWalkMode mode;

  @override
  State<LetterWalkScreen> createState() => _LetterWalkState();
}

class _LetterWalkState extends State<LetterWalkScreen> {
  late final _bank = widget.mode.bank(widget.state.wordLanguage);
  late final _id = widget.mode.progressId(widget.state.wordLanguage);
  late final _ladder = LevelLadder(
    gameId: _id,
    store: SharedLevelStore(widget.state),
    maxLevel: _bank!.length,
  );
  late final _resume = ResumeStore(widget.state, _id, 1);
  late final _personal = !GamePreset.isTransit && !GamePreset.isWarmup;
  final _entries = <int, String>{};
  Set<String> _availableWords = {};
  int _level = 1;
  int? _selected;
  bool _ready = false;
  bool _playing = false;
  bool _busy = false;
  bool? _won;

  LetterWalkBoard get _board => _bank![_level - 1];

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
    _entries.clear();
    final blanks = _board.blanks.toSet();
    final draft = _personal ? _resume.peek() : null;
    final entries = draft?['entries'];
    if (draft?['level'] == _level && entries is Map) {
      final letters = _board.options.toSet();
      for (final entry in entries.entries) {
        final key = entry.key;
        final cell = key is String ? int.tryParse(key) : null;
        final letter = entry.value;
        if (cell != null &&
            blanks.contains(cell) &&
            letter is String &&
            letters.contains(letter)) {
          _entries[cell] = letter;
        }
      }
    }
    _selected =
        blanks.where((cell) => !_entries.containsKey(cell)).firstOrNull ??
        blanks.firstOrNull;
    _refreshWords();
  }

  void _refreshWords() {
    _availableWords = {
      for (final word in _board.words)
        if (_board.findWord(word, _entries) != null) word,
    };
  }

  Future<void> _place(String? letter) async {
    final cell = _selected;
    if (cell == null || _busy || _won != null || _entries[cell] == letter) {
      return;
    }
    final previous = _availableWords.length;
    setState(() {
      _busy = true;
      if (letter == null) {
        _entries.remove(cell);
      } else {
        _entries[cell] = letter;
        _selected =
            _board.blanks
                .where((index) => !_entries.containsKey(index))
                .firstOrNull ??
            cell;
      }
      _refreshWords();
    });
    final feedback = GameCues(widget.state);
    try {
      if (_board.accepts(_entries)) {
        unawaited(feedback.win());
        final counted = await _ladder.win(stars: 3);
        if (_personal) await _resume.clear();
        if (mounted) setState(() => _won = counted);
      } else {
        if (_entries.length == _board.blanks.length) {
          unawaited(feedback.miss());
        } else if (_availableWords.length > previous) {
          unawaited(feedback.hit());
        }
        if (_personal) {
          if (_entries.isEmpty) {
            await _resume.clear();
          } else {
            await _resume.save({
              'level': _level,
              'entries': {
                for (final entry in _entries.entries)
                  '${entry.key}': entry.value,
              },
            });
          }
        }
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
    final sample = _bank!.first;
    final answer = sample.solutions().single;
    final cell = answer.keys.first;
    final target = sample.words.firstWhere(
      (word) => sample.findWord(word, const {}) == null,
    );
    final path = sample.findWord(target, answer)!;
    NativeSpatialLesson([
      (
        explanation: L.f('letterWalkLessonFirst', {'letter': answer[cell]!}),
        field: (_, side) => _WalkGrid(board: sample, selected: cell),
      ),
      (
        explanation: L.f('letterWalkLessonSecond', {'word': target}),
        field: (_, side) => _WalkGrid(
          board: sample,
          entries: answer,
          highlighted: path.toSet(),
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
    final playable = !_busy && _won == null;
    final full = _entries.length == _board.blanks.length;
    final guest = LevelResult.authoredBoardWin(context, _ladder);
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
          label: L.t('letterWalkReadable'),
          value: '${_availableWords.length}/${_board.words.length}',
          icon: Icons.text_fields,
        ),
      ],
      field: (context, height) => _playing
          ? CenteredGameField.list(
              padding: const EdgeInsets.all(12),
              children: [
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 10,
                  children: [
                    for (final word in _board.words)
                      Text(
                        word,
                        style: TextStyle(
                          color: full && !_availableWords.contains(word)
                              ? GamePlaySurface.boardOf(context).wrongInk
                              : null,
                          decoration: _availableWords.contains(word)
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: math.max(100, height - 130),
                  ),
                  child: _WalkGrid(
                    board: _board,
                    entries: _entries,
                    selected: _won == null ? _selected : null,
                    onSelect: playable
                        ? (cell) => setState(() => _selected = cell)
                        : null,
                  ),
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 4,
                  children: [
                    for (final letter in _board.options)
                      TextButton(
                        key: ValueKey('letter-walk-letter-$letter'),
                        onPressed: playable ? () => _place(letter) : null,
                        child: Text(letter),
                      ),
                    if (_entries.containsKey(_selected))
                      IconButton(
                        tooltip: L.t('a11yErase'),
                        onPressed: playable ? () => _place(null) : null,
                        icon: const Icon(Icons.backspace_outlined),
                      ),
                  ],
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
                  icon: Icons.text_fields,
                  preview: CompactGameExample(child: _WalkGrid(board: _board)),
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

class _WalkGrid extends StatelessWidget {
  const _WalkGrid({
    required this.board,
    this.entries = const {},
    this.selected,
    this.highlighted = const {},
    this.onSelect,
  });

  final LetterWalkBoard board;
  final Map<int, String> entries;
  final int? selected;
  final Set<int> highlighted;
  final ValueChanged<int>? onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final blanks = board.blanks.toSet();
    final tangled = board is TangledWordsBoard
        ? board as TangledWordsBoard
        : null;
    return Center(
      child: LayoutBuilder(
        builder: (context, bounds) {
          final width = math
              .min(
                math.min(bounds.maxWidth, 432),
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
                          child: Builder(
                            builder: (context) {
                              final cell = row * board.width + column;
                              final blank = blanks.contains(cell);
                              final arrow = tangled?.arrows[cell];
                              final circle =
                                  tangled?.circles.contains(cell) ?? false;
                              final highlightedCell =
                                  cell == selected ||
                                  highlighted.contains(cell);
                              final ink = highlightedCell
                                  ? colors.onStrong
                                  : arrow != null
                                  ? GameColors.auroraDark.onCell
                                  : colors.onCell;
                              final value =
                                  entries[cell] ??
                                  (blank ? '…' : board.given(cell));
                              return AspectRatio(
                                aspectRatio: 1,
                                child: Material(
                                  color:
                                      cell == selected ||
                                          highlighted.contains(cell)
                                      ? colors.selected
                                      : arrow != null
                                      ? colors.stimulusField
                                      : blank
                                      ? colors.cellAlt
                                      : colors.cell,
                                  shape: RoundedRectangleBorder(
                                    side: BorderSide(color: colors.boardLine),
                                  ),
                                  child: InkWell(
                                    key: ValueKey('letter-walk-cell-$cell'),
                                    onTap: blank && onSelect != null
                                        ? () => onSelect!(cell)
                                        : null,
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        if (circle)
                                          FractionallySizedBox(
                                            widthFactor: .68,
                                            heightFactor: .68,
                                            child: DecoratedBox(
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                border: Border.all(color: ink),
                                              ),
                                            ),
                                          ),
                                        Center(
                                          child: Text(
                                            value,
                                            style: TextStyle(
                                              color: ink,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        if (arrow != null)
                                          Positioned(
                                            right: 3,
                                            top: 1,
                                            child: Text(
                                              arrow.label,
                                              style: TextStyle(
                                                color: ink,
                                                fontWeight: FontWeight.w800,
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
          );
        },
      ),
    );
  }
}
