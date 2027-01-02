import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/game_sound_family.dart';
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
import '../sudoku/keypad.dart';
import '../word_puzzles/locale.dart';
import 'model.dart';

const letterWeightsRoute = '/games/letter-weights';

String _levelKey(String language) =>
    wordPuzzleProgressId('letter_weights', language);

HubCard? letterWeightsCard(String language) =>
    !letterWeightBanks.containsKey(language)
    ? null
    : HubCard(
        route: letterWeightsRoute,
        icon: 'text',
        nameKey: 'letterWeightsTitle',
        descKey: 'letterWeightsRules',
        type: null,
        levelKey: _levelKey(language),
      );

class LetterWeightsScreen extends StatefulWidget {
  const LetterWeightsScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<LetterWeightsScreen> createState() => _LetterWeightsState();
}

class _LetterWeightsState extends State<LetterWeightsScreen> {
  late final _bank = letterWeightBanks[widget.state.wordLanguage];
  late final _id = _levelKey(widget.state.wordLanguage);
  late final _ladder = LevelLadder(
    gameId: _id,
    store: SharedLevelStore(widget.state),
    maxLevel: _bank!.length,
  );
  late final _resume = ResumeStore(widget.state, _id, 1);
  late final _personal = !GamePreset.isTransit && !GamePreset.isWarmup;
  final _weights = <String, int>{};
  int _level = 1;
  String? _selected;
  bool _ready = false;
  bool _playing = false;
  bool _busy = false;
  bool? _won;

  LetterWeightBoard get _board => _bank![_level - 1];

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
    _weights.clear();
    final draft = _personal ? _resume.peek() : null;
    final weights = draft?['weights'];
    final letters = _board.letters;
    if (draft?['level'] == _level && weights is Map) {
      for (final entry in weights.entries) {
        final letter = entry.key;
        final value = entry.value;
        if (letter is String &&
            letters.contains(letter) &&
            value is int &&
            value >= _board.minValue &&
            value <= _board.maxValue &&
            !_weights.containsValue(value)) {
          _weights[letter] = value;
        }
      }
    }
    _selected =
        letters.where((letter) => !_weights.containsKey(letter)).firstOrNull ??
        letters.first;
  }

  Future<void> _place(int? value) async {
    final letter = _selected;
    if (letter == null || _busy || _won != null || _weights[letter] == value) {
      return;
    }
    setState(() {
      _busy = true;
      if (value == null) {
        _weights.remove(letter);
      } else {
        _weights.removeWhere((_, old) => old == value);
        _weights[letter] = value;
        _selected =
            _board.letters
                .where((next) => !_weights.containsKey(next))
                .firstOrNull ??
            letter;
      }
    });
    final feedback = GameCues(widget.state);
    try {
      if (_board.accepts(_weights)) {
        unawaited(feedback.win());
        final counted = await _ladder.win(stars: 3);
        if (_personal) await _resume.clear();
        if (mounted) setState(() => _won = counted);
      } else {
        if (_weights.length == _board.letters.length) {
          unawaited(feedback.miss());
        } else if (value != null &&
            _board.totals.entries.every((clue) {
              final sum = _board.sum(clue.key, _weights);
              return sum == null || sum == clue.value;
            })) {
          unawaited(feedback.hit());
        }
        if (_personal) {
          if (_weights.isEmpty) {
            await _resume.clear();
          } else {
            await _resume.save({'level': _level, 'weights': _weights});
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
    final solution = sample.solutions().single;
    final clue = sample.totals.entries.first;
    NativeSpatialLesson([
      (
        explanation: L.f('letterWeightsLessonClue', {
          'word': clue.key,
          'sum': '${clue.value}',
        }),
        field: (_, side) => _WeightField(board: sample, focused: clue.key),
      ),
      (
        explanation: L.t('letterWeightsLessonSolved'),
        field: (_, side) =>
            _WeightField(board: sample, weights: solution, focused: clue.key),
      ),
    ]).open(
      context,
      title: L.t('letterWeightsTitle'),
      rule: L.t('letterWeightsRules'),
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
    return GameShell(
      title: L.t('letterWeightsTitle'),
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
          label: L.t('letterWeightsAssigned'),
          value: '${_weights.length}/${_board.letters.length}',
          icon: Icons.tag,
        ),
      ],
      field: (_, height) => _playing
          ? CenteredGameField.list(
              padding: const EdgeInsets.all(12),
              children: [
                _WeightField(
                  board: _board,
                  weights: _weights,
                  selected: _won == null ? _selected : null,
                  onSelect: playable
                      ? (letter) => setState(() => _selected = letter)
                      : null,
                ),
                const SizedBox(height: 12),
                SudokuKeys(
                  values: [
                    for (
                      var value = _board.minValue;
                      value <= _board.maxValue;
                      value++
                    )
                      value,
                  ],
                  maxRows: 2,
                  firstRowCount: 5,
                  enabled: playable,
                  onDigit: _place,
                  onErase: () => _place(null),
                  onPaint: (_) {},
                  digitKey: sudokuDigitKeys('letter-weights'),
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
                  preview: CompactGameExample(
                    child: _WeightField(board: _board),
                  ),
                  ladder: _ladder,
                  onPick: (level) => setState(() {
                    _ladder.selectForSetup(level);
                    _restore();
                  }),
                ),
                Text(L.t('letterWeightsRules'), textAlign: TextAlign.center),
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

class _WeightField extends StatelessWidget {
  const _WeightField({
    required this.board,
    this.weights = const {},
    this.selected,
    this.focused,
    this.onSelect,
  });

  final LetterWeightBoard board;
  final Map<String, int> weights;
  final String? selected;
  final String? focused;
  final ValueChanged<String>? onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final letters = board.letters.toList()..sort();
    final full = weights.length == letters.length;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final clue in board.totals.entries)
              Builder(
                builder: (context) {
                  final sum = board.sum(clue.key, weights);
                  final wrong = full && sum != clue.value;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Material(
                      color: wrong
                          ? colors.wrongFill
                          : clue.key == focused
                          ? colors.selected
                          : colors.cellAlt,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        child: Text(
                          '${clue.key}   →   ${clue.value}${sum == null ? '' : '  ($sum)'}',
                          key: wrong
                              ? ValueKey('letter-weights-error-${clue.key}')
                              : null,
                          style: TextStyle(
                            color: wrong
                                ? colors.wrongInk
                                : clue.key == focused
                                ? colors.onStrong
                                : colors.onCell,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final letter in letters)
                  Material(
                    color: letter == selected ? colors.selected : colors.cell,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(color: colors.boardLine),
                    ),
                    child: InkWell(
                      key: ValueKey('letter-weights-cell-$letter'),
                      onTap: onSelect == null ? null : () => onSelect!(letter),
                      child: SizedBox(
                        width: 52,
                        height: 54,
                        child: Center(
                          child: Text(
                            '$letter  ${weights[letter] ?? '…'}',
                            style: TextStyle(
                              color: letter == selected
                                  ? colors.onStrong
                                  : colors.onCell,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
