import 'dart:math';

import 'package:flutter/services.dart';

import '../../shell/voice_index.dart';
import '../../shell/voice.dart';
import '../languages/json_asset.dart';
import '../phoneme_pairs/model.dart';
import 'pilot_run.dart';

const runnerPhonemeLanguage = 'en';

class RunnerPhonemeBank {
  RunnerPhonemeBank._(this.trials, this.assets);
  final List<PhTrial> trials;
  final Map<String, String> assets;

  static Future<RunnerPhonemeBank> load(int seed) async {
    final data = PhData.fromJson(
      await loadJsonAsset('assets/vocab/phoneme-pairs.json') as Map,
    );
    final index = await VoiceIndex.load();
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final bundled = manifest.listAssets().toSet();
    final assets = <String, String>{};
    final easy = phPool(
      data.pairs[runnerPhonemeLanguage] ?? const [],
      phLevelParams(1).easyOnly,
    );
    String? clip(String word) {
      final name = index.samples[runnerPhonemeLanguage]?[word];
      if (name == null || !RegExp(r'^[0-9a-f]{16}\.opus$').hasMatch(name)) {
        return null;
      }
      final path =
          'assets/voice/phoneme-pairs/$runnerPhonemeLanguage-${name.replaceFirst('.opus', '.m4a')}';
      return bundled.contains(path) ? path : null;
    }

    final playable = <(String, String)>[];
    for (final pair in easy) {
      final first = clip(pair.$1), second = clip(pair.$2);
      if (first == null || second == null) continue;
      assets[pair.$1] = first;
      assets[pair.$2] = second;
      playable.add(pair);
    }
    if (playable.length < 2) {
      throw StateError('No complete bundled phoneme bank');
    }
    final params = phLevelParams(1);
    return RunnerPhonemeBank._(
      List.unmodifiable(
        buildPhTrials(playable, params.trials, Random(seed).nextDouble),
      ),
      Map.unmodifiable(assets),
    );
  }
}

class PhonemeRunner extends BinaryGateRun {
  PhonemeRunner(this.bank, {this.voice})
    : super(
        GateLesson(
          id: 737,
          goal: bank.trials.length - phLevelParams(1).maxErrors,
          firstGate: 21,
          gap: 21,
          speed: 8,
          questions: [
            for (final trial in bank.trials)
              RunnerQuestion('♫', [
                trial.words.$1,
                '—',
                trial.words.$2,
              ], trial.correctIdx * 2),
          ],
        ),
      );

  final RunnerPhonemeBank bank;
  final VoiceLayer? voice;
  int? _heardStation;
  int? get station => question == null ? null : road.nextRow;
  String? get currentClip =>
      station == null ? null : bank.assets[bank.trials[station!].spoken];
  double get rate => phLevelParams(1).rate;
  @override
  bool get inputUnlocked => station != null && station == _heardStation;

  void confirmHeard(int station) {
    if (phase == RunnerPhase.running && this.station == station) {
      _heardStation = station;
    }
  }

  void lockPrompt() => _heardStation = null;

  @override
  void pause() {
    lockPrompt();
    super.pause();
  }

  @override
  void restart() {
    lockPrompt();
    super.restart();
  }
}
