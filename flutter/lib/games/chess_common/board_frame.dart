import 'dart:math';

import 'package:flutter/material.dart';

/// Единая внешняя разметка шахматных игр: буквы снизу, цифры слева.
///
/// 🔴 Доска канонически слева направо: при арабском языке a — всё равно слева.
class ChessBoardFrame extends StatelessWidget {
  const ChessBoardFrame({
    super.key,
    required this.board,
    required this.cellSize,
    this.rows = 8,
    this.cols = 8,
    this.coords = true,
    this.whiteBottom = true,
  });

  /// Ширина полосы подписей.
  static const double labels = 18;

  final Widget board;
  final double cellSize;
  final int rows;
  final int cols;
  final bool coords;
  final bool whiteBottom;

  @override
  Widget build(BuildContext context) {
    if (!coords) {
      return Directionality(textDirection: TextDirection.ltr, child: board);
    }
    final step = cellSize;
    final style = TextStyle(
      fontSize: max(10, step * 0.28),
      fontWeight: FontWeight.w600,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: labels,
            height: step * rows,
            child: Column(
              children: [
                for (var r = 0; r < rows; r++)
                  SizedBox(
                    height: step,
                    child: Center(
                      child: Text(
                        '${whiteBottom ? rows - r : r + 1}',
                        style: style,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              board,
              SizedBox(
                width: step * cols,
                height: labels,
                child: Row(
                  children: [
                    for (var c = 0; c < cols; c++)
                      SizedBox(
                        width: step,
                        child: Center(
                          child: Text(
                            String.fromCharCode(
                              97 + (whiteBottom ? c : cols - 1 - c),
                            ),
                            style: style,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
