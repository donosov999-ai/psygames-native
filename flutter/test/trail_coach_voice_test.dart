import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/authored_trails/registry.dart';
import 'package:psygames_flutter/games/cake_place/board.dart';
import 'package:psygames_flutter/games/cake_place/screen.dart';
import 'package:psygames_flutter/shell/arcade_announcer.dart';
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/coach_voice.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/lesson.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Voice implements ArcadeVoicePlayer {
  final said = <String>[];
  @override
  Future<void> play(VoiceClip clip, double volume, bool Function() current) async {
    if (current()) said.add((clip as CoachClip).moment.name);
  }

  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

/// Тренер говорит на итоге шага КАЖДОЙ тропы (замечание Дениса 25.12.2026).
/// Здесь проверяется путь от итога игры до голоса; что сами игры отдают итог,
/// сторожит `level_transition_targets_test.dart`.
void main() {
  setUpAll(() => L.load('ru'));

  for (final kind in HubTrailKind.values.where((k) => k != HubTrailKind.unified)) {
    testWidgets('${kind.name}: победа и проигрыш озвучены', (t) async {
      SharedPreferences.setMockInitialValues({'language': 'ru', 'psygames_volume': '80'});
      final state = await SharedState.open();
      final voice = _Voice();
      final resolve = LevelTransition.resolve;
      addTearDown(() {
        LevelTransition.resolve = resolve;
        GamePreset.set({});
      });
      LevelTransition.resolve = (_) => (_) => const Scaffold(body: Text('игра'));
      late BuildContext host;
      await t.pumpWidget(ArcadeAnnouncerHost(
        state: state,
        player: voice,
        child: MaterialApp(home: Builder(builder: (c) {
          host = c;
          return const Scaffold(body: Text('тропа'));
        })),
      ));
      final steps = (await t.runAsync(kind.load))!;
      final ids = [for (final s in steps) s.id];
      final byRoute = <String, int>{};
      for (final (i, s) in steps.indexed) {
        byRoute.putIfAbsent(s.preview!.route, () => i);
      }
      final silent = <String>[];
      for (final MapEntry(key: route, value: at) in byRoute.entries) {
        for (final won in [true, false]) {
          voice.said.clear();
          final ladder = LevelLadder(
            gameId: kind.host,
            store: AuthoredTrailProgress(state, state.activeProfile, kind.host, ids, at + 1),
            maxLevel: ids.length + 1,
            lastLevel: ids.length,
          );
          await t.runAsync(ladder.load);
          final before = LevelLadder.onOutcome;
          var done = false;
          TransitOutcome? outcome;
          steps[at].play(host, state, ladder).then((o) {
            outcome = o;
            done = true;
          });
          for (var i = 0; i < 60 && identical(LevelLadder.onOutcome, before); i++) {
            await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
            await t.pump(const Duration(milliseconds: 20));
          }
          await t.pump(const Duration(milliseconds: 400));
          LevelLadder.onOutcome!(won, false);
          for (var i = 0; i < 80 && !done; i++) {
            await t.pump(const Duration(milliseconds: 200));
            await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1)));
          }
          while (t.takeException() != null) {}
          final wanted = won ? {'trailStep', 'win'} : {'lose'};
          if (voice.said.length != 1 || !wanted.contains(voice.said.single)) {
            silent.add('$route ${won ? 'победа' : 'проигрыш'}: ${voice.said} $outcome');
          }
        }
      }
      debugPrint('ТРОПА ${kind.name}: игр ${byRoute.length}, без голоса ${silent.length} $silent');
      // Дыхание, гимнастика и отдых молчат нарочно: там нет победы и нужна тишина.
      if (kind == HubTrailKind.relaxation) {
        expect(silent, hasLength(byRoute.length * 2));
      } else {
        expect(silent, isEmpty);
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 10));
    });
  }

  Future<(SharedState, _Voice)> open() async {
    SharedPreferences.setMockInitialValues({'language': 'ru', 'psygames_volume': '80'});
    addTearDown(() {
      GamePreset.set({});
      LessonUsed.reset();
    });
    return (await SharedState.open(), _Voice());
  }

  for (final won in [true, false]) {
    testWidgets('босс тропы: ${won ? 'победа' : 'проигрыш'} озвучены один раз', (t) async {
      final (state, voice) = await open();
      late BuildContext host;
      await t.pumpWidget(ArcadeAnnouncerHost(
        state: state,
        player: voice,
        child: MaterialApp(home: Builder(builder: (c) {
          host = c;
          return const Scaffold();
        })),
      ));
      final ladder = LevelLadder(gameId: 'sudoku', store: MemoryLevelStore());
      final play = LevelTransition.play(
        host,
        state: state,
        host: ladder,
        step: const LadderTransit(game: '/games/sudoku-samurai', boss: true, blocks: false),
        buildGuest: (_) => const Scaffold(body: Text('босс')),
      );
      await t.pump(const Duration(milliseconds: 500));
      LevelLadder.onOutcome!(won, false);
      await t.pump(const Duration(seconds: 2));
      await t.pump(const Duration(seconds: 1));
      expect(await play, won ? TransitOutcome.passed : TransitOutcome.failed);
      await t.pump();
      expect(voice.said, [won ? 'win' : 'lose']);
    });
  }

  for (final (name, preset, lesson, spoken) in [
    ('сама по себе', <String, String>{}, false, ['lose']),
    ('в тропе', {'ladderGame': 'sorting_trail', 'ladderLevel': '3'}, false, ['lose']),
    ('в зарядке', {'wu': '1', 'warmup': '1'}, false, <String>[]),
    ('после обучения', <String, String>{}, true, <String>[]),
  ]) {
    testWidgets('тупик с отменой хода, партия $name', (t) async {
      final (state, voice) = await open();
      GamePreset.set(preset);
      if (lesson) LessonUsed.mark();
      Widget app(bool announce) => ArcadeAnnouncerHost(
        state: state,
        player: voice,
        child: MaterialApp(
          home: Scaffold(
            body: LevelResult.adapt(ReportOutcomeAdapter(title: 'Тупик', announceLoss: announce)),
          ),
        ),
      );
      await t.pumpWidget(app(true));
      await t.pump(const Duration(seconds: 1));
      expect(voice.said, spoken);
    });
  }

  testWidgets('обычный отчёт без проигрыша молчит', (t) async {
    final (state, voice) = await open();
    await t.pumpWidget(ArcadeAnnouncerHost(
      state: state,
      player: voice,
      child: MaterialApp(
        home: Scaffold(body: LevelResult.adapt(const ReportOutcomeAdapter(title: 'Готово'))),
      ),
    ));
    await t.pump(const Duration(seconds: 1));
    expect(voice.said, isEmpty);
  });

  testWidgets('«Расстановка»: стол занят, тренер отвечает на проигрыш', (t) async {
    final (state, voice) = await open();
    await state.set(
      'psygames_cake_place_level_${SharedState.progressProfile(state.activeProfile)}', '1');
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      await t.pumpWidget(ArcadeAnnouncerHost(
        state: state,
        player: voice,
        child: MaterialApp(home: CakePlaceScreen(state: state)),
      ));
      for (var i = 0; i < 40 && find.byType(PlaceTable).evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await t.pump(const Duration(milliseconds: 50));
      }
    });
    await t.pump();
    game() => t.widget<PlaceTable>(find.byType(PlaceTable)).game;
    for (var i = 0; i < 60 && !game().lost && !game().won; i++) {
      final hand = [0, 1, 2].firstWhere((h) => game().handPlate(h) != null);
      final cell = game().table.indexWhere((p) => p.isEmpty);
      await t.tap(find.byKey(ValueKey('place-hand-$hand')));
      await t.pump();
      await t.tap(find.byKey(ValueKey('place-cell-$cell')));
      for (var k = 0; k < 8; k++) {
        await t.pump(const Duration(milliseconds: 260));
      }
    }
    expect(game().lost, isTrue, reason: 'проба должна довести партию до проигрыша');
    // Экран открыт в настоящем времени: очередь голоса живёт там же.
    for (var i = 0; i < 6; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await t.pump();
    }
    expect(voice.said, ['lose']);
  });
}
