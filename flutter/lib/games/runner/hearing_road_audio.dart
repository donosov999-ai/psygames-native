import 'dart:async';

import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import '../../shell/listening_prompt.dart';
import '../../shell/noise.dart';
import '../../shell/voice.dart';
import '../../shell/voice_index.dart';
import '../rhythm_pitch/core.dart';
import '../rhythm_pitch/tones.dart';
import 'hearing_road.dart';
import 'pilot_run.dart';

Future<Map<String, String>> bundledChineseRoadSpeech() =>
    bundledRoadSpeech('zh');

Future<Map<String, String>> bundledRoadSpeech(String lang) async {
  final index = await VoiceIndex.load();
  final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
  final listed = manifest.listAssets().toSet();
  final matching = <String, String>{};
  for (final e in (index.samples[lang] ?? const <String, String>{}).entries) {
    if (!RegExp(r'^[a-f0-9]{16}\.opus$').hasMatch(e.value)) continue;
    final path =
        'assets/voice/phoneme-pairs/$lang-${e.value.replaceFirst('.opus', '.m4a')}';
    if (listed.contains(path)) matching[e.key] = path;
  }
  return matching;
}

abstract interface class RoadTonePlayback {
  Future<bool> play(RpRound round, bool Function() current);
  Future<void> stop();
  Future<void> dispose();
}

/// Play the source game's click exercise as a single in-memory sample.
/// A load/play failure does not count as having heard it.
class NativeRoadTonePlayback implements RoadTonePlayback {
  AudioPlayer? _player;

  @override
  Future<bool> play(RpRound round, bool Function() current) async {
    final p = _player ??= AudioPlayer();
    await p.setAudioSource(
      BytesAudioSource(renderRpTonesWav(rpRoundTones(round))),
    );
    if (!current()) return false;
    await p.setVolume(.65);
    if (!current()) return false;
    await p.play();
    return current() && p.processingState == ProcessingState.completed;
  }

  @override
  Future<void> stop() async => _player?.stop();
  @override
  Future<void> dispose() async => _player?.dispose();
}

class HearingRoadAudio {
  HearingRoadAudio(
    this.run,
    this.voice, {
    required this.visible,
    required this.changed,
    RoadTonePlayback? tone,
  }) : tone = tone ?? NativeRoadTonePlayback() {
    controller = ListeningPromptController(
      isVisible: () => visible() && run.phase == RunnerPhase.running,
      onChange: () {
        if (_disposed || run.phase == RunnerPhase.paused) return;
        final id = _presented;
        if (id != null &&
            controller.canAnswer &&
            !controller.failed &&
            !controller.playing &&
            (soundOn || !run.needsSoundAfterPrompt)) {
          run.confirmSound(id);
        } else {
          run.lockSound();
        }
        changed();
      },
    );
  }

  final HearingRoad run;
  final VoiceLayer voice;
  final RoadTonePlayback tone;
  final bool Function() visible;
  final void Function() changed;
  late final ListeningPromptController controller;
  int? _presented;
  bool _disposed = false;
  Future<void> _cancelled = Future.value();

  bool get soundOn => voice.soundOn();
  bool get canReplay =>
      _presented == run.promptId &&
      !controller.playing &&
      run.canReplayPrompt &&
      (run is! RhythmRoad || (run as RhythmRoad).round.tutorialReplay);

  void sync() {
    if (_disposed ||
        !visible() ||
        !run.hasPrompt ||
        _presented == run.promptId) {
      return;
    }
    final speech = run.speech;
    final sample = run.tones;
    final series = run is ListeningSpanRoad ? run as ListeningSpanRoad : null;
    final lines = series?.lines;
    if (speech == null && sample == null && lines == null) return;
    final id = _presented = run.promptId;
    controller.present(
      ListeningPrompt(
        playbackLimit: const Duration(seconds: 18),
        cancelPlayback: _cancel,
        play: (current) async {
          bool valid() =>
              current() && !_disposed && soundOn && id == run.promptId;
          await _cancelled;
          if (!valid()) return false;
          if (sample != null) return await tone.play(sample, valid) && valid();
          if (series != null && lines != null) {
            series.noteSpoken(id, 0);
            changed();
            for (final (i, line) in lines.indexed) {
              if (!await _playLine(line, valid)) return false;
              series.noteSpoken(id, i + 1);
              changed();
              // The source inserts this gap after the last word too.
              await Future<void>.delayed(series.wordGap);
              if (!valid()) return false;
            }
            if (series.retention > Duration.zero) {
              await Future<void>.delayed(series.retention);
            }
            return valid();
          }
          return _playLine(speech!, valid);
        },
      ),
    );
  }

  Future<bool> _playLine(RoadSpeech line, bool Function() valid) async {
    if (!valid()) return false;
    final backend = voice.backend;
    if (line.asset != null &&
        backend is AssetVoiceBackend &&
        await (backend as AssetVoiceBackend).playAsset(
          line.asset!,
          line.rate,
        )) {
      return valid();
    }
    // Use only an installed voice: even a configured online recording
    // must never be fetched by a runner.
    if (!valid() || !await voice.hasSystemVoice(line.lang) || !valid()) {
      return false;
    }
    return await backend.speakSystem(
          line.text,
          voiceBcp47[line.lang] ?? line.lang,
          line.rate,
        ) &&
        valid();
  }

  void replay() {
    if (canReplay) controller.replay();
  }

  void pause() {
    _cancelled = _cancel();
    controller.suspend();
  }

  void resume() {
    controller.resume(needsPrompt: _presented == run.promptId);
    sync();
  }

  Future<void> _cancel() async {
    try {
      if (run is RhythmRoad) {
        await tone.stop().timeout(const Duration(milliseconds: 600));
      } else {
        await voice.cancel().timeout(const Duration(milliseconds: 600));
      }
    } catch (_) {
      /* retry stays available */
    }
  }

  void stop() {
    _presented = null;
    run.lockSound();
    _cancelled = _cancel();
    controller.clear();
  }

  void dispose() {
    _disposed = true;
    controller.dispose();
    unawaited(_cancel().whenComplete(tone.dispose));
  }
}
