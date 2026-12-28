import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail_checkpoint.dart';
import '../card_solitaire/klondike.dart' show Suit, SuitColor;
import '../card_solitaire/screen.dart' show CardFace;
import 'deals.dart';
import 'model.dart';

const freeCellRoute = '/games/card-solitaire?mode=freecell';
const freeCellId = 'freecell';

class FreeCellScreen extends StatefulWidget {
  const FreeCellScreen({super.key, required this.state});
  final SharedState state;
  @override
  State<FreeCellScreen> createState() => _FreeCellScreenState();
}

class _FreeCellScreenState extends State<FreeCellScreen> {
  late final _ladder = LevelLadder(
    gameId: freeCellId,
    store: SharedLevelStore(widget.state),
    maxLevel: FreeCell.levelCount,
    onEarnedVictoryCue: _feedback.victory,
  );
  late final _resume = ResumeStore(widget.state, freeCellId, 1);
  late final _trail = TrailCheckpoint.current(widget.state, host: GamePreset.str('ladderGame'));
  late final _feedback = AnswerFeedback(
    widget.state,
    adapter: const ContinuousAnswerFeedbackAdapter(),
  );
  late final _personal = !GamePreset.isWarmup && !GamePreset.isTransit;
  final _moves = <int>[];
  final _history = <FreeCell>[];
  Future<void> _writes = Future.value();
  FreeCell? _game;
  FreeCellPick? _selected;
  int _level = 1;
  bool _settled = false;
  bool _counted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_load()));
  }

  Future<void> _load() async {
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      _deal();
      _restore();
    });
    if (_game!.won) unawaited(_finish());
  }

  void _deal() {
    _level = (GamePreset.isPreset ? GamePreset.num('lvl', GamePreset.num('level', _ladder.level))
        : _ladder.level).clamp(1, FreeCell.levelCount);
    _game = FreeCell.deal(_level);
    _history.clear();
    _moves.clear();
    _selected = null;
    _counted = _settled = false;
    _ladder.startIndependentAttempt();
  }

  void _restore() {
    final data = _personal ? _resume.peek() : _trail?.read();
    final codes = data?['moves'];
    if (data?['level'] != _level || codes is! List) return;
    final history = <FreeCell>[];
    var board = _game!;
    for (final code in codes) {
      if (code is! int || code < 0 || board.won) return;
      final next = board.play(FreeCell.decode(code));
      if (next == null) return;
      history.add(board);
      board = next;
    }
    _history.addAll(history);
    _moves.addAll(codes.cast<int>());
    _game = board;
    if (data?['lesson'] == true) LessonUsed.mark();
  }

  void _save() {
    final snapshot = {'level': _level, 'moves': List.of(_moves), 'lesson': LessonUsed.inRound};
    _writes = _writes.then<void>((_) async {
      if (_personal) {
        await _resume.save(snapshot);
      } else {
        await _trail?.save(snapshot);
      }
    }).catchError((
      Object error,
    ) {
      debugPrint('FreeCell draft: ${error.runtimeType}');
    });
  }

  void _restart() {
    _feedback.clear();
    setState(_deal);
    _save();
  }

  void _undo() {
    if (_history.isEmpty || _game!.won) return;
    setState(() {
      _game = _history.removeLast();
      _moves.removeLast();
      _selected = null;
    });
    _save();
  }

  void _move(FreeCellMove move) {
    final game = _game!;
    if (game.won) return;
    final next = game.play(move);
    if (next == null) {
      unawaited(_feedback.show(false, true));
      return;
    }
    setState(() {
      _history.add(game);
      _moves.add(FreeCell.encode(move));
      _game = next;
      _selected = null;
    });
    _save();
    unawaited(_feedback.show(true, true));
    if (next.won) unawaited(_finish());
  }

  Future<void> _finish() async {
    await _writes;
    final counted = await _ladder.win(score: 52, stars: 3);
    if (_personal) {
      await _resume.clear();
    } else {
      await _trail?.clear();
    }
    if (!mounted) return;
    setState(() {
      _counted = counted;
      _settled = true;
    });
  }

  void _tap(int place, int count) {
    final game = _game!;
    final selected = _selected;
    if (selected != null && selected.from != place) {
      final move = (from: selected.from, count: selected.count, to: place);
      if (game.canMove(move) || !game.canPick((from: place, count: count))) {
        _move(move);
        return;
      }
    }
    final pick = (from: place, count: count);
    if (game.canPick(pick)) {
      setState(() => _selected = selected == pick ? null : pick);
    }
  }

  void _lesson() {
    var board = FreeCell.deal(1);
    final parkingIndex = freeCellWitnesses.first.indexWhere((code) {
      final move = FreeCell.decode(code);
      return move.to >= FreeCell.cellStart && move.to < FreeCell.baseStart;
    });
    for (final code in freeCellWitnesses.first.take(parkingIndex)) {
      board = board.play(FreeCell.decode(code))!;
    }
    final parking = FreeCell.decode(freeCellWitnesses.first[parkingIndex]);
    final parked = board.play(parking)!;
    final foundation = FreeCell.decode(
      freeCellWitnesses.first[parkingIndex + 1],
    );
    final cleared = parked.play(foundation)!;
    LessonUsed.mark();
    _save();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: L.t('freecell'),
          rule: L.t('freecellRules'),
          steps: [
            LessonStep(text: L.t('freecellTeachBefore')),
            LessonStep(text: L.t('freecellTeachCell')),
            LessonStep(text: L.t('freecellTeachBase')),
          ],
          board: (_, side, step) => SizedBox(
            width: side,
            height: side,
            child: FreeCellBoard(
              game: [board, parked, cleared][step.clamp(0, 2)],
              selected: step == 0 ? (from: parking.from, count: 1) : null,
              highlight: step == 1
                  ? parking.to
                  : step >= 2
                  ? foundation.to
                  : null,
              legend: false,
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    unawaited(_feedback.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final board = _game;
    if (board == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return GameShell(
      title: L.t('freecell'),
      onLesson: board.won ? null : _lesson,
      hud: [
        HudItem(
          label: L.t('level'),
          value: '$_level',
          icon: Icons.flag_outlined,
        ),
        HudItem(
          label: L.t('freecellBases'),
          value: '${board.homeCount}/52',
          widthSample: '52/52',
          icon: Icons.home_outlined,
        ),
      ],
      field: (_, _) => FreeCellBoard(
        game: board,
        selected: _selected,
        onTap: board.won ? null : _tap,
        onDrop: board.won ? null : _move,
      ),
      auxRow: board.won
          ? null
          : AuxBar(
              children: [
                AuxAction(
                  key: const Key('freecell-undo'),
                  icon: Icons.undo_rounded,
                  label: L.t('btn_undo'),
                  onPressed: _history.isEmpty ? null : _undo,
                ),
              ],
            ),
      pauseActions: [
        if (!board.won)
          PauseAction(
            label: L.t('restart'),
            icon: Icons.refresh,
            onPressed: _restart,
          ),
      ],
      toolbar: board.won
          ? LevelResult.rankedRound(
              passed: true,
              countedWin: _counted,
              settled: _settled,
              playedLevel: _level,
              ladder: _ladder,
              layout: GameOutcomeLayout.inline,
              next: _restart,
            )
          : !board.hasMove
          ? LevelResult.adapt(
              ReportOutcomeAdapter(
                title: L.t('freecellNoMoves'),
                layout: GameOutcomeLayout.inline,
                moreActions: [
                  GameResultAction(
                    label: L.t('btn_undo'),
                    icon: Icons.undo,
                    onTap: _undo,
                  ),
                  GameResultAction(
                    label: L.t('restart'),
                    icon: Icons.refresh,
                    onTap: _restart,
                  ),
                ],
              ),
            )
          : null,
    );
  }
}

class FreeCellBoard extends StatelessWidget {
  const FreeCellBoard({
    super.key,
    required this.game,
    this.selected,
    this.highlight,
    this.onTap,
    this.onDrop,
    this.legend = true,
  });
  final FreeCell game;
  final FreeCellPick? selected;
  final int? highlight;
  final void Function(int, int)? onTap;
  final ValueChanged<FreeCellMove>? onDrop;
  final bool legend;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: CenteredGameField(
      padding: const EdgeInsets.all(8),
      child: LayoutBuilder(
        builder: (context, bounds) {
          const gap = 4.0;
          final width = min(520.0, bounds.maxWidth);
          final cardWidth = (width - 7 * gap) / 8;
          final cardHeight = cardWidth * 1.4;
          final overlap = cardWidth * .59;
          final colors = Theme.of(context).colorScheme;
          Widget slot(String label, bool glow) => Container(
            alignment: Alignment.center,
            width: cardWidth,
            height: cardHeight,
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(
                color: glow ? colors.primary : colors.outlineVariant,
                width: glow ? 2 : 1,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: cardWidth * .46,
                color: colors.onSurfaceVariant,
              ),
            ),
          );
          Widget drop(int place, Widget child) {
            if (onDrop == null) return child;
            return DragTarget<FreeCellPick>(
              onWillAcceptWithDetails: (details) => game.canMove((
                from: details.data.from,
                count: details.data.count,
                to: place,
              )),
              onAcceptWithDetails: (details) => onDrop!((
                from: details.data.from,
                count: details.data.count,
                to: place,
              )),
              builder: (_, candidates, _) => DecoratedBox(
                decoration: BoxDecoration(
                  color: candidates.isEmpty ? null : colors.primaryContainer,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: child,
              ),
            );
          }

          Widget face(int id, int place, int count) {
            final pick = (from: place, count: count);
            final view = CardFace(
              card: FreeCell.card(id),
              width: cardWidth,
              height: cardHeight,
              glow:
                  highlight == place ||
                  (selected?.from == place && count <= selected!.count),
            );
            if (onTap == null) return view;
            final tap = GestureDetector(
              key: ValueKey('freecell-card-$id'),
              onTap: () => onTap!(place, count),
              child: view,
            );
            if (!game.canPick(pick)) return tap;
            return Draggable<FreeCellPick>(
              data: pick,
              feedback: Material(type: MaterialType.transparency, child: view),
              child: tap,
            );
          }

          Widget target(int place, Widget child) => drop(
            place,
            GestureDetector(
              key: ValueKey('freecell-target-$place'),
              behavior: HitTestBehavior.opaque,
              onTap: onTap == null ? null : () => onTap!(place, 1),
              child: child,
            ),
          );
          return Center(
            child: SizedBox(
              width: width,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (legend)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            L.t('freecellCells'),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            L.t('freecellBases'),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final (index, id) in game.cells.indexed)
                        target(
                          8 + index,
                          id == null
                              ? slot('·', highlight == 8 + index)
                              : face(id, 8 + index, 1),
                        ),
                      for (final (index, rank) in game.bases.indexed)
                        target(
                          12 + index,
                          rank == 0
                              ? slot(
                                  Suit.values[index].glyph,
                                  highlight == 12 + index,
                                )
                              : CardFace(
                                  card: FreeCell.card(index * 13 + rank - 1),
                                  width: cardWidth,
                                  height: cardHeight,
                                  glow: highlight == 12 + index,
                                ),
                        ),
                    ],
                  ),
                  SizedBox(height: cardWidth * .4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final (index, pile) in game.columns.indexed)
                        target(
                          index,
                          SizedBox(
                            width: cardWidth,
                            height:
                                cardHeight + max(0, pile.length - 1) * overlap,
                            child: Stack(
                              children: [
                                if (pile.isEmpty) slot('·', highlight == index),
                                for (final (at, id) in pile.indexed)
                                  Positioned(
                                    top: at * overlap,
                                    child: face(id, index, pile.length - at),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}
