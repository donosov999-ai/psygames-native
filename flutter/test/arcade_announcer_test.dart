import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/arcade_announcer.dart';
import 'package:psygames_flutter/shell/coach_voice.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/lesson.dart';
import 'package:psygames_flutter/shell/lesson_player.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/warmup_owner.dart';
import 'package:psygames_flutter/shell/warmup_screens.dart';
import 'package:psygames_flutter/shell/warmup_step_bridge.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Player implements ArcadeVoicePlayer {
  final played = <(VoiceClip, double)>[];
  Completer<void>? loading;
  int stops = 0;

  @override
  Future<void> play(
    VoiceClip cue,
    double volume,
    bool Function() current,
  ) async {
    await loading?.future;
    if (current()) played.add((cue, volume));
  }

  @override
  Future<void> stop() async => stops++;

  @override
  Future<void> dispose() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedState state;
  late _Player player;

  setUp(() async {
    GamePreset.clear();
    WarmupUi.complete.value = null;
    SharedPreferences.setMockInitialValues({'psygames_voice_style': 'arcade', });
    state = await SharedState.open();
    player = _Player();
  });
  tearDown(GamePreset.clear);

  Widget host(Widget home) => ArcadeAnnouncerHost(
    state: state,
    player: player,
    child: MaterialApp(home: home),
  );

  test('cue files are bundled English WAVs', () async {
    for (final cue in ArcadeCue.values) {
      final bytes = await rootBundle.load(cue.asset);
      expect(bytes.lengthInBytes, greaterThan(44));
      expect(bytes.getUint32(0), 0x52494646); // RIFF
      expect(bytes.getUint32(8), 0x57415645); // WAVE
    }
  });

  test('ten distinct rivals use their own clips and other games fall back', () {
    const roster = <String, ArcadeCue>{
      'sudoku': ArcadeCue.sudokuWins,
      'puzzles_sokoban': ArcadeCue.sokobanWins,
      'n_back': ArcadeCue.nBackWins,
      'cats': ArcadeCue.meowdokuWins,
      'schulte_table': ArcadeCue.schulteWins,
      'math_sprint': ArcadeCue.mathSprintWins,
      'number_run': ArcadeCue.numberRunWins,
      'mental_rotation': ArcadeCue.mentalRotationWins,
      'stroop': ArcadeCue.stroopWins,
      'goods_sort': ArcadeCue.goodsSortWins,
    };
    expect(roster.keys.map(ArcadeCue.defeatFor), roster.values);
    expect(roster.values.toSet(), hasLength(10));
    expect(ArcadeCue.defeatFor('cats_sizes'), ArcadeCue.meowdokuWins);
    expect(ArcadeCue.defeatFor('schulte_table_speed'), ArcadeCue.schulteWins);
    expect(ArcadeCue.defeatFor('puzzles_sokoban_sizes'), ArcadeCue.sokobanWins);
    expect(ArcadeCue.defeatFor('other'), ArcadeCue.roundLost);
    expect(ArcadeCue.defeatFor(null), ArcadeCue.roundLost);
  });

  test('defeat stays silent for children, quiet and muted play', () async {
    final voice = ArcadeAnnouncer(state, player: player);
    addTearDown(voice.dispose);
    for (final profile in ['kids', 'preschool']) {
      await state.set('psygames_active_profile', profile);
      voice.lose('cats');
      await voice.settled;
    }
    await state.set('psygames_active_profile', 'free');
    GamePreset.set({'wu': '1', 'quiet': '1'});
    voice.lose('cats');
    await voice.settled;
    GamePreset.clear();
    await state.set(voiceStyleKey, 'off');
    voice.lose('cats');
    await voice.settled;
    expect(player.played, isEmpty);
    await state.set(voiceStyleKey, 'arcade');
    voice.lose('cats');
    await voice.settled;
    expect(player.played.map((event) => event.$1), [ArcadeCue.meowdokuWins]);
  });

  test(
    'retry escalation, same-level comeback, and one workout record',
    () async {
      final voice = ArcadeAnnouncer(state, player: player);
      addTearDown(voice.dispose);
      final route = Object();
      for (final event in <void Function()>[
        () => voice.start(route),
        () => voice.start(route),
        () => voice.retry(route, 3),
        () => voice.retry(route, 3),
        () => voice.win(route, 3, perfect: true),
        () => voice.win(route, 4, perfect: true),
        () => voice.workoutResult(123, record: true),
        () => voice.workoutResult(123, record: false),
      ]) {
        event();
        await voice.settled;
      }
      expect(player.played.map((event) => event.$1), [
        ArcadeCue.roundOne,
        ArcadeCue.roundTwo,
        ArcadeCue.roundThree,
        ArcadeCue.comeback,
        ArcadeCue.flawlessVictory,
        ArcadeCue.newRecord,
      ]);
    },
  );

  test(
    'mute invalidates a pending clip and survives reopening settings',
    () async {
      final voice = ArcadeAnnouncer(state, player: player);
      addTearDown(voice.dispose);
      final pending = player.loading = Completer<void>();
      voice.play(ArcadeCue.roundOne);
      await Future<void>.delayed(Duration.zero);
      await state.set(voiceStyleKey, 'off');
      pending.complete();
      await voice.settled;
      expect(player.played, isEmpty);
      expect(player.stops, greaterThan(1));
      expect(voiceStyle(await SharedState.open()), VoiceStyle.off);

      await state.set(voiceStyleKey, 'arcade');
      await state.set('psygames_sound_enabled', 'false');
      voice.play(ArcadeCue.playerWins);
      await voice.settled;
      expect(player.played, isEmpty);

      await state.set('psygames_sound_enabled', 'true');
      await state.set('psygames_volume', '35');
      voice.foreground(false);
      voice.play(ArcadeCue.playerWins);
      voice.foreground(true);
      GamePreset.set({'wu': '1', 'quiet': '1'});
      voice.play(ArcadeCue.playerWins);
      await voice.settled;
      expect(player.played, isEmpty);
      GamePreset.clear();
      voice.play(ArcadeCue.playerWins);
      await voice.settled;
      expect(player.played.single.$1, ArcadeCue.playerWins);
      expect(player.played.single.$2, closeTo(.056, 1e-9));
    },
  );

  test('coach speaks its own clips, one voice at a time', () async {
    await state.set(voiceStyleKey, 'coach');
    await state.set('language', 'ru');
    final voice = ArcadeAnnouncer(state, player: player);
    addTearDown(voice.dispose);
    final route = Object();
    Future<CoachMoment?> after(void Function() event) async {
      player.played.clear();
      event();
      await voice.settled;
      if (player.played.isEmpty) return null;
      final clip = player.played.single.$1 as CoachClip;
      expect(clip.lang, 'ru');
      return clip.moment;
    }

    expect(await after(() => voice.start(route)), isNull);
    expect(await after(() => voice.lose('sudoku', route: route)), CoachMoment.lose);
    expect(await after(() => voice.retry(route, 3)), isNull);
    expect(await after(() => voice.lose('sudoku', route: route)), CoachMoment.lose);
    expect(await after(() => voice.retry(route, 3)), isNull);
    expect(await after(() => voice.lose('sudoku', route: route)), CoachMoment.struggle);
    expect(await after(() => voice.win(route, 3)), CoachMoment.comeback);
    expect(await after(() => voice.win(route, 4, perfect: true)), CoachMoment.flawless);
    expect(await after(() => voice.win(route, 5)), CoachMoment.win);
    expect(await after(() => voice.win(route, 6, trail: true)), CoachMoment.trailStep);
    final now = DateTime(2026, 12, 25, 9);
    Future<CoachMoment?> greeting(List<String> days) async {
      await state.set(
        'psygames_warmup_history',
        '[${days.map((d) => '{"date":"$d","completed":true}').join(',')}]',
      );
      return after(() => voice.workoutStart(now));
    }

    expect(await greeting([]), CoachMoment.sessionStart);
    expect(await greeting(['2026-12-24']), CoachMoment.sessionStart);
    expect(await greeting(['2026-12-23', '2026-12-24']), CoachMoment.streak);
    expect(await greeting(['2026-12-22']), CoachMoment.welcomeBack);
    expect(await after(voice.lessonStart), CoachMoment.lessonStart);
    expect(await after(voice.lessonEnd), CoachMoment.lessonEnd);
    expect(await after(() => voice.play(ArcadeCue.finalRound)), isNull);
    expect(await after(() => voice.workoutResult(1, record: true)), CoachMoment.record);
    expect(await after(() => voice.workoutResult(2, record: false)), CoachMoment.workoutEnd);

    await state.set('psygames_active_profile', 'kids');
    expect(await after(() => voice.win(route, 6, perfect: true)), CoachMoment.winKids);
    expect(await after(() => voice.lose('sudoku', route: route)), isNull);
  });

  test('voice default is the coach, an old mute stays mute', () async {
    SharedPreferences.setMockInitialValues({});
    expect(voiceStyle(await SharedState.open()), VoiceStyle.coach);
    SharedPreferences.setMockInitialValues({arcadeAnnouncerKey: 'false'});
    final muted = await SharedState.open();
    expect(voiceStyle(muted), VoiceStyle.off);
    await muted.set(voiceStyleKey, 'arcade');
    expect(voiceStyle(muted), VoiceStyle.arcade);
  });

  test('every coach line the app can pick is bundled', () async {
    for (final lang in CoachClip.languages) {
      for (final moment in CoachMoment.values) {
        for (var i = 0; i < moment.variants; i++) {
          final bytes = await rootBundle.load(CoachClip(moment, i, lang).asset);
          expect(bytes.lengthInBytes, greaterThan(2000));
          expect(bytes.getUint32(4), 0x66747970); // ftyp
        }
      }
    }
  });

  testWidgets('lesson player: coach opens and closes the lesson', (t) async {
    await state.set(voiceStyleKey, 'coach');
    await t.pumpWidget(
      host(
        LessonPlayerScreen(
          title: 'x',
          steps: const [LessonStep(text: 'a'), LessonStep(text: 'b')],
          board: (_, _, _) => null,
        ),
      ),
    );
    await t.pump();
    CoachMoment last() => (player.played.last.$1 as CoachClip).moment;
    expect(last(), CoachMoment.lessonStart);
    await t.tap(find.byKey(const Key('lesson-next')));
    await t.pump();
    expect(player.played, hasLength(1));
    await t.tap(find.byKey(const Key('lesson-next')));
    await t.pump();
    expect(player.played, hasLength(2));
    expect(last(), CoachMoment.lessonEnd);
    await t.pumpWidget(const SizedBox());
  });

  test('coach never repeats a line twice in a row, unknown languages get English', () {
    final picker = CoachPicker();
    final seen = <int>{};
    int? last;
    for (var i = 0; i < 400; i++) {
      final clip = picker.next(CoachMoment.record, 'de');
      expect(clip.lang, 'en');
      expect(clip.variant, isNot(last));
      seen.add(last = clip.variant);
    }
    expect(seen, {0, 1, 2, 3, 4});
  });


  testWidgets('workout result reads only the explicit cue from the host', (
    t,
  ) async {
    await t.pumpWidget(host(const WarmupCompleteScreen()));
    WarmupUi.complete.value = {'completed': true, 'announcer': null};
    await t.pump();
    expect(player.played, isEmpty);
    final result = {
      'completed': true,
      'announcer': {'run': 10, 'record': true},
    };
    WarmupUi.complete.value = result;
    await t.pump();
    await t.pump();
    expect(player.played.map((event) => event.$1), [ArcadeCue.newRecord]);
    WarmupUi.complete.value = {...result};
    await t.pump();
    expect(player.played, hasLength(1));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('shared result: one defeat cue, then retry and comeback', (
    t,
  ) async {
    final phase = ValueNotifier(0);
    addTearDown(phase.dispose);
    await t.pumpWidget(
      host(
        Scaffold(
          body: ValueListenableBuilder(
            valueListenable: phase,
            builder: (_, value, _) => switch (value) {
              1 => const SizedBox(),
              _ => LevelResult(
                passed: value == 2,
                auto: false,
                level: 3,
                onNext: () => phase.value = 1,
              ),
            },
          ),
        ),
      ),
    );
    await t.pump();
    expect(player.played.map((event) => event.$1), [ArcadeCue.roundLost]);
    await t.tap(find.byKey(const Key('level-result-next')));
    await t.pump();
    expect(player.played.map((event) => event.$1), [
      ArcadeCue.roundLost,
      ArcadeCue.roundTwo,
    ]);
    phase.value = 2;
    await t.pump();
    await t.pump();
    expect(player.played.map((event) => event.$1), [
      ArcadeCue.roundLost,
      ArcadeCue.roundTwo,
      ArcadeCue.comeback,
    ]);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('shared result names Meowdoku by its ladder, only once', (
    t,
  ) async {
    final refresh = ValueNotifier(0);
    addTearDown(refresh.dispose);
    final ladder = LevelLadder(gameId: 'cats_sizes', store: MemoryLevelStore());
    await t.pumpWidget(
      host(
        Scaffold(
          body: ValueListenableBuilder(
            valueListenable: refresh,
            builder: (_, value, _) => LevelResult.adapt(
              LevelOutcomeAdapter(
                passed: false,
                playedLevel: 5,
                advanceLadder: ladder,
                playNext: () {},
                score: '$value',
              ),
            ),
          ),
        ),
      ),
    );
    await t.pump();
    refresh.value++;
    await t.pump();
    await t.pump();
    expect(player.played.map((event) => event.$1), [ArcadeCue.meowdokuWins]);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets(
    'changing workout metadata only announces the actual final step',
    (t) async {
      final info = ValueNotifier<WarmupStepInfo?>(null);
      addTearDown(info.dispose);
      await t.pumpWidget(
        host(
          WarmupStepFrame(
            info: info,
            onSkip: () => true,
            child: const SizedBox(),
          ),
        ),
      );
      info.value = const WarmupStepInfo(
        idx: 2,
        total: 3,
        title: 'Final exercise',
        owner: WarmupOwner('run', 2, 'try'),
      );
      await t.pump();
      await t.pump();
      expect(player.played.map((event) => event.$1), [ArcadeCue.finalRound]);
      info.value = const WarmupStepInfo(
        idx: 2,
        total: 3,
        title: 'Replacement',
        owner: WarmupOwner('run', 2, 'retry'),
      );
      await t.pump();
      expect(player.played, hasLength(1));
      await t.pumpWidget(const SizedBox());
    },
  );
}
