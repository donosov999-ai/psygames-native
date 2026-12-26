import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../chess_blind/game.dart';
import '../chess_common/board.dart';
import 'chess_blind_road.dart';

class ChessBlindRoadHud extends StatelessWidget {
  const ChessBlindRoadHud({
    super.key,
    required this.run,
    required this.ink,
    required this.updated,
  });
  final ChessBlindRoad run;
  final Color ink;
  final ValueChanged<VoidCallback> updated;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final side = min(size.width - 40, (size.height * .30).clamp(96.0, 192.0));
    final current = run.source.current;
    final reveal = run.reveal;
    final marked = <int, Color>{
      if (run.source.phase == ChessBlindPhase.quiz)
        for (final square in run.source.pendingSquares)
          square: const Color(0xff449aac),
      if (current != null && reveal == null)
        current.sq: const Color(0xff19647a),
      if (reveal != null)
        reveal.question.sq: reveal.right
            ? const Color(0xff128552)
            : const Color(0xffc12b52),
    };
    // Keep these values out of null-aware map literals: the iOS standalone
    // frontend can crash recording const Color usage in the lowered entries.
    if (run.highlightedFrom case final square?) {
      marked[square] = const Color(0xffc18528);
    }
    if (run.highlightedTo case final square?) {
      marked[square] = const Color(0xffc18528);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          switch (run.source.phase) {
            ChessBlindPhase.expose =>
              '${L.t('runnerBlindMemorize')} · ${run.exposeLeft}″',
            ChessBlindPhase.blind =>
              '${L.t('runnerBlindMasked')} · ${run.moveNumber}/${run.source.moves.length}',
            ChessBlindPhase.quiz || ChessBlindPhase.done => L.f(
              'runnerBlindPick',
              {'q': '${run.source.asked}/${run.possible}'},
            ),
            ChessBlindPhase.interference => '',
          },
          key: ValueKey('runner-blind-${run.source.phase.name}'),
          style: TextStyle(color: ink, fontWeight: FontWeight.w700),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        RepaintBoundary(
          child: ChessBoardView(
            keyPrefix: 'runner-blind-cell',
            side: side,
            pieces: {
              for (final piece in run.pieces)
                piece.sq: BoardPiece(piece.type, white: piece.white),
            },
            masked: run.masked,
            sideDiscs: true,
            revealed: reveal == null ? const {} : {reveal.question.sq},
            strong: reveal == null ? current?.sq : null,
            outlines: marked,
            onTapSquare: run.canSelect
                ? (square) => updated(() => run.selectQuestion(square))
                : null,
          ),
        ),
        if (reveal != null)
          Text(
            reveal.right ? '✓' : '×',
            key: const Key('runner-blind-reveal'),
            style: TextStyle(color: ink, fontWeight: FontWeight.w800),
          )
        else if (run.source.phase == ChessBlindPhase.quiz)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 4,
            children: [
              for (var i = 0; i < run.options.length; i += 3)
                OutlinedButton(
                  key: ValueKey('runner-blind-bank-${i ~/ 3}'),
                  onPressed: run.canSelect
                      ? () => updated(() => run.selectBank(i ~/ 3))
                      : null,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ink,
                    backgroundColor: i ~/ 3 == run.bank
                        ? const Color(0xfff1dcb7)
                        : const Color(0xfff9ead9),
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (
                        var j = i;
                        j < min(i + 3, run.options.length);
                        j++
                      ) ...[
                        Text(ChessBlindRoad.label(j)),
                        ChessPieceImage(
                          type: run.options[j][0],
                          white: run.options[j][1] == 'w',
                          size: 20,
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
