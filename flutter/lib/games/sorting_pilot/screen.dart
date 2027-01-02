import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';
import '../../shell/l10n.dart';
import '../../shell/shared_state.dart';
import '../animal_queue/model.dart';
import '../animal_queue/screen.dart';
import '../sorting_hub/order_course.dart';
import 'boards.dart';

Widget beforeQueueScreen(SharedState state) => SortingOrderCourse<AnimalQueue>(
  state: state,
  id: beforeQueueId,
  title: L.t('sortingBeforeTitle'),
  rule: L.t('sortingBeforeRule'),
  levels: beforeQueues,
  move: (board, action) =>
      action >= 0 && action < board.animals.length ? board.play(action) : null,
  solved: (board) => board.done,
  solution: queueSteps,
  explain: (board, move) =>
      L.f('sortingBeforeStep', {'animal': board.animals[move]}),
  field: (board, input) => AnimalQueueBoard(game: board, onTap: input),
);

Widget flipTubesScreen(SharedState state) => SortingOrderCourse<FlipTubes>(
  state: state,
  id: flipTubesId,
  title: L.t('sortingFlipTitle'),
  rule: L.t('sortingFlipRule'),
  levels: flipTubeBoards,
  move: (board, action) => board.move(action),
  solved: (board) => board.solved,
  solution: flipTubeSteps,
  explain: (board, move) => move < 0
      ? L.f('sortingFlipTurnStep', {'tube': '${-move}'})
      : L.f('sortingFlipTakeStep', {'tube': '$move', 'ball': '${board.next}'}),
  field: _FlipTubesField.new,
);

Widget traitChainScreen(SharedState state) => SortingOrderCourse<TraitChain>(
  state: state,
  id: traitChainId,
  title: L.t('sortingTraitChainTitle'),
  rule: L.t('sortingTraitChainRule'),
  levels: traitChainBoards,
  move: (board, action) => board.place(action),
  solved: (board) => board.solved,
  solution: traitChainSteps,
  explain: (board, move) => L.f('sortingTraitChainStep', {
    'strip': board.strips[move].split('').join(' · '),
  }),
  field: _TraitChainField.new,
);

class SortingPilotPreview extends StatelessWidget {
  const SortingPilotPreview({required this.route, super.key});

  final String route;

  @override
  Widget build(BuildContext context) => OrderBoardPreview(
    child: switch (route) {
      beforeQueueRoute => AnimalQueueBoard(game: beforeQueues.first),
      traitChainRoute => _TraitChainField(traitChainBoards.first, null),
      _ => _FlipTubesField(flipTubeBoards.first, null),
    },
  );
}

class _FlipTubesField extends StatelessWidget {
  const _FlipTubesField(this.board, this.input);

  final FlipTubes board;
  final ValueChanged<int>? input;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              board.solved
                  ? L.t('done')
                  : L.f('sortingFlipNext', {'n': '${board.next}'}),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 14,
              runSpacing: 12,
              children: [
                for (final (index, tube) in board.tubes.indexed)
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        label: L.t('sortingFlipTake'),
                        button: true,
                        child: InkWell(
                          key: ValueKey('flip-take-$index'),
                          onTap: input == null || tube.isEmpty
                              ? null
                              : () => input!(index + 1),
                          borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(26),
                          ),
                          child: Container(
                            width: 70,
                            height: 152,
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: colors.cell,
                              border: Border.all(
                                color: colors.boardLine,
                                width: 2,
                              ),
                              borderRadius: const BorderRadius.vertical(
                                bottom: Radius.circular(26),
                              ),
                            ),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.arrow_upward_rounded,
                                  size: 18,
                                ),
                                for (final value in tube)
                                  Container(
                                    width: 29,
                                    height: 29,
                                    margin: const EdgeInsets.only(top: 1),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: colors.selected,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Text(
                                      '$value',
                                      style: TextStyle(color: colors.onCell),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        key: ValueKey('flip-turn-$index'),
                        tooltip: L.t('sortingFlipTurn'),
                        onPressed: input == null || tube.length < 2
                            ? null
                            : () => input!(-index - 1),
                        icon: const Icon(Icons.swap_vert_rounded),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TraitChainField extends StatelessWidget {
  const _TraitChainField(this.board, this.input);

  final TraitChain board;
  final ValueChanged<int>? input;

  @override
  Widget build(BuildContext context) {
    final strips = [
      board.start,
      for (var i = 0; i < board.strips.length; i++)
        i < board.order.length ? board.strips[board.order[i]] : null,
      board.end,
    ];
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final (i, strip) in strips.indexed)
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: _NumberStrip(
                        digits: strip,
                        fixed: i == 0 || i == strips.length - 1,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, strip) in board.strips.indexed)
                  SizedBox(
                    width: 44,
                    child: InkWell(
                      key: ValueKey('trait-strip-$i'),
                      borderRadius: BorderRadius.circular(12),
                      onTap: input == null || board.order.contains(i)
                          ? null
                          : () => input!(i),
                      child: _NumberStrip(
                        digits: board.order.contains(i) ? null : strip,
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

class _NumberStrip extends StatelessWidget {
  const _NumberStrip({this.digits, this.fixed = false});

  final String? digits;
  final bool fixed;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    return Container(
      width: 42,
      height: 88,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fixed ? colors.selected : colors.cell,
        border: Border.all(color: colors.boardLine),
        borderRadius: BorderRadius.circular(12),
      ),
      child: digits == null
          ? const SizedBox.shrink()
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final digit in digits!.split(''))
                  Text(
                    digit,
                    style: TextStyle(
                      color: colors.onCell,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),
    );
  }
}
