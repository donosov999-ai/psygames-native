import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../animal_queue/screen.dart' show AnimalQueueBoard;
import '../kids_sort/model.dart';
import '../tower_london/board.dart' show ballColors;
import '../tower_london/model.dart';
import 'pilot_run.dart';
import 'sorting_task_roads.dart';

class SortingTaskHud extends StatelessWidget {
  const SortingTaskHud({
    super.key,
    required this.run,
    required this.ink,
    required this.updated,
  });

  final LanePilotRun run;
  final Color ink;
  final ValueChanged<VoidCallback> updated;

  Widget _label(String text, {String? id, double? size}) => Text(
    text,
    key: id == null ? null : ValueKey(id),
    textAlign: TextAlign.center,
    style: TextStyle(color: ink, fontWeight: FontWeight.w700, fontSize: size),
  );

  static int ballRgb(String? cargo) =>
      (ballColors[cargo]?.last.toARGB32() ?? 0xffefc778) & 0xffffff;

  Widget _pegs(TolState board, {LondonRoad? up}) {
    final ballSize = up == null ? 16.0 : 20.0;
    final height = board.caps.reduce((a, b) => a > b ? a : b) * ballSize;
    return Row(
      textDirection: TextDirection.ltr,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final (i, peg) in board.pegs.indexed)
          Semantics(
            button: up != null,
            selected: up?.source == i,
            label:
                '${String.fromCharCode(65 + i)}: ${peg.join(' ')} / ${board.caps[i]}',
            excludeSemantics: true,
            child: GestureDetector(
              key: up == null ? null : ValueKey('runner-london-peg-$i'),
              behavior: HitTestBehavior.opaque,
              onTap: up == null || !up.canEdit || up.reviewing || peg.isEmpty
                  ? null
                  : () => updated(() => up.selectPeg(i)),
              child: Container(
                width: 63,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: up?.source == i
                        ? const Color(0xffffd079)
                        : Colors.white24,
                    width: up?.source == i ? 2 : 1,
                  ),
                  color: const Color(0xff263946),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: height,
                      child: Stack(
                        alignment: Alignment.bottomCenter,
                        children: [
                          Container(
                            width: 3,
                            height: board.caps[i] * ballSize,
                            color: const Color(0xffa3b7be),
                          ),
                          for (final (j, ball) in peg.indexed)
                            Positioned(
                              bottom: j * ballSize,
                              child: Container(
                                width: ballSize,
                                height: ballSize,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: ballColors[ball]!.first,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: ballColors[ball]!.last,
                                  ),
                                ),
                                child: Text(
                                  ball,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: Colors.black,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    _label(
                      '${String.fromCharCode(65 + i)} · ${peg.length}/${board.caps[i]}',
                      size: 11,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _london(LondonRoad up) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _label(
        '${L.t('goalLabel')} · ${up.round}/${up.rounds}',
        id: 'runner-london-goal',
      ),
      _pegs(up.puzzle.goal),
      const SizedBox(height: 4),
      _pegs(up.board, up: up),
      _label(
        up.reviewing
            ? L.t('runnerLondonSolved')
            : L.t(up.source == null ? 'runnerLondonPick' : 'runnerLondonCarry'),
        id: 'runner-london-stage',
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: _label(
              L.f('runnerLondonStats', {
                'm': '${up.moves}',
                'p': '${up.puzzle.minMoves}',
                'e': '${up.extra}',
              }),
              size: 12,
            ),
          ),
          TextButton(
            key: const ValueKey('runner-london-undo'),
            style: TextButton.styleFrom(foregroundColor: ink),
            onPressed: up.canUndo ? () => updated(up.undoMove) : null,
            child: Text(L.t('btn_undo')),
          ),
        ],
      ),
    ],
  );

  Widget _queue(AnimalQueueRoad road) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _label(L.t('runnerQueuePick')),
      Wrap(
        key: const ValueKey('runner-queue-clues'),
        alignment: WrapAlignment.center,
        spacing: 6,
        children: [
          for (final clue in road.game.clues)
            _label(
              AnimalQueueBoard.clueLabel(clue, road.game.animals),
              size: 13,
            ),
        ],
      ),
      const SizedBox(height: 4),
      _label(
        [
          '🚪',
          for (var i = 0; i < road.possible; i++)
            i < road.score ? road.game.animals[road.game.queue[i]] : '□',
        ].join('  '),
        id: 'runner-queue-line',
        size: 22,
      ),
    ],
  );

  static Color cardColor(KidsColor color) => color == KidsColor.red
      ? const Color(0xffe11d48)
      : const Color(0xff2563eb);

  static Widget token(KidsCard card, {required double size, Key? key}) =>
      Semantics(
        key: key,
        label: L.t(switch ((card.color, card.shape)) {
          (KidsColor.red, KidsShape.circle) => 'runnerKidsRedCircle',
          (KidsColor.red, KidsShape.square) => 'runnerKidsRedSquare',
          (KidsColor.blue, KidsShape.circle) => 'runnerKidsBlueCircle',
          (KidsColor.blue, KidsShape.square) => 'runnerKidsBlueSquare',
        }),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xffe7eff8),
            borderRadius: BorderRadius.circular(size / 6),
          ),
          child: SizedBox.square(
            dimension: size,
            child: Center(
              child: Container(
                width: size * (card.size == KidsSize.small ? .43 : .73),
                height: size * (card.size == KidsSize.small ? .43 : .73),
                decoration: BoxDecoration(
                  color: cardColor(card.color),
                  shape: card.shape == KidsShape.circle
                      ? BoxShape.circle
                      : BoxShape.rectangle,
                  borderRadius: card.shape == KidsShape.square
                      ? BorderRadius.circular(3)
                      : null,
                ),
              ),
            ),
          ),
        ),
      );

  Widget _kids(KidsSortRoad road) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      if (road.card case final card?)
        token(card, size: 54, key: const ValueKey('runner-kids-card')),
      const SizedBox(width: 10),
      Flexible(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _label(L.t('runnerKidsDeliver')),
            _label(
              '${road.session.total}/${road.possible} · '
              '${L.t('errors')}: ${road.session.errors}',
              size: 12,
            ),
          ],
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => switch (run) {
    final LondonRoad road => _london(road),
    final AnimalQueueRoad road => _queue(road),
    final KidsSortRoad road => _kids(road),
    _ => const SizedBox.shrink(),
  };
}
