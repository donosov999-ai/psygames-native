import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../spatial_lab/net.dart' show maskAt;
import '../spatial_lab/screen.dart' show PipePainter;
import 'spatial_lab_runner.dart';

class SpatialLabRunnerHud extends StatelessWidget {
  const SpatialLabRunnerHud({
    super.key,
    required this.run,
    required this.ink,
    required this.onCell,
    required this.onUndo,
    required this.onRedo,
  });

  final SpatialLabRunner run;
  final Color ink;
  final ValueChanged<int> onCell;
  final VoidCallback onUndo, onRedo;

  @override
  Widget build(BuildContext context) {
    final board = run.board;
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    const extent = 48.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: board.width * extent,
          height: board.height * extent,
          child: Stack(
            key: const Key('runner-lab-board'),
            children: [
              for (var i = 0; i < board.cells.length; i++)
                Positioned(
                  left: (i % board.width) * extent,
                  top: (i ~/ board.width) * extent,
                  width: extent,
                  height: extent,
                  child: AnimatedContainer(
                    duration: motion,
                    margin: const EdgeInsets.all(1),
                    decoration: BoxDecoration(
                      color: run.highlights(i)
                          ? const Color(0xff175e62)
                          : !run.maySelect(i)
                          ? const Color(0xff35434d)
                          : const Color(0xff203138),
                      border: Border.all(
                        color: run.highlights(i)
                            ? const Color(0xff7ff3ce)
                            : run.task.highlighted.contains(i)
                            ? const Color(0xffffce87)
                            : const Color(0xff61737b),
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              for (final (i, cell) in board.cells.indexed)
                AnimatedPositioned(
                  key: ValueKey('runner-lab-piece-${cell.id}'),
                  left: (i % board.width) * extent,
                  top: (i ~/ board.width) * extent,
                  width: extent,
                  height: extent,
                  duration: motion,
                  curve: Curves.easeOutCubic,
                  child: run.pipes
                      ? CustomPaint(
                          painter: PipePainter(
                            maskAt(cell),
                            source: cell.id == 0,
                            connected: run.connected.contains(i),
                            colour: run.connected.contains(i)
                                ? const Color(0xff8efde7)
                                : const Color(0xffc4d0de),
                          ),
                        )
                      : Center(
                          child: Text(
                            '${cell.id + 1}',
                            style: TextStyle(
                              color: ink,
                              fontWeight: FontWeight.w800,
                              fontSize: 22,
                            ),
                          ),
                        ),
                ),
              for (var i = 0; i < board.cells.length; i++)
                Positioned(
                  left: (i % board.width) * extent,
                  top: (i ~/ board.width) * extent,
                  width: extent,
                  height: extent,
                  child: Semantics(
                    label: _cellLabel(i),
                    selected: run.highlights(i),
                    child: InkWell(
                      key: ValueKey('runner-lab-cell-$i'),
                      onTap: run.canEditBoard && run.maySelect(i)
                          ? () => onCell(i)
                          : null,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: const Key('runner-lab-undo'),
              tooltip: L.t('btn_undo'),
              color: ink,
              onPressed: run.canUndo ? onUndo : null,
              icon: const Icon(Icons.undo_rounded),
            ),
            Text(
              run.pipes
                  ? L.f('runnerLabLeaks', {'n': '${run.leaks}'})
                  : L.f('runnerLabMoves', {'n': '${run.moves}'}),
              style: TextStyle(color: ink, fontWeight: FontWeight.w700),
            ),
            IconButton(
              key: const Key('runner-lab-redo'),
              tooltip: L.t('spatialLabRedo'),
              color: ink,
              onPressed: run.canRedo ? onRedo : null,
              icon: const Icon(Icons.redo_rounded),
            ),
          ],
        ),
      ],
    );
  }

  String _cellLabel(int i) {
    final width = run.board.width;
    final position = L.f('spatialLabLinePos', {
      'r': '${i ~/ width + 1}',
      'c': '${i % width + 1}',
    });
    return run.pipes ? position : '$position · ${run.board.cells[i].id + 1}';
  }
}
