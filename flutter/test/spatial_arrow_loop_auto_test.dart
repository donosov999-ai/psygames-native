import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/spatial_arrow_loop/screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/game_hud.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final digitsFirst in [false, true]) {
    testWidgets('089 auto scores with digits first: $digitsFirst', (t) async {
      t.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(312, 680);
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({});
      await L.load('en');
      final state = await SharedState.open();
      await t.pumpWidget(
        MaterialApp(home: HybridApp.native[arrowLoopRoute]!(state)),
      );
      await t.pumpAndSettle();
      Future<void> tap(String key) async {
        final target = find.byKey(ValueKey(key));
        await t.ensureVisible(target);
        await t.tap(target);
        await t.pumpAndSettle();
      }

      String counter(String key) => t
          .widget<GameHud>(find.byType(GameHud))
          .items
          .singleWhere((item) => item.key == ValueKey(key))
          .value;

      await tap('game-start');
      expect(find.text(L.t('check')), findsNothing);
      const route = [0, 3, 4, 5, 2, 1];
      const digits = [1, 0, 2, 2, 0, 1];
      final unlocked = 'psygames_${arrowLoopKey}_level___shared__';
      if (!digitsFirst) {
        await tap('spatial-arrow-loop-0');
        expect(
          find.byKey(const ValueKey('arrow-loop-landing-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('arrow-loop-landing-3')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('arrow-loop-landing-4')),
          findsNothing,
        );
        await tap('spatial-arrow-loop-4'); // Not a neighboring cell.
        expect(counter('arrow-loop-route-counter'), '1/6');
        await tap('arrow-loop-undo');
        expect(counter('arrow-loop-route-counter'), '0/6');
        await tap('spatial-arrow-loop-0');
        for (final cell in route.skip(1)) {
          await tap('spatial-arrow-loop-$cell');
        }
        expect(state.get(unlocked), isNull);
        expect(
          find.byKey(const ValueKey('arrow-loop-unresolved')),
          findsNothing,
        );
      }

      await tap('arrow-loop-digit-mode');
      final pathTab = find.byKey(const Key('arrow-loop-path-mode'));
      final digitTab = find.byKey(const Key('arrow-loop-digit-mode'));
      expect(t.widget<ChoiceChip>(find.descendant(
        of: pathTab, matching: find.byType(ChoiceChip),
      )).selected, isFalse);
      expect(t.widget<ChoiceChip>(find.descendant(
        of: digitTab, matching: find.byType(ChoiceChip),
      )).selected, isTrue);
      expect(find.descendant(of: pathTab, matching: find.byIcon(Icons.route_outlined)), findsOneWidget);
      expect(t.widget<GameHud>(find.byType(GameHud)).items.singleWhere(
        (item) => item.key == const ValueKey('arrow-loop-route-counter'),
      ).icon, digitsFirst ? Icons.route_outlined : Icons.task_alt);
      for (final (cell, digit) in digits.indexed) {
        await tap('spatial-arrow-loop-$cell');
        if (cell == 2) {
          expect(
            find.byKey(const ValueKey('arrow-loop-ray-0')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('arrow-loop-ray-1')),
            findsOneWidget,
          );
          expect(find.byKey(const ValueKey('arrow-loop-ray-3')), findsNothing);
        }
        await tap('arrow-loop-digit-${cell == 5 && !digitsFirst ? 0 : digit}');
      }
      expect(state.get(unlocked), isNull);
      if (digitsFirst) {
        await tap('arrow-loop-path-mode');
        for (final cell in route.take(5)) {
          await tap('spatial-arrow-loop-$cell');
        }
        expect(state.get(unlocked), isNull);
        await tap('spatial-arrow-loop-1');
      } else {
        expect(
          find.byKey(const ValueKey('arrow-loop-unresolved')),
          findsOneWidget,
        );
        await tap('arrow-loop-erase');
        expect(
          find.byKey(const ValueKey('arrow-loop-unresolved')),
          findsNothing,
        );
        expect(counter('arrow-loop-digit-counter'), '5/6');
        expect(state.get(unlocked), isNull);
        await tap('arrow-loop-digit-1');
      }
      expect(state.get(unlocked), '2');
      await t.pumpAndSettle();
      expect(state.get(unlocked), '2');
      expect(t.takeException(), isNull);
    });
  }
}
