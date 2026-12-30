import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse_pet/synapse_pet.dart';

Widget host(
  SynapseController c, {
  List<SynapseCompanionAction> actions = const [],
  SynapseCompanionProgress? progress,
  String locale = 'ru',
  double scale = 1,
}) =>
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: SynapseCompanionView(
            controller: c,
            name: locale == 'ru' ? 'Синапс' : 'Synapse',
            careHeading: locale == 'ru' ? 'Забота о питомце' : 'Pet care',
            actionErrorText: 'Действие не удалось сохранить',
            actions: actions,
            progress: progress,
            animationBuilder: (_, pose, __) =>
                Text(pose, key: const Key('qa-pose')),
          ),
        ),
      ),
    );

void main() {
  testWidgets('no fabricated progress, care status or unsupported actions', (
    t,
  ) async {
    final c = SynapseController(advisor: Advisor(locale: 'ru'));
    await t.pumpWidget(host(c));
    expect(find.text('Синапс'), findsOneWidget);
    expect(find.byType(SynapsePet), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.textContaining('сыт'), findsNothing);
    expect(c.memory.toJson(), '[]');
    await t.pumpWidget(const SizedBox.shrink());
    c.dispose();
  });

  for (final locale in ['ru', 'en']) {
    testWidgets('$locale 320px text2 keeps progress and care readable', (
      t,
    ) async {
      t.view.physicalSize = const Size(320, 568);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final c = SynapseController(advisor: Advisor(locale: locale));
      await t.pumpWidget(
        host(
          c,
          locale: locale,
          scale: 2,
          progress: SynapseCompanionProgress(
            title:
                locale == 'ru' ? 'Ваши сохранённые партии' : 'Your saved games',
            detail: locale == 'ru' ? '7 из 10' : '7 of 10',
            sourceId: 'fixture-acknowledged-store',
            completed: 7,
            target: 10,
          ),
          actions: [
            SynapseCompanionAction(
              id: 'feed',
              label: locale == 'ru' ? 'Покормить' : 'Feed',
              icon: Icons.restaurant,
              caption: locale == 'ru' ? 'Бесплатно' : 'Free',
              perform: c.feed,
            ),
            const SynapseCompanionAction(
              id: 'wash',
              label: 'Недоступно',
              icon: Icons.bubble_chart,
            ),
            SynapseCompanionAction(
              id: 'play',
              label: locale == 'ru' ? 'Поиграть' : 'Play',
              icon: Icons.sports_esports,
              perform: () {},
            ),
          ],
        ),
      );
      expect(
        t
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        .7,
      );
      expect(t.takeException(), isNull);
      await t.ensureVisible(
        find.byKey(const Key('synapse-companion-action-feed')),
      );
      expect(
          t
              .getSize(find.byKey(const Key('synapse-companion-action-feed')))
              .width,
          280,
          reason: 'Large text uses one full-width care card');
      await t.tap(find.byKey(const Key('synapse-companion-action-feed')));
      await t.pump();
      expect(c.pose, SynapsePose.eat);
      expect(c.memory.toJson(), '[]');
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
      c.dispose();
    });
  }

  testWidgets(
    'pending adapter action rejects duplicate taps and does not award progress',
    (t) async {
      final c = SynapseController(advisor: Advisor(locale: 'en'));
      final acknowledged = Completer<void>();
      var calls = 0;
      await t.pumpWidget(
        host(
          c,
          actions: [
            SynapseCompanionAction(
              id: 'feed',
              label: 'Feed',
              icon: Icons.restaurant,
              perform: () {
                calls++;
                return acknowledged.future;
              },
            ),
          ],
        ),
      );
      final button = find.byKey(const Key('synapse-companion-action-feed'));
      await t.ensureVisible(button);
      await t.tap(button);
      await t.pump();
      expect(t.widget<FilledButton>(button).onPressed, isNull);
      expect(calls, 1);
      expect(c.pose, SynapsePose.idle);
      expect(c.memory.toJson(), '[]');
      acknowledged.complete();
      await t.pump();
      expect(t.widget<FilledButton>(button).onPressed, isNotNull);
      await t.pumpWidget(const SizedBox.shrink());
      c.dispose();
    },
  );

  testWidgets(
    'failed app action is explained without exposing error or inventing care success',
    (t) async {
      final c = SynapseController(advisor: Advisor(locale: 'en'));
      await t.pumpWidget(
        host(
          c,
          actions: [
            SynapseCompanionAction(
              id: 'feed',
              label: 'Feed',
              icon: Icons.restaurant,
              perform: () => throw StateError('private diagnostic'),
            ),
          ],
        ),
      );
      final button = find.byKey(const Key('synapse-companion-action-feed'));
      await t.ensureVisible(button);
      await t.tap(button);
      await t.pump();
      expect(find.text('Действие не удалось сохранить'), findsOneWidget);
      expect(find.textContaining('private diagnostic'), findsNothing);
      expect(c.memory.toJson(), '[]');
      expect(c.pose, SynapsePose.idle);
      await t.pumpWidget(const SizedBox.shrink());
      c.dispose();
    },
  );

  testWidgets(
    'leaving while action awaits acknowledgement produces no late UI update',
    (t) async {
      final c = SynapseController(advisor: Advisor(locale: 'en'));
      final acknowledged = Completer<void>();
      await t.pumpWidget(
        host(
          c,
          actions: [
            SynapseCompanionAction(
              id: 'feed',
              label: 'Feed',
              icon: Icons.restaurant,
              perform: () => acknowledged.future,
            ),
          ],
        ),
      );
      final button = find.byKey(const Key('synapse-companion-action-feed'));
      await t.ensureVisible(button);
      await t.tap(button);
      await t.pump();
      await t.pumpWidget(const SizedBox.shrink());
      acknowledged.completeError(StateError('read-only simulated failure'));
      await t.pump();
      expect(t.takeException(), isNull);
      c.dispose();
    },
  );

  testWidgets('unproven progress provenance does not draw a fake meter', (
    t,
  ) async {
    final c = SynapseController(advisor: Advisor(locale: 'en'));
    await t.pumpWidget(
      host(
        c,
        progress: const SynapseCompanionProgress(
          title: 'Progress unavailable',
          detail: 'Not measured',
          sourceId: '',
          completed: 5,
          target: 10,
        ),
      ),
    );
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
    c.dispose();
  });
}
