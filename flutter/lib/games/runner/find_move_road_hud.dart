import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../chess_common/board.dart';
import '../find_move/lesson.dart' show findMoveThemeKeys;
import '../scholars_mate/screen.dart'
    show scholarsPieces, scholarsSquareIndex, scholarsSquareName;
import 'find_move_road.dart';

class FindMoveRoadHud extends StatelessWidget {
  const FindMoveRoadHud({
    super.key,
    required this.run,
    required this.ink,
    required this.updated,
  });
  final FindMoveRoad run;
  final Color ink;
  final ValueChanged<VoidCallback> updated;

  @override
  Widget build(BuildContext context) {
    final source = run.source;
    final size = MediaQuery.sizeOf(context);
    final side = min(size.width - 40, (size.height * .34).clamp(96.0, 216.0));
    final white = run.whiteBottom;
    int index(String square) => scholarsSquareIndex(square, whiteBottom: white);
    final from = source.selected;
    final hint = source.hintSquare;
    final last = source.lastMove;
    final style = TextStyle(color: ink, fontWeight: FontWeight.w700);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${source.step + 1}/${run.possible} · ${source.secondsLeft.ceil()}″'
          '${source.themeShown ? ' · ${L.t(findMoveThemeKeys[source.puzzle.theme])}' : ''}',
          key: const Key('runner-find-move-clock'),
          textAlign: TextAlign.center,
          style: style,
        ),
        const SizedBox(height: 3),
        RepaintBoundary(
          child: ChessBoardView(
            pieces: scholarsPieces(source.fen, whiteBottom: white),
            side: side,
            keyPrefix: 'runner-find-move-cell',
            whiteBottom: white,
            selected: from == null ? null : index(from),
            hinted: hint == null ? null : index(hint),
            targets: {
              for (var lane = 0; lane < 3; lane++)
                if (run.target(lane) case final at?) index(at),
            },
            outlines: last == null
                ? const {}
                : {
                    index(last.substring(0, 2)): const Color(0xff4f968f),
                    index(last.substring(2, 4)): const Color(0xff4f968f),
                  },
            onTapSquare: run.canSelect
                ? (cell) => updated(
                    () => run.select(
                      scholarsSquareName(cell, whiteBottom: white),
                    ),
                  )
                : null,
          ),
        ),
        if (source.verdict case final verdict?)
          Text(
            source.attempts.last.timeout
                ? L.t('runnerScholarsTimeout')
                : verdict.ok
                ? '✓'
                : '× ${L.t('runnerScholarsBest')}: ${verdict.best ?? '—'}',
            key: const Key('runner-find-move-verdict'),
            style: style,
          )
        else if (source.promotion.isNotEmpty)
          Text(L.t('runnerFindMovePromotion'), style: style)
        else
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (from == null) Text(L.t('runnerScholarsPick'), style: style),
              if (run.pages > 1)
                TextButton(
                  key: const Key('runner-find-move-page'),
                  onPressed: run.canSelect ? () => updated(run.nextPage) : null,
                  style: TextButton.styleFrom(foregroundColor: ink),
                  child: Text(
                    '${L.t('runnerScholarsMore')} ${run.page + 1}/${run.pages}',
                  ),
                ),
              if (run.canHint)
                IconButton(
                  key: const Key('runner-find-move-hint'),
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
