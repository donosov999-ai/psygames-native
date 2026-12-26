import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../targets/model.dart' show TargetsOutcome;
import 'memory_finishing_roads.dart';

class MemoryFinishingHud extends StatelessWidget {
  const MemoryFinishingHud({
    super.key,
    required this.ink,
    this.targets,
    this.mnemo,
  }) : assert((targets == null) != (mnemo == null));

  final Color ink;
  final TargetsRoad? targets;
  final MnemoOrderRoad? mnemo;

  Widget _line(String text, String id, {double size = 15}) => Text(
    text,
    key: ValueKey(id),
    textAlign: TextAlign.center,
    style: TextStyle(fontSize: size, color: ink, fontWeight: FontWeight.w700),
  );

  Widget _token(String color, int symbol, String id, {required bool circle}) {
    final paint = Color(0xff000000 | TargetsRoad.rgbOf(color));
    return Container(
      key: ValueKey(id),
      width: 37,
      height: 37,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: paint,
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(6),
      ),
      child: Text(
        '$symbol',
        style: TextStyle(
          fontSize: 17,
          color: paint.computeLuminance() > .35 ? Colors.black : Colors.white,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _targets(TargetsRoad run) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _line(
        L.f('runnerTargetsStatus', {
          'r': '${run.roundsCompleted}/${run.possible}',
          'l': '${run.remainingLives}',
          's': '${run.balance}',
        }),
        'runner-targets-status',
        size: 13,
      ),
      if (run.stimulus case final row?) ...[
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          textDirection: TextDirection.ltr,
          children: [
            _token(
              row.squares.first,
              TargetsRoad.symbolOf(row.squares.first),
              'runner-targets-left',
              circle: false,
            ),
            const SizedBox(width: 13),
            _token(
              row.roadMatchColor,
              run.avatarSymbol!,
              'runner-targets-reference',
              circle: true,
            ),
            const SizedBox(width: 13),
            _token(
              row.squares.last,
              TargetsRoad.symbolOf(row.squares.last),
              'runner-targets-right',
              circle: false,
            ),
          ],
        ),
        const SizedBox(height: 4),
        SizedBox(
          width: 120,
          child: LinearProgressIndicator(
            key: const Key('runner-targets-window'),
            value: (run.remaining / (TargetsRoad.params.delayMs / 1000)).clamp(
              0,
              1,
            ),
          ),
        ),
      ] else
        _line(switch (run.feedback) {
          TargetsOutcome.hit => L.t('runnerTargetsHit'),
          TargetsOutcome.commission => L.t('runnerTargetsWrong'),
          TargetsOutcome.omission => L.t('runnerTargetsOmitted'),
          _ => L.t('runnerTargetsWait'),
        }, 'runner-targets-feedback'),
    ],
  );

  Widget _mnemo(MnemoOrderRoad run) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _line(
        run.studying ? L.t('runnerMnemoStudy') : L.t('label_restore_order'),
        'runner-mnemo-stage',
      ),
      if (run.studying)
        _line(run.studiedWords.join('  ·  '), 'runner-mnemo-row', size: 21)
      else
        _line(
          [
            ...run.accepted,
            for (var i = run.score; i < run.possible; i++) '·',
          ].join('  '),
          'runner-mnemo-accepted',
          size: 19,
        ),
      if (run.errors > 0)
        _line(
          '${L.t('hud_errors')}: ${run.errors} · +${run.penaltySeconds} ${L.t('secShort')}',
          'runner-mnemo-penalty',
        ),
    ],
  );

  @override
  Widget build(BuildContext context) =>
      targets != null ? _targets(targets!) : _mnemo(mnemo!);
}
