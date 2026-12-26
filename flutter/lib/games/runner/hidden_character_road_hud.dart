import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../hidden_character/screen.dart' show FacePainter, questionText;
import 'hidden_character_road.dart';

class HiddenCharacterRoadHud extends StatelessWidget {
  const HiddenCharacterRoadHud({
    super.key,
    required this.run,
    required this.ink,
    required this.updated,
  });

  final HiddenCharacterRoad run;
  final Color ink;
  final ValueChanged<VoidCallback> updated;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final faceSize = (constraints.maxWidth / 8 - 4).clamp(20.0, 36.0);
      final last = run.deal.asked.lastOrNull;
      Widget selector(
        String text,
        String key,
        bool active,
        VoidCallback press,
      ) => Expanded(
        child: OutlinedButton(
          key: ValueKey(key),
          onPressed: run.canEdit ? () => updated(press) : null,
          style: OutlinedButton.styleFrom(
            foregroundColor: ink,
            backgroundColor: active ? ink.withValues(alpha: .16) : null,
            padding: const EdgeInsets.symmetric(horizontal: 3),
          ),
          child: Text(text, textAlign: TextAlign.center, maxLines: 2),
        ),
      );
      return DefaultTextStyle.merge(
        style: TextStyle(color: ink, fontWeight: FontWeight.w600),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < run.possible; i++)
                  Semantics(
                    key: ValueKey('runner-hidden-suspect-$i'),
                    enabled: run.deal.remaining.contains(i),
                    label: HiddenCharacterRoad.suspectName(i),
                    excludeSemantics: true,
                    child: Opacity(
                      opacity: run.deal.remaining.contains(i) ? 1 : .25,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Column(
                          children: [
                            CustomPaint(
                              size: Size.square(faceSize),
                              painter: FacePainter(run.deal.suspects[i]),
                            ),
                            Text(HiddenCharacterRoad.suspectName(i)),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                last == null
                    ? L.t('hcStart')
                    : '${questionText(last.$1)} — ${last.$2 ? L.t('hcYes') : L.t('hcNo')}',
                key: const ValueKey('runner-hidden-answer'),
                textAlign: TextAlign.center,
              ),
            ),
            Row(
              children: [
                selector(
                  L.t('hcQuestions'),
                  'runner-hidden-questions',
                  run.pickRow == null,
                  run.selectQuestions,
                ),
                const SizedBox(width: 4),
                for (var row = 0; row < 2; row++) ...[
                  selector(
                    row == 0 ? 'A–D' : 'E–H',
                    'runner-hidden-row-$row',
                    run.pickRow == row,
                    () => run.selectSuspects(row),
                  ),
                  if (row == 0) const SizedBox(width: 4),
                ],
              ],
            ),
            if (run.pickRow == null)
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                children: [
                  for (var i = 0; i < run.deal.questions.length; i++)
                    if (run.questionAt(i) case final q?)
                      Text('?${i + 1} · ${questionText(q)}'),
                ],
              ),
          ],
        ),
      );
    },
  );
}
