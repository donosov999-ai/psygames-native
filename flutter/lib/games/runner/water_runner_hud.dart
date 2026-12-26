import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../sort_tubes/board.dart';
import 'tube_runner_mode.dart';
import 'water_runner.dart';

class WaterRunnerHud extends StatelessWidget {
  const WaterRunnerHud({
    super.key,
    required this.run,
    required this.palette,
    required this.onSource,
    required this.onCycle,
    required this.onUndo,
    this.mode = TubeRunnerMode.water,
  });

  final WaterRunner run;
  final List<PieceColor> palette;
  final ValueChanged<int> onSource;
  final VoidCallback onCycle, onUndo;
  final TubeRunnerMode mode;

  Widget _layer(int? type) {
    final piece = type == null ? null : palette[type];
    final asset = piece == null ? null : mode.assetFor(piece);
    return Container(
      height: mode == TubeRunnerMode.water ? 11 : 15,
      alignment: Alignment.center,
      color: mode != TubeRunnerMode.water
          ? const Color(0xff152e3b)
          : piece?.fill ?? const Color(0xff152e3b),
      child: piece == null
          ? null
          : asset != null
          ? Image.asset(asset, fit: BoxFit.contain, excludeFromSemantics: true)
          : Text(
              piece.mark,
              style: const TextStyle(
                fontSize: 8,
                height: 1,
                color: Colors.white,
                shadows: [Shadow(color: Colors.black, blurRadius: 3)],
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final from = run.source;
    if (from == null) return const SizedBox.shrink();
    const ink = TextStyle(color: Colors.white, fontWeight: FontWeight.w700);
    final field = run.field;
    final last = run.lastPour;
    final color = run.carriedColor;
    return Column(
      key: const Key('runner-water-board'),
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '${mode.sourceLabel} ${WaterRunner.tubeName(from)}'
            '${color == null ? '' : ' ${palette[color].mark}'}',
            style: ink,
          ),
        ),
        Row(
          children: [
            for (final (index, tube) in field.tubes.indexed)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Semantics(
                    selected: index == from,
                    label:
                        '${WaterRunner.tubeName(index)} · ${tube.length}/${field.capOf(index)}'
                        ' · ${tube.reversed.map((part) => palette[part].mark).join(' ')}',
                    child: Material(
                      color: index == from
                          ? const Color(0xff28616b)
                          : const Color(0xff203c4a),
                      borderRadius: BorderRadius.circular(8),
                      child: InkWell(
                        key: ValueKey('runner-water-source-$index'),
                        borderRadius: BorderRadius.circular(8),
                        onTap: run.canSelect(index)
                            ? () => onSource(index)
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 2,
                            vertical: 4,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 31,
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: index == from
                                        ? const Color(0xff7eeeed)
                                        : const Color(0xff87aebd),
                                  ),
                                  borderRadius: mode == TubeRunnerMode.nuts
                                      ? BorderRadius.circular(2)
                                      : const BorderRadius.vertical(
                                          bottom: Radius.circular(7),
                                          top: Radius.circular(3),
                                        ),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Column(
                                  children: [
                                    for (
                                      var layer = field.capOf(index) - 1;
                                      layer >= 0;
                                      layer--
                                    )
                                      _layer(
                                        layer < tube.length
                                            ? tube[layer]
                                            : null,
                                      ),
                                  ],
                                ),
                              ),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${WaterRunner.tubeName(index)}${field.isDone(index) && tube.isNotEmpty ? ' ✓' : ''}',
                                  style: ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (last != null)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${WaterRunner.tubeName(last.from)} → ${WaterRunner.tubeName(last.to)} · ${mode.transferLabel} ${last.amount}',
              key: const Key('runner-water-poured'),
              style: ink,
            ),
          ),
        if (run.canUndo || run.hasMoreGates)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              if (run.canUndo)
                TextButton(
                  key: const Key('runner-water-undo'),
                  onPressed: onUndo,
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xffa8edf0),
                  ),
                  child: Text(mode.undoLabel),
                ),
              if (run.hasMoreGates)
                TextButton(
                  key: const Key('runner-water-cycle'),
                  onPressed: onCycle,
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xffa8edf0),
                  ),
                  child: Text(L.t('runnerWaterMoreGates')),
                ),
            ],
          ),
      ],
    );
  }
}
