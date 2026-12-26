import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../chess_common/board.dart';
import '../solitaire_chess/game.dart';
import 'solitaire_chess_road.dart';

class SolitaireChessRoadHud extends StatelessWidget {
  const SolitaireChessRoadHud({
    super.key,
    required this.run,
    required this.ink,
    required this.updated,
  });
  final SolitaireChessRoad run;
  final Color ink;
  final ValueChanged<VoidCallback> updated;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final side = min(size.width - 40, (size.height * .31).clamp(96.0, 184.0));
    final source = run.source;
    final capture = source.lastCapture;
    final style = TextStyle(color: ink, fontWeight: FontWeight.w700);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${source.step + 1}/${run.possible} · ${source.secondsLeft.ceil()}″ · ${source.board.count}',
          key: const Key('runner-solitaire-clock'),
          style: style,
        ),
        const SizedBox(height: 3),
        RepaintBoundary(
          child: ChessBoardView(
            pieces: {
              for (final e in source.board.cells.entries)
                e.key: BoardPiece(e.value, white: true),
            },
            side: side,
            dim: source.board.dim,
            keyPrefix: 'runner-solitaire-cell',
            selected: source.selected,
            hinted: source.hintSquare,
            targets: source.targets.toSet(),
            outlines: capture == null
                ? const {}
                : {
                    capture.$1: const Color(0xff659d81),
                    capture.$2: const Color(0xff659d81),
                  },
            onTapSquare: run.canSelect
                ? (cell) => updated(() => run.select(cell))
                : null,
          ),
        ),
        if (source.verdict case final verdict?)
          Text(
            switch (verdict) {
              SolitaireVerdict.solved => '✓',
              SolitaireVerdict.stuck => L.t('runnerSolitaireStuck'),
              SolitaireVerdict.timeout => L.t('runnerScholarsTimeout'),
            },
            key: const Key('runner-solitaire-verdict'),
            style: style,
            textAlign: TextAlign.center,
          ),
        if (run.canRetry || run.canHint)
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              if (run.canRetry)
                TextButton(
                  key: const Key('runner-solitaire-retry'),
                  onPressed: () => updated(run.retryPuzzle),
                  style: TextButton.styleFrom(foregroundColor: ink),
                  child: Text(L.t('runnerSolitaireRetry')),
                ),
              if (run.canHint)
                IconButton(
                  key: const Key('runner-solitaire-hint'),
                  tooltip: L.t('btn_hint'),
                  color: ink,
                  onPressed: () => updated(run.takeHint),
                  icon: const Icon(Icons.lightbulb_outline),
                ),
            ],
          ),
      ],
    );
  }
}
