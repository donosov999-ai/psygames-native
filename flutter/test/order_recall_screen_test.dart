import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/order_recall/model.dart';
import 'package:psygames_flutter/games/order_recall/screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/game_clock_fake.dart';

void main() {
  setUpAll(() async {
    await L.load('ru');
  });

  for (final kind in RecallKind.values) {
    for (final wrongOrder in [false, true]) {
      testWidgets(
        '${kind.id} hides stimuli and scores the whole row; wrong=$wrongOrder',
        (tester) async {
          useFakeGameClock(tester);
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(312, 680);
          addTearDown(tester.view.reset);
          SharedPreferences.setMockInitialValues({
            'psygames_sound_enabled': 'false',
          });
          final state = await SharedState.open();
          final entry = HybridApp.native['/games/${kind.slug}'];
          expect(entry, isNotNull);
          await tester.pumpWidget(MaterialApp(home: entry!(state)));
          await tester.pumpAndSettle();
          final screen = find.byType(OrderRecallScreen);
          expect(tester.widget<OrderRecallScreen>(screen).kind, kind);

          final seq = kind.boards.first;
          final firstPicture = find.byKey(ValueKey('recall-picture-${seq.first}'));
          expect(firstPicture, findsNothing);
          await tester.tap(find.byKey(const Key('game-start')));
          await tester.pump();
          final field = find.byKey(const Key('order-recall-field'));
          final bounds = tester.getRect(field);
          if (kind == RecallKind.pictures) {
            expect(firstPicture, findsOneWidget);
          }
          final firstPick = find.byKey(ValueKey('recall-pick-${seq.first}'));
          expect(firstPick, findsNothing);

          await tester.pump(Duration(seconds: seq.length));
          expect(find.byKey(const Key('order-retention')), findsOneWidget);
          expect(firstPick, findsNothing);
          expect(firstPicture, findsNothing);
          expect(tester.getRect(field), bounds);
          await tester.pump(const Duration(milliseconds: 900));

          final order = wrongOrder ? [seq[1], seq[0], seq[2]] : seq;
          for (final id in order) {
            if (kind == RecallKind.cards) {
              final suit = find.byKey(ValueKey('recall-suit-${id ~/ 13}'));
              await tester.ensureVisible(suit);
              expect(
                tester.getSize(suit).shortestSide,
                greaterThanOrEqualTo(48),
              );
              await tester.tap(suit);
              await tester.pump();
            }
            final button = find.byKey(ValueKey('recall-pick-$id'));
            await tester.ensureVisible(button);
            expect(
              tester.getSize(button).shortestSide,
              greaterThanOrEqualTo(48),
            );
            await tester.tap(button);
            await tester.pump();
            if (id != order.last) {
              expect(find.byType(LevelResult), findsNothing);
            }
          }
          await tester.pumpAndSettle();
          final result = tester.widget<LevelResult>(find.byType(LevelResult));
          expect(result.passed, !wrongOrder);
          final levelKey = SharedState.levelKey(kind.id, state.activeProfile);
          if (wrongOrder) {
            expect(state.get(levelKey), isNot('2'));
          } else {
            expect(state.get(levelKey), '2');
          }
          final other = kind == RecallKind.cards
              ? RecallKind.pictures
              : RecallKind.cards;
          expect(
            state.get(SharedState.levelKey(other.id, state.activeProfile)),
            isNull,
          );
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }
}
