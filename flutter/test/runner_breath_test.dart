import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/runner/breath_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/runner_cues.dart';
import 'package:psygames_flutter/games/runner/runner_hubs.dart';

void _tick(BreathRunner run, double seconds) {
  for (var i = 0; i < (seconds * 20).round(); i++) {
    run.advance(.05);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('original four breath cycles clear without a lane, timer pressure or penalties', () async {
    final run = BreathRunner(await BreathRunner.load());
    expect(run.cycleMs, 10000);
    expect(run.durationMs, 40000);
    expect(run.score, 0);
    expect(run.question, isNull);
    expect(run.cue, (id: 'inhale', progress: 0.0, leftSeconds: 4));
    expect(RunnerHub.relaxation.feedback, RunnerFeedbackProfile.quiet);

    run.resume();
    _tick(run, 3);
    run.pause();
    final heldCue = run.cue;
    final heldDistance = run.road.z;
    _tick(run, 9);
    expect(run.cue, heldCue);
    expect(run.road.z, heldDistance);
    expect(run.takeCues(), isEmpty);
    run.resume();
    _tick(run, 1);
    expect(run.cue, (id: 'exhale', progress: 0.0, leftSeconds: 6));
    run.choose(2);
    _tick(run, 6);
    expect(run.cue, (id: 'inhale', progress: 0.0, leftSeconds: 4));
    expect(run.score, 1);
    expect(run.takeCues().single.kind, RunnerCueKind.checkpoint);
    run.choose(0);
    _tick(run, 30);
    expect(run.phase, RunnerPhase.passed);
    expect(run.score, 4);
    expect(run.road.mistakes, 0);
    expect(run.takeCues().map((c) => c.kind), [
      RunnerCueKind.checkpoint,
      RunnerCueKind.checkpoint,
      RunnerCueKind.checkpoint,
      RunnerCueKind.won,
    ]);
    _tick(run, 1);
    expect(run.takeCues(), isEmpty);
    run.restart();
    expect(run.phase, RunnerPhase.ready);
    expect(run.progress, 0);
  });
}
