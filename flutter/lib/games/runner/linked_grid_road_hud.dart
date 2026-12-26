import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../cats/screen.dart' show CatsBoardView;
import '../fractal/rules.dart' as fractal;
import '../fractal/screen.dart' show FractalGridView;
import '../samurai/rules.dart' as samurai;
import 'board_path_runner.dart';
import 'linked_grid_road.dart';
import 'sudoku_variant_road_hud.dart' show RunnerCellLaneMarker;

class LinkedGridRoadHud extends StatelessWidget {
  const LinkedGridRoadHud({
    super.key,
    required this.run,
    required this.updated,
    required this.ink,
  });

  final LinkedGridRoad run;
  final ValueChanged<VoidCallback> updated;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    if (run.aimedGate case final lane?) {
      final at = run.localCell(lane);
      final cargo = switch (run) {
        DigitPaneRoad(cargo: final value?) => value == 0 ? '⌫' : '$value',
        CatsPaneRoad(:final noteTool) => L.t(
          noteTool ? 'runnerCatsNote' : 'runnerCatsReveal',
        ),
        _ => '',
      };
      // The large board stays out of the camera while the chosen arch is
      // approaching. A short receipt leaves the cargo and destination visible.
      return Text(
        '$cargo  →  ${at == null ? '' : run.nameOf(at)}',
        key: const Key('runner-linked-transit'),
        style: TextStyle(color: ink, fontSize: 18, fontWeight: FontWeight.w800),
        textAlign: TextAlign.center,
      );
    }
    final screen = MediaQuery.sizeOf(context);
    final style = TextStyle(
      color: ink,
      fontWeight: FontWeight.w700,
      fontSize: 12,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = math.min(
          math.min(288.0, screen.height * .32),
          constraints.maxWidth,
        );
        final inset = run is CatsPaneRoad ? 8.0 : 0.0;
        final cellSize = (side - inset * 2) / run.paneSize;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (run case final DigitPaneRoad digit)
              _paneControls(context, digit, style),
            SizedBox.square(
              dimension: side,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _board(side),
                  for (var lane = 0; lane < 3; lane++)
                    if (run.localCell(lane) case final at?)
                      Positioned(
                        left: inset + at.c * cellSize,
                        top: inset + at.r * cellSize,
                        width: cellSize,
                        height: cellSize,
                        child: IgnorePointer(
                          child: RunnerCellLaneMarker(
                            label: run.nameOf(at),
                            enabled: run.gates[lane] != BoardPathRunner.blank,
                            aimed: run.aimedGate == lane,
                          ),
                        ),
                      ),
                ],
              ),
            ),
            Text(
              _instruction(),
              style: style,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              key: const Key('runner-linked-instruction'),
            ),
            if (run case final DigitPaneRoad digit)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var value = 1; value <= 9; value++)
                    Flexible(
                      child: _button(
                        context,
                        name: 'runner-linked-carry-$value',
                        text: '$value',
                        active: digit.cargo == value,
                        onTap: run.canEdit
                            ? () => updated(() => digit.carry(value))
                            : null,
                      ),
                    ),
                ],
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (run case final DigitPaneRoad digit)
                  IconButton(
                    key: const Key('runner-linked-erase'),
                    tooltip: L.t('runnerSudokuErase'),
                    isSelected: digit.cargo == 0,
                    color: ink,
                    onPressed: run.canEdit
                        ? () => updated(() => digit.carry(0))
                        : null,
                    icon: const Icon(Icons.backspace_outlined),
                    selectedIcon: const Icon(Icons.backspace),
                  ),
                if (run case final CatsPaneRoad cats) ...[
                  _button(
                    context,
                    name: 'runner-cats-reveal-tool',
                    text: L.t('runnerCatsReveal'),
                    active: !cats.noteTool,
                    onTap: cats.canEdit
                        ? () => updated(() => cats.setNoteTool(false))
                        : null,
                  ),
                  _button(
                    context,
                    name: 'runner-cats-note-tool',
                    text: L.t('runnerCatsNote'),
                    active: cats.noteTool,
                    onTap: cats.canEdit
                        ? () => updated(() => cats.setNoteTool(true))
                        : null,
                  ),
                ],
                IconButton(
                  key: const Key('runner-linked-undo'),
                  tooltip: L.t('btn_undo'),
                  color: ink,
                  onPressed: run.canUndo ? () => updated(run.undo) : null,
                  icon: const Icon(Icons.undo_rounded),
                ),
                Text(
                  '${L.t('errors')}: ${run.errors}${switch (run) {
                    final SamuraiPaneRoad r => '/${r.errorLimit}',
                    CatsPaneRoad() => '/${CatsPaneRoad.errorLimit}',
                    _ => '',
                  }}',
                  style: style,
                  key: const Key('runner-linked-errors'),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  String _instruction() => switch (run) {
    FractalPaneRoad(undecided: true) => L.t('runnerFractalUncertain'),
    DigitPaneRoad(cargo: null) => L.t('runnerSudokuCarryDigit'),
    _ when run.segment == null => L.t('runnerSudokuLineUp'),
    _ => L.t('runnerSudokuChooseGate'),
  };

  Widget _board(double side) {
    void select(int r, int c) => updated(() => run.lineUp(r, c));
    final route = run;
    if (route is CatsPaneRoad) {
      return CatsBoardView(
        key: const Key('runner-linked-board'),
        board: route.board,
        marks: route.marks,
        height: side,
        onTap: select,
      );
    }
    if (route is SamuraiPaneRoad) {
      final origin = samurai.gridOrigins[route.pane];
      List<List<int>> window(List<List<int>> values) => [
        for (var r = origin[0]; r < origin[0] + 9; r++)
          values[r].sublist(origin[1], origin[1] + 9),
      ];
      return FractalGridView(
        key: const Key('runner-linked-board'),
        size: side,
        keyPrefix: 'runner-linked-cell-',
        selected: null,
        values: window(route.grid),
        given: window(route.board.puzzle),
        colors: [
          for (var r = 0; r < 9; r++)
            [for (var c = 0; c < 9; c++) route.shared((r: r, c: c)) ? 1 : -1],
        ],
        wrong: (r, c) => route.wrongAt((r: r, c: c)),
        onTap: select,
      );
    }
    final tree = route as FractalPaneRoad;
    final child = tree.child;
    return FractalGridView(
      key: const Key('runner-linked-board'),
      size: side,
      keyPrefix: 'runner-linked-cell-',
      selected: null,
      values: tree.values,
      given: child == null
          ? tree.puzzle.rootPuzzle
          : tree.puzzle.children[child].puzzle,
      fed: child == null ? tree.fedChild : null,
      ghost: (i) => (
        grid: tree.play.children[i].grid,
        given: tree.puzzle.children[i].puzzle,
      ),
      dimmed: (r, c) =>
          tree.fedChild(r, c) != null && tree.play.rootGrid[r][c] == 0,
      portalTag: child == null
          ? null
          : fractal.portalOf(tree.puzzle.portals, child)?.other,
      portal: (r, c) => tree.portalAt((r: r, c: c)),
      wrong: (r, c) => tree.wrongAt((r: r, c: c)),
      onTap: select,
    );
  }

  Widget _paneControls(
    BuildContext context,
    DigitPaneRoad digit,
    TextStyle style,
  ) {
    void open(int i) => updated(() => digit.openPane(i));
    if (digit is SamuraiPaneRoad) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox.square(
            dimension: 54,
            child: CustomPaint(painter: _SamuraiOverview(digit.pane)),
          ),
          for (final (i, arrow) in const ['↖', '↗', '↙', '↘', '◆'].indexed)
            Flexible(
              child: _button(
                context,
                name: 'runner-linked-pane-$i',
                text: arrow,
                active: digit.pane == i,
                onTap: digit.canEdit ? () => open(i) : null,
              ),
            ),
        ],
      );
    }
    final f = digit as FractalPaneRoad;
    final current = f.child;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              key: const Key('runner-linked-pane-0'),
              tooltip: L.t('fractalRoot'),
              onPressed: digit.canEdit ? () => open(0) : null,
              color: ink,
              isSelected: current == null,
              icon: const Icon(Icons.account_tree_outlined),
              selectedIcon: const Icon(Icons.account_tree),
            ),
            for (var i = 1; i < f.paneCount; i++)
              Flexible(
                child: _button(
                  context,
                  name: 'runner-linked-pane-$i',
                  text: '$i',
                  active: i == f.pane,
                  done: f.play.children[i - 1].done,
                  onTap: f.canEdit ? () => open(i) : null,
                ),
              ),
          ],
        ),
        Text(
          current == null
              ? '${L.t('fractalOpened')}: ${f.unlocked}/${f.puzzle.children.length}'
              : '${L.t('fractalChildN')} ${current + 1}: ${f.childProgress(current)}/${f.puzzle.children[current].unlockCells}',
          key: const Key('runner-linked-fractal-count'),
          style: style,
        ),
      ],
    );
  }

  Widget _button(
    BuildContext context, {
    required String name,
    required String text,
    required bool active,
    required VoidCallback? onTap,
    bool done = false,
  }) {
    final s = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: OutlinedButton(
        key: ValueKey(name),
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(32, 41),
          padding: const EdgeInsets.symmetric(horizontal: 2),
          foregroundColor: active ? s.onPrimaryContainer : s.onSurface,
          backgroundColor: active
              ? s.primaryContainer
              : (done ? s.tertiaryContainer : s.surface),
          side: BorderSide(
            color: active ? s.primary : s.outline,
            width: active ? 2 : 1,
          ),
        ),
        child: Text(
          text,
          maxLines: 1,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}

class _SamuraiOverview extends CustomPainter {
  const _SamuraiOverview(this.pane);
  final int pane;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / samurai.samuraiSize;
    Rect rect(List<int> start) =>
        Rect.fromLTWH(start[1] * scale, start[0] * scale, 9 * scale, 9 * scale);
    final fill = Paint()..color = const Color(0xffd9e2f8);
    final edge = Paint()
      ..color = const Color(0xff60758a)
      ..style = PaintingStyle.stroke;
    for (final o in samurai.gridOrigins) {
      canvas.drawRect(rect(o), fill);
      canvas.drawRect(rect(o).deflate(.5), edge);
    }
    final selected = rect(samurai.gridOrigins[pane]).deflate(.75);
    canvas.drawRect(selected, fill..color = const Color(0xff5ba89e));
    canvas.drawRect(
      selected,
      edge
        ..color = const Color(0xff093e43)
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(covariant _SamuraiOverview oldDelegate) =>
      oldDelegate.pane != pane;
}
