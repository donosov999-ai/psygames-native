import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:practice_kit/practice_kit.dart';
import 'package:psygames_flutter/games/pause/eye_gym.dart';
import 'package:psygames_flutter/games/pause/screen.dart';
import 'package:psygames_flutter/games/pause/trail_source.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final engine = Practices(
    jsonDecode(
      File('../packages/practice_kit/assets/practices.json').readAsStringSync(),
    ) as Json,
  );
  final copy =
      jsonDecode(File('assets/pause/copy.json').readAsStringSync()) as Json;
  final catalog = relaxationTrailSources(engine);
  late SharedState state;
  late List<RelaxationCompletion> events;
  late List<Json> reports;
  var now = 0;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = await SharedState.open();
    events = [];
    reports = [];
    now = 0;
    GamePreset.clear();
    SessionReport.sink = (raw) async => reports.add(jsonDecode(raw) as Json);
  });

  tearDown(() {
    GamePreset.clear();
    SessionReport.sink = null;
  });

  Future<void> open(
    WidgetTester t,
    PauseFlavor flavor, {
    RelaxationLaunch launch = RelaxationLaunch.standalone,
  }) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: PauseScreen(
          state: state,
          flavor: flavor,
          engine: engine,
          copy: copy,
          clock: () => now,
          trailObserver: RelaxationTrailObserver(
            launch: launch,
            nextAttemptId: () => 'fixture-attempt',
            onCompletion: events.add,
          ),
        ),
      ),
    );
    await t.pump();
    await t.pump();
  }

  Future<void> tap(WidgetTester t, String key) async {
    final target = find.byKey(Key(key));
    await t.ensureVisible(target);
    await t.tap(target);
    await t.pump();
  }

  Future<void> at(WidgetTester t, int ms) async {
    now = ms;
    await t.pump(const Duration(milliseconds: 16));
    await t.pump();
  }

  test('v1 source keys match the frozen practice parameters', () {
    final fixture = jsonDecode(
      File('test/fixtures/relaxation-trail-sources-v1.json').readAsStringSync(),
    );
    expect(
      {
        for (final source in catalog)
          source.taskId: jsonDecode(source.signature),
      },
      fixture,
    );
  });

  testWidgets('real standalone breathing and one unchanged session report', (
    t,
  ) async {
    await open(t, PauseFlavor.breathing);
    await tap(t, 'pause-start');
    await at(t, 3000);
    await at(t, 98999);
    expect(events, isEmpty);
    await at(t, 99000);
    expect(events.single.source.taskId, 'relaxation/breathing/box-6cy-v1');
    expect(events.single.profileId, 'nzt48');
    expect(events.single.attemptId, 'fixture-attempt');
    expect(reports.single['mode'], '6cyc');
    await at(t, 100000);
    expect(events, hasLength(1));
    expect(reports, hasLength(1));
  });

  testWidgets('real eye level 1 matches exact stock phases and speed', (
    t,
  ) async {
    await open(t, PauseFlavor.eyeGym);
    await tap(t, 'pause-start');
    final duration = eyeSteps(
      'full',
      eyeGymLevel(1).scale,
    ).fold(0, (seconds, step) => seconds + step.dur);
    await at(t, duration * 1000);
    expect(events.single.source.taskId, 'relaxation/eye-gym/full-l1-v1');
    expect(reports.single['game_type'], 'eye_gym');
    expect(state.get(SharedState.levelKey('eye_gym', 'nzt48')), '2');
  });

  testWidgets('real Pause PMR approach preserves one mastery increment', (
    t,
  ) async {
    await open(t, PauseFlavor.hub);
    await tap(t, 'pause-set-relaxation');
    await tap(t, 'pause-start');
    await at(t, 120000);
    expect(events.single.source.taskId, 'relaxation/pause/pmr-groups-2min-v1');
    expect(reports.single['game_type'], 'pause');
    expect(jsonDecode(state.get(SharedState.gamePreferenceKey('pause_solo'))!), {
      'relaxation': 1,
    });
  });

  testWidgets('skipping a phase before natural finish does not mint credit', (
    t,
  ) async {
    await open(t, PauseFlavor.breathing);
    await tap(t, 'pause-start');
    await at(t, 3000);
    t.state<PauseScreenState>(find.byType(PauseScreen)).act('skip');
    await at(t, 99000);
    expect(reports, hasLength(1));
    expect(events, isEmpty);
  });

  testWidgets('the same breathing exercise in a warmup is excluded', (t) async {
    GamePreset.set({'wu': '1', 'tech': 'box'});
    await open(t, PauseFlavor.breathing);
    await at(t, 3000);
    await at(t, 99000);
    expect(reports, hasLength(1));
    expect(events, isEmpty);
  });

  test(
    'admission rejects wrong profile, changed variant and edited attempt',
    () {
      final source = catalog.first;
      final attempt = RelaxationAttempt(
        launch: RelaxationLaunch.relaxationTrail,
        profileId: 'fixture-profile',
        attemptId: 'guest-attempt',
        initialSignature: source.signature,
      );
      RelaxationCompletion? admit({
        String profile = 'fixture-profile',
        String? signature,
        bool finished = true,
        bool edited = false,
      }) => attempt.admit(
        source: source,
        activeProfileId: profile,
        finalSignature: signature ?? source.signature,
        naturallyCompleted: finished,
        editedOrSkipped: edited,
      );
      expect(admit()?.source, source);
      expect(admit(profile: 'other-profile'), isNull);
      expect(admit(signature: catalog.last.signature), isNull);
      expect(admit(finished: false), isNull);
      expect(admit(edited: true), isNull);
    },
  );
}
