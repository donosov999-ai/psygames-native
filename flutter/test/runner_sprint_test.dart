import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/math_sprint/model.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/runner_cues.dart';
import 'package:psygames_flutter/games/runner/runner_hubs.dart';
import 'package:psygames_flutter/games/runner/sprint_runner.dart';

void main() {
  test(
    'Sprint gates are real first-band tasks with non-duplicated answers',
    () {
      for (var seed = 0; seed < 20; seed++) {
        final level = makeSprintRunner(seed: seed);
        expect(level.questions.length, 16);
        expect(level.questions.map((q) => q.prompt).toSet().length, 16);
        expect(level.goal, sprintCorrectToPass);
        expect(
          level.course.length / level.course.speed,
          closeTo(sprintSeconds, .0001),
        );
        for (final q in level.questions) {
          final m = RegExp(r'^([0-9]+) ([+−-]) ([0-9]+) = [?]$')
              .firstMatch(q.prompt)!;
          final left = int.parse(m[1]!);
          final right = int.parse(m[3]!);
          expect(
            int.parse(q.choices[q.correctLane]),
            m[2] == '+' ? left + right : left - right,
          );
          expect(q.choices.toSet(), hasLength(3));
        }
      }
    },
  );

  test('Sprint finishes at sixteen gates, preserves streak and loses under twelve correct', () {
    final level = makeSprintRunner();
    GateRun play(int correctUntil) {
      final run = GateRun(level)..resume();
      for (var i = 0; i < 620 && run.phase == RunnerPhase.running; i++) {
        final q = run.question!;
        run.choose(
          run.road.nextRow < correctUntil
              ? q.correctLane
              : (q.correctLane + 1) % 3,
        );
        run.advance(.1);
      }
      return run;
    }

    final winner = play(12);
    expect(winner.score, 12);
    expect(winner.phase, RunnerPhase.passed);
    expect(
      winner.points,
      List.generate(12, (n) => pointsForStreak(n + 1)).reduce((a, b) => a + b) -
          4 * sprintPenalty,
    );
    expect(winner.takeCues().last.kind, RunnerCueKind.won);
    final loser = play(11);
    expect(loser.score, 11);
    expect(loser.phase, RunnerPhase.missed);
    expect(loser.takeCues().last.kind, RunnerCueKind.lost);
  });

  test('feedback profiles cover all thirteen hubs without borrowing voice', () {
    expect(RunnerHub.values.map((h) => h.id).toSet(), hasLength(13));
    expect(RunnerHub.hearing.feedback, RunnerFeedbackProfile.listening);
    expect(RunnerHub.relaxation.feedback, RunnerFeedbackProfile.quiet);
    expect(RunnerHub.counting.feedback, RunnerFeedbackProfile.standard);
  });

  test('handoff counts canonical levels once across all thirteen hubs', () {
    final inventory = jsonDecode(
      File('lib/games/runner/rollout_inventory.json').readAsStringSync(),
    ) as Map;
    final groups = (inventory['groups'] as List).cast<Map>();
    expect(groups.map((g) => g['id']), RunnerHub.values.map((h) => h.id));
    expect(
      groups.first['levels'],
      isEmpty,
      reason: 'Languages reuses the Words and Hearing IDs',
    );
    final entries = groups.expand((g) => (g['levels'] as List).cast<Map>());
    final canonical = entries.where((row) => row['kind'] == 'level');
    expect(canonical.length, 122);
    expect(canonical.map((r) => r['levelId']).toSet().length, 122);
    expect(entries.where((row) => row['kind'] == 'optional').length, 19);
  });
}
