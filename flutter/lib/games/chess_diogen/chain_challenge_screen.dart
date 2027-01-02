import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_sound_family.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_shell.dart';
import '../../shell/game_preset.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_state.dart';
import '../chess_common/board.dart';
import '../diogen/board_completion.dart';
import '../diogen/modal_entry.dart';
import '../scholars_mate/screen.dart'
    show scholarsSquareIndex, scholarsSquareName;
import 'chain_challenge.dart';
import 'course_progress.dart';
import '../diogen/modal_routes.dart';
import '../spatial_hub/native_lesson.dart';

String chainChallengeTitle() =>
    L.t('diogenUiChessDiogenChainChallengeScreenAttackChainMaximum');

Future<void> openChainChallenge(BuildContext context, SharedState state) async {
  final release = holdGame();
  final parent = LevelLadder.current;
  try {
    await openDiogenMode(context, 'chess_diogen_044_challenge');
  } finally {
    parent?.activateForCurrentScreen();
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
  late final _haptics = GameCues(widget.state);
  late final String _profile = widget.state.activeProfile;
  late ChainChallengeRound _round;
  late ResumeStore _resume;
  var _level = 0;
  int? _selected;
  var _saving = false;
  var _saveFailed = false;
  DiogenBoardCompletion? _completion;
  bool get _guest => GamePreset.isTransit || GamePreset.isWarmup;

  String _winKey(int level) =>
      '${SharedState.prefix}${chainChallenges[level].id}_won_${SharedState.progressProfile(_profile)}';

  String get _activeKey =>
      '${SharedState.prefix}chess_diogen_044_challenge_active_${SharedState.progressProfile(_profile)}';
  bool _won(int level) => widget.state.get(_winKey(level)) == '1';
  bool get _canEdit => !_saving && _profile == widget.state.activeProfile;

  @override
  void initState() {
    super.initState();
    unawaited(_openLadder());
  }

  Future<void> _openLadder() async {
    final ladder = await loadChessDiogenLadder(
      widget.state,
      gameId: 'chess_diogen_044_challenge',
      count: chainChallenges.length,
      alreadyWon: (level) => _won(level - 1),
    );
    if (!mounted) return;
    final active = int.tryParse(widget.state.get(_activeKey) ?? '');
    var level = ladder.level;
    if (!_guest &&
        active != null &&
        active >= 0 &&
        active < chainChallenges.length &&
        !_won(active)) {
      level = active + 1;
      ladder.restoreAttemptLevel(level);
    }
    setState(() {
      _completion = DiogenBoardCompletion(widget.state, ladder);
      _load(_completion!.playingLevel - 1);
    });
  }

  @override
  void dispose() {
    _completion?.dispose();
    super.dispose();
  }

  void _load(int level) {
    _level = level;
    final field = chainChallenges[level];
    _round = ChainChallengeRound(field);
    _resume = ResumeStore(widget.state, field.id, 1, profile: _profile);
    _selected = null;
    _saveFailed = false;
    final saved = _guest ? null : _resume.peek()?['moves'];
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
    final guest = _guest;
    _saving = true;
    _saveFailed = false;
    try {
      if (!guest) await resume.save({'moves': moves});
      if (won) {
        await _completion!.saveInlineWin(stars: 3);
        if (!guest) await widget.state.set(winKey, '1');
      }
      if (!guest) await widget.state.set(_activeKey, active);
      if (mounted) setState(() => _saving = false);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveFailed = true;
      });
    }
  }

  Future<void> _playLevel(int level) async {
    if (!_canEdit) return;
    final completion = _completion!;
    completion.reset();
    await completion.ladder.pick(level);
    if (mounted) setState(() => _load(level - 1));
  }

  void _next() {
    if (_level + 1 == chainChallenges.length) {
      _reset();
    } else {
      unawaited(_playLevel(_level + 2));
    }
  }

  void _reset({bool undo = false}) {
    if (!_canEdit) return;
    setState(() {
      if (undo) {
        _round.undo();
      } else {
        _completion!.reset();
        _completion!.ladder.restoreAttemptLevel(_level + 1);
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
                  title: Text(
                    L.t('diogenUiChessDiogenChainChallengeScreenPromotePawn'),
                  ),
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
        if (!_round.won) unawaited(_haptics.hit());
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
    if (_completion == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final round = _round;
    final cycle = round.cycle;
    final max = round.field.maximum;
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
    final game = GameShell(
      title: chainChallengeTitle(),
      allowFavorite: false,
      toolbar: round.won && !_saving && !_saveFailed
          ? _completion!.inlineResult(
              context,
              playNext: _next,
              titleKey: const Key('chain-challenge-win'),
            )
          : null,
      playLevel: _guest ? null : _playLevel,
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: _reset,
        ),
      ],
      onBack: () => Navigator.of(context).pop(),
      field: (context, height) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: LayoutBuilder(
            builder: (context, constraints) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  L.f(
                    'diogenUiChessDiogenChainChallengeScreenPlayBothSidesUsingLegal',
                    {'v0': '$max'},
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  round.whiteToMove
                      ? L.f(
                          'diogenUiChessDiogenChainChallengeScreenWhiteToMoveLeft',
                          {'v0': '${round.remaining}'},
                        )
                      : L.f(
                          'diogenUiChessDiogenChainChallengeScreenBlackToMoveLeft',
                          {'v0': '${round.remaining}'},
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
                    L.f('diogenUiChessDiogenChainChallengeScreenChainOf', {
                      'v0': '${cycle.length}',
                      'v1': '$max',
                    }),
                    key: const Key('chain-challenge-score'),
                  )
                else if (round.remaining == 0)
                  Text(
                    L.t(
                      'diogenUiChessDiogenChainChallengeScreenThereIsNoClosedChain',
                    ),
                  ),
                if (_saveFailed)
                  TextButton(
                    onPressed: () => setState(_save),
                    child: Text(
                      L.t('diogenUiChessDiogenChainChallengeScreenRetrySaving'),
                    ),
                  ),
                if (!round.won)
                  Wrap(
                    children: [
                      if (round.moves.isNotEmpty && !round.won)
                        TextButton(
                          onPressed: _canEdit ? () => _reset(undo: true) : null,
                          child: Text(
                            L.t(
                              'diogenUiChessDiogenChainChallengeScreenUndoMove',
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    return diogenModeEntry(
      context,
      id: 'chess_diogen_044_challenge',
      ladder: _completion?.ladder,
      prepare: (level) {
        _completion!.reset();
        _load(level - 1);
      },
      rule: L.f(
        'diogenUiChessDiogenChainChallengeScreenPlayBothSidesUsingLegal',
        {'v0': '$max'},
      ),
      game: game,
      teaching: DiogenModeTeaching(
        preview: LayoutBuilder(
          builder: (_, constraints) => ChessBoardView(
            pieces: round.pieces,
            side: math.min(constraints.maxWidth, constraints.maxHeight),
            keyPrefix: 'chain-preview-cell',
          ),
        ),
        lesson: chainChallengeLesson,
      ),
    );
  }
}

NativeSpatialLesson chainChallengeLesson() {
  // Show just the first legal move of a two-move field.
  final round = ChainChallengeRound(chainChallenges[1]);
  final before = round.pieces;
  final from = scholarsSquareIndex('d1', whiteBottom: true);
  final to = scholarsSquareIndex('e2', whiteBottom: true);
  if (!round.play('d1e2')) throw StateError('Invalid chain lesson move');
  final after = round.pieces;
  return NativeSpatialLesson([
    (
      explanation: L.t('diogenTeachChainLegal'),
      field: (_, side) => ChessBoardView(
        pieces: before,
        side: side,
        selected: from,
        targets: {to},
        keyPrefix: 'chain-lesson-cell',
      ),
    ),
    (
      explanation: L.t('diogenTeachChainOtherSide'),
      field: (_, side) => ChessBoardView(
        pieces: after,
        side: side,
        selected: to,
        keyPrefix: 'chain-lesson-cell',
      ),
    ),
  ]);
}
