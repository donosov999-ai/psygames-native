import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../posner/screen.dart' show PosnerBoxes;
import '../sdmt/screen.dart' show sdmtSymbolIcon;
import 'cloze_runner.dart';
import 'matrix_runner.dart';
import 'nback_runner.dart';
import 'pilot_run.dart';
import 'posner_runner.dart';
import 'sdmt_runner.dart';

class CognitiveRunnerHud extends StatelessWidget {
  const CognitiveRunnerHud({
    super.key,
    required this.run,
    required this.ink,
    required this.selectRow,
  });

  final LanePilotRun run;
  final Color ink;
  final ValueChanged<int> selectRow;

  @override
  Widget build(BuildContext context) => switch (run) {
    final ClozeRunner cloze => Column(
      children: [
        Text(
          cloze.current.text,
          key: const Key('runner-cloze-phrase'),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: ink,
            fontWeight: FontWeight.w800,
            fontSize: 23,
          ),
        ),
        Text(
          '${cloze.secondsLeft} ${L.t('secShort')}',
          key: const Key('runner-cloze-time'),
          style: TextStyle(color: ink),
        ),
      ],
    ),
    final SdmtRunner sdmt => Column(
      children: [
        Row(
          children: [
            for (final item in sdmt.legend)
              Expanded(
                child: Column(
                  children: [
                    Icon(sdmtSymbolIcon(item.sym), size: 21, color: ink),
                    Text('${item.digit}', style: TextStyle(color: ink)),
                  ],
                ),
              ),
          ],
        ),
        Icon(
          sdmtSymbolIcon(sdmt.stimulus.sym),
          size: 47,
          color: const Color(0xffffdd8d),
          key: ValueKey('runner-sdmt-stim-${sdmt.stimulus.sym}'),
        ),
        Text(
          '${sdmt.secondsLeft} ${L.t('secShort')} · ${(sdmt.accuracy * 100).round()}%',
          key: const Key('runner-sdmt-time'),
          style: TextStyle(color: ink),
        ),
      ],
    ),
    final PosnerRunner posner => Directionality(
      textDirection: TextDirection.ltr,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: DefaultTextStyle.merge(
          style: TextStyle(color: ink, fontWeight: FontWeight.w700),
          child: PosnerBoxes(
            key: const Key('runner-posner-boxes'),
            trial: posner.stimulus,
            cueShown: posner.cueShown,
            targetShown: posner.targetShown,
          ),
        ),
      ),
    ),
    final NbackRunner nback => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _CellGrid(
          side: 3,
          isLit: (i) => i == nback.visibleCell,
          isSelected: (_) => false,
        ),
        Text(
          '${nback.index + 1}/${nback.trials} · 1-back',
          key: const Key('runner-nback-index'),
          style: TextStyle(color: ink),
        ),
      ],
    ),
    final MatrixRunner matrix => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          textDirection: TextDirection.ltr,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Column(
              children: [
                for (var row = 0; row < matrix.side; row++)
                  SizedBox(
                    width: 44,
                    height: 42,
                    child: TextButton(
                      key: ValueKey('runner-matrix-row-$row'),
                      onPressed: matrix.selectingRow
                          ? () => selectRow(row)
                          : null,
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        foregroundColor: ink,
                        disabledForegroundColor: ink.withValues(alpha: .65),
                        backgroundColor: row == matrix.row
                            ? const Color(0xff20847b)
                            : null,
                      ),
                      child: Text('${row + 1}'),
                    ),
                  ),
              ],
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  textDirection: TextDirection.ltr,
                  children: [
                    for (var col = 0; col < matrix.side; col++)
                      SizedBox(
                        width: 42,
                        child: Text(
                          String.fromCharCode(65 + col),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
                _CellGrid(
                  side: matrix.side,
                  isLit: (i) =>
                      matrix.revealsPattern && matrix.current.set1.contains(i),
                  isSelected: (i) => matrix.current.picked.contains(i),
                ),
              ],
            ),
          ],
        ),
        Text(
          '${matrix.round}/${matrix.possible} · ${L.t(switch (matrix.stage) {
            MatrixRunStage.readyToShow || MatrixRunStage.showing => 'runnerMatrixWatch',
            MatrixRunStage.recalling => 'runnerNativeChooseRow',
            MatrixRunStage.reviewing => matrix.current.lostOn == null ? 'runnerMatrixDone' : 'runnerMatrixMiss',
          })}',
          key: const Key('runner-matrix-stage'),
          style: TextStyle(color: ink),
          textAlign: TextAlign.center,
        ),
      ],
    ),
    _ => const SizedBox.shrink(),
  };
}

class _CellGrid extends StatelessWidget {
  const _CellGrid({
    required this.side,
    required this.isLit,
    required this.isSelected,
  });

  final int side;
  final bool Function(int) isLit, isSelected;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var y = 0; y < side; y++)
        Row(
          mainAxisSize: MainAxisSize.min,
          textDirection: TextDirection.ltr,
          children: [
            for (var x = 0; x < side; x++)
              SizedBox(
                width: 42,
                height: 42,
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: DecoratedBox(
                    key: ValueKey('runner-cognitive-cell-${y * side + x}'),
                    decoration: BoxDecoration(
                      color: isLit(y * side + x)
                          ? const Color(0xffa362fc)
                          : const Color(0xff303957),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected(y * side + x)
                            ? const Color(0xff7affdc)
                            : const Color(0xff999cbf),
                        width: 2,
                      ),
                    ),
                    child: isSelected(y * side + x)
                        ? const Icon(
                            Icons.circle,
                            color: Color(0xff7affdc),
                            size: 13,
                          )
                        : isLit(y * side + x)
                        ? const Icon(
                            Icons.circle,
                            color: Colors.white,
                            size: 13,
                            key: Key('runner-cognitive-lit'),
                          )
                        : null,
                  ),
                ),
              ),
          ],
        ),
    ],
  );
}
