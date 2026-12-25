import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/cats/ladder.dart';
import 'package:psygames_flutter/games/cats/screen.dart';
import 'package:psygames_flutter/games/stroop/model.dart';
import 'package:psygames_flutter/games/stroop/screen.dart';
import 'package:psygames_flutter/shell/arcade_announcer.dart';
import 'package:psygames_flutter/shell/coach_voice.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/lesson.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail_result_control.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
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
  const map = Key('level-advance-trail');
  const start = Key('trail-gate-start');
  const cats = '/games/cats';
  const stroop = '/games/stroop';
  late SharedState state;
  late _VoiceSpy voice;
  late MemoryLevelStore store;
  late LevelLadder host;
  late List<Map<String, dynamic>> reports;
  late int clock;
  TransitOutcome? outcome;

  setUp(() async {
    final oldEffects = LevelResult.effects;
    LevelResult.effects = true;
    addTearDown(() => LevelResult.effects = oldEffects);
    GamePreset.clear();
    LessonUsed.reset();
    LevelLadder.newScreen();
    LevelRules.debugSetTable({});
    voice = _VoiceSpy();
    store = MemoryLevelStore();
    host = LevelLadder(gameId: 'trail_gate', store: store, maxLevel: 3);
    await host.load();
    SharedPreferences.setMockInitialValues({
      'psygames_voice_style': 'arcade',
      'psygames_active_profile': 'nzt48',
      'psygames_arcade_announcer_enabled': 'true',
      'psygames_sound_enabled': 'true',
      'psygames_stroop_level_nzt48': '5',
      'psygames_cats_level_nzt48': '5',
    });
    state = await SharedState.open();
    reports = [];
    SessionReport.sink = (r) async =>
        reports.add(jsonDecode(r) as Map<String, dynamic>);
    clock = 0;
    outcome = null;
    LevelTransition.resolve = (route) => switch (route) {
      cats => (s) => CatsScreen(state: s),
      stroop => (s) => StroopScreen(state: s, clock: () => clock),
      _ => null,
    };
    await L.load('en');
  });

  tearDown(() {
    SessionReport.sink = null;
    LevelRules.debugSetTable(null);
    GamePreset.clear();
    LevelTransition.resolve = (_) => null;
  });

  Future<void> open(
    WidgetTester t,
    String route, {
    String? taskId,
    VoidCallback? skipAction,
  }) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ArcadeAnnouncerHost(
        state: state,
        player: voice,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  key: start,
                  onPressed: () async {
                    outcome = await LevelTransition.play(
                      context,
                      state: state,
                      host: host,
                      step: LadderTransit(
                        game: route, gameLevel: 1, taskId: taskId,
                      ),
                      skipAction: skipAction,
                    );
                  },
                  child: const Text('Play trail'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.byKey(start));
    await t.pumpAndSettle();
    expect(GamePreset.isTransit, isTrue);
  }

  Future<void> stroopRound(WidgetTester t, {required bool correct}) async {
    for (var i = 0; i < StroopLevel.of(1).trials; i++) {
      final stimulus = t.widget<Text>(find.byKey(const Key('stroop-stimulus')));
      final color = stimulus.style!.color!.toARGB32() & 0xFFFFFF;
      final answer = stroopColorsDefault.firstWhere(
        (c) => (int.parse(c.hex.substring(1), radix: 16) == color) == correct,
      );
      clock += 300;
      await t.tap(find.byKey(Key('stroop-answer-${answer.name}')));
      await t.pump();
      await t.pump(Duration(milliseconds: stroopFeedbackMs + 30));
    }
    for (
      var i = 0;
      i < 10 && find.byType(LevelResult).evaluate().isEmpty;
      i++
    ) {
      await t.pump(const Duration(milliseconds: 40));
    }
  }

  Future<void> returnFromGuest(WidgetTester t) async {
    await t.pump(LevelTransition.closeDelay);
    for (
      var i = 0;
      i < 15 && outcome == null && find.byKey(map).evaluate().isEmpty;
      i++
    ) {
      await t.pump(const Duration(milliseconds: 40));
    }
  }

  Future<void> finishJourney(WidgetTester t) async {
    final limit =
        VictoryTrailTiming.departure +
        VictoryTrailTiming.walk +
        VictoryTrailTiming.destination +
        const Duration(seconds: 1);
    for (
      var elapsed = 0;
      elapsed < limit.inMilliseconds && outcome == null;
      elapsed += 40
    ) {
      await t.pump(const Duration(milliseconds: 40));
    }
    await t.pumpAndSettle();
  }

  for (final route in [stroop, cats]) {
    testWidgets(
      '$route: confirmed host stars, one voice and one shared journey',
      (t) async {
        await open(t, route);
        if (route == stroop) {
          await stroopRound(t, correct: true);
        } else {
          const cell = Key('cell_0_0');
          await t.runAsync(() async {
            for (
              var i = 0;
              i < 50 && find.byKey(cell).evaluate().isEmpty;
              i++
            ) {
              await Future<void>.delayed(const Duration(milliseconds: 20));
              await t.pump(const Duration(milliseconds: 35));
            }
          });
          final board = dealCatsLevel(1, 'cats|L1|A0')!.puzzle.board;
          final miss = List.generate(
            board.n * board.n,
            (i) => i,
          ).firstWhere((cell) => !board.solutionCells.contains(cell));
          await t.longPress(
            find.byKey(Key('cell_${miss ~/ board.n}_${miss % board.n}')),
          );
          await t.pump();
          for (var r = 0; r < board.solution.length; r++) {
            await t.longPress(
              find.byKey(Key('cell_${r}_${board.solution[r]}')),
            );
            await t.pump();
          }
        }

        expect(
          find.byType(LevelResult),
          findsWidgets,
          reason: 'guest keeps its shared result',
        );
        expect(
          voice.cues,
          isEmpty,
          reason: 'guest must not announce a personal unlock',
        );
        if (route == cats) {
          await t.pump(VictoryTrailTiming.celebration + const Duration(milliseconds: 1));
          await t.pump();
          final award = find.byKey(const Key('level-result-stars'));
          expect(t.widget<LevelAwardStars>(award).earned, 2);
          expect(
            find.text(L.t('levelDone').replaceAll('{n}', '1')),
            findsOneWidget,
          );
        }
        await returnFromGuest(t);
        expect(host.level, 2);
        expect((await host.stars())[1], route == cats ? 2 : 3);
        expect(host.lastUnlock?.stars, route == cats ? 2 : 3);
        expect(host.lastUnlock?.to, 2, reason: 'saved on the host ladder');
        expect(voice.cues, [ArcadeCue.playerWins]);
        expect(
          find.byKey(map),
          findsOneWidget,
          reason: 'current outcome $outcome',
        );
        expect(state.get('psygames_${route.split('/').last}_level_nzt48'), '5');
        expect(reports, hasLength(1));
        expect(reports.single['game_type'], route.split('/').last);
        expect(reports.single['details']['ladderGame'], 'trail_gate');
        expect(reports.single['details']['ladderLevel'], 1);
        final cat = find.byKey(const Key('level-map-synapse'));
        final initial = t.getCenter(cat);
        final lastFrame = find.byKey(const Key('level-map-synapse-frame-6'));
        expect(
          (t.widget<Image>(lastFrame).image as AssetImage).assetName,
          'assets/trail_cat/walk5.webp',
        );
        await t.runAsync(() async {
          await Future.wait([
            for (var i = 0; i < 7; i++)
              rootBundle.load(
                i == 0
                    ? 'assets/trail_cat/idle0.webp'
                    : 'assets/trail_cat/walk${i - 1}.webp',
              ),
          ]);
        });
        await t.pump(
          VictoryTrailTiming.departure + const Duration(milliseconds: 60),
        );
        await t.pump(const Duration(milliseconds: 300));
        expect(t.getCenter(cat), isNot(initial));
        expect(
          find.descendant(of: cat, matching: find.byIcon(Icons.pets_rounded)),
          findsNothing,
        );
        await finishJourney(t);
        expect(outcome, TransitOutcome.passed);
        expect(find.byKey(map), findsNothing);
        expect(voice.cues, [ArcadeCue.playerWins]);
      },
    );
  }

  testWidgets(
    'changing profiles before the guest closes never writes host credit',
    (t) async {
      await open(t, stroop);
      await stroopRound(t, correct: true);
      await state.set('psygames_active_profile', 'free');
      expect(state.activeProfile, 'free');
      await returnFromGuest(t);
      expect(outcome, TransitOutcome.left);
      expect(host.level, 1);
      expect(await host.stars(), isEmpty);
      expect(voice.cues, isEmpty);
      expect(find.byKey(map), findsNothing);
    },
  );

  testWidgets('an old guest cannot report a victory into the next launch', (
    t,
  ) async {
    await open(t, stroop);
    final guest = find.byType(StroopScreen);
    final old = LevelLadder.current!;
    Navigator.of(t.element(guest)).pop();
    await t.pumpAndSettle();
    expect(outcome, TransitOutcome.left);
    outcome = null;
    await t.tap(find.byKey(start));
    await t.pumpAndSettle();
    expect(LevelLadder.current, isNot(same(old)));
    await old.win(report: false, errors: 1);
    await t.pump(LevelTransition.closeDelay + const Duration(milliseconds: 30));
    expect(guest, findsOneWidget);
    expect(outcome, isNull);
    expect(await host.stars(), isEmpty);
    expect(voice.cues, isEmpty);
    Navigator.of(t.element(guest)).pop();
    await t.pumpAndSettle();
  });

  testWidgets(
    'defeat keeps the shared result, announces once and never walks',
    (t) async {
      await open(t, stroop);
      await stroopRound(t, correct: false);
      final result = t.widget<LevelResult>(find.byType(LevelResult).first);
      expect(result.report?.goalMet, isFalse);
      expect(voice.cues, isEmpty);
      await returnFromGuest(t);
      expect(find.byKey(map), findsNothing);
      expect(host.level, 1);
      expect(await host.stars(), isEmpty);
      expect(outcome, TransitOutcome.failed);
      expect(voice.cues, [ArcadeCue.stroopWins]);
    },
  );

  testWidgets('three real guest defeats never move a scored trail backwards', (
    t,
  ) async {
    await store.writeStars(host.gameId, {1: 3});
    await host.setLevel(2);
    for (var attempt = 0; attempt < 3; attempt++) {
      outcome = null;
      await open(t, stroop, taskId: 'stroop/regular/l1');
      expect(GamePreset.str('ladderLevel'), '2');
      await stroopRound(t, correct: false);
      final result = t.widget<LevelResult>(find.byType(LevelResult).first);
      expect(result.report?.goalMet, isFalse);
      await returnFromGuest(t);
      expect(outcome, TransitOutcome.failed);
      expect(find.byKey(map), findsNothing);
    }
    final restored = LevelLadder(gameId: host.gameId, store: store, maxLevel: 3);
    await restored.load();
    expect(restored.level, 2);
    expect(await restored.stars(), {1: 3});
    expect(voice.cues, List.filled(3, ArcadeCue.stroopWins));
    expect(reports, hasLength(3));
  });

  testWidgets('the trail retry starts the same task with a new live attempt', (
    t,
  ) async {
    const taskId = 'stroop/regular/l1';
    await open(t, stroop, taskId: taskId);
    final firstRun = GamePreset.str('ladderRun');
    await stroopRound(t, correct: false);
    final retry = find.byKey(const Key('level-result-next'));
    expect(retry, findsOneWidget);
    await t.tap(retry);
    await t.pumpAndSettle();
    expect(GamePreset.str('ladderRun'), isNot(firstRun));
    expect(GamePreset.str('trailTask'), taskId);
    expect(find.byKey(const Key('stroop-stimulus')), findsOneWidget);
    // An old close timer must not pop the new attempt.
    await t.pump(LevelTransition.closeDelay);
    expect(find.byKey(const Key('stroop-stimulus')), findsOneWidget);
    expect(find.byKey(map), findsNothing);
    expect(host.level, 1);
    expect(await host.stars(), isEmpty);
    expect(voice.cues, [ArcadeCue.stroopWins, ArcadeCue.roundTwo]);
    await stroopRound(t, correct: true);
    await returnFromGuest(t);
    expect(find.byKey(map), findsOneWidget);
    await finishJourney(t);
    expect(outcome, TransitOutcome.passed);
    expect(host.level, 2);
    expect((await host.stars()).keys, [1]);
    expect(voice.cues, [
      ArcadeCue.stroopWins,
      ArcadeCue.roundTwo,
      ArcadeCue.comeback,
    ]);
    expect(reports, hasLength(2));
  });

  testWidgets('the guest Next button keeps the shared cat journey and one win', (
    t,
  ) async {
    await open(t, stroop, taskId: 'stroop/regular/l1');
    await stroopRound(t, correct: true);
    await t.pump(VictoryTrailTiming.celebration + const Duration(milliseconds: 1));
    await t.pump();
    final next = find.byKey(const Key('level-result-next'));
    expect(next, findsOneWidget);
    await t.tap(next);
    // The original delay has not elapsed; the manual action owns the handoff.
    await t.pump();
    await t.pump(const Duration(milliseconds: 350));
    expect(find.byKey(map), findsOneWidget);
    expect(find.byKey(const Key('level-map-synapse')), findsOneWidget);
    await finishJourney(t);
    expect(outcome, TransitOutcome.passed);
    expect(host.level, 2);
    expect((await host.stars()).keys, [1]);
    expect(voice.cues, [ArcadeCue.playerWins]);
    expect(reports, hasLength(1));
  });

  testWidgets('unconfirmed board can still submit through its own button', (t) async {
    var confirmed = false;
    const key = Key('confirm-trail-board');
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TrailResultControl(
          primary: () => null,
          skip: () => null,
          child: LevelResult.pendingBoard(
            confirmKey: key,
            confirm: () => confirmed = true,
          ),
        ),
      ),
    ));
    await t.tap(find.byKey(key));
    expect(confirmed, isTrue);
  });

  testWidgets(
    'voice setting mutes the cue without cancelling the recorded walk',
    (t) async {
      await state.set(voiceStyleKey, 'off');
      await open(t, stroop);
      await stroopRound(t, correct: true);
      await returnFromGuest(t);
      expect(find.byKey(map), findsOneWidget);
      expect(voice.cues, isEmpty);
      await finishJourney(t);
      expect(outcome, TransitOutcome.passed);
      expect(host.level, 2);
      expect(voice.cues, isEmpty);
    },
  );

  testWidgets(
    'Back during the walk keeps the saved unlock and pauses continuation',
    (t) async {
      await open(t, stroop);
      await stroopRound(t, correct: true);
      await returnFromGuest(t);
      expect(find.byKey(map), findsOneWidget);
      t.state<NavigatorState>(find.byType(Navigator)).pop();
      await t.pumpAndSettle();
      expect(outcome, TransitOutcome.passedAndPaused);
      expect(host.level, 2);
      expect((await host.stars())[1], greaterThan(0));
      expect(voice.cues, [ArcadeCue.playerWins]);
    },
  );

  testWidgets(
    'Back before outcome never produces a result cue, stars or journey',
    (t) async {
      await open(t, stroop);
      t.state<NavigatorState>(find.byType(Navigator)).pop();
      await t.pumpAndSettle();
      expect(outcome, TransitOutcome.left);
      expect(host.level, 1);
      expect(await host.stars(), isEmpty);
      expect(voice.cues, isEmpty);
      expect(find.byKey(map), findsNothing);
    },
  );

  testWidgets('a solution shown in the guest cannot award trail effects', (
    t,
  ) async {
    await open(t, stroop);
    LessonUsed.mark();
    await stroopRound(t, correct: true);
    await returnFromGuest(t);
    expect(outcome, TransitOutcome.lesson);
    expect(host.level, 1);
    expect(await host.stars(), isEmpty);
    expect(voice.cues, isEmpty);
    expect(find.byKey(map), findsNothing);
  });

  testWidgets('Skip is available during the game and returns a skipped outcome', (
    t,
  ) async {
    var taps = 0;
    await open(
      t,
      stroop,
      taskId: 'stroop/regular/l1',
      skipAction: () => taps++,
    );
    final skip = find.byKey(const Key('warmup-skip-step'));
    expect(skip, findsOneWidget);
    await t.tap(skip);
    await t.pumpAndSettle();
    expect(taps, 1);
    expect(outcome, TransitOutcome.skipped);
    expect(host.level, 1);
    expect(await host.stars(), isEmpty);
  });

  testWidgets('Skip remains available on the trail result', (t) async {
    var taps = 0;
    await open(
      t,
      stroop,
      taskId: 'stroop/regular/l1',
      skipAction: () => taps++,
    );
    await stroopRound(t, correct: false);
    final skip = find.byKey(const Key('level-result-skip'));
    expect(skip, findsOneWidget);
    await t.tap(skip);
    await t.pumpAndSettle();
    expect(taps, 1);
    expect(outcome, TransitOutcome.skipped);
    expect(host.level, 1);
    expect(await host.stars(), isEmpty);
  });

  testWidgets('last step announces the win without implying another unlock', (
    t,
  ) async {
    host = LevelLadder(gameId: 'trail_gate', store: store, maxLevel: 1);
    await host.load();
    await open(t, stroop);
    await stroopRound(t, correct: true);
    await returnFromGuest(t);
    expect(outcome, TransitOutcome.passed);
    expect(host.level, 1);
    expect((await host.stars())[1], greaterThan(0));
    expect(voice.cues, [ArcadeCue.playerWins]);
    expect(find.byKey(map), findsNothing);
  });
}
