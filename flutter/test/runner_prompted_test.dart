import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/flanker/model.dart';
import 'package:psygames_flutter/games/runner/digit_span_runner.dart';
import 'package:psygames_flutter/games/runner/flanker_runner.dart';
import 'package:psygames_flutter/games/runner/phoneme_runner.dart';
import 'package:psygames_flutter/games/runner/phoneme_runner_audio.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/runner_cues.dart';
import 'package:psygames_flutter/shell/voice.dart';

void reveal(LanePilotRun run) {
  final gate = run as RunnerInputGate;
  for (var i = 0; i < 150 && !gate.inputUnlocked; i++) {
    run.advance(.1);
  }
  expect(gate.inputUnlocked, isTrue);
}

void cross(LanePilotRun run, int lane) {
  final before = run.road.nextRow;
  run.choose(lane);
  for (var i = 0; i < 80 && run.road.nextRow == before; i++) {
    run.advance(.1);
  }
  expect(run.road.nextRow, before + 1);
}

class _LocalVoice implements VoiceBackend, AssetVoiceBackend {
  final List<Completer<bool>> calls = [];
  final List<String> assets = [];
  @override
  Future<bool> playAsset(String path, double rate) {
    assets.add(path);
    final call = Completer<bool>();
    calls.add(call);
    return call.future;
  }

  @override
  Future<void> cancel() async {}
  @override
  Future<bool> hasSystemVoice(String bcp47) async => false;
  @override
  Future<bool> playUrl(String url, double rate) =>
      throw StateError('No network audio');
  @override
  Future<bool> speakSystem(String text, String bcp47, double rate) =>
      throw StateError('No fallback');
}

Future<void> flush() => Future<void>.delayed(Duration.zero);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('digit preview hides itself and the whole row, not each digit, determines success', () {
    final run = DigitSpanRunner(174)..resume();
    final first = run.visibleDigits;
    expect(first, hasLength(4));
    expect(run.visibleChoices, isEmpty);
    final at = run.road.z;
    run.choose(2);
    run.advance(.1);
    expect(run.road.z, at);
    run.pause();
    for (var i = 0; i < 80; i++) {
      run.advance(.1);
    }
    expect(run.visibleDigits, first);
    run.resume();
    for (var row = 0; row < 3; row++) {
      final expected = run.visibleDigits;
      reveal(run);
      expect(run.visibleDigits, isEmpty);
      for (final (index, digit) in expected.indexed) {
        final correct = run.visibleChoices.indexOf(digit);
        expect(correct, isNonNegative);
        cross(run, row > 0 && index == 0 ? (correct + 1) % 3 : correct);
        if (index + 1 < expected.length) expect(run.takeCues(), isEmpty);
      }
      expect(run.lastRowCorrect, row == 0);
      expect(
        run.takeCues().first.kind,
        row == 0 ? RunnerCueKind.gateCorrect : RunnerCueKind.gateWrong,
      );
    }
    expect(run.phase, RunnerPhase.passed);
    expect(run.score, 4);
    run.restart();
    expect(run.visibleDigits, first);
    expect(run.score, 0);
  });

  test('phonemes stay stopped for mute, failure, or a stale clip and accept an audible retry', () async {
    final bank = await RunnerPhonemeBank.load(174);
    final backend = _LocalVoice();
    var enabled = false;
    final run = PhonemeRunner(
      bank,
      voice: VoiceLayer(backend: backend, soundOn: () => enabled),
    )..resume();
    final audio = PhonemeRunnerAudio(run, visible: () => true, changed: () {});
    addTearDown(audio.dispose);
    audio.sync();
    await flush();
    expect(audio.controller.failed, isTrue);
    expect(backend.calls, isEmpty);
    final start = run.road.z;
    run.advance(.25);
    expect(run.road.z, start);

    enabled = true;
    audio.replay();
    await flush();
    expect(backend.calls, hasLength(1));
    run.pause();
    audio.stop();
    backend.calls.first.complete(true);
    run.resume();
    audio.sync();
    await flush();
    expect(backend.calls, hasLength(2));
    expect(run.inputUnlocked, isFalse);
    backend.calls.last.complete(false);
    await flush();
    expect(audio.controller.failed, isTrue);
    expect(run.inputUnlocked, isFalse);

    audio.replay();
    await flush();
    backend.calls.last.complete(true);
    await flush();
    expect(run.inputUnlocked, isTrue);
    expect(backend.assets.toSet(), {run.currentClip});
    cross(run, run.question!.correctLane);
    expect(run.inputUnlocked, isFalse);
    expect(run.road.target, 0);
    expect(run.score, 1);
  });

  test(
    'real phoneme deck supplies eight offline trials and passes at six',
    () async {
      final bank = await RunnerPhonemeBank.load(174);
      expect(bank.trials, hasLength(8));
      final run = PhonemeRunner(bank)..resume();
      for (var i = 0; i < 8; i++) {
        expect(run.inputUnlocked, isFalse);
        expect(run.currentClip, bank.assets[bank.trials[i].spoken]);
        run.confirmHeard(i);
        cross(
          run,
          i < 2 ? 2 - run.question!.correctLane : run.question!.correctLane,
        );
      }
      expect(run.score, 6);
      expect(run.phase, RunnerPhase.passed);
    },
  );

  test('flanker follows only the centre, uses the original threshold and resets to neutral', () {
    final run = FlankerRunner(174)..resume();
    expect(run.possible, 20);
    expect(run.goal, 16);
    expect(run.stimulus, isNull);
    for (var i = 0; i < run.prompts.length; i++) {
      expect(run.road.target, 0);
      reveal(run);
      final trial = run.stimulus!;
      final expected = flankerCorrect(trial) == FlankerDirection.left ? 0 : 2;
      expect(run.question!.correctLane, expected);
      cross(run, i < 4 ? 2 - expected : expected);
    }
    expect(run.score, 16);
    expect(run.phase, RunnerPhase.passed);
  });
}
