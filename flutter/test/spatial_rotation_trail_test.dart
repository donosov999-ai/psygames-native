import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/mental_rotation/fixed_task.dart';
import 'package:psygames_flutter/games/mental_rotation/memory.dart';
import 'package:psygames_flutter/games/mental_rotation/screen.dart';
import 'package:psygames_flutter/games/mental_rotation/task.dart';
import 'package:psygames_flutter/games/spatial_hub/trail.dart';
import 'package:psygames_flutter/games/spatial_hub/trail_progress.dart';
import 'package:psygames_flutter/shell/arcade_announcer.dart';
import 'package:psygames_flutter/shell/coach_voice.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _VoiceSpy implements ArcadeVoicePlayer {
  final cues = <VoiceClip>[];

  @override
  Future<void> play(
    VoiceClip cue,
    double volume,
    bool Function() current,
  ) async {
    if (current()) cues.add(cue);
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    GamePreset.clear();
    LevelLadder.newScreen();
    final oldEffects = LevelResult.effects;
    LevelResult.effects = true;
    addTearDown(() {
      LevelResult.effects = oldEffects;
      GamePreset.clear();
    });
  });

  test(
    'saved stars follow the task identity when the generator reorders it',
    () async {
      const profile = 'reorder';
      const first = 'mental-rotation/net-05';
      const second = 'mental-rotation/net-06';
      SharedPreferences.setMockInitialValues({
        'psygames_voice_style': 'arcade',
        'psygames_active_profile': profile,
        SpatialTrailProgress.key(profile): jsonEncode({
          'current': second,
          'stars': {first: 2},
        }),
      });
      final state = await SharedState.open();
      final afterReorder = SpatialTrailProgress(
        state: state,
        profile: profile,
        taskIds: [second, first],
        playedLevel: 1,
      );
      expect(await afterReorder.readStars('spatial_rotation_trail'), {2: 2});
      expect(SpatialTrailProgress.read(state, profile).current, second);
      await afterReorder.writeStars('spatial_rotation_trail', {1: 3, 2: 2});
      expect(SpatialTrailProgress.read(state, profile).stars, {
        first: 2,
        second: 3,
      });
      expect(SpatialTrailProgress.read(state, profile).current, isNull);
    },
  );

  final journey = find.byKey(const Key('level-advance-trail'));

  Future<void> returnFromGuest(WidgetTester tester, {required bool won}) async {
    await tester.pump(LevelTransition.closeDelay);
    for (var i = 0; i < 30 && journey.evaluate().isEmpty; i++) {
      if (!won && find.byType(MentalRotationScreen).evaluate().isEmpty) break;
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

  Future<void> finishJourney(WidgetTester tester) async {
    for (var i = 0; i < 140 && journey.evaluate().isNotEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pumpAndSettle();
    expect(journey, findsNothing);
  }

  Future<Map<String, FixedRotationTask>> loadTasks(WidgetTester tester) async {
    return (await tester.runAsync(() async {
      await L.load('ru');
      final tasks = await loadSpatialRotationTrail();
      return {for (final task in tasks) task.id: task};
    }))!;
  }

  Future<void> waitForMap(WidgetTester tester) async {
    final mode = find.byKey(const Key('rotation-trail-mode'));
    await tester.runAsync(() async {
      for (var i = 0; i < 80 && mode.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 25));
        await Future<void>.delayed(const Duration(milliseconds: 12));
      }
    });
    expect(mode, findsOneWidget);
  }

  testWidgets(
    'a stored task ID reopens the same fixed question and awards the trail only',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'psygames_voice_style': 'arcade',
        'psygames_active_profile': 'returning',
        'psygames_mental_rotation_level_returning': '7',
        'psygames_mental_rotation_stars_returning': '{"1":3}',
        arcadeAnnouncerKey: 'true',
        'psygames_sound_enabled': 'true',
      });
      final state = await SharedState.open();
      final voice = _VoiceSpy();
      final tasks = await loadTasks(tester);
      expect(
        tasks.values.map((task) => task.kind).toSet(),
        TaskKind.values.toSet(),
      );
      const id = 'mental-rotation/projection-01';
      final progressKey = SpatialTrailProgress.key('returning');
      final correct = tasks[id]!.build().correctIdx;
      await tester.pumpWidget(
        ArcadeAnnouncerHost(
          state: state,
          player: voice,
          child: MaterialApp(home: SpatialRotationTrail(state: state)),
        ),
      );
      await waitForMap(tester);
      final tile = find.byKey(const ValueKey(id));
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.byType(MentalRotationScreen), findsOneWidget);
      expect(jsonDecode(state.get(progressKey)!)['current'], id);

      final context = tester.element(find.byType(MentalRotationScreen));
      Navigator.of(context).pop();
      await tester.pumpAndSettle();
      expect(tester.widget<ListTile>(tile).selected, isTrue);
      expect(voice.cues, isEmpty);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('вариант$correct')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      expect(find.byType(LevelResult), findsWidgets);
      expect(voice.cues, isEmpty);
      await returnFromGuest(tester, won: true);
      expect(journey, findsOneWidget);
      expect(jsonDecode(state.get(progressKey)!)['done'], [id]);
      expect(jsonDecode(state.get(progressKey)!)['stars'], {id: 3});
      expect(voice.cues, [ArcadeCue.playerWins]);
      await finishJourney(tester);
      expect(find.byType(MentalRotationScreen), findsNothing);
      expect(voice.cues, [ArcadeCue.playerWins]);
      expect(state.get('psygames_mental_rotation_level_returning'), '7');
      expect(state.get('psygames_mental_rotation_stars_returning'), '{"1":3}');
    },
  );
  testWidgets('a 7-face net opens and wins from its mode at 312 px', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(312, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const id = 'mental-rotation/net-05';
    SharedPreferences.setMockInitialValues({
      'psygames_voice_style': 'arcade',
      'psygames_active_profile': 'prism',
      SpatialTrailProgress.key('prism'): jsonEncode({'current': id}),
    });
    final state = await SharedState.open();
    final tasks = await loadTasks(tester);
    final correct = tasks[id]!.build().correctIdx;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: SpatialRotationTrail(state: state),
      ),
    );
    await waitForMap(tester);
    await tester.tap(find.byKey(const Key('rotation-trail-mode')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Развёртка · 20').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rotation-trail-resume')));
    await tester.pumpAndSettle();
    expect(find.text('Граней: 7'), findsOneWidget);
    expect(find.byKey(const Key('prism-net-reference')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(Key('вариант$correct')));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    await returnFromGuest(tester, won: true);
    expect(journey, findsOneWidget);
    await finishJourney(tester);
    expect(jsonDecode(state.get(SpatialTrailProgress.key('prism'))!)['done'], [
      id,
    ]);
  });

  testWidgets(
    'Memory resumes the exposure and an accepted answer without double scoring',
    (tester) async {
      const id = 'mental-rotation/memory-01';
      const profile = 'rotation-memory-resume';
      SharedPreferences.setMockInitialValues({
        'psygames_voice_style': 'arcade',
        'psygames_active_profile': profile,
        'psygames_mental_rotation_level_$profile': '7',
        SpatialTrailProgress.key(profile): jsonEncode({'current': id}),
      });
      final oldWall = gameWallMs;
      final previous = SessionReport.sink;
      addTearDown(() {
        gameWallMs = oldWall;
        SessionReport.sink = previous;
      });
      var now = gameWallMs();
      gameWallMs = () => now;
      final reports = <Map<String, dynamic>>[];
      SessionReport.sink = (raw) async =>
          reports.add(jsonDecode(raw) as Map<String, dynamic>);
      final state = await SharedState.open();
      final tasks = await loadTasks(tester);
      final task = tasks[id]!.build() as MemoryTask;
      final route = find.byType(MentalRotationScreen);
      final resume = find.byKey(const Key('rotation-trail-resume'));
      final exposed = find.byKey(const Key('пусто-память'));
      final answer = find.byKey(Key('вариант${task.correctIdx}'));
      await tester.pumpWidget(
        MaterialApp(home: SpatialRotationTrail(state: state)),
      );
      await waitForMap(tester);

      Future<void> playTime(int ms) async {
        now += ms;
        await tester.pump(Duration(milliseconds: ms));
        await tester.pump();
      }

      Future<void> reopen() async {
        await tester.tap(resume);
        await tester.pumpAndSettle();
        expect(route, findsOneWidget);
      }

      Future<void> leave() async {
        Navigator.of(tester.element(route)).pop();
        await tester.pumpAndSettle();
        expect(route, findsNothing);
        expect(SpatialTrailProgress.read(state, profile).stars, isEmpty);
      }

      await reopen();
      expect(exposed, findsWidgets);
      final first = task.exposureMs ~/ 2;
      await playTime(first);
      await leave();
      final checkpoint = state.snapshot().entries.singleWhere(
        (entry) => entry.key.startsWith('psygames_resume_spatial_guest_'),
      );
      final saved = (jsonDecode(checkpoint.value) as Map)['state'] as Map;
      expect(saved['exposure'], task.exposureMs - first);
      now += 60000;
      await reopen();
      expect(exposed, findsWidgets);
      await playTime(task.exposureMs - first - 1);
      expect(exposed, findsWidgets);
      await playTime(1);
      expect(exposed, findsNothing);
      await playTime(400);
      await tester.tap(answer);
      await playTime(100);
      await leave();
      expect(reports, isEmpty);
      final feedback =
          (jsonDecode(state.get(checkpoint.key)!) as Map)['state'] as Map;
      expect(feedback['answer'], task.correctIdx);
      expect(feedback['reaction'], 400);
      expect(feedback['advance'], 550);
      now += 60000;
      await reopen();
      expect(exposed, findsNothing);
      await playTime(549);
      expect(reports, isEmpty);
      await playTime(1);
      expect(find.byType(LevelResult), findsWidgets);
      expect(reports, hasLength(1));
      await returnFromGuest(tester, won: true);
      await finishJourney(tester);
      expect(reports, hasLength(1));
      expect(SpatialTrailProgress.read(state, profile).stars, {id: 3});
      expect(state.get('psygames_mental_rotation_level_$profile'), '7');
      expect(state.get(checkpoint.key), isNull);
    },
  );

  testWidgets(
    'a failed authored task keeps the shared loss and does not advance',
    (tester) async {
      const id = 'mental-rotation/net-05';
      final progressKey = SpatialTrailProgress.key('failure');
      SharedPreferences.setMockInitialValues({
        'psygames_voice_style': 'arcade',
        'psygames_active_profile': 'failure',
        progressKey: jsonEncode({'current': id}),
        arcadeAnnouncerKey: 'true',
        'psygames_sound_enabled': 'true',
      });
      final state = await SharedState.open();
      final voice = _VoiceSpy();
      final tasks = await loadTasks(tester);
      final wrong = tasks[id]!.build().correctIdx == 0 ? 1 : 0;
      await tester.pumpWidget(
        ArcadeAnnouncerHost(
          state: state,
          player: voice,
          child: MaterialApp(home: SpatialRotationTrail(state: state)),
        ),
      );
      await waitForMap(tester);
      await tester.tap(find.byKey(const Key('rotation-trail-resume')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('вариант$wrong')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('следующий-раунд')));
      await tester.pump();
      expect(
        tester
            .widget<LevelResult>(find.byType(LevelResult).first)
            .report
            ?.goalMet,
        isFalse,
      );
      expect(voice.cues, isEmpty);
      await returnFromGuest(tester, won: false);
      expect(journey, findsNothing);
      expect(voice.cues, [ArcadeCue.mentalRotationWins]);
      expect(jsonDecode(state.get(progressKey)!)['current'], id);
      expect(jsonDecode(state.get(progressKey)!)['stars'], isEmpty);
    },
  );
}
