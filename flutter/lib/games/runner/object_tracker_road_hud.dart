import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import 'object_tracker_road.dart';

/// Instructions and optional stepping only; the balls themselves are
/// rendered in the 3D road scene rather than copied into a 2D overlay.
class ObjectTrackerRoadHud extends StatelessWidget {
  const ObjectTrackerRoadHud({
    super.key,
    required this.run,
    required this.ink,
    required this.updated,
  });

  final ObjectTrackerRoad run;
  final Color ink;
  final ValueChanged<VoidCallback> updated;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        switch (run.stage) {
          TrackingStage.preview => L.f('trkPreview', {
            'n': '${run.trial.targetCount}',
          }),
          TrackingStage.moving => L.t('trkMoving'),
          TrackingStage.recall => L.t('runnerTrackerRecall'),
          TrackingStage.verdict => '',
        },
        key: ValueKey('runner-tracker-${run.stage.name}'),
        textAlign: TextAlign.center,
        style: TextStyle(color: ink, fontWeight: FontWeight.w700),
      ),
      if (run.stage == TrackingStage.preview)
        FilterChip(
          key: const ValueKey('runner-tracker-stepwise'),
          label: Text(L.t('trackerStepwise')),
          selected: run.stepwise,
          onSelected: run.canEdit
              ? (value) => updated(() => run.setStepwise(value))
              : null,
        ),
      if (run.stage == TrackingStage.moving && run.stepwise)
        OutlinedButton(
          key: const ValueKey('runner-tracker-step'),
          style: OutlinedButton.styleFrom(foregroundColor: ink),
          onPressed: () => updated(run.stepMotion),
          child: Text(L.t('runnerTrackerStep')),
        ),
    ],
  );
}
