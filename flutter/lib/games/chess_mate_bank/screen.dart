import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/app_haptics.dart';
import '../../shell/game_mode_page.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/hub_screen.dart' show HubCard;
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../chess_common/board.dart';
import 'mate_attempt.dart';
import 'positions.dart';

enum MateBank {
  beginner('/games/scholars-mate?mode=mate-bank', 'mate_bank_beginner'),
  advanced('/games/find-move?mode=mate-bank', 'mate_bank_advanced');

  const MateBank(this.route, this.gameId);
  final String route, gameId;
  String get titleKey => switch (this) {
    beginner => 'champMateBeginner',
    advanced => 'champMateAdvanced',
  };
}

String mateBankTitle(MateBank bank) => switch (bank) {
  MateBank.beginner => L.t('champMateBeginner'),
  MateBank.advanced => L.t('champMateAdvanced'),
};

final championshipChessCards = List<HubCard>.unmodifiable([
  for (final bank in MateBank.values)
    HubCard(
      route: bank.route,
      icon: 'grid-outline',
      nameKey: bank.titleKey,
      descKey: 'champMateBankRules',
      type: null,
      levelKey: bank.gameId,
    ),
]);

Future<void> openMateBank(
  BuildContext context,
  SharedState state,
  MateBank bank,
) => openGameMode(
  context,
  route: bank.route,
  builder: (_) => MateBankScreen(state: state, bank: bank),
);

class MateBankScreen extends StatefulWidget {
  const MateBankScreen({super.key, required this.state, required this.bank});

  final SharedState state;
  final MateBank bank;

  @override
  State<MateBankScreen> createState() => _MateBankScreenState();
}

class _MateBankScreenState extends State<MateBankScreen> {
  late final _feedback = AnswerFeedback(
    widget.state,
    adapter: const InlineAnswerFeedbackAdapter(keepInputHold: true),
  );
  late final _haptics = AppHaptics(widget.state);
  late final _positions = widget.bank == MateBank.beginner
      ? beginnerMates
      : advancedMates;
  late final _ladder = LevelLadder(
    gameId: widget.bank.gameId,
    maxLevel: _positions.length,
    store: SharedLevelStore(widget.state),
  );
  late var _attempt = MateAttempt(_positions.first);
  var _index = 0;
  var _replay = 0;
  int? _selected, _rejected;
  var _targets = <int>{};
  bool _ready = false, _saved = false;
  int _errors = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      _index = _ladder.level - 1;
      _attempt = MateAttempt(_positions[_index]);
      _ready = true;
    });
  }

  Future<void> _saveMate() async {
    final attempt = _attempt;
    await _ladder.win(
      errors: _errors,
      emitOutcome: GamePreset.isTransit || GamePreset.isWarmup,
    );
    if (mounted && identical(attempt, _attempt)) setState(() => _saved = true);
  }

  String _square(int i) => '${String.fromCharCode(97 + i % 8)}${8 - i ~/ 8}';
  int _indexOf(String sq) => (8 - int.parse(sq[1])) * 8 + sq.codeUnitAt(0) - 97;

  Map<int, BoardPiece> _pieces() {
    final result = <int, BoardPiece>{};
    var index = 0;
    for (final symbol
        in _attempt.fen.split(' ').first.replaceAll('/', '').split('')) {
      final empty = int.tryParse(symbol);
      if (empty != null) {
        index += empty;
      } else {
        result[index++] = BoardPiece(
          symbol.toLowerCase(),
          white: symbol == symbol.toUpperCase(),
        );
      }
    }
    return result;
  }

  void _tap(int square) {
    if (!_ready || _attempt.solved || _feedback.busy) return;
    final selected = _selected;
    if (selected != null && _targets.contains(square)) {
      final result = _attempt.play('${_square(selected)}${_square(square)}');
      setState(() {
        _selected = null;
        _targets = {};
      });
      switch (result) {
        case MateMove.illegal:
          break;
        case MateMove.wrong:
          unawaited(_reject(square));
        case MateMove.continued:
          unawaited(_haptics.hit());
        case MateMove.solved:
          _feedback.victory();
          unawaited(_saveMate());
      }
      return;
    }
    final moves = _attempt.legalMovesFrom(_square(square));
    setState(() {
      _selected = moves.isEmpty || square == selected ? null : square;
      _targets = _selected == null
          ? {}
          : {for (final move in moves) _indexOf(move.substring(2, 4))};
    });
  }

  Future<void> _reject(int square) async {
    final attempt = _attempt;
    setState(() {
      _errors++;
      _rejected = square;
    });
    // Keep feedback in the existing goal line and on the attempted square;
    // the board and pieces stay visible and no solution square is revealed.
    await _feedback.show(square, null, right: false);
    if (mounted && identical(attempt, _attempt)) {
      setState(() => _rejected = null);
    }
  }

  void _reset({required bool advance}) {
    _feedback.clear();
    setState(() {
      if (advance) {
        _index++;
        _replay = 0;
      } else {
        _replay++;
      }
      _attempt = MateAttempt(_positions[_index], defenseOffset: _replay);
      _errors = 0;
      _saved = false;
      _selected = null;
      _rejected = null;
      _targets = {};
    });
  }

  @override
  void dispose() {
    unawaited(_feedback.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final last = _index == _positions.length - 1;
    final guestWin = LevelResult.authoredBoardWin(context, _ladder);
    return GameShell(
      title: mateBankTitle(widget.bank),
      profilePlaySurface: true,
      allowFavorite: false,
      levelMap: _ready && !GamePreset.isTransit && !GamePreset.isWarmup,
      playLevel: !_ready || GamePreset.isTransit || GamePreset.isWarmup
          ? null
          : (level) async {
              await _ladder.pick(level);
              if (mounted) {
                _index = _ladder.level - 1;
                _reset(advance: false);
              }
            },
      onBack: () => Navigator.of(context).pop(),
      onRules: () => showGameRules(
        context,
        title: mateBankTitle(widget.bank),
        ruleText: L.t('champMateBankRules'),
      ),
      hud: [
        HudItem(
          label: L.t('round'),
          value: '${_index + 1}/${_positions.length}',
        ),
      ],
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: () => _reset(advance: false),
        ),
      ],
      toolbar: SizedBox(
        height: 86,
        child: !_attempt.solved
            ? null
            : GamePreset.isTransit
            ? guestWin == null
                  ? null
                  : LevelResult.pendingBoard(authoredWin: guestWin)
            : LevelResult.adapt(
                ReportOutcomeAdapter(
                  layout: GameOutcomeLayout.inline,
                  title: L.t('done'),
                  goalMet: true,
                  awardStars: _saved ? _ladder.lastSavedWin?.stars : null,
                  action: GameResultAction(
                    key: const Key('mate-bank-next'),
                    icon: Icons.arrow_forward,
                    label: L.t(last ? 'done' : 'softEntryContinue'),
                    onTap: () {
                      if (!_saved) return;
                      if (last) {
                        Navigator.of(context).pop();
                      } else {
                        _ladder.restoreAttemptLevel(_index + 2);
                        _reset(advance: true);
                      }
                    },
                  ),
                ),
              ),
      ),
      field: (context, height) => LayoutBuilder(
        builder: (context, bounds) {
          final colors = GamePlaySurface.boardOf(context);
          final side = min(
            bounds.maxWidth - 16,
            height - 44,
          ).clamp(120.0, 480.0);
          return CenteredGameField.list(
            children: [
              SizedBox(
                height: 36,
                child: Center(
                  child: Semantics(
                    liveRegion: true,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _rejected != null
                              ? Icons.cancel_outlined
                              : _attempt.solved
                              ? Icons.check_circle_outline
                              : Icons.flag_outlined,
                          size: 18,
                          color: _rejected == null ? null : colors.wrong,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            _rejected != null
                                ? L.t('incorrect')
                                : _attempt.solved
                                ? '#${_attempt.position.moves}'
                                : '#${_attempt.position.moves} · ${L.f('blockMovesLeft', {'n': '${_attempt.remaining}'})}',
                            key: const Key('mate-bank-goal'),
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  color: _rejected == null
                                      ? null
                                      : colors.wrong,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              ChessBoardView(
                side: side,
                outlines: {
                  if (_attempt.lastMove case final move?) ...{
                    _indexOf(move.substring(0, 2)): colors.inkPlaced,
                    _indexOf(move.substring(2, 4)): colors.inkPlaced,
                  },
                  ?_rejected: colors.wrong,
                },
                pieces: _pieces(),
                keyPrefix: 'mate-bank-square',
                selected: _selected,
                targets: _targets,
                onTapSquare: _attempt.solved ? null : _tap,
              ),
            ],
          );
        },
      ),
    );
  }
}
