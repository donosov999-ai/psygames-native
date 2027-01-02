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
import '../spatial_hub/hex_playfield.dart';
import '../spatial_hub/native_lesson.dart';
import '../word_puzzles/locale.dart';
import 'bank.dart';
import 'model.dart';

const vowelPairsRoute = '/games/vowel-letter-pairs';
const _gameId = 'vowel_letter_pairs';
const _directions = ['→', '↘', '↙', '←', '↖', '↗'];
typedef _PairPlacement = ({PairCell start, int direction});

HubCard? vowelPairsCard(String language) =>
    vowelPairsBanks.containsKey(language)
    ? HubCard(
        route: vowelPairsRoute,
        icon: 'grid',
        nameKey: 'vowelPairsTitle',
        descKey: 'vowelPairsRules',
        type: null,
        levelKey: wordPuzzleProgressId(_gameId, language),
      )
    : null;

class VowelPairsScreen extends StatefulWidget {
  const VowelPairsScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<VowelPairsScreen> createState() => _VowelPairsState();
}

class _VowelPairsState extends State<VowelPairsScreen> {
  late final _bank = vowelPairsBanks[widget.state.wordLanguage];
  late final _id = wordPuzzleProgressId(_gameId, widget.state.wordLanguage);
  late final _ladder = LevelLadder(
    gameId: _id,
    store: SharedLevelStore(widget.state),
    maxLevel: _bank!.length,
  );
  late final _resume = ResumeStore(widget.state, _id, 1);
  late final _personal = !GamePreset.isTransit && !GamePreset.isWarmup;
  late final _haptics = GameCues(widget.state);
  final _placements = <String, _PairPlacement>{};

  bool _ready = false, _started = false, _busy = false, _wrong = false;
  bool? _won;
  int _level = 1, _direction = 0;
  String? _word;
  PairCell? _error;
  VowelPairsBoard get _board => _bank![_level - 1];

  Map<PairCell, String> _filled({String? without}) => {
    ..._board.givens,
    for (final entry in _placements.entries)
      if (entry.key != without)
        ..._board.placement(
          entry.key,
          entry.value.start,
          entry.value.direction,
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
      _started = GamePreset.autostart || !_personal;
      _ready = true;
      _restore();
    });
  }

  bool _legal(String word, _PairPlacement move) {
    final others = _filled(without: word);
    final occupied = {
      for (final entry in _placements.entries)
        if (entry.key != word)
          ..._board
              .placement(entry.key, entry.value.start, entry.value.direction)
              .keys,
    };
    final tiles = _board.placement(word, move.start, move.direction);
    return tiles.entries.every(
          (tile) =>
              _board.inside(tile.key) &&
              !occupied.contains(tile.key) &&
              (others[tile.key] == null || others[tile.key] == tile.value),
        ) &&
        _board.compatible({...others, ...tiles});
  }

  void _restore() {
    _level = _ladder.level.clamp(1, _bank!.length);
    _placements.clear();
    _error = null;
    _wrong = false;
    final saved = _personal ? _resume.peek() : null;
    if (saved?['level'] == _level && saved?['words'] is Map) {
      final entries = saved!['words'] as Map;
      for (final word in _board.words) {
        if (entries[word] case [
          final int q,
          final int r,
          final int direction,
        ]) {
          final move = (start: (q: q, r: r), direction: direction);
          if (direction >= 0 &&
              direction < pairSteps.length &&
              _legal(word, move)) {
            _placements[word] = move;
          }
        }
      }
    }
    _word = _board.words.firstWhere(
      (word) => !_placements.containsKey(word),
      orElse: () => _board.words.first,
    );
    _direction = _placements[_word]?.direction ?? 0;
  }

  Future<void> _change(PairCell? anchor) async {
    final word = _word;
    if (word == null || _busy || _won != null) return;
    final move = anchor == null ? null : (start: anchor, direction: _direction);
    if (move != null && !_legal(word, move)) {
      setState(() => _error = anchor);
      unawaited(_haptics.miss());
      return;
    }
    setState(() {
      _error = null;
      _busy = true;
      if (move == null) {
        _placements.remove(word);
      } else {
        _placements[word] = move;
        _word =
            _board.words
                .where((word) => !_placements.containsKey(word))
                .firstOrNull ??
            word;
      }
    });
    try {
      final full = _placements.length == _board.words.length;
      final accepted = full && _board.accepts(_filled());
      if (accepted) {
        final won = await _ladder.win(stars: 3);
        if (_personal) await _resume.clear();
        unawaited(_haptics.win());
        if (mounted) {
          setState(() {
            _won = won;
            _wrong = false;
          });
        }
      } else {
        if (move != null) unawaited(full ? _haptics.miss() : _haptics.hit());
        if (mounted) setState(() => _wrong = full);
        if (_personal) {
          await _resume.save({
            'level': _level,
            'words': {
              for (final entry in _placements.entries)
                entry.key: [
                  entry.value.start.q,
                  entry.value.start.r,
                  entry.value.direction,
                ],
            },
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
    } else {
      setState(() {
        _won = null;
        _restore();
      });
    }
  }

  void _lesson() {
    final board = _bank!.first;
    final answer = board.solutions().single;
    final dot = board.dots.keys.first;
    final highlighted = {dot.first, dot.second};
    NativeSpatialLesson([
      (
        explanation: L.t('vowelPairsChooseEdge'),
        field: (_, side) => _PairsGrid(board: board, highlighted: highlighted),
      ),
      (
        explanation: L.f('vowelPairsSameLetter', {
          'letter': answer[dot.first]!,
        }),
        field: (_, side) =>
            _PairsGrid(board: board, letters: answer, highlighted: highlighted),
      ),
    ]).open(
      context,
      title: L.t('vowelPairsTitle'),
      rule: L.t('vowelPairsRules'),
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
    final guest = LevelResult.authoredBoardWin(context, _ladder);
    final selected = _placements[_word];
    final highlighted = selected == null
        ? const <PairCell>{}
        : _board
              .placement(_word!, selected.start, selected.direction)
              .keys
              .toSet();
    return GameShell(
      title: L.t('vowelPairsTitle'),
      allowPause: _started,
      onLesson: _lesson,
      setupLadder: _started ? null : _ladder,
      onSetupLevelChanged: _started ? null : () => setState(_restore),
      startAction: _started
          ? null
          : GameStartAction(onTap: () => setState(() => _started = true)),
      hud: [
        HudItem(
          label: L.t('level'),
          value: '$_level',
          icon: Icons.flag_outlined,
        ),
        HudItem(
          label: L.t('commonLettersPlaced'),
          value: '${_placements.length}/${_board.words.length}',
          icon: Icons.text_fields,
        ),
      ],
      field: (_, height) => _started
          ? CenteredGameField.list(
              padding: const EdgeInsets.all(12),
              children: [
                _PairsGrid(
                  board: _board,
                  letters: _filled(),
                  highlighted: _won == null ? highlighted : const {},
                  error: _error,
                  onCell: playable ? _change : null,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final word in _board.words)
                      ChoiceChip(
                        key: ValueKey('vowel-pair-word-$word'),
                        label: Text(word),
                        selected: _word == word,
                        onSelected: playable
                            ? (_) => setState(() {
                                _word = word;
                                _direction =
                                    _placements[word]?.direction ?? _direction;
                                _error = null;
                              })
                            : null,
                      ),
                  ],
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 5,
                  children: [
                    for (final (i, label) in _directions.indexed)
                      ChoiceChip(
                        key: ValueKey('vowel-pair-direction-$i'),
                        label: Text(label),
                        selected: i == _direction,
                        onSelected: playable
                            ? (_) => setState(() {
                                _direction = i;
                                _error = null;
                              })
                            : null,
                      ),
                    if (selected != null)
                      IconButton(
                        tooltip: L.t('a11yErase'),
                        icon: const Icon(Icons.backspace_outlined),
                        onPressed: playable ? () => _change(null) : null,
                      ),
                  ],
                ),
                if (_wrong)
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
                  icon: Icons.hexagon_outlined,
                  preview: CompactGameExample(child: _PairsGrid(board: _board)),
                  ladder: _ladder,
                  onPick: (step) => setState(() {
                    _ladder.selectForSetup(step);
                    _restore();
                  }),
                ),
                Text(L.t('vowelPairsRules'), textAlign: TextAlign.center),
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

class _PairsGrid extends StatelessWidget {
  const _PairsGrid({
    required this.board,
    this.letters = const {},
    this.highlighted = const {},
    this.error,
    this.onCell,
  });

  final VowelPairsBoard board;
  final Map<PairCell, String> letters;
  final Set<PairCell> highlighted;
  final PairCell? error;
  final ValueChanged<PairCell>? onCell;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    return Center(
      child: LayoutBuilder(
        builder: (context, box) {
          final shape = SpatialHexGrid(board.width, board.height, 1);
          final unit = math.min(
            math.min(box.maxWidth, 430) / shape.columns,
            box.maxHeight / shape.rows,
          );
          final grid = SpatialHexGrid(board.width, board.height, unit);
          Rect position(PairCell cell) =>
              grid.at(cell.r * board.width + cell.q);
          final dark = GameColors.auroraLight.onCell;
          final light = GameColors.auroraDark.onCell;
          return SizedBox.fromSize(
            size: grid.size,
            child: Stack(
              children: [
                for (final cell in board.cells)
                  Positioned.fromRect(
                    rect: position(cell),
                    child: SpatialHexTile(
                      tapKey: ValueKey('vowel-pair-cell-${cell.q}-${cell.r}'),
                      fill: cell == error
                          ? colors.wrongFill
                          : highlighted.contains(cell)
                          ? colors.selected
                          : board.givens.containsKey(cell)
                          ? colors.cellAlt
                          : colors.cell,
                      edge: colors.boardLine,
                      highlighted: highlighted.contains(cell),
                      onTap: onCell == null ? null : () => onCell!(cell),
                      child: Text(
                        letters[cell] ?? board.givens[cell] ?? '',
                        style: TextStyle(
                          color: highlighted.contains(cell)
                              ? colors.onStrong
                              : colors.onCell,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                for (final entry in board.dots.entries)
                  Positioned.fromRect(
                    rect: Rect.fromCenter(
                      center: Offset.lerp(
                        position(entry.key.first).center,
                        position(entry.key.second).center,
                        .5,
                      )!,
                      width: unit * .22,
                      height: unit * .22,
                    ),
                    child: IgnorePointer(
                      child: Semantics(
                        label: L.t(
                          entry.value ? 'kropkiDarkDot' : 'kropkiLightDot',
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: entry.value ? dark : light,
                            border: Border.all(
                              color: entry.value ? light : dark,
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
