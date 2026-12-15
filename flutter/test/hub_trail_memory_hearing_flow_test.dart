import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/authored_trails/registry.dart';
import 'package:psygames_flutter/games/faces_names/model.dart';
import 'package:psygames_flutter/games/memory_palace/screen.dart';
import 'package:psygames_flutter/games/phoneme_pairs/model.dart';
import 'package:psygames_flutter/games/phoneme_pairs/screen.dart';
import 'package:psygames_flutter/games/rhythm_pitch/screen.dart';
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/voice.dart';
import 'package:shared_preferences/shared_preferences.dart';

// The only fake is the audio device: the actual phoneme round picks and
// speaks the stimulus, and the test answers the word it received.
class _VoiceRecorder implements VoiceBackend {
  final words = <String>[];

  @override
  Future<bool> speakSystem(String text, String bcp47, double rate) async {
    words.add(text);
    return true;
  }

  @override
  Future<void> cancel() async {}

  @override
  Future<bool> hasSystemVoice(String bcp47) async => true;

  @override
  Future<bool> playUrl(String url, double rate) async => false;
}

const _start = Key('authored-trail-start');
const _journey = Key('level-advance-trail');
const _cat = Key('level-map-synapse');

Future<void> _ready(WidgetTester t, Finder finder) async {
  await t.runAsync(() async {
    for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 12));
      await t.pump(const Duration(milliseconds: 30));
    }
  });
  expect(finder, findsOneWidget);
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.tap(find.byKey(ValueKey(key)));
  await t.pump();
}

Future<void> _showJourney(WidgetTester t) async {
  await t.pump(LevelTransition.closeDelay);
  await _ready(t, find.byKey(_journey));
  final cat = find.byKey(_cat);
  final before = t.getCenter(cat);
  await t.pump(VictoryTrailTiming.departure);
  await t.pump(const Duration(milliseconds: 300));
  expect(t.getCenter(cat), isNot(before));
  for (var i = 0; i < 45 && cat.evaluate().isNotEmpty; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  expect(find.byKey(_journey), findsNothing);
}

void main() {
  late SharedState state;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
      'psygames_faces_names_level_nzt48': '8',
      'psygames_phoneme_pairs_level_nzt48': '6',
      'psygames_rhythm_pitch_level_nzt48': '7',
    });
    state = await SharedState.open();
    final resolve = LevelTransition.resolve;
    final delay = LevelTransition.closeDelay;
    final effects = LevelResult.effects;
    LevelResult.effects = true;
    LevelTransition.closeDelay = const Duration(milliseconds: 2000);
    LevelTransition.resolve = (route) =>
        HybridApp.native[HybridApp.routeOf(route)];
    addTearDown(() {
      LevelTransition.resolve = resolve;
      LevelTransition.closeDelay = delay;
      LevelResult.effects = effects;
      GamePreset.clear();
    });
  });

  Future<void> enter(WidgetTester t, HubTrailKind kind) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: kind.screen(state)));
    await _ready(t, find.byKey(_start));
    await t.pumpAndSettle();
    await t.tap(find.byKey(_start));
    await t.pump();
    await t.pump(const Duration(milliseconds: 350));
  }

  testWidgets('Mnemonics plays faces, walks the cat and starts Memory Palace', (
    t,
  ) async {
    const kind = HubTrailKind.mnemonics;
    await enter(t, kind);
    await _ready(t, find.byKey(const Key('fn-next')));
    expect(GamePreset.str('trailTask'), 'faces-names/regular/l1');
    final library = FacesNamesLibrary.fromJsonString(
      File('assets/faces-names.json').readAsStringSync(),
    );
    final board = generateFacesNamesPuzzle(library, 'faces-names-1', 1);
    for (final _ in board.studiedPersonIds) {
      await _tap(t, 'fn-next');
    }
    for (final problem in board.interferencePrompts) {
      await _tap(t, 'sum-${problem.answer}');
    }
    for (final trial in board.trials) {
      await _tap(t, 'face-${trial.targetPersonId}');
      await _tap(t, 'name-${trial.targetPersonId}');
    }
    final result = find.byType(LevelResult);
    await _ready(t, result);
    expect(t.widget<LevelResult>(result).report?.goalMet, true);
    await _showJourney(t);
    final palace = find.byType(MemoryPalaceScreen);
    await _ready(t, palace);
    await _ready(t, find.byKey(const Key('mp-to-place')));
    expect(GamePreset.str('trailTask'), 'memory-palace/regular/l1');
    expect(state.get(SharedState.levelKey('faces_names', 'nzt48')), '8');
    expect(AuthoredTrailProgress.read(state, 'nzt48', kind.host), {
      'faces-names/regular/l1': 3,
    });
    Navigator.of(t.element(palace)).pop();
    await t.pumpAndSettle();
    expect(t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current, 2);
  });

  testWidgets('Hearing recognizes phonemes then walks the cat to Rhythm', (
    t,
  ) async {
    final voice = _VoiceRecorder();
    LevelTransition.resolve = (route) =>
        Uri.parse(route).path == '/games/phoneme-pairs'
        ? (s) => PhonemePairsScreen(
            state: s,
            voice: VoiceLayer(backend: voice, soundOn: () => true),
          )
        : HybridApp.native[HybridApp.routeOf(route)];
    const kind = HubTrailKind.hearing;
    await enter(t, kind);
    for (var round = 0; round < phLevelParams(1).trials; round++) {
      final first = find.byKey(const Key('ph-word-0'));
      await _ready(t, first);
      await t.pump(const Duration(milliseconds: 450));
      expect(voice.words, hasLength(round + 1));
      final label = t
          .widgetList<Text>(
            find.descendant(of: first, matching: find.byType(Text)),
          )
          .first
          .data;
      final pick = label == voice.words.last ? 0 : 1;
      await _tap(t, 'ph-word-$pick');
      await t.pump(const Duration(milliseconds: 1200));
    }
    final result = find.byType(LevelResult);
    await _ready(t, result);
    expect(t.widget<LevelResult>(result).report?.goalMet, true);
    await _showJourney(t);
    final rhythm = find.byType(RhythmPitchScreen);
    await _ready(t, rhythm);
    await _ready(t, find.byKey(const Key('rp-play-calibration')));
    expect(GamePreset.str('trailTask'), 'rhythm-pitch/regular/l1');
    expect(state.get(SharedState.levelKey('phoneme_pairs', 'nzt48')), '6');
    expect(state.get(SharedState.levelKey('rhythm_pitch', 'nzt48')), '7');
    expect(AuthoredTrailProgress.read(state, 'nzt48', kind.host), {
      'phoneme-pairs/regular/l1': 3,
    });
    Navigator.of(t.element(rhythm)).pop();
    await t.pumpAndSettle();
  });
}
