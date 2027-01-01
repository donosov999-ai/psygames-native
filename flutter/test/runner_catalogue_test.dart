import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/number_run/screen.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/games/runner/catalogue.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/runner_hubs.dart';
import 'package:psygames_flutter/games/runner/runner_result.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Run implements PilotRun {
  _Run(this.score, this.goal, this.possible, [this.phase = RunnerPhase.passed]);
  @override
  final int score, goal, possible;
  @override
  final RunnerPhase phase;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('в приложении все 122 забега из описи, «Орбита» и «Числовой забег», каждый открывается по адресу', () {
    final inventory = jsonDecode(
      File('lib/games/runner/rollout_inventory.json').readAsStringSync(),
    ) as Map;
    final expected = {
      for (final p in inventory['playablePilots'] as List)
        (p as Map)['entry'] as String,
      numberRunRoute,
    };
    final routes = [for (final e in runnerCatalogue) e.route];
    expect(routes.toSet(), expected);
    expect(routes.length, 124, reason: 'без повторов');
    for (final route in routes) {
      expect(HybridApp.native, contains(route));
    }
  });

  test('в каждом хабе с забегами ровно одна игра', () {
    for (final hub in RunnerHub.values) {
      final cards = runnerCardsOf('/games/${hub.id}');
      expect(cards.length, runnersOf(hub).isEmpty ? 0 : 1, reason: hub.id);
      for (final card in cards) {
        expect(HybridApp.native, contains(card.route));
      }
    }
    expect(runnersOf(RunnerHub.languages), isEmpty);
  });

  test('каждая подпись забега и карточки есть во всех словарях приложения', () {
    final keys = {
      ...runnerHubKeys,
      for (final e in runnerCatalogue) ...[e.titleKey, e.descKey],
    };
    for (final lang in [
      'ru',
      'en',
      'es',
      'de',
      'zh',
      'hi',
      'pt',
      'fr',
      'it',
      'ja',
      'ko',
      'ar',
      ...L.beta.keys,
    ]) {
      Map read(String code) =>
          jsonDecode(File('assets/l10n/$code.json').readAsStringSync()) as Map;
      // У беты длинное описание может быть английским — но не служебным именем.
      final words = {
        if (L.beta.containsKey(lang)) ...read('en'),
        ...read(lang),
      };
      expect(
        keys.where((k) => (words[k] as String? ?? '').isEmpty),
        isEmpty,
        reason: lang,
      );
    }
  });

  test('ни одна подпись внутри забегов не покажется служебным именем', () {
    final base = {
      for (final m in RegExp(r'^  (\w+):\s*\{', multiLine: true).allMatches(
        File('../frontend/src/contexts/LanguageContext.tsx').readAsStringSync(),
      ))
        m[1]!,
    };
    final literals = <String>{
      for (final f in Directory(
        'lib/games/runner',
      ).listSync().whereType<File>())
        if (f.path.endsWith('.dart'))
          for (final m in RegExp(
            r"'([a-z]\w*[A-Z_]\w*)'",
          ).allMatches(f.readAsStringSync().replaceAll(RegExp(r'//.*'), '')))
            m[1]!,
    };
    final words =
        jsonDecode(File('assets/l10n/ru.json').readAsStringSync()) as Map;
    final keys = literals.intersection(base);
    expect(keys.length, greaterThan(400));
    expect(keys.where((k) => !words.containsKey(k)), isEmpty);
    expect(
      literals.where(
        (k) => k.startsWith(RegExp('runner[A-Z]')) && !base.contains(k),
      ),
      isEmpty,
    );
  });

  test('ключи звёзд не сталкиваются', () {
    final ids = [for (final e in runnerCatalogue) e.gameId];
    expect(ids.toSet().length, ids.length);
  });

  test('звёзды: порог — одна, без потерь — три', () {
    expect(runnerStars(_Run(2, 2, 4)), 1);
    expect(runnerStars(_Run(3, 2, 4)), 2);
    expect(runnerStars(_Run(4, 2, 4)), 3);
  });

  testWidgets(
    'победа сохраняется, худший повтор её не портит, проигрыш не пишется',
    (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'ru'});
      final state = await SharedState.open();
      late BuildContext inside;
      await tester.pumpWidget(
        RunnerResultScope(
          onPassed: (stars) => saveRunnerStars(state, 'runner_probe', stars),
          child: Builder(
            builder: (context) {
              inside = context;
              return const SizedBox();
            },
          ),
        ),
      );
      Future<int?> after(PilotRun run) async {
        await RunnerResultScope.report(inside, run);
        await tester.pump();
        return (await SharedLevelStore(state).readStars('runner_probe'))[1];
      }

      expect(await after(_Run(1, 2, 4, RunnerPhase.missed)), isNull);
      expect(await after(_Run(3, 2, 4)), 2);
      expect(await after(_Run(2, 2, 4)), 2);
      expect(await after(_Run(4, 2, 4)), 3);
    },
  );

  testWidgets(
    'общая лестница читает старые звёзды и сохраняет именно сыгранный забег',
    (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'ru'});
      final state = await SharedState.open();
      final ids = [
        'runner_first_probe',
        'runner_second_probe',
        'runner_third_probe',
      ];
      await saveRunnerStars(state, ids.first, 3);
      LevelLadder.newScreen();
      late BuildContext inside;
      await tester.pumpWidget(
        MaterialApp(
          home: RunnerProgress(
            state: state,
            gameId: ids[1],
            gameIds: ids,
            level: 2,
            child: Builder(
              builder: (context) {
                inside = context;
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final scope = RunnerResultScope.of(inside)!;
      final ladder = scope.ladder!;
      expect(LevelLadder.current, same(ladder));
      expect(ladder.level, 2);
      expect(await ladder.stars(), {1: 3});
      await RunnerResultScope.report(inside, _Run(1, 2, 4, RunnerPhase.missed));
      expect(await ladder.stars(), {1: 3});
      await RunnerResultScope.report(inside, _Run(3, 2, 4));
      expect(ladder.lastSavedWin?.level, 2);
      expect(ladder.lastSavedWin?.stars, 2);
      expect(await ladder.stars(), {1: 3, 2: 2});
      await RunnerResultScope.report(inside, _Run(2, 2, 4));
      expect(await ladder.stars(), {1: 3, 2: 2});
      final store = SharedLevelStore(state);
      expect(await store.readStars(ids.first), {1: 3});
      expect(await store.readStars(ids[1]), {1: 2});
      expect(await store.readStars(ids.last), isEmpty);
      expect(await store.readInt('${ids[1]}.level'), isNull);
    },
  );

  testWidgets(
    'игра хаба открывается на первом непройденном забеге; уровни выбираются номером',
    (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'ru'});
      await L.load('ru');
      final state = await SharedState.open();
      final hub = RunnerHub.counting;
      final entries = runnersOf(hub);
      expect(runnerLevelOf(state, hub), 1);
      await saveRunnerStars(state, entries.first.gameId, 2);
      expect(runnerCardLevel(state, runnerListRoute(hub)), 2);
      expect(runnerCardLevel(state, '/games/schulte'), isNull);

      await tester.pumpWidget(
        MaterialApp(
          home: RunnerJourneyScreen(state: state, hub: hub),
        ),
      );
      await tester.pump();
      expect(find.text(L.t(entries[1].titleKey)), findsWidgets);
      await tester.tap(find.byKey(const Key('field-only-pause')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(L.t('levelMap')).hitTestable().last);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const Key('level-map')), findsOneWidget);
      expect(find.byKey(const Key('level-stars-1')), findsOneWidget);
      await tester.tap(find.byKey(const Key('level-node-1')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(L.t(entries.first.titleKey)), findsWidgets);
      expect(LevelLadder.current?.level, 1);
      expect(runnerLevelOf(state, hub), 2);
      for (final e in entries) {
        await saveRunnerStars(state, e.gameId, 1);
      }
      expect(runnerLevelOf(state, hub), entries.length);
    },
  );

  test('«Числовой забег» последний: текущий забег раздела ни у кого не сдвинулся', () async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final hub = RunnerHub.counting;
    final entries = runnersOf(hub);
    expect(entries.last.route, numberRunRoute);
    for (var done = 0; done < entries.length - 1; done++) {
      expect(runnerLevelOf(state, hub), done + 1);
      await saveRunnerStars(state, entries[done].gameId, 1);
    }
    expect(runnerLevelOf(state, hub), entries.length);
  });

  testWidgets('«Числовой забег» среди забегов: свои уровни на месте, к остальным есть выход', (tester) async {
    SharedPreferences.setMockInitialValues({
      'language': 'ru',
      '${SharedState.prefix}number_run_level___shared__': '5',
      '${SharedState.prefix}number_run_stars___shared__': '{"1":3}',
    });
    await L.load('ru');
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final state = await SharedState.open();
    final hub = RunnerHub.counting;
    final entries = runnersOf(hub);
    for (final e in entries.take(entries.length - 1)) {
      await saveRunnerStars(state, e.gameId, 1);
    }
    await tester.pumpWidget(
      MaterialApp(home: RunnerJourneyScreen(state: state, hub: hub)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(NumberRunScreen), findsOneWidget);
    final trail = tester.widget<LevelSetupTrail>(find.byType(LevelSetupTrail));
    expect(trail.current, 5);
    expect(trail.stars, {1: 3});
    final runs = find.byKey(const Key('nr-runners'));
    // Выход к остальным забегам виден сразу, без прокрутки.
    expect(runs.hitTestable(), findsOneWidget);
    await tester.tap(runs);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('level-map')), findsOneWidget);
    await tester.tap(find.byKey(Key('level-node-${entries.length - 1}')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(NumberRunScreen), findsNothing);
    expect(find.text(L.t(entries[entries.length - 2].titleKey)), findsWidgets);
    expect(state.get('${SharedState.prefix}number_run_level___shared__'), '5');
  });

  test('у каждого хаба своя обложка забегов, и она лежит в сборке', () {
    final seen = <String>{};
    for (final hub in RunnerHub.values) {
      final tile = runnerTile(hub);
      expect(tile, endsWith('/${hub.id}.webp'));
      final bytes = File(tile).readAsBytesSync();
      expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WEBP', reason: tile);
      expect(
        seen.add('${bytes.length}:${Object.hashAll(bytes)}'),
        isTrue,
        reason: '$tile — копия другой',
      );
      for (final card in runnerCardsOf('/games/${hub.id}')) {
        expect(card.coverAsset, tile);
      }
    }
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('- assets/runner_pilot/tiles/'),
    );
  });
}
