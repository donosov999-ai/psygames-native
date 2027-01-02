// ignore_for_file: avoid_relative_lib_imports, avoid_print

import 'dart:convert';
import 'dart:io';

import '../lib/games/flanker/model.dart' as flanker;
import '../lib/games/stroop/model.dart' as stroop;

void main() {
  final ref = jsonDecode(
    File('test/fixtures/stroop-reference.json').readAsStringSync(),
  ) as Map;
  for (final entry in ref['levels'] as List) {
    final level = entry['level'] as int;
    final p = stroop.StroopLevel.of(level);
    if (p.trials != entry['trials'] ||
        p.windowMs != entry['windowMs'] ||
        p.switchRate != entry['switchRate'] ||
        p.decoys != entry['decoys']) {
      throw StateError('Stroop L$level changed');
    }
  }
  for (var level = 1; level <= 3; level++) {
    final p = stroop.StroopLevel.of(level, extended: true);
    final stimulus = stroop.makeTrial(
      level,
      stroop.stroopColorsDefault,
      () => 0.9,
      extended: true,
    );
    if (stimulus.decoys.length != p.decoys ||
        p.windowMs != stroop.StroopLevel.of(15).windowMs) {
      throw StateError('Invalid new Stroop L$level');
    }
    final arrows = flanker.FlankerLevel.of(level, extended: true);
    if (arrows.pCong != flanker.flankerPCong ||
        arrows.pIncong != flanker.flankerPIncong ||
        arrows.targetSize != 56 - 4 * level) {
      throw StateError('Invalid new Flanker L$level');
    }
  }
  print('Legacy Stroop levels 1–20 match fixture; separate extensions checked');
}
