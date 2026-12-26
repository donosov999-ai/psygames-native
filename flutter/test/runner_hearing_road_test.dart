import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/runner/followup_runner_kind.dart';
import 'package:psygames_flutter/games/runner/hearing_road.dart';
import 'package:psygames_flutter/games/runner/hearing_road_audio.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/pilot_screen.dart';
import 'package:psygames_flutter/games/vocab_srs/typing.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/voice.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'runner_counting_new_test.dart' show tickCounting;
import 'runner_reading_test.dart' show cross;

String dictationInput(DictationRoad run) => run.typing.pattern
    .substring(run.typing.pos)
    .split('')
    .where((c) => !isPunct(c))
    .join();

class RecordingVoice extends VoiceBackend {
  final List<Completer<bool>> local = [];
  int networkStarts = 0;

  @override
  Future<void> cancel() async {}
  @override
  Future<bool> hasSystemVoice(String locale) async => true;
  @override
  Future<bool> playUrl(String url, double rate) async {
    networkStarts++;
    return true;
  }

  @override
  Future<bool> speakSystem(String text, String locale, double rate) {
    final pending = Completer<bool>();
    local.add(pending);
    return pending.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Hearing hub keeps all five source routes and switches only the new cards',
    () async {
      SharedPreferences.setMockInitialValues({'language': 'ru'});
      final state = await SharedState.open();
      final hub = HybridApp.native['/games/hearing-hub']!(state) as HubScreen;
      for (final slug in [
        'phoneme-pairs',
        'chinese-tones',
        'pseudoword-echo',
        'dictation',
        'rhythm-pitch',
      ]) {
        expect(HybridApp.native.containsKey('/games/$slug'), isTrue);
        final route = '/games/$slug-runner';
        expect(
          hub.additionalCards.any((card) => card.route == route),
          runnerPilotEnabled,
        );
        expect(HybridApp.native.containsKey(route), runnerPilotEnabled);
      }
    },
  );

  test('Mandarin voice assets cover all four source tones', () async {
    final run = (await FollowupRunnerKind.tones.load(174)) as HearingChoiceRoad;
    expect(
      run.trials.every((t) => run.localRecordings.containsKey(t.stimulus)),
      isTrue,
    );
    expect(run.possible, 8);
    expect(run.goal, 6);
    run.resume();
    for (var i = 0; i < 8; i++) {
      final id = run.promptId;
      tickCounting(run, 1.2);
      run.confirmSound(id - 1);
      run.choose(run.trial.answer);
      final row = run.road.nextRow;
      tickCounting(run, 1.8);
      expect(
        run.road.nextRow,
        row,
        reason: 'wrong prompt cannot unlock current gate',
      );
      run.confirmSound(id);
      final answer = run.trial.answer;
      cross(run, i < 2 ? (answer + 1) % 4 : answer);
    }
    expect(run.score, 6);
    expect(run.phase, RunnerPhase.passed);
  });

  test(
    'Pseudowords use the source first deck and its stricter threshold',
    () async {
      final one = await HearingChoiceRoad.loadEcho(174, 'ru');
      final two = await HearingChoiceRoad.loadEcho(174, 'en');
      expect(one.lang, 'en');
      expect(two.lang, 'es');
      expect(one.trials.length, 8);
      expect(
        one.trials.every(
          (t) => t.answer >= 0 && t.choices.toSet().length == t.choices.length,
        ),
        isTrue,
      );
      one.resume();
      for (var i = 0; i < 8; i++) {
        tickCounting(one, 1.4);
        one.confirmSound(one.promptId);
        final answer = one.trial.answer;
        cross(one, i < 2 ? (answer + 1) % one.trial.choices.length : answer);
      }
      expect(one.score, 6);
      expect(one.phase, RunnerPhase.missed);
    },
  );

  test('Dictation checks characters at crossings, shows hint, stays on source phrase until valid', () async {
    final run = await DictationRoad.load(174, 'ru')
      ..resume();
    expect(run.possible, 4);
    expect(run.canEdit, isFalse);
    run.confirmSound(run.promptId);
    expect(run.inputUnlocked, isTrue);
    for (var i = 0; i < 3; i++) {
      run.editDraft('Ж');
      cross(run, 1);
      expect(run.currentTypos, i + 1);
    }
    expect(run.reveal, greaterThan(0));
    expect(run.index, 0);
    for (var phrase = 0; phrase < run.possible; phrase++) {
      run.confirmSound(run.promptId);
      final before = run.typing.pos;
      run.editDraft(dictationInput(run));
      expect(run.typing.pos, before);
      var segments = 0;
      while (run.index == phrase && segments++ < 60) {
        expect(
          run.draft,
          isNotEmpty,
          reason: 'segment must not discard valid suffix',
        );
        cross(run, 1);
      }
      expect(run.index, phrase + 1);
    }
    expect(run.typos, 3);
    expect(run.metrics.accuracy, greaterThanOrEqualTo(90));
    expect(run.phase, RunnerPhase.passed);
  });

  test('Rhythm timestamps ignore travel; replay discards the old response', () {
    final run = RhythmRoad()..resume();
    expect(run.round.level, 1);
    run.tap();
    expect(run.taps, 0);
    run.confirmSound(run.promptId);
    run.tap();
    expect(run.taps, 1);
    run.lockSound();
    expect(run.taps, 0);
    run.confirmSound(run.promptId);
    final start = run.elapsed;
    for (final beat in run.round.beats) {
      tickCounting(run, start + beat.onsetMs / 1000 - run.elapsed + .00001);
      run.tap();
    }
    final tapped = run.session.rhythmTaps;
    cross(run, 1);
    expect(run.session.rhythmTaps, tapped);
    expect(run.score, 100);
    expect(run.phase, RunnerPhase.passed);
  });

  test('Offline playback: failures, mute and stale completion never grant a crossing', () async {
    final run = await HearingChoiceRoad.loadEcho(174, 'ru')
      ..resume();
    final backend = RecordingVoice();
    var sound = true;
    final voice = VoiceLayer(
      backend: backend,
      soundOn: () => sound,
      live: {
        'en': {run.trial.stimulus: 'not-used.opus'},
      },
    );
    final audio = HearingRoadAudio(
      run,
      voice,
      visible: () => true,
      changed: () {},
    );
    addTearDown(audio.dispose);
    Future<void> flush() => Future<void>.delayed(Duration.zero);
    audio.sync();
    await flush();
    expect(backend.local, hasLength(1));
    expect(run.inputUnlocked, isFalse);
    backend.local[0].complete(false);
    await flush();
    expect(audio.controller.failed, isTrue);
    sound = false;
    audio.replay();
    await flush();
    expect(backend.local, hasLength(1));
    sound = true;
    audio.replay();
    await flush();
    expect(backend.local, hasLength(2));
    audio.stop();
    audio.sync();
    await flush();
    expect(backend.local, hasLength(3));
    backend.local[1].complete(true);
    await flush();
    expect(run.inputUnlocked, isFalse);
    backend.local[2].complete(true);
    await flush();
    expect(run.inputUnlocked, isTrue);
    run.pause();
    audio.pause();
    run.resume();
    audio.resume();
    await flush();
    expect(
      run.inputUnlocked,
      isTrue,
      reason: 'pause after successful playback restores the same answer',
    );
    expect(backend.local, hasLength(3));
    expect(backend.networkStarts, 0);
  });
}
