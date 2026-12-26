import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../chess_common/board.dart';
import '../knights_queens/game.dart';
import 'queens_placement_road.dart';

class QueensPlacementRoadHud extends StatelessWidget {
  const QueensPlacementRoadHud({
    super.key,
    required this.run,
    required this.ink,
    required this.updated,
  });
  final QueensPlacementRoad run;
  final Color ink;
  final ValueChanged<VoidCallback> updated;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final side = min(size.width - 40, (size.height * .29).clamp(96.0, 172.0));
    final source = run.source;
    final board = source.board;
    final style = TextStyle(color: ink, fontWeight: FontWeight.w700);
    final row = run.selectedRow;
    final outlines = <int, Color>{
      if (source.highlight)
        for (var cell = 0; cell < board.n * board.n; cell++)
          if (board.attacked(cell)) cell: const Color(0xffaa7138),
      if (row != null)
        for (var col = 0; col < board.n; col++)
          run.cellAt(row, col): const Color(0xff428983),
      for (final cell in board.conflicts) cell: const Color(0xffb62745),
    };
    if (source.mistakeCell case final cell?) {
      outlines[cell] = const Color(0xffd3132e);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${source.step + 1}/${run.possible} · ${source.secondsLeft.ceil()}″ · ♕ ${board.queens.length}/${board.n}',
          key: const Key('runner-queens-clock'),
          style: style,
        ),
        const SizedBox(height: 3),
        SizedBox.square(
          dimension: side,
          child: Column(
            children: [
              for (var r = 0; r < board.n; r++)
                Expanded(
                  child: Row(
                    textDirection: TextDirection.ltr,
                    children: [
                      for (var c = 0; c < board.n; c++)
                        Expanded(
                          child: Builder(
                            builder: (context) {
                              final id = run.cellAt(r, c);
                              final hole = board.holes.contains(id);
                              final fixed = board.givens.contains(id);
                              final tint = hole
                                  ? const Color(0xff454655)
                                  : id == source.hintCell
                                  ? const Color(0xffffd780)
                                  : (r + c).isEven
                                  ? const Color(0xffffefd5)
                                  : const Color(0xffd0ac89);
                              return Semantics(
                                label:
                                    '${run.cellName(r, c)}${hole ? ' · ${L.t('runnerQueensBlocked')}' : ''}',
                                child: InkWell(
                                  key: ValueKey('runner-queens-cell-$id'),
                                  onTap: run.canHelp
                                      ? () => updated(() => run.selectRow(r))
                                      : null,
                                  child: Container(
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: tint,
                                      border: Border.all(
                                        color:
                                            outlines[id] ??
                                            const Color(0x55785842),
                                        width: outlines.containsKey(id) ? 2 : 1,
                                      ),
                                    ),
                                    child: hole
                                        ? const Icon(
                                            Icons.block,
                                            size: 16,
                                            color: Colors.white70,
                                          )
                                        : board.queens.contains(id)
                                        ? ChessPieceImage(
                                            type: 'Q',
                                            white: !fixed,
                                            size: side / board.n * .69,
                                          )
                                        : null,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (source.verdict case final verdict?)
          Text(
            switch (verdict) {
              KqVerdict.solved => '✓',
              KqVerdict.stuck => L.t('runnerQueensConflict'),
              KqVerdict.timeout => L.t('runnerScholarsTimeout'),
            },
            key: const Key('runner-queens-verdict'),
            style: style,
            textAlign: TextAlign.center,
          )
        else if (source.noMistake)
          Text(L.t('runnerQueensNoMistake'), style: style),
        if (run.canHelp)
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              IconButton(
                key: const Key('runner-queens-retry'),
                tooltip: L.t('runnerSolitaireRetry'),
                onPressed: () => updated(run.retryPuzzle),
                icon: const Icon(Icons.restart_alt, size: 19),
                color: ink,
              ),
              TextButton(
                key: const Key('runner-queens-mistake'),
                onPressed: () => updated(run.checkMistake),
                style: TextButton.styleFrom(foregroundColor: ink),
                child: Text(L.t('runnerQueensMistake')),
              ),
              if (run.canHint)
                IconButton(
                  key: const Key('runner-queens-hint'),
                  tooltip: L.t('btn_hint'),
                  onPressed: () => updated(run.takeHint),
                  icon: const Icon(Icons.lightbulb_outline),
                  color: ink,
                ),
            ],
          ),
      ],
    );
  }
}
