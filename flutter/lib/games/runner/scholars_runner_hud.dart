import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../chess_common/board.dart';
import '../scholars_mate/screen.dart'
    show scholarsPieces, scholarsSquareIndex, scholarsSquareName;
import 'scholars_runner.dart';

class ScholarsRunnerHud extends StatelessWidget {
  const ScholarsRunnerHud({
    super.key,
    required this.run,
    required this.ink,
    required this.onSource,
    required this.onPage,
  });

  final ScholarsRunner run;
  final Color ink;
  final ValueChanged<String> onSource;
  final VoidCallback onPage;

  @override
  Widget build(BuildContext context) {
    final white = run.whiteBottom;
    int index(String square) => scholarsSquareIndex(square, whiteBottom: white);
    final selected = run.selected;
    final verdict = run.verdict;
    final last = run.lastMove;
    final size = MediaQuery.sizeOf(context);
    final side = math.min(
      size.width - 40,
      (size.height * .34).clamp(96.0, 216.0),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${run.position + 1} / ${run.possible} · ${L.t('scholarsMateAsk')} · ${run.seconds}',
          key: const Key('runner-scholars-clock'),
          textAlign: TextAlign.center,
          style: TextStyle(color: ink, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        RepaintBoundary(
          child: ChessBoardView(
            pieces: scholarsPieces(run.fen, whiteBottom: white),
            side: side,
            keyPrefix: 'runner-scholar-cell',
            whiteBottom: white,
            selected: selected == null ? null : index(selected),
            targets: {
              for (final square in run.destinations)
                if (square != null) index(square),
            },
            onTapSquare: run.canSelect
                ? (cell) =>
                      onSource(scholarsSquareName(cell, whiteBottom: white))
                : null,
          ),
        ),
        if (last != null && verdict != null)
          Text(
            last.timeout
                ? L.t('runnerScholarsTimeout')
                : verdict.ok
                ? '✓ ${verdict.best ?? last.answer}'
                : '× ${L.t('runnerScholarsBest')}: ${verdict.best ?? '—'}',
            key: const Key('runner-scholars-verdict'),
            style: TextStyle(color: ink),
          )
        else if (run.canPage)
          TextButton(
            key: const Key('runner-scholars-page'),
            onPressed: onPage,
            style: TextButton.styleFrom(foregroundColor: ink),
            child: Text(L.t('runnerScholarsMore')),
          )
        else if (selected == null)
          Text(L.t('runnerScholarsPick'), style: TextStyle(color: ink)),
      ],
    );
  }
}
