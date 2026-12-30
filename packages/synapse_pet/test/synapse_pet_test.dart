import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse_pet/synapse_pet.dart';

final game = GameInfo(id: 'schulte_table', name: 'Таблицы Шульте', category: 'attention');
SessionFact g(int min, {int? score, int? errors, int? level, int? before, Outcome o = Outcome.won}) => SessionFact(
    gameId: 'schulte_table', outcome: o, at: DateTime(2026, 10, 7, 10, min), score: score, errors: errors,
    level: level, levelBefore: before);

Widget host(SynapseController c, List<String> poses) => MaterialApp(
      home: Scaffold(
        body: Center(
          child: SynapsePet(
            controller: c,
            animationBuilder: (context, pose, done) {
              poses.add(pose);
              return Text('pose:$pose');
            },
          ),
        ),
      ),
    );

void main() {
  testWidgets('a saved game shows the first line, Next pages, Close hides', (t) async {
    final c = SynapseController(advisor: Advisor(locale: 'ru'));
    final poses = <String>[];
    await t.pumpWidget(host(c, poses));
    expect(find.textContaining('Дальше'), findsNothing);

    c.onGameSaved(g(10, level: 3, before: 2), [g(0)], game: game);
    await t.pump();
    expect(find.textContaining('Уровень 3'), findsOneWidget);
    expect(find.text('pose:happy'), findsOneWidget);

    await t.tap(find.text('Дальше'));
    await t.pump();
    expect(find.textContaining('уровень 4'), findsOneWidget);
    expect(find.text('pose:wave'), findsOneWidget);

    await t.tap(find.text('Закрыть'));
    await t.pump();
    expect(find.textContaining('уровень'), findsNothing);
    expect(find.text('pose:idle'), findsOneWidget);
  });

  testWidgets('lesson stays silent, disabled pet shows nothing', (t) async {
    final c = SynapseController(advisor: Advisor(locale: 'ru'));
    await t.pumpWidget(host(c, []));
    c.onGameSaved(g(10, o: Outcome.lesson), [], game: game);
    await t.pump();
    expect(find.byType(Text).evaluate().where((e) => (e.widget as Text).data?.startsWith('pose') != true), isEmpty);

    c.enabled = false;
    c.onGameSaved(g(11, level: 2, before: 1), [g(0)], game: game);
    await t.pump();
    expect(find.textContaining('Уровень'), findsNothing);
    expect(find.textContaining('pose:'), findsNothing);
  });

  testWidgets('sleep plays lie-down then the sleep loop; a game wakes the pet up', (t) async {
    final c = SynapseController(advisor: Advisor(locale: 'en'));
    final poses = <String>[];
    await t.pumpWidget(host(c, poses));
    c.sleep();
    await t.pump();
    expect(find.text('pose:lie-down'), findsOneWidget);
    c.transitionDone();
    await t.pump();
    expect(find.text('pose:sleep'), findsOneWidget);

    c.onGameSaved(g(10, level: 2, before: 1), [g(0)], game: game);
    await t.pump();
    expect(c.asleep, isFalse);
    expect(find.textContaining('Level 2'), findsOneWidget);
  });

  testWidgets('narrow screen: the bubble fits 320 px and large text without overflow', (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final c = SynapseController(advisor: Advisor(locale: 'ru'));
    await t.pumpWidget(MediaQuery(
      data: const MediaQueryData(size: Size(320, 568), textScaler: TextScaler.linear(1.6)),
      child: host(c, []),
    ));
    final hist = [for (var i = 0; i < 5; i++) g(i, errors: 1)];
    c.onGameSaved(g(30, errors: 0), hist, game: game);
    await t.pump();
    expect(t.takeException(), isNull);
  });

  testWidgets('stage 2: the bubble shows the rephrase; a stale answer is dropped', (t) async {
    final gate = <Completer<String?>>[];
    final c = SynapseController(
      advisor: Advisor(locale: 'en'),
      paraphraser: Paraphraser(token: 'x', post: (u, h, b) { final cp = Completer<String?>(); gate.add(cp); return cp.future; }),
    );
    await t.pumpWidget(host(c, []));
    c.onGameSaved(g(10, level: 2, before: 1), [g(0)], game: game);
    await t.pump();
    expect(find.textContaining('Level 2'), findsNothing); // waits for the model (≤ timeout)
    for (final cp in gate) {
      cp.complete('{"text":"Level 2 in Таблицы Шульте is open now!","source":"model"}');
    }
    await t.pumpAndSettle();
    expect(find.textContaining('is open now'), findsOneWidget);

    gate.clear();
    c.onGameSaved(g(20, level: 3, before: 2), [g(0)], game: game);
    c.sleep(); // the pet went to sleep while the rephrase was in flight
    for (final cp in gate) {
      cp.complete('{"text":"Level 3 in Таблицы Шульте!","source":"model"}');
    }
    await t.pumpAndSettle();
    expect(find.textContaining('Level 3'), findsNothing);
  });

  testWidgets('commands: greet and feed play a pose and return to idle; no line, no facts', (t) async {
    final c = SynapseController(advisor: Advisor(locale: 'ru'));
    await t.pumpWidget(host(c, []));
    c.greet();
    await t.pump();
    expect(find.text('pose:wave'), findsOneWidget);
    expect(c.current, isNull);
    await t.pump(SynapseController.greetFor + const Duration(milliseconds: 50));
    expect(find.text('pose:idle'), findsOneWidget);

    c.feed();
    await t.pump();
    expect(find.text('pose:eat'), findsOneWidget);
    c.idle(); // cancels at once
    await t.pump();
    expect(find.text('pose:idle'), findsOneWidget);
    await t.pump(SynapseController.feedFor);
    expect(find.text('pose:idle'), findsOneWidget);

    c.sleep();
    await t.pump();
    c.idle(); // a sleeping pet stays asleep on idle
    await t.pump();
    expect(c.asleep, isTrue);
    c.feed(); // food wakes it
    await t.pump();
    expect(c.asleep, isFalse);
    expect(find.text('pose:eat'), findsOneWidget);
    await t.pump(SynapseController.feedFor + const Duration(milliseconds: 50));
    c.dispose();
  });

  testWidgets('poses load from the package by default — the app copies nothing', (t) async {
    final c = SynapseController(advisor: Advisor(locale: 'ru'));
    await t.pumpWidget(MaterialApp(home: SynapsePet(controller: c)));
    final w = t.widget<SynapsePet>(find.byType(SynapsePet));
    expect(w.assetsPackage, 'synapse_pet');
  });
}
