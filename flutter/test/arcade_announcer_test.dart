import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/arcade_announcer.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/warmup_owner.dart';
import 'package:psygames_flutter/shell/warmup_screens.dart';
import 'package:psygames_flutter/shell/warmup_step_bridge.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Player implements ArcadeVoicePlayer {
  final played = <(ArcadeCue, double)>[];
  Completer<void>? loading;
  int stops = 0;

  @override
  Future<void> play(
    ArcadeCue cue,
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
    SharedPreferences.setMockInitialValues({});
    state = await SharedState.open();
    player = _Player();
  });
  tearDown(GamePreset.clear);

  test('cue files are bundled English WAVs', () async {
    for (final cue in ArcadeCue.values) {
      final bytes = await rootBundle.load(cue.asset);
      expect(bytes.lengthInBytes, greaterThan(44));
      expect(bytes.getUint32(0), 0x52494646); // RIFF
      expect(bytes.getUint32(8), 0x57415645); // WAVE
    }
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
      await state.set(arcadeAnnouncerKey, 'false');
      pending.complete();
      await voice.settled;
      expect(player.played, isEmpty);
      expect(player.stops, greaterThan(1));
      expect(arcadeAnnouncerEnabled(await SharedState.open()), isFalse);

      await state.set(arcadeAnnouncerKey, 'true');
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
      expect(player.played, [(ArcadeCue.playerWins, .35)]);
    },
  );

  Widget host(Widget home) => ArcadeAnnouncerHost(
    state: state,
    player: player,
    child: MaterialApp(home: home),
  );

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

  testWidgets(
    'shared result: defeat stays quiet; retry and comeback play once',
    (t) async {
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
      expect(player.played, isEmpty);
      await t.tap(find.byKey(const Key('level-result-next')));
      await t.pump();
      expect(player.played.map((event) => event.$1), [ArcadeCue.roundTwo]);
      phase.value = 2;
      await t.pump();
      await t.pump();
      expect(player.played.map((event) => event.$1), [
        ArcadeCue.roundTwo,
        ArcadeCue.comeback,
      ]);
      await t.pumpWidget(const SizedBox());
    },
  );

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
