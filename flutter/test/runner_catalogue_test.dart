import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/runner/catalogue.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/runner_hubs.dart';
import 'package:psygames_flutter/games/runner/runner_result.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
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
  test('в приложении все 122 забега из описи и «Орбита», каждый открывается по адресу', () {
    final inventory = jsonDecode(File('lib/games/runner/rollout_inventory.json').readAsStringSync()) as Map;
    final expected = {for (final p in inventory['playablePilots'] as List) (p as Map)['entry'] as String};
    final routes = [for (final e in runnerCatalogue) e.route];
    expect(routes.toSet(), expected);
    expect(routes.length, 123, reason: 'без повторов');
    for (final route in routes) {
      expect(HybridApp.native, contains(route));
    }
  });

  test('в каждом хабе с забегами ровно одна карточка, и она ведёт на список', () {
    for (final hub in RunnerHub.values) {
      final cards = runnerCardsOf('/games/${hub.id}');
      expect(cards.length, runnersOf(hub).isEmpty ? 0 : 1, reason: hub.id);
      for (final card in cards) {
        expect(HybridApp.native, contains(card.route));
      }
    }
    expect(runnersOf(RunnerHub.languages), isEmpty);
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

  testWidgets('победа сохраняется, худший повтор её не портит, проигрыш не пишется', (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final state = await SharedState.open();
    late BuildContext inside;
    await tester.pumpWidget(
      RunnerResultScope(
        onPassed: (stars) => saveRunnerStars(state, 'runner_probe', stars),
        child: Builder(builder: (context) {
          inside = context;
          return const SizedBox();
        }),
      ),
    );
    Future<int?> after(PilotRun run) async {
      RunnerResultScope.report(inside, run);
      await tester.pump();
      return (await SharedLevelStore(state).readStars('runner_probe'))[1];
    }

    expect(await after(_Run(1, 2, 4, RunnerPhase.missed)), isNull);
    expect(await after(_Run(3, 2, 4)), 2);
    expect(await after(_Run(2, 2, 4)), 2);
    expect(await after(_Run(4, 2, 4)), 3);
  });

  testWidgets('список хаба показывает забеги и звёзды', (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final state = await SharedState.open();
    await saveRunnerStars(state, runnersOf(RunnerHub.chess).first.gameId, 2);
    await tester.pumpWidget(MaterialApp(home: RunnerListScreen(state: state, hub: RunnerHub.chess)));
    expect(find.byIcon(Icons.star_rounded), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
