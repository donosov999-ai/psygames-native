import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/pilot_screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';

void advance(PilotRun run, double seconds) {
  for (var i = 0; i < (seconds * 100).round(); i++) {
    run.advance(.01);
  }
}

final vocabularyPilot = GateLesson(
  id: 1,
  goal: 2,
  questions: const [
    RunnerQuestion('Яблоко', ['Apple', 'Pear', 'Peach'], 0),
    RunnerQuestion('Книга', ['Glass', 'Book', 'Chair'], 1),
    RunnerQuestion('Окно', ['Door', 'Floor', 'Window'], 2),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Kenney tent geometry and its texture are in a single offline GLB',
    () async {
      final glb = await rootBundle.load(
        'assets/runner_pilot/decoration-tents.glb',
      );
      expect(glb.getUint32(0, Endian.little), 0x46546c67);
      final jsonSize = glb.getUint32(12, Endian.little);
      final json = jsonDecode(
        utf8.decode(glb.buffer.asUint8List(glb.offsetInBytes + 20, jsonSize)),
      ) as Map<String, dynamic>;
      final png = (json['images'] as List).single as Map<String, dynamic>;
      expect(png['mimeType'], 'image/png');
      expect(png['uri'], isNull);
      final view =
          (json['bufferViews'] as List)[png['bufferView'] as int]
              as Map<String, dynamic>;
      final offset = 28 + jsonSize + (view['byteOffset'] as int);
      expect(glb.getUint32(offset), 0x89504e47);
    },
  );

  testWidgets(
    'an unavailable native renderer has no start or silent fallback',
    (tester) async {
      await L.load('en');
      for (final screen in [
        RunnerPilotScreen.vocabulary(lesson: vocabularyPilot),
        RunnerPilotScreen.orbit(),
      ]) {
        await tester.pumpWidget(MaterialApp(home: screen));
        expect(find.text(L.t('runnerPilotGpuUnavailable')), findsOneWidget);
        expect(find.byKey(const Key('runner-pilot-start')), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    },
  );

  test(
    'a vocabulary gate scores only on crossing and advances to the next word',
    () {
      final run = GateRun(vocabularyPilot)..resume();
      expect(run.question!.prompt, 'Яблоко');
      run.choose(0);
      advance(run, 2);
      expect(run.score, 0);
      advance(run, 2.1);
      expect(run.question!.prompt, 'Книга');
      expect(run.lastAnswer!.value, 'Apple');
      expect(run.lastAnswer!.ok, true);
      run.choose(1);
      advance(run, 5);
      expect(run.question!.prompt, 'Окно');
      run.choose(2);
      advance(run, 5);
      expect(run.road.answers.map((a) => a.value), ['Apple', 'Book', 'Window']);
      expect(run.score, 3);
      expect(run.phase, RunnerPhase.passed);
      advance(run, 2);
      expect(run.score, 3);
      run.restart();
      expect(run.phase, RunnerPhase.ready);
      expect(run.question!.prompt, 'Яблоко');
      expect(run.road.answers, isEmpty);
    },
  );

  test('wrong gates still advance; a failed level cannot run forever', () {
    final run = GateRun(vocabularyPilot)..resume();
    run.choose(2);
    advance(run, 4.1);
    expect(run.lastAnswer!.value, 'Peach');
    expect(run.lastAnswer!.ok, false);
    run.choose(0);
    advance(run, 10.2);
    expect(run.road.answers.length, 3);
    expect(run.score, 0);
    expect(run.phase, RunnerPhase.missed);
    expect(run.question, isNull);
  });

  test('pause and a long frame do not steal the next answer', () {
    final run = GateRun(vocabularyPilot)..resume();
    advance(run, 1);
    final before = run.road.z;
    run.advance(2);
    expect(run.phase, RunnerPhase.paused);
    expect(run.road.z, before);
    advance(run, 3);
    expect(run.road.z, before);
    run.resume();
    run.choose(0);
    advance(run, 3.1);
    expect(run.score, 1);
  });

  test('invalid level data rejects out-of-range or ambiguous lanes', () {
    expect(
      () => GateLesson(
        id: 1,
        goal: 1,
        questions: const [
          RunnerQuestion('prompt', ['a', 'a', 'b'], 3),
        ],
      ),
      throwsArgumentError,
    );
  });

  test('flight checks X, Y and depth; matching X alone is not enough', () {
    SpaceRun fresh() => SpaceRun(
      SpaceFlightLevel(
        length: 80,
        goal: 1,
        targets: const [SpaceTarget(-2, 1.7, 34)],
      ),
    )..resume();
    final wrongHeight = fresh();
    wrongHeight.aim(-2 / SpaceRun.maxX, 0);
    advance(wrongHeight, .6);
    wrongHeight.fire();
    advance(wrongHeight, 4);
    expect(wrongHeight.score, 0);
    expect(wrongHeight.shields, 3);

    final rightHeight = fresh();
    rightHeight.aim(-2 / SpaceRun.maxX, 1.7 / SpaceRun.maxY);
    advance(rightHeight, .6);
    rightHeight.fire();
    expect(rightHeight.score, 0, reason: 'projectiles travel in depth');
    advance(rightHeight, 1);
    expect(rightHeight.score, 1);
    rightHeight.firing = true;
    advance(rightHeight, 10);
    expect(rightHeight.phase, RunnerPhase.passed);
    expect(rightHeight.score, 1);
  });

  test(
    'flight level can be cleared and resets hull, projectiles, and depth',
    () {
      final run = SpaceRun(spacePilot)..resume();
      advance(run, 1.1);
      expect(run.score, 1, reason: 'primary engine fires without a button');
      for (final station in spacePilot.stations) {
        final gate = station.gates.singleWhere(
          (g) => g.glyph == station.prompt,
        );
        run.aim(gate.x / SpaceRun.maxX, gate.y / SpaceRun.maxY);
        while (run.depth < station.depth + 13 &&
            run.phase == RunnerPhase.running) {
          run.advance(.02);
        }
      }
      advance(run, 5);
      expect(
        run.phase,
        RunnerPhase.passed,
        reason:
            'depth=${run.depth}, hull=${run.shields}, gates=${run.gateResults}',
      );
      expect(run.passedGates, 3);
      expect(run.bonusPoints, 3);
      expect(run.points, run.score + 9);
      run.restart();
      expect(run.shields, 3);
      expect(run.bolts, isEmpty);
      expect(run.resolved, isEmpty);
      expect(run.collected, isEmpty);
      expect(run.gateResults, isEmpty);
      expect(run.progress, 0);
      expect(run.phase, RunnerPhase.ready);
    },
  );

  test(
    'hitting targets is not a substitute for crossing the correct 3D gate',
    () {
      final run = SpaceRun(spacePilot)..resume();
      // The first diamond is on the left but also above the center line.
      run.aim(-2.65 / SpaceRun.maxX, -.85 / SpaceRun.maxY);
      advance(run, 5);
      expect(run.gateResults, [false]);
      expect(run.passedGates, 0);
      // The center gate in the second station is high up, not at y = 0.
      run.aim(0, -1.3 / SpaceRun.maxY);
      advance(run, 6.5);
      expect(run.gateResults, [false, false]);
      advance(run, 16);
      expect(run.phase, RunnerPhase.missed);
    },
  );

  test(
    'asteroids cannot be shot; collision damages once and pause cuts fire',
    () {
      final run = SpaceRun(
        SpaceFlightLevel(
          length: 64,
          goal: 1,
          targets: const [
            SpaceTarget(0, 0, 15, hazard: true),
            SpaceTarget(3, 2, 35),
          ],
        ),
      )..resume();
      run.firing = true;
      advance(run, 2);
      expect(run.shields, 2);
      expect(run.score, 0);
      final depth = run.depth;
      run.pause();
      advance(run, 3);
      expect(run.depth, depth);
      expect(run.firing, false);
      run.resume();
      advance(run, 6);
      expect(run.phase, RunnerPhase.missed);
      expect(run.shields, 2);
    },
  );
}
