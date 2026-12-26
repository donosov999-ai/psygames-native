import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import 'span_recall_road.dart';

class SpanRecallRoadHud extends StatelessWidget {
  const SpanRecallRoadHud({
    super.key,
    required this.run,
    required this.ink,
    required this.updated,
  });

  final SpanRecallRoad run;
  final Color ink;
  final ValueChanged<VoidCallback> updated;

  Widget _line(String value, String key, {double size = 14}) => Text(
    value,
    key: ValueKey(key),
    textAlign: TextAlign.center,
    style: TextStyle(color: ink, fontSize: size, fontWeight: FontWeight.w700),
  );

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: switch (run.stage) {
      SpanRoadStage.judge => [
        _line(
          '${run.judged + 1}/${run.possible} · ${run.mathJudgment ? L.t('ospanEqHint') : L.t('runnerSpanSenseQuestion')}',
          'runner-span-task-number',
        ),
        _line(run.stimulus, 'runner-span-stimulus', size: 21),
      ],
      SpanRoadStage.reveal => [
        _line(L.t('ospanRememberLetter'), 'runner-span-reveal-title'),
        _line(run.visibleToken!, 'runner-span-revealed', size: 32),
      ],
      SpanRoadStage.hold => [_line(L.t('runnerSpanHold'), 'runner-span-hold')],
      SpanRoadStage.recall => [
        _line(
          run.mathJudgment
              ? L.t('ospanRecallTitle')
              : L.t('runnerSpanRecallWords'),
          'runner-span-recall-title',
        ),
        _line(
          [
            ...run.draft,
            for (var i = run.draft.length; i < run.possible; i++) '·',
          ].join('  '),
          'runner-span-draft',
          size: 19,
        ),
        if (run.sending)
          _line(L.t('runnerSpanSendCue'), 'runner-span-send-cue'),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 3,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (!run.sending && run.pageCount > 1) ...[
              IconButton(
                key: const Key('runner-span-prev'),
                tooltip: L.t('runnerSpanPrev'),
                color: ink,
                onPressed: run.canEditRecall
                    ? () => updated(() => run.pageBy(-1))
                    : null,
                icon: const Icon(Icons.chevron_left),
              ),
              _line('${run.page + 1}/${run.pageCount}', 'runner-span-page'),
              IconButton(
                key: const Key('runner-span-next'),
                tooltip: L.t('runnerSpanNext'),
                color: ink,
                onPressed: run.canEditRecall
                    ? () => updated(() => run.pageBy(1))
                    : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
            TextButton(
              key: const Key('runner-span-undo'),
              style: TextButton.styleFrom(foregroundColor: ink),
              onPressed: run.canEditRecall && run.draft.isNotEmpty
                  ? () => updated(run.undoToken)
                  : null,
              child: Text(L.t('btn_undo')),
            ),
            TextButton(
              key: const Key('runner-span-send'),
              style: TextButton.styleFrom(foregroundColor: ink),
              onPressed: run.canEditRecall
                  ? () => updated(run.toggleSend)
                  : null,
              child: Text(
                run.sending ? L.t('runnerSpanEdit') : L.t('runnerCodeSend'),
              ),
            ),
          ],
        ),
      ],
    },
  );
}
