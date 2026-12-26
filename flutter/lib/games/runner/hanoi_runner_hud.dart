import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import 'hanoi_runner.dart';

const hanoiDiscColors = [
  Color(0xfff8c876),
  Color(0xff69dcb1),
  Color(0xffe98973),
];

class HanoiRunnerHud extends StatelessWidget {
  const HanoiRunnerHud({
    super.key,
    required this.run,
    required this.onSource,
    required this.onUndo,
  });
  final HanoiRunner run;
  final ValueChanged<int> onSource;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    const ink = TextStyle(color: Colors.white, fontWeight: FontWeight.w700);
    return Column(
      key: const Key('runner-hanoi-board'),
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '${L.t('runnerHanoiCarrying')} ${run.carried} · ${L.t('runnerHanoiMoves')} ${run.moves}',
            key: const Key('runner-hanoi-carried'),
            style: ink,
          ),
        ),
        Row(
          children: [
            for (final (index, peg) in run.pegs.indexed)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Material(
                    color: index == run.source
                        ? const Color(0xff30604e)
                        : const Color(0xff183a35),
                    borderRadius: BorderRadius.circular(8),
                    child: Semantics(
                      selected: index == run.source,
                      label:
                          '${HanoiRunner.labels[index]} ${peg.reversed.join(' ')}',
                      child: InkWell(
                        key: ValueKey('runner-hanoi-source-$index'),
                        borderRadius: BorderRadius.circular(8),
                        onTap: run.canSelect(index)
                            ? () => onSource(index)
                            : null,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              height: 55,
                              child: Center(
                                child: Stack(
                                  alignment: Alignment.bottomCenter,
                                  children: [
                                    Container(
                                      width: 4,
                                      height: 49,
                                      decoration: BoxDecoration(
                                        color: const Color(0xffb78b61),
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ),
                                    Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        for (final disc in peg.reversed)
                                          Container(
                                            key: ValueKey(
                                              'runner-hanoi-disc-$disc-on-$index',
                                            ),
                                            width: 24 + disc * 13.0,
                                            height: 14,
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: hanoiDiscColors[disc - 1],
                                              borderRadius:
                                                  BorderRadius.circular(5),
                                            ),
                                            child: Text(
                                              '$disc',
                                              style: const TextStyle(
                                                color: Color(0xff163029),
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        Container(
                                          width: 70,
                                          height: 4,
                                          color: const Color(0xffb78b61),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Text(
                              '${HanoiRunner.labels[index]}${index == 2 ? ' ⚑' : ''}',
                              style: ink,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (run.canUndo)
          TextButton(
            key: const Key('runner-hanoi-undo'),
            onPressed: onUndo,
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xffa8edf0),
            ),
            child: Text(L.t('runnerTubeUndo')),
          ),
      ],
    );
  }
}
