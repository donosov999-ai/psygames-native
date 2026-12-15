import 'package:flutter/services.dart';

import '../../shell/shared_state.dart';
import '../../shell/trail/credit_service.dart';
import '../../shell/trail/progress.dart';
import '../puzzles/ladder.dart';
import 'trail_plan.dart';
import 'trail_sources.dart';

const sudokuCreditHub = 'sudoku-authored';
final _loaded = Expando<Future<TrailCreditService>>();

Future<TrailCreditService> sudokuCreditService(SharedState state) =>
    _loaded[state] ??= _register(state);

Future<TrailCreditService> _register(SharedState state) async {
  try {
    final plan = SudokuTrailPlan.decode(
      await rootBundle.loadString(SudokuTrailPlan.asset),
    );
    await PuzzleModes.load();
    final bindings = [
      for (final step in plan.steps)
        if (step.track != SudokuTrailTrack.regular)
          if (Uri.parse(step.route) case Uri(
            path: '/games/puzzles',
            :final queryParameters,
          ))
            if (PuzzleModes.all[queryParameters['mode']] case final mode?)
              SudokuTrailSources.describeTatham(step, mode),
    ];
    final byId = {for (final binding in bindings) binding.taskId: binding};
    final sources = SudokuTrailSourceProgress(state, bindings);
    return TrailCreditService.of(state)..register(
      hub: sudokuCreditHub,
      tasks: [
        for (final step in plan.steps)
          (id: step.taskId, source: byId[step.taskId]?.source),
      ],
      applySourceCredit: sources.applySourceCredit,
    );
  } catch (_) {
    _loaded[state] = null;
    rethrow;
  }
}

Future<void> recordSudokuSourceVictory(
  SharedState state,
  String profile,
  TrailSourceKey source,
  int stars,
) async {
  final service = await sudokuCreditService(state);
  await service.recordSourceVictory(
    profile: profile,
    source: source,
    stars: stars,
  );
}
