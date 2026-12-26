import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../math_slider/model.dart' as source;
import 'scale_runner.dart';

class ScaleRunnerHud extends StatelessWidget {
  const ScaleRunnerHud(this.run, {super.key, required this.ink});

  final ScaleRunner run;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    final locale = source.numberLocale(L.locale);
    final expression = source.formatExpression(
      run.current.expression,
      locale: locale,
    );
    String display(double n) => source.formatNumber(n, locale: locale);
    final last = run.feedback;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          run.isTraining
              ? L.t('runnerScaleTraining')
              : '${run.trial} / ${source.trialsPerRound}',
          style: TextStyle(color: ink),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            expression,
            key: ValueKey('runner-scale-question-${run.trial}'),
            style: TextStyle(
              color: ink,
              fontSize: 26,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (last == null)
          Text(
            '${L.t('runnerScaleEstimate')}: ${display(run.aimValue)}',
            key: const Key('runner-scale-estimate'),
            style: TextStyle(color: ink),
          )
        else
          Text(
            '${display(last.estimate)} → ${display(last.answer)} · ${(last.accuracy * 100).round()}%',
            key: const Key('runner-scale-feedback'),
            style: TextStyle(color: ink, fontWeight: FontWeight.w700),
          ),
      ],
    );
  }
}

class ScaleRunnerControls extends StatelessWidget {
  const ScaleRunnerControls(
    this.run, {
    super.key,
    required this.onAim,
    required this.onDepart,
  });

  final ScaleRunner run;
  final ValueChanged<double> onAim;
  final VoidCallback onDepart;

  @override
  Widget build(BuildContext context) {
    final scale = run.current.scale;
    final locale = source.numberLocale(L.locale);
    String display(double n) => source.formatNumber(n, locale: locale);
    return Material(
      color: const Color(0xf2263c44),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 3, 12, 5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SliderTheme(
              data: SliderTheme.of(
                context,
              ).copyWith(padding: const EdgeInsets.symmetric(horizontal: 18)),
              child: Slider(
                key: const Key('runner-scale-slider'),
                value: run.aimFraction.clamp(0, 1),
                activeColor: const Color(0xff95ded5),
                onChanged: run.canAim ? onAim : null,
                semanticFormatterCallback: (fraction) => display(
                  source.snapValue(scale.min + fraction * scale.width, scale),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  display(scale.min),
                  style: const TextStyle(color: Colors.white),
                ),
                Text(
                  display(scale.max),
                  style: const TextStyle(color: Colors.white),
                ),
              ],
            ),
            FilledButton(
              key: const Key('runner-scale-depart'),
              onPressed: run.canDepart ? onDepart : null,
              child: Text(L.t('runnerScaleDepart')),
            ),
          ],
        ),
      ),
    );
  }
}
