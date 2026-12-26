import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../sudoku/mode_board.dart';
import '../sudoku/screen.dart' show SudokuBoardView;
import 'board_path_runner.dart';
import 'sudoku_variant_road.dart';

class SudokuVariantRoadHud extends StatelessWidget {
  const SudokuVariantRoadHud({
    super.key,
    required this.run,
    required this.ink,
    required this.onCarry,
    required this.onLineUp,
    required this.onUndo,
  });

  final SudokuVariantRoad run;
  final Color ink;
  final ValueChanged<int> onCarry;
  final void Function(int row, int col) onLineUp;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final edgeClues =
        run.board.geometry.towers != null || run.board.geometry.unequal != null;
    final gutters = run.board.geometry.towers != null ? 1 : 0;
    final text = TextStyle(
      color: ink,
      fontWeight: FontWeight.w700,
      fontSize: 13,
    );
    final height = math.min(310.0, screen.height * .34);
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = math.min(height, constraints.maxWidth);
        final tile = (side - 16) / (run.board.n + 2 * gutters);
        final pad = 8 + gutters * tile;
        final selected = run.segment;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: side,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (edgeClues)
                    ModeBoard(
                      key: const Key('runner-sudoku-variant-board'),
                      board: run.boardWithEdgeClues,
                      mode: run.variant.mode!,
                      grid: run.grid,
                      given: run.givens,
                      marks: const [],
                      colors: const [],
                      selected: null,
                      height: side,
                      onTap: onLineUp,
                    )
                  else
                    SudokuBoardView(
                      key: const Key('runner-sudoku-variant-board'),
                      board: run.board,
                      grid: run.grid,
                      given: run.givens,
                      marks: const [],
                      colors: const [],
                      selected: null,
                      height: side,
                      onTap: onLineUp,
                      symbols: run.symbols,
                    ),
                  if (selected != null)
                    for (var lane = 0; lane < 3; lane++)
                      if (run.cellForLane(lane) case final cell?)
                        Positioned(
                          left: pad + tile * cell.c,
                          top: pad + tile * cell.r,
                          width: tile,
                          height: tile,
                          child: IgnorePointer(
                            child: RunnerCellLaneMarker(
                              label: run.cellName(cell),
                              enabled: run.gates[lane] != BoardPathRunner.blank,
                              aimed: run.aimedGate == lane,
                            ),
                          ),
                        ),
                ],
              ),
            ),
            Text(
              run.correction != null
                  ? L.t(run.correction!)
                  : L.t(
                      run.cargo == null
                          ? (run.animals
                                ? 'runnerSudokuCarryAnimal'
                                : 'runnerSudokuCarryDigit')
                          : (run.segment == null
                                ? 'runnerSudokuLineUp'
                                : 'runnerSudokuChooseGate'),
                    ),
              key: const Key('runner-sudoku-variant-instruction'),
              style: text,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var v = 1; v <= run.board.n; v++)
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: _carryButton(context, v),
                    ),
                  ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  key: const Key('runner-sudoku-erase-cargo'),
                  tooltip: L.t('runnerSudokuErase'),
                  color: run.cargo == 0
                      ? Theme.of(context).colorScheme.tertiary
                      : ink,
                  isSelected: run.cargo == 0,
                  onPressed: run.canEdit ? () => onCarry(0) : null,
                  icon: const Icon(Icons.backspace_outlined),
                  selectedIcon: const Icon(Icons.backspace),
                ),
                IconButton(
                  key: const Key('runner-sudoku-variant-undo'),
                  tooltip: L.t('btn_undo'),
                  color: ink,
                  onPressed: run.canUndo ? onUndo : null,
                  icon: const Icon(Icons.undo_rounded),
                ),
                Text(
                  '${L.t('errors')}: ${run.errors}/${run.errorLimit}',
                  key: const Key('runner-sudoku-variant-errors'),
                  style: text,
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _carryButton(BuildContext context, int value) {
    final chosen = run.cargo == value;
    final scheme = Theme.of(context).colorScheme;
    final art = run.symbols.image(value);
    final glyph = run.symbols.glyph(value);
    return OutlinedButton(
      key: ValueKey('runner-sudoku-carry-$value'),
      onPressed: run.canEdit ? () => onCarry(value) : null,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(38, 44),
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
        backgroundColor: chosen ? scheme.primaryContainer : scheme.surface,
        foregroundColor: chosen ? scheme.onPrimaryContainer : scheme.onSurface,
        side: BorderSide(
          width: chosen ? 2 : 1,
          color: chosen ? scheme.primary : scheme.outline,
        ),
      ),
      child: art == null
          ? Text(glyph, style: const TextStyle(fontWeight: FontWeight.w800))
          : Semantics(
              label: glyph,
              child: Image.asset(
                art,
                width: 31,
                height: 31,
                fit: BoxFit.contain,
              ),
            ),
    );
  }
}

class RunnerCellLaneMarker extends StatelessWidget {
  const RunnerCellLaneMarker({
    super.key,
    required this.label,
    required this.enabled,
    required this.aimed,
  });
  final String label;
  final bool enabled, aimed;

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xff086b5e);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(
          color: enabled ? accent : const Color(0x88667782),
          width: aimed ? 3 : 1.5,
        ),
      ),
      child: Align(
        alignment: Alignment.topRight,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          color: enabled ? accent : const Color(0xff566473),
          child: Text(
            label,
            maxLines: 1,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 10,
            ),
          ),
        ),
      ),
    );
  }
}
