import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../puzzles/frame.dart';
import 'counter_road.dart';
import 'native_route_board_runner.dart';
import 'pilot_run.dart';
import 'reactive_lane_run.dart';
import 'sudoku_variant_road_hud.dart' show RunnerCellLaneMarker;

class CountingRoadHud extends StatelessWidget {
  const CountingRoadHud({
    super.key,
    required this.run,
    required this.ink,
    required this.updated,
  });
  final LanePilotRun run;
  final Color ink;
  final ValueChanged<VoidCallback> updated;

  TextStyle get _text =>
      TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w700);

  @override
  Widget build(BuildContext context) {
    final run = this.run;
    final lane = (run as ReactiveLaneRun).aimedGate;
    if (lane != null) {
      return switch (run) {
        final CounterRoad r => _counterSummary(r),
        _ => Text(
          run.question?.choices[lane] ?? '',
          style: _text,
          key: const Key('runner-counting-transit'),
        ),
      };
    }
    return switch (run) {
      final CounterRoad r => _counter(context, r),
      final MinesRoad r => _mines(context, r),
      final GuessCodeRoad r => _code(context, r),
      _ => const SizedBox.shrink(),
    };
  }

  Widget _counterSummary(CounterRoad r) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
    children: [
      Flexible(
        child: Text(
          '${L.t('runnerCounterTarget')}: ${r.deal.target}',
          key: const Key('runner-counter-target'),
          style: _text,
        ),
      ),
      Flexible(
        child: Text(
          '${L.t('runnerCounterSum')}: ${r.sum}',
          key: const Key('runner-counter-sum'),
          style: _text,
        ),
      ),
      Flexible(
        child: Text(
          '${r.seconds} ${L.t('secShort')}',
          key: const Key('runner-counter-time'),
          style: _text,
        ),
      ),
    ],
  );

  Widget _counter(BuildContext context, CounterRoad r) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _counterSummary(r),
        Text(
          '${L.t('round')} ${r.round}/${r.settings.rounds} · ${L.t('errors')}: ${r.errors}',
          key: const Key('runner-counter-round'),
          style: _text,
        ),
        const SizedBox(height: 3),
        for (var row = 0; row < r.settings.gridSize; row++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var col = 0; col < r.settings.gridSize; col++)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 3,
                    vertical: 2,
                  ),
                  child: OutlinedButton(
                    key: ValueKey(
                      'runner-counter-tile-${row * r.settings.gridSize + col}',
                    ),
                    onPressed:
                        r.canEdit && r.feedback == CounterRoadFeedback.none
                        ? () => updated(() => r.selectRow(row))
                        : null,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(50, 43),
                      padding: const EdgeInsets.all(3),
                      foregroundColor:
                          r.picked.contains(row * r.settings.gridSize + col)
                          ? colors.onPrimaryContainer
                          : colors.onSurface,
                      backgroundColor:
                          r.picked.contains(row * r.settings.gridSize + col)
                          ? colors.primaryContainer
                          : colors.surface,
                      side: BorderSide(
                        color: r.row == row ? colors.primary : colors.outline,
                        width: r.row == row ? 2 : 1,
                      ),
                    ),
                    child: Text(
                      '${r.deal.numbers[row * r.settings.gridSize + col]}',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        Text(
          L.t(switch (r.feedback) {
            CounterRoadFeedback.hit => 'runnerCounterMatched',
            CounterRoadFeedback.timeout => 'runnerCounterTimeout',
            _ when r.clearing => 'runnerCounterOvershot',
            _ => 'runnerCounterCues',
          }),
          style: _text,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _mines(BuildContext context, MinesRoad r) {
    final screen = MediaQuery.sizeOf(context);
    final side = math.min(
      math.min(screen.width - 48, screen.height * .35),
      285.0,
    );
    final area = Size.square(side);
    final view = PuzzleViewport.fit(area, r.size, r.viewport);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${L.t('runnerMinesFlags')}: ${r.flagged.length}/${r.mineCount}',
          key: const Key('runner-mines-flags'),
          style: _text,
        ),
        GestureDetector(
          key: const Key('runner-mines-board'),
          behavior: HitTestBehavior.opaque,
          onTapUp: r.canEdit
              ? (e) => updated(
                  () => r.selectBoardPoint(
                    (e.localPosition - view.origin) / view.scale,
                  ),
                )
              : null,
          child: SizedBox.fromSize(
            size: area,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(
                  painter: PuzzlePainter(
                    frame: r.frame,
                    palette: r.colours,
                    engineSize: r.size,
                    background: const Color(0xffeaf0f2),
                    viewport: r.viewport,
                  ),
                ),
                for (var lane = 0; lane < 3; lane++)
                  if (r.cellForLane(lane) case final i?)
                    Positioned.fromRect(
                      rect: Rect.fromLTWH(
                        view.origin.dx + r.cellRect(i).left * view.scale,
                        view.origin.dy + r.cellRect(i).top * view.scale,
                        r.tile * view.scale,
                        r.tile * view.scale,
                      ),
                      child: IgnorePointer(
                        child: RunnerCellLaneMarker(
                          label: r.nameOf(i),
                          aimed: false,
                          enabled: r.canAim(lane),
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 4,
          children: [
            for (final (tool, label) in const {
              MinesRoadTool.open: 'runnerMinesOpen',
              MinesRoadTool.flag: 'runnerMinesFlag',
              MinesRoadTool.neighbours: 'runnerMinesSweep',
            }.entries.map((e) => (e.key, e.value)))
              _tool(
                'runner-mines-tool-${tool.name}',
                L.t(label),
                tool == r.tool,
                r.canEdit ? () => updated(() => r.setTool(tool)) : null,
              ),
          ],
        ),
      ],
    );
  }

  Widget _code(BuildContext context, GuessCodeRoad r) {
    final theme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${L.t('runnerCodeTries')}: ${r.attempts.length}/${r.attemptLimit}',
          style: _text,
        ),
        const SizedBox(height: 4),
        if (r.attempts.isNotEmpty)
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (index, attempt) in r.attempts.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 1),
                  child: Row(
                    key: ValueKey('runner-code-attempt-$index'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final v in attempt.colors) _peg(r, v, 21, theme),
                      const SizedBox(width: 7),
                      Text(
                        '● ${attempt.exact}   ○ ${attempt.misplaced}',
                        style: _text,
                        semanticsLabel:
                            '${L.t('runnerCodeExact')} ${attempt.exact}; ${L.t('runnerCodeClose')} ${attempt.misplaced}',
                      ),
                    ],
                  ),
                ),
            ],
          ),
        Row(
          key: const Key('runner-code-draft'),
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final (index, v) in r.draft.indexed)
              Padding(
                padding: const EdgeInsets.all(3),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _peg(r, v, 34, theme),
                    Text(
                      '${index + 1}${r.holds.contains(index) ? ' · ✓' : ''}',
                      style: _text,
                    ),
                  ],
                ),
              ),
          ],
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 4,
          children: [
            for (int v = 1; v <= r.colorCount; v++)
              OutlinedButton(
                key: ValueKey('runner-code-carry-$v'),
                onPressed: r.canEdit
                    ? () => updated(() => r.carryColor(v))
                    : null,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(41, 41),
                  padding: const EdgeInsets.all(3),
                  backgroundColor: r.carry == v && r.tool == CodeRoadTool.color
                      ? theme.primaryContainer
                      : theme.surface,
                ),
                child: _peg(r, v, 23, theme),
              ),
          ],
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 3,
          children: [
            _tool(
              'runner-code-erase',
              L.t('runnerSudokuErase'),
              r.carry == 0 && r.tool == CodeRoadTool.color,
              r.canEdit ? () => updated(() => r.carryColor(0)) : null,
            ),
            _tool(
              'runner-code-hold',
              L.t('runnerCodeHold'),
              r.tool == CodeRoadTool.hold,
              r.canEdit
                  ? () => updated(() => r.setTool(CodeRoadTool.hold))
                  : null,
            ),
            _tool(
              'runner-code-send',
              L.t('runnerCodeSend'),
              r.tool == CodeRoadTool.send,
              r.canEdit && r.readyToSend
                  ? () => updated(() => r.setTool(CodeRoadTool.send))
                  : null,
            ),
            IconButton(
              key: const Key('runner-code-undo'),
              tooltip: L.t('btn_undo'),
              color: ink,
              onPressed: !(r.canUndoDraft || r.canUndo)
                  ? null
                  : () => updated(r.canUndoDraft ? r.undoDraft : r.undoNative),
              icon: const Icon(Icons.undo_rounded),
            ),
          ],
        ),
      ],
    );
  }

  Widget _tool(String name, String text, bool active, VoidCallback? action) =>
      ChoiceChip(
        key: ValueKey(name),
        label: Text(text),
        selected: active,
        onSelected: action == null ? null : (_) => action(),
      );

  Widget _peg(GuessCodeRoad r, int v, double size, ColorScheme theme) {
    final rgb = v == 0 ? null : r.colours[v + 5];
    final color = rgb == null
        ? theme.surfaceContainerLow
        : Color.fromARGB(255, rgb[0], rgb[1], rgb[2]);
    return Container(
      width: size,
      height: size,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: theme.outline),
      ),
      child: Text(
        v == 0 ? '·' : '$v',
        style: TextStyle(
          fontSize: size * .53,
          color: color.computeLuminance() > .37 ? Colors.black : Colors.white,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
