import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../proofreading/model.dart' show ProofGame;
import 'proofreading_road.dart';

class ProofreadingRoadHud extends StatelessWidget {
  const ProofreadingRoadHud({
    super.key,
    required this.run,
    required this.ink,
    required this.updated,
  });

  final ProofreadingRoad run;
  final Color ink;
  final ValueChanged<VoidCallback> updated;

  @override
  Widget build(BuildContext context) {
    final source = run.source;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 280),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${source.grid.targets.join(' · ')}   ${run.score}/${run.possible}   ${run.secondsLeft}″',
                  key: const Key('runner-proofreading-status'),
                  style: TextStyle(color: ink, fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                key: const Key('runner-proofreading-hint'),
                tooltip:
                    '${L.t('btn_hint')}: ${ProofGame.maxHints - source.hints}',
                onPressed: run.canEdit && source.hints < ProofGame.maxHints
                    ? () => updated(run.hint)
                    : null,
                icon: Icon(Icons.lightbulb_outline, color: ink, size: 20),
              ),
            ],
          ),
          for (var row = 0; row < run.physicalRows; row++)
            Row(
              textDirection: TextDirection.ltr,
              children: [
                for (var half = 0; half < 2; half++) ...[
                  if (half > 0) const SizedBox(width: 4),
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: run.selectedRow == row * 2 + half,
                      label:
                          '${run.cellName(row * 2 + half, 0)}–${run.cellName(row * 2 + half, 3)}',
                      child: InkWell(
                        key: ValueKey('runner-proofreading-bank-$row-$half'),
                        onTap: run.canEdit
                            ? () => updated(() => run.selectRow(row * 2 + half))
                            : null,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: run.selectedRow == row * 2 + half
                                ? const Color(0xffc9e9ea)
                                : const Color(0xffecf5fa),
                            border: Border.all(
                              color: run.selectedRow == row * 2 + half
                                  ? const Color(0xff448482)
                                  : const Color(0xffbbd3dd),
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            textDirection: TextDirection.ltr,
                            children: [
                              for (var lane = 0; lane < run.columnCount; lane++)
                                Expanded(
                                  child: _glyph(
                                    run.cellAt(row * 2 + half, lane),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _glyph(int id) {
    final source = run.source;
    final marked = source.found.contains(id);
    return Container(
      key: ValueKey('runner-proofreading-cell-$id'),
      height: 21,
      alignment: Alignment.center,
      color: switch (id) {
        _ when marked => const Color(0xffb8ebce),
        _ when source.hintCell == id => const Color(0xffffd680),
        _ when run.wrongAt == id => const Color(0xfff7b8c2),
        _ => null,
      },
      child: Text(
        source.grid.letters[id],
        style: TextStyle(
          color: marked ? const Color(0xff165239) : const Color(0xff1c3846),
          fontSize: 15,
          fontWeight: FontWeight.w700,
          decoration: marked ? TextDecoration.lineThrough : null,
        ),
      ),
    );
  }
}
