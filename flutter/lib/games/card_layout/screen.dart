import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_rules.dart';
import '../spatial_hub/spatial_hud.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/puzzle_cover_art.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../sorting_hub/course_controls.dart';
import '../sorting_hub/ranked_course.dart';
import '../card_solitaire/klondike.dart' show PlayingCard, Suit;
import '../card_solitaire/screen.dart' show CardFace;
import 'course.dart';
import 'model.dart';
import 'snake_screen.dart';

class CardLayoutScreen extends StatefulWidget {
  const CardLayoutScreen({super.key, this.state});

  final SharedState? state;

  @override
  State<CardLayoutScreen> createState() => _CardLayoutScreenState();
}

const _suits = ['', '♠', '♦', '♣', '♥'];
String _rank(int rank) => switch (rank) {
  11 => 'J',
  12 => 'Q',
  13 => 'K',
  14 => 'A',
  0 => '·',
  _ => '$rank',
};
String _card(LayoutCard card) => '${_rank(card.rank)}${_suits[card.suit]}';

String _name(CardLayoutMode mode) => switch (mode) {
  CardLayoutMode.patience => L.t('cardLayout'),
  CardLayoutMode.neighbors => L.t('cardNeighbors'),
  CardLayoutMode.poker => L.t('cardPoker'),
  CardLayoutMode.snake => L.t('layoutSnake'),
};

String _rule(CardLayoutMode mode) => switch (mode) {
  CardLayoutMode.patience => L.t('cardLayoutDesc'),
  CardLayoutMode.neighbors => L.t('cardNeighborsRule'),
  CardLayoutMode.poker => L.t('cardPokerRule'),
  CardLayoutMode.snake => L.t('layoutSnakeRule'),
};

class _CardLayoutScreenState extends State<CardLayoutScreen> {
  SharedState? _state;
  SortingRankedCourse? _course;
  bool _playing = false;
  bool _loading = true;
  bool _modeSelected = false;
  CardLayoutMode _mode = CardLayoutMode.patience;
  int _level = 0;
  List<CardLayoutLevel> get _levels => cardLayoutCourse[_mode]!;
  late CardLayoutBoard _board = CardLayoutBoard(_levels.first.puzzle);
  final _history = <CardLayoutBoard>[];
  int? _picked;
  bool get _usesCardFaces =>
      _mode == CardLayoutMode.neighbors || _mode == CardLayoutMode.poker;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    final state = widget.state ?? await SharedState.open();
    if (!mounted) return;
    _state = state;
    await _openMode(
      sortingCourseMode(state, 'card_layout', CardLayoutMode.values),
    );
  }

  Future<void> _openMode(CardLayoutMode mode) async {
    _course?.dispose();
    _course = null;
    setState(() {
      _mode = mode;
      _loading = mode != CardLayoutMode.snake;
    });
    if (mode == CardLayoutMode.snake) return;
    final course = SortingRankedCourse(
      _state!,
      ladder: LevelLadder(
        gameId: cardLayoutLevelKey(mode),
        store: SharedLevelStore(_state!),
        maxLevel: _levels.length,
      ),
      cover: switch (mode) {
        CardLayoutMode.patience => '084',
        CardLayoutMode.neighbors => '109',
        CardLayoutMode.poker => '117',
        CardLayoutMode.snake => '085',
      },
    );
    _course = course;
    await course.load();
    if (!mounted || _course != course) return;
    setState(() {
      _loading = false;
      _playing =
          !_modeSelected && (GamePreset.autostart || GamePreset.isTransit);
      _restore();
    });
  }

  void _restore() {
    final course = _course!;
    _level = course.selectedIndex;
    _reset();
    final boards = SortingRankedCourse.restoreHistory(
      course.readBoard(_level),
      _decode,
    );
    if (boards.isEmpty || boards.last.solved) return;
    _board = boards.removeLast();
    _history.addAll(boards);
  }

  CardLayoutBoard? _decode(Object? data) {
    final rows = SortingRankedCourse.tuples(data, 2);
    if (rows == null) return null;
    var board = CardLayoutBoard(_levels[_level].puzzle);
    for (final row in rows) {
      final next = board.put(row[0], row[1]);
      if (next == null) return null;
      board = next;
    }
    return board;
  }

  void _save() => _course!.save(_level, [
    for (final board in [..._history, _board])
      [
        for (final entry in board.placed.entries) [entry.key, entry.value],
      ],
  ]);

  void _reset() {
    _board = CardLayoutBoard(_levels[_level].puzzle);
    _picked = null;
    _history.clear();
  }

  Future<void> _tap(int index) async {
    if (_board.solved) return;
    final picked = _picked;
    final next = picked == null
        ? (_board.placed.containsKey(index) ? _board.remove(index) : null)
        : _board.put(index, picked);
    if (next == null) return;
    setState(() {
      _history.add(_board);
      _board = next;
      _picked = null;
    });
    final course = _course!;
    if (!_board.solved) {
      course.completion.editAccepted();
      _save();
      return;
    }
    final nextLevel = await course.finish(context);
    if (!mounted || _course != course) return;
    if (nextLevel) {
      _start();
    } else {
      setState(() {});
    }
  }

  void _start({bool restore = false}) {
    final course = _course!;
    course.completion.reset();
    setState(() {
      _level = course.selectedIndex;
      _playing = true;
      if (restore) {
        _restore();
      } else {
        _reset();
        _save();
      }
    });
  }

  PlayingCard _playingCard(LayoutCard card) => PlayingCard(
    const [Suit.spades, Suit.diamonds, Suit.clubs, Suit.hearts][card.suit - 1],
    card.rank == 14 ? 1 : card.rank,
  );

  Widget _felt(BuildContext context, Widget board) {
    if (!_usesCardFaces) return board;
    final colors = GamePlaySurface.boardOf(context);
    final poker = _mode == CardLayoutMode.poker;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(19),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(colors.cellAlt, colors.correct, poker ? .38 : .34)!,
            Color.lerp(colors.cellAlt, colors.correct, poker ? .55 : .34)!,
          ],
        ),
        border: Border.all(color: colors.correct),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: colors.onCell, fontWeight: FontWeight.w700),
          child: board,
        ),
      ),
    );
  }

  Widget _deckCard(int index, LayoutCard card, {required bool compact}) =>
      Semantics(
        selected: index == _picked,
        button: true,
        child: InkWell(
          key: ValueKey('layout-deck-$index'),
          borderRadius: BorderRadius.circular(7),
          onTap: _board.solved
              ? null
              : () => setState(() => _picked = _picked == index ? null : index),
          child: CardFace(
            card: _playingCard(card),
            width: compact ? 32 : 44,
            height: compact ? 45 : 62,
            glow: index == _picked,
          ),
        ),
      );

  void _undo() => setState(() {
    _board = _history.removeLast();
    _picked = null;
    _save();
  });

  void _lesson() => _course!.lesson(
    context,
    title: _name(_mode),
    rule: _rule(_mode),
    move: L.t('cardLayoutMove'),
  );

  @override
  void dispose() {
    _course?.dispose();
    super.dispose();
  }

  Widget _modePicker() => DropdownButton<CardLayoutMode>(
    value: _mode,
    isExpanded: true,
    items: [
      for (final mode in CardLayoutMode.values)
        DropdownMenuItem(
          value: mode,
          child: PuzzleCoverLabel(switch (mode) {
            CardLayoutMode.patience => '084',
            CardLayoutMode.snake => '085',
            CardLayoutMode.neighbors => '109',
            CardLayoutMode.poker => '117',
          }, _name(mode)),
        ),
    ],
    onChanged: (mode) {
      if (mode == null || mode == _mode) return;
      _modeSelected = true;
      selectSortingCourseMode(_state, 'card_layout', mode);
      _openMode(mode);
    },
  );

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_mode == CardLayoutMode.snake) {
      return CardSnakeExercise(
        modePicker: _modePicker(),
        state: _state!,
        cardLabel: _card,
        enterSetup: _modeSelected,
      );
    }
    final course = _course!;
    if (!_playing) {
      return course.home(
        title: _name(_mode),
        rule: _rule(_mode),
        modePicker: _modePicker(),
        play: () => _start(restore: true),
        pick: (level) => setState(() => course.ladder.selectForSetup(level)),
        lesson: _lesson,
      );
    }
    final puzzle = _board.puzzle;
    final hasVisible = puzzle.visibleRows.isNotEmpty;
    final hasFilters = puzzle.rowRanks.isNotEmpty;
    final instruction = puzzle.fullPoker
        ? L.t('layoutPokerFull')
        : _mode == CardLayoutMode.poker
        ? (_level == 0
              ? L.t('layoutPokerFirstLesson')
              : L.t('layoutPokerLesson'))
        : _rule(_mode);
    return GameShell(
      title: _name(_mode),
      hud: [spatialLevelHud(_level, _levels.length)],
      onRules: () =>
          showGameRules(context, title: _name(_mode), ruleText: instruction),
      allowFavorite: false,
      onLesson: _lesson,
      toolbar: _board.solved ? course.completion.guestResult(context) : null,
      auxRow: AuxBar(
        children: [
          AuxAction(
            icon: Icons.undo,
            label: L.t('btn_undo'),
            onPressed: _history.isEmpty || _board.solved ? null : _undo,
          ),
          AuxAction(
            inPause: true,
            icon: Icons.refresh,
            label: L.t('restart'),
            onPressed: _board.solved ? null : _start,
          ),
        ],
      ),
      field: (context, height) => SortingCourseField(
        height: height,
        maxWidth: 440,
        header: Column(
          children: [
            if (course.personal) _modePicker(),
            const SizedBox(height: 12),
          ],
        ),
        board: _felt(
          context,
          Column(
            children: [
              if (puzzle.fullPoker)
                Wrap(
                  spacing: 16,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final line in puzzle.handColumns)
                      Text(
                        L.f('layoutPokerColumn', {
                          'n': '${line.column + 1}',
                          'length': '${line.length}',
                          'hand': _handName(line.hand),
                        }),
                      ),
                  ],
                ),
              if (hasVisible)
                Row(
                  children: [
                    const SizedBox(width: 28),
                    for (final rank in puzzle.visibleColumns)
                      Expanded(child: Center(child: Text(_rank(rank)))),
                  ],
                ),
              if (hasFilters)
                Row(
                  children: [
                    const SizedBox(width: 48),
                    for (final suits in puzzle.columnSuits)
                      Expanded(
                        child: Center(
                          child: Text(
                            suits.map((suit) => _suits[suit]).join(' '),
                          ),
                        ),
                      ),
                  ],
                ),
              for (var y = 0; y < puzzle.height; y++)
                Row(
                  children: [
                    if (_mode == CardLayoutMode.poker && _level > 0)
                      SizedBox(
                        width: 70,
                        child: Text(
                          _handName(puzzle.hands[y]),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ),
                    if (hasVisible)
                      SizedBox(
                        width: 28,
                        child: Center(
                          child: Text(_rank(puzzle.visibleRows[y])),
                        ),
                      ),
                    if (hasFilters)
                      SizedBox(
                        width: 48,
                        child: Center(
                          child: Text(puzzle.rowRanks[y].map(_rank).join(' ')),
                        ),
                      ),
                    for (var x = 0; x < puzzle.width; x++)
                      Expanded(child: _cell(context, y * puzzle.width + x)),
                  ],
                ),
            ],
          ),
        ),
        controls: Column(
          children: [
            const SizedBox(height: 8),
            if (puzzle.fullPoker)
              Text(L.f('layoutPokerPlaced', {'n': '${_board.placed.length}'})),
            Wrap(
              spacing: 5,
              runSpacing: 4,
              alignment: WrapAlignment.center,
              children: [
                for (final (i, card) in puzzle.deck.indexed)
                  if (!_board.placed.containsValue(i) &&
                      // Identical ranks in Patience are interchangeable.
                      !puzzle.deck
                          .take(i)
                          .indexed
                          .any(
                            (entry) =>
                                entry.$2 == card &&
                                !_board.placed.containsValue(entry.$1),
                          ))
                    if (_usesCardFaces)
                      _deckCard(i, card, compact: puzzle.deck.length > 18)
                    else
                      ChoiceChip(
                        key: ValueKey('layout-deck-$i'),
                        label: Text(_card(card)),
                        selected: i == _picked,
                        onSelected: _board.solved
                            ? null
                            : (selected) =>
                                  setState(() => _picked = selected ? i : null),
                      ),
              ],
            ),
            Semantics(
              liveRegion: true,
              child: Text(
                _board.solved ? L.t('pentoSolved') : L.t('cardLayoutMove'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cell(BuildContext context, int index) {
    final puzzle = _board.puzzle;
    final card = _board.cardAt(index);
    final open = puzzle.open.contains(index);
    final rank = puzzle.rankClues[index];
    final suit = puzzle.suitClues[index];
    final label = card != null
        ? _card(card)
        : puzzle.counts[index]?.toString() ??
              '${rank == null ? '' : _rank(rank)}${suit == null ? '' : _suits[suit]}';
    final colors = GamePlaySurface.boardOf(context);
    final column = puzzle.handColumns.indexWhere(
      (line) =>
          index % puzzle.width == line.column &&
          index ~/ puzzle.width < line.length,
    );
    final color = switch (column) {
      0 => Color.lerp(colors.cell, colors.link, .20)!,
      1 => Color.lerp(colors.cell, colors.highlight, .32)!,
      _ => open ? colors.cell : colors.cellAlt,
    };
    final visibleSuit = card?.suit ?? suit;
    if (_usesCardFaces) {
      return _cardCell(
        index,
        card,
        open,
        label,
        colors,
        column < 0 ? null : color,
      );
    }
    final ink = visibleSuit == 2 || visibleSuit == 4
        ? colors.wrongInk
        : colors.onCell;
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(7),
          side: BorderSide(color: colors.boardLine),
        ),
        child: InkWell(
          key: ValueKey('layout-cell-$index'),
          onTap: open && !_board.solved ? () => _tap(index) : null,
          child: SizedBox(
            height: puzzle.height > 5 ? 48 : 58,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: TextStyle(
                    color: ink,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cardCell(
    int index,
    LayoutCard? card,
    bool open,
    String label,
    GameColors colors,
    Color? lane,
  ) => Padding(
    padding: const EdgeInsets.all(3),
    child: LayoutBuilder(
      builder: (context, bounds) {
        final width = bounds.maxWidth.clamp(0.0, 70.0);
        final height = width * 1.16;
        return Center(
          child: SizedBox(
            width: width,
            height: height,
            child: InkWell(
              key: ValueKey('layout-cell-$index'),
              borderRadius: BorderRadius.circular(7),
              onTap: open && !_board.solved ? () => _tap(index) : null,
              child: card != null
                  ? CardFace(
                      card: _playingCard(card),
                      width: width,
                      height: height,
                    )
                  : DecoratedBox(
                      decoration: BoxDecoration(
                        color: open
                            ? lane ?? colors.cell.withValues(alpha: .65)
                            : colors.cellAlt.withValues(alpha: .56),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(
                          color: open && _picked != null
                              ? colors.selected
                              : colors.boardLine,
                          width: open && _picked != null ? 1.8 : 1,
                        ),
                      ),
                      child: Center(
                        child: label.isNotEmpty
                            ? Text(
                                label,
                                style: TextStyle(
                                  color: colors.onCell,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              )
                            : Icon(
                                Icons.style_outlined,
                                color: colors.onCell.withValues(alpha: .43),
                                size: (width * .48).clamp(0, 20).toDouble(),
                              ),
                      ),
                    ),
            ),
          ),
        );
      },
    ),
  );
}

String _handName(LayoutHand hand) => switch (hand) {
  LayoutHand.pair => L.t('layoutHandPair'),
  LayoutHand.three => L.t('layoutHandThree'),
  LayoutHand.straight => L.t('layoutHandStraight'),
  LayoutHand.flush => L.t('layoutHandFlush'),
  LayoutHand.fullHouse => L.t('layoutHandFullHouse'),
  LayoutHand.four => L.t('layoutHandFour'),
  LayoutHand.aces => L.t('layoutHandAces'),
  LayoutHand.straightFlush => L.t('layoutHandStraightFlush'),
  LayoutHand.royalFlush => L.t('layoutHandRoyalFlush'),
};

class CardLayoutPreview extends StatelessWidget {
  const CardLayoutPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final puzzle = CardLayoutPuzzle.forMode(CardLayoutMode.patience);
    final colors = Theme.of(context).colorScheme;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var y = 0; y < puzzle.height; y++)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var x = 0; x < puzzle.width; x++)
                  Container(
                    width: 25,
                    height: 25,
                    margin: const EdgeInsets.all(1),
                    alignment: Alignment.center,
                    color: puzzle.open.contains(y * puzzle.width + x)
                        ? colors.surfaceContainerHighest
                        : colors.surfaceContainerLow,
                    child: Text(
                      puzzle.counts[y * puzzle.width + x]?.toString() ?? '',
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 4),
          Text(puzzle.deck.map(_card).toSet().join('   ')),
        ],
      ),
    );
  }
}
