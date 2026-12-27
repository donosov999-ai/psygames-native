import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/app_haptics.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_result.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_state.dart';
import '../chess_common/board.dart';
import '../scholars_mate/screen.dart'
    show scholarsSquareIndex, scholarsSquareName;
import 'chain_challenge.dart';

String _text(String ru, String en) => L.locale == 'ru' ? ru : en;

String chainChallengeTitle() =>
    _text('Цепь угроз · максимум', 'Attack chain · maximum');

Future<void> openChainChallenge(BuildContext context, SharedState state) async {
  final release = holdGame();
  try {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => ChainChallengeScreen(state: state)),
    );
  } finally {
    release();
  }
}

class ChainChallengeScreen extends StatefulWidget {
  const ChainChallengeScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<ChainChallengeScreen> createState() => _ChainChallengeScreenState();
}

class _ChainChallengeScreenState extends State<ChainChallengeScreen> {
  late final _haptics = AppHaptics(widget.state);
  late final String _profile = widget.state.activeProfile;
  late ChainChallengeRound _round;
  late ResumeStore _resume;
  var _level = 0;
  int? _selected;
  var _saving = false;
  var _saveFailed = false;

  String _winKey(int level) =>
      '${SharedState.prefix}${chainChallenges[level].id}_won_${SharedState.progressProfile(_profile)}';

  String get _activeKey =>
      '${SharedState.prefix}chess_diogen_044_challenge_active_${SharedState.progressProfile(_profile)}';
  bool _won(int level) => widget.state.get(_winKey(level)) == '1';
  bool get _canEdit => !_saving && _profile == widget.state.activeProfile;

  @override
  void initState() {
    super.initState();
    final active = int.tryParse(widget.state.get(_activeKey) ?? '');
    if (active != null &&
        active >= 0 &&
        active < chainChallenges.length &&
        !_won(active)) {
      _level = active;
    } else {
      while (_level + 1 < chainChallenges.length && _won(_level)) {
        _level++;
      }
    }
    _load(_level);
  }

  void _load(int level) {
    _level = level;
    final field = chainChallenges[level];
    _round = ChainChallengeRound(field);
    _resume = ResumeStore(widget.state, field.id, 1, profile: _profile);
    _selected = null;
    _saveFailed = false;
    final saved = _resume.peek()?['moves'];
    if (saved is List) {
      for (final move in saved) {
        if (move is! String || !_round.play(move)) break;
      }
    }
    if (_round.won && !_won(level)) _save();
  }

  Future<void> _save() async {
    final resume = _resume;
    final moves = _round.moves;
    final won = _round.won;
    final winKey = _winKey(_level);
    final active = _level.toString();
    _saving = true;
    _saveFailed = false;
    try {
      await resume.save({'moves': moves});
      if (won) await widget.state.set(winKey, '1');
      await widget.state.set(_activeKey, active);
      if (mounted) setState(() => _saving = false);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveFailed = true;
      });
    }
  }

  void _selectLevel(int level) {
    if (!_canEdit) return;
    setState(() => _load(level));
  }

  void _reset({bool undo = false}) {
    if (!_canEdit) return;
    setState(() {
      if (undo) {
        _round.undo();
      } else {
        _round.reset();
      }
      _selected = null;
      _save();
    });
  }

  Future<void> _tap(int square) async {
    if (!_canEdit || _round.won) return;
    final dest = scholarsSquareName(square, whiteBottom: true);
    final from = _selected;
    final legal = _round.legalMoves;
    if (from != null && from != square) {
      final prefix = scholarsSquareName(from, whiteBottom: true) + dest;
      final choices = legal.where((move) => move.startsWith(prefix)).toList();
      if (choices.isNotEmpty) {
        final move = choices.length == 1
            ? choices.single
            : await showDialog<String>(
                context: context,
                builder: (context) => SimpleDialog(
                  title: Text(_text('Превращение пешки', 'Promote pawn')),
                  children: [
                    for (final option in choices)
                      SimpleDialogOption(
                        onPressed: () => Navigator.of(context).pop(option),
                        child: ChessPieceImage(
                          type: option[4],
                          white: _round.whiteToMove,
                          size: 36,
                        ),
                      ),
                  ],
                ),
              );
        if (!mounted || move == null || !_canEdit) return;
        if (!_round.play(move)) return;
        setState(() {
          _selected = null;
          _save();
        });
        unawaited(_round.won ? _haptics.win() : _haptics.hit());
        return;
      }
    }
    setState(() {
      _selected = from != square && legal.any((move) => move.startsWith(dest))
          ? square
          : null;
    });
    if (from != null && from != square && _selected == null) {
      unawaited(_haptics.miss());
    }
  }

  @override
  Widget build(BuildContext context) {
    final round = _round;
    final cycle = round.cycle;
    final max = round.field.maximum;
    final next = _level + 1;
    final hasNext = next < chainChallenges.length;
    final selected = _selected;
    final targets = selected == null
        ? const <int>{}
        : round.legalMoves
              .where(
                (move) => move.startsWith(
                  scholarsSquareName(selected, whiteBottom: true),
                ),
              )
              .map(
                (move) => scholarsSquareIndex(
                  move.substring(2, 4),
                  whiteBottom: true,
                ),
              )
              .toSet();
    final colors = Theme.of(context).colorScheme;
    return GameShell(
      title: chainChallengeTitle(),
      allowFavorite: false,
      levelMap: false,
      onBack: () => Navigator.of(context).pop(),
      field: (context, height) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: LayoutBuilder(
            builder: (context, constraints) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButton<int>(
                  key: const Key('chain-challenge-levels'),
                  value: _level,
                  onChanged: _canEdit
                      ? (level) {
                          if (level != null && level != _level) {
                            _selectLevel(level);
                          }
                        }
                      : null,
                  items: [
                    for (var i = 0; i < chainChallenges.length; i++)
                      DropdownMenuItem(
                        value: i,
                        child: Text(
                          _text(
                            "Испытание ${i + 1}/${chainChallenges.length}${_won(i) ? ' ✓' : ''}",
                            "Challenge ${i + 1}/${chainChallenges.length}${_won(i) ? ' ✓' : ''}",
                          ),
                        ),
                      ),
                  ],
                ),
                Text(
                  _text(
                    'Ходи за обе стороны по шахматным правилам. Каждая фигура должна угрожать ровно одной другой, независимо от цвета цели. Пройди всю цепь и вернись в начало. Цель — $max фигур.',
                    'Play both sides using legal chess moves. Each piece must attack exactly one other piece, regardless of its colour. Follow the chain back to its start through every piece. Aim for $max pieces.',
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  round.whiteToMove
                      ? _text(
                          'Ход белых · осталось ${round.remaining}',
                          'White to move · ${round.remaining} left',
                        )
                      : _text(
                          'Ход чёрных · осталось ${round.remaining}',
                          'Black to move · ${round.remaining} left',
                        ),
                  key: const Key('chain-challenge-turn'),
                ),
                const SizedBox(height: 8),
                ChessBoardView(
                  pieces: round.pieces,
                  keyPrefix: 'chain-challenge-cell',
                  side: math.min(constraints.maxWidth, 400),
                  onTapSquare: _canEdit ? _tap : null,
                  selected: selected,
                  targets: targets,
                  outlines: {for (final cell in cycle) cell: colors.primary},
                ),
                if (cycle.isNotEmpty)
                  Text(
                    _text(
                      'Цепь: ${cycle.length} из $max',
                      'Chain: ${cycle.length} of $max',
                    ),
                    key: const Key('chain-challenge-score'),
                  )
                else if (round.remaining == 0)
                  Text(
                    _text('Замкнутой цепи нет.', 'There is no closed chain.'),
                  ),
                if (_saveFailed)
                  TextButton(
                    onPressed: () => setState(_save),
                    child: Text(_text('Повторить сохранение', 'Retry saving')),
                  ),
                if (round.won && !_saving && !_saveFailed)
                  LevelResult.adapt(
                    ReportOutcomeAdapter(
                      layout: GameOutcomeLayout.inline,
                      title: _text('Максимум достигнут', 'Maximum reached'),
                      titleKey: const Key('chain-challenge-win'),
                      goalMet: true,
                      action: GameResultAction(
                        label: hasNext
                            ? _text('Следующее испытание', 'Next challenge')
                            : L.t('restart'),
                        icon: hasNext ? Icons.arrow_forward : Icons.refresh,
                        onTap: hasNext ? () => _selectLevel(next) : _reset,
                      ),
                    ),
                  ),
                if (!round.won || hasNext)
                  Wrap(
                    children: [
                      if (round.moves.isNotEmpty && !round.won)
                        TextButton(
                          onPressed: _canEdit ? () => _reset(undo: true) : null,
                          child: Text(_text('Отменить ход', 'Undo move')),
                        ),
                      TextButton(
                        onPressed: _canEdit ? _reset : null,
                        child: Text(L.t('restart')),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
