import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:synapse_pet/synapse_pet.dart';

const game = GameInfo(id: 'chess', name: 'Chess', category: 'logic');
SessionFact fact({Outcome outcome = Outcome.won}) => SessionFact(
      gameId: game.id,
      outcome: outcome,
      at: DateTime.utc(2026, 10, 9, 10),
      level: 2,
      levelBefore: 1,
    );

void main() {
  for (final action in [
    'dispose',
    'dismiss',
    'cancel',
    'idle',
    'disable-enable',
    'greet',
    'feed',
    'sleep',
    'wake'
  ]) {
    testWidgets(
        'late response is discarded after $action without poisoning memory',
        (t) async {
      final responses = <Completer<String?>>[];
      final c = SynapseController(
        advisor: Advisor(locale: 'en'),
        paraphraser: Paraphraser(
            token: 'fixture-not-a-secret',
            post: (_, __, ___) {
              final response = Completer<String?>();
              responses.add(response);
              return response.future;
            }),
      );
      final memory = c.memory.toJson();
      final pending = c.onGameSaved(fact(), [], game: game);
      expect(responses, isNotEmpty);
      switch (action) {
        case 'dispose':
          c.dispose();
        case 'dismiss':
          c.dismiss();
        case 'cancel':
          c.cancel();
        case 'idle':
          c.idle();
        case 'disable-enable':
          c.enabled = false;
          c.enabled = true;
        case 'greet':
          c.greet();
        case 'feed':
          c.feed();
        case 'sleep':
          c.sleep();
        case 'wake':
          c.wake();
      }
      for (final response in responses) {
        response.complete(null);
      }
      await expectLater(pending, completes);
      expect(c.current, isNull);
      expect(c.memory.toJson(), memory);
      if (action != 'dispose') c.dispose();
      expect(t.takeException(), isNull);
    });
  }

  testWidgets(
      'old greeting timer cannot reset a newer result with the same pose',
      (t) async {
    final c = SynapseController(advisor: Advisor(locale: 'en'));
    c.greet();
    await c.onGameSaved(fact(), [], game: game);
    while (c.current != null && c.current!.kind != LineKind.nextStep) {
      c.next(); // the next-step uses the greeting's wave pose
    }
    expect(c.pose, SynapsePose.wave);
    expect(c.current, isNotNull);
    await t.pump(SynapseController.greetFor + const Duration(milliseconds: 1));
    expect(c.pose, SynapsePose.wave);
    c.dispose();
  });

  testWidgets('a silent lesson removes previous speech', (t) async {
    final c = SynapseController(advisor: Advisor(locale: 'en'));
    await c.onGameSaved(fact(), [], game: game);
    expect(c.current, isNotNull);
    await c.onGameSaved(fact(outcome: Outcome.lesson), [], game: game);
    expect(c.current, isNull);
    expect(c.pose, SynapsePose.idle);
    c.dispose();
  });

  for (final locale in ['ru', 'en']) {
    testWidgets(
        'finished result is neutral in its whole queue ($locale), with no model call',
        (t) async {
      var calls = 0;
      final c = SynapseController(
        advisor: Advisor(locale: locale),
        paraphraser: Paraphraser(
            token: 'fixture',
            post: (_, __, ___) async {
              calls++;
              return '{"text":"You won Chess!","source":"model"}';
            }),
      );
      await c.onGameSaved(fact(outcome: Outcome.finished), [], game: game);
      expect(c.current?.semanticId, startsWith('finished:'));
      var lines = 0;
      while (c.current != null) {
        lines++;
        expect(c.current!.kind, LineKind.technique);
        expect(c.pose, SynapsePose.think);
        expect(c.current!.text, isNot(contains('You won')));
        c.next();
      }
      expect(lines, greaterThan(0));
      expect(calls, 0);
      c.dispose();
    });
  }

  testWidgets('dispose is safe even from the onLine callback', (t) async {
    late SynapseController c;
    c = SynapseController(
        advisor: Advisor(locale: 'en'), onLine: (_) => c.dispose());
    await expectLater(c.onGameSaved(fact(), [], game: game), completes);
    c.greet();
    c.sleep();
    c.wake();
    c.cancel();
    c.enabled = false;
    expect(t.takeException(), isNull);
  });

  testWidgets('actual package Lottie stops/resumes when reduced motion changes',
      (t) async {
    await t.runAsync(() => SynapseAssets.provider(
            'assets/synapse/synapse-idle.json',
            package: 'synapse_pet')
        .load());
    final c = SynapseController(advisor: Advisor(locale: 'en'));
    final reduced = ValueNotifier(false);
    addTearDown(c.dispose);
    addTearDown(reduced.dispose);
    await t.pumpWidget(MaterialApp(
      builder: (context, child) => ValueListenableBuilder<bool>(
        valueListenable: reduced,
        builder: (_, value, __) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: value),
          child: child!,
        ),
      ),
      home: Scaffold(body: SynapsePet(controller: c)),
    ));
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)));
    await t.pump();
    AnimationController animation() =>
        t.widget<Lottie>(find.byType(Lottie)).controller!
            as AnimationController;
    expect(t.widget<Lottie>(find.byType(Lottie)).composition, isNotNull);
    expect(animation().isAnimating, isTrue);
    reduced.value = true;
    await t.pump();
    expect(animation().isAnimating, isFalse);
    expect(find.byType(Lottie), findsOneWidget);
    reduced.value = false;
    await t.pump();
    expect(animation().isAnimating, isTrue);
    await t.pumpWidget(const SizedBox.shrink());
    expect(t.takeException(), isNull);
  });

  testWidgets(
      'actual reduced-motion sleep/wake settles without running transitions',
      (t) async {
    for (final file in [
      'synapse-lie-down.json',
      'synapse-front-lie-sleep.json',
      'synapse-get-up.json',
      'synapse-idle.json'
    ]) {
      await t.runAsync(() =>
          SynapseAssets.provider('assets/synapse/$file', package: 'synapse_pet')
              .load());
    }
    final c = SynapseController(advisor: Advisor(locale: 'en'));
    addTearDown(c.dispose);
    await t.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!),
      home: Scaffold(body: SynapsePet(controller: c)),
    ));
    c.sleep();
    await t.pump();
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)));
    await t.pump();
    await t.pump();
    await t.pump();
    expect(c.pose, SynapsePose.sleep);
    c.wake();
    await t.pump();
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)));
    await t.pump();
    await t.pump();
    await t.pump();
    expect(c.pose, SynapsePose.idle);
    expect(
        (t.widget<Lottie>(find.byType(Lottie)).controller!
                as AnimationController)
            .isAnimating,
        isFalse);
    await t.pumpWidget(const SizedBox.shrink());
    expect(t.takeException(), isNull);
  });
}
