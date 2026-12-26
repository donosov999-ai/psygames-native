import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../puzzles/frame.dart';
import 'native_board_runner.dart';

class NativeBoardRunnerHud extends StatelessWidget {
  const NativeBoardRunnerHud({
    super.key,
    required this.run,
    required this.ink,
    required this.onRow,
    required this.onUndo,
  });

  final NativeBoardRunner run;
  final Color ink;
  final ValueChanged<int> onRow;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final width = math.min(
      math.min(size.width - 100, size.height * .24),
      228.0,
    );
    final font = TextStyle(color: ink, fontWeight: FontWeight.w700);
    final kind = run.kind;
    final rowSize = width / (kind.rows + 1);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (kind.usesRows)
              Column(
                children: [
                  for (var row = 0; row < kind.rows; row++)
                    SizedBox(
                      width: 46,
                      height: rowSize,
                      child: TextButton(
                        key: ValueKey('runner-native-row-$row'),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          foregroundColor: ink,
                          disabledForegroundColor: ink.withValues(alpha: .72),
                          backgroundColor: run.pickedRow == row
                              ? const Color(0xff167663)
                              : null,
                          disabledBackgroundColor: run.pickedRow == row
                              ? const Color(0xff2a615c)
                              : null,
                        ),
                        onPressed: run.selectedGate == null
                            ? () => onRow(row)
                            : null,
                        child: Text(
                          '${row + 1}',
                          semanticsLabel:
                              '${L.t('runnerNativeBoardRow')} ${row + 1}',
                        ),
                      ),
                    ),
                ],
              ),
            SizedBox(
              width: width,
              height: width,
              child: CustomPaint(
                key: const Key('runner-native-board'),
                painter: PuzzlePainter(
                  frame: run.frame,
                  palette: run.colours,
                  engineSize: run.boardSize,
                  background: const Color(0xffd4d4d4),
                ),
                foregroundPainter: _BoardGuide(kind, run.cells, run.pickedRow),
              ),
            ),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${L.t('runnerSokobanMoves')}: ${kind == NativeBoardKind.fifteen ? run.nativeSteps : run.moves}'
              '${run.moveLimit == 0 ? '' : '/${run.moveLimit}'}'
              '${kind == NativeBoardKind.sameGame ? ' · ${L.t('score')}: ${run.groupPoints}' : ''}',
              key: const Key('runner-native-moves'),
              style: font,
            ),
            IconButton(
              key: const Key('runner-native-undo'),
              tooltip: L.t('btn_undo'),
              color: ink,
              disabledColor: ink.withValues(alpha: .53),
              onPressed: run.canUndo ? onUndo : null,
              icon: const Icon(Icons.undo),
            ),
          ],
        ),
        if (run.deadEnd)
          Text(
            L.t('runnerSameGameDeadEnd'),
            style: font,
            textAlign: TextAlign.center,
          )
        else if (kind.usesRows && run.pickedRow == null)
          Text(L.t('runnerNativeChooseRow'), style: font),
      ],
    );
  }
}

class _BoardGuide extends CustomPainter {
  const _BoardGuide(this.kind, this.cells, this.row);
  final NativeBoardKind kind;
  final List<int> cells;
  final int? row;

  @override
  void paint(Canvas canvas, Size size) {
    final tile = size.width / (kind.cols + 1);
    final half = tile / 2;
    final pen = Paint()..color = Colors.white;
    if (kind.usesRows) {
      if (row case final selected?) {
        pen
          ..color = const Color(0xffffe087)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5;
        canvas.drawRect(
          Rect.fromLTWH(half, (selected + .5) * tile, tile * kind.cols, tile),
          pen,
        );
      }
      for (var col = 0; col < kind.cols; col++) {
        final text = TextPainter(
          text: TextSpan(
            text: String.fromCharCode(65 + col),
            style: const TextStyle(
              color: Color(0xff263148),
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        text.paint(
          canvas,
          Offset((col + 1) * tile - text.width / 2, (half - text.height) / 2),
        );
        text.dispose();
      }
    }
    if (kind == NativeBoardKind.flood) {
      for (final (index, colour) in cells.indexed) {
        final x = (index % kind.cols + 1) * tile;
        final y = (index ~/ kind.cols + 1) * tile;
        final r = tile * .15;
        switch (colour) {
          case 2:
            canvas.drawCircle(Offset(x, y), r, pen);
          case 3:
            canvas.drawPath(
              Path()
                ..moveTo(x, y - r)
                ..lineTo(x + r, y + r)
                ..lineTo(x - r, y + r)
                ..close(),
              pen,
            );
          case 4:
            canvas.drawRect(
              Rect.fromCenter(
                center: Offset(x, y),
                width: r * 2,
                height: r * 2,
              ),
              pen,
            );
        }
      }
      pen
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke;
      canvas.drawRect(
        Rect.fromLTWH(half + 1, half + 1, tile - 2, tile - 2),
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BoardGuide oldDelegate) =>
      kind != oldDelegate.kind ||
      row != oldDelegate.row ||
      cells != oldDelegate.cells;
}
