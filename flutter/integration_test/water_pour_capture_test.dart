import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/sort_tubes/board.dart';
import 'package:psygames_flutter/games/sort_tubes/model.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder key(String name) => find.byKey(ValueKey(name));

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'native water visibly pours two layers on iPhone in both themes',
    (t) async {
      await L.load('ru');
      const output = String.fromEnvironment('WATER_POUR_OUTPUT');

      Future<void> capture(String name) async {
        final bytes = await binding.takeScreenshot(name);
        if (output.isNotEmpty) {
          await File('$output/$name.png').writeAsBytes(bytes);
        }
      }

      for (final brightness in Brightness.values) {
        await t.pumpWidget(const SizedBox.shrink());
        await t.pumpAndSettle();
        SharedPreferences.setMockInitialValues({});
        final state = await SharedState.open();
        await t.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: appShellTheme(
              state,
              brightness: brightness,
              templateOverride: UiTemplate.aurora,
            ),
            home: AuroraGameScope(
              route: '/games/water-sort',
              child: HybridApp.native['/games/water-sort']!(state),
            ),
          ),
        );
        for (var i = 0; i < 40 && key('tube-2').evaluate().isEmpty; i++) {
          await t.pump(const Duration(milliseconds: 50));
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        await t.pumpAndSettle();
        final tag = brightness.name;
        await capture('$tag-before');
        await t.tap(key('tube-2'));
        await t.pump();
        await t.tap(key('tube-4'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 275));
        expect(key('tube-pour-source'), findsOneWidget);
        expect(key('tube-pour-stream'), findsOneWidget);
        final during = t.widget<TubesField>(find.byType(TubesField));
        expect(during.transfer!.amount, 2);
        expect(during.transfer!.transferred, inExclusiveRange(0, 2));
        await capture('$tag-stream');
        await t.pumpAndSettle();
        expect(key('tube-pour-stream'), findsNothing);
        final field = t.widget<TubesField>(find.byType(TubesField)).field;
        expect(field.tubes[4], [0, 0]);
        expect(field.tubes[2], [2, 1]);
        await capture('$tag-after');
      }
    },
  );
  testWidgets('native expert fields and nut seating render on iPhone', (
    t,
  ) async {
    await L.load('ru');
    const output = String.fromEnvironment('WATER_POUR_OUTPUT');

    Future<void> capture(String name) async {
      final bytes = await binding.takeScreenshot(name);
      if (output.isNotEmpty) {
        await File('$output/$name.png').writeAsBytes(bytes);
      }
    }

    for (final (route, game, tag, capacity) in [
      ('/games/water-sort', 'water_sort', 'water', 5),
      ('/games/nut-sort', 'nut_sort', 'nuts', 8),
    ]) {
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final levels = SharedLevelStore(state);
      await levels.writeInt('$game.level', 90);
      await levels.writeInt('$game.best', 90);
      await t.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appShellTheme(
            state,
            brightness: Brightness.dark,
            templateOverride: UiTemplate.aurora,
          ),
          home: AuroraGameScope(
            route: route,
            child: HybridApp.native[route]!(state),
          ),
        ),
      );
      for (var i = 0; i < 40 && key('tube-0').evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      await t.pumpAndSettle();
      final rule = find.text(L.t('ctaGotIt'));
      if (rule.evaluate().isNotEmpty) {
        await t.tap(rule);
        await t.pumpAndSettle();
      }
      TubesField view() => t.widget<TubesField>(find.byType(TubesField));
      final before = view().field;
      expect(before.cap, capacity);
      await capture('$tag-expert');
      for (var i = 0; i < before.length; i++) {
        expect(
          key('tube-$i').hitTestable(),
          findsOneWidget,
          reason: '$tag tube $i',
        );
      }
      if (tag == 'water') continue;
      final choices = legalMoves(before);
      final move = choices.firstWhere(
        (m) => pourAmount(before, m.from, m.to) > 1,
        orElse: () => choices.first,
      );
      Future<void> performMove() async {
        await t.tap(key('tube-${move.from}'));
        await t.pump();
        await t.tap(key('tube-${move.to}'));
        await t.pump();
      }

      await performMove();
      await t.pump(const Duration(milliseconds: 280));
      expect(key('nut-transfer'), findsOneWidget);
      await capture('nuts-expert-transfer');
      await t.pumpAndSettle();
      await t.tap(find.bySemanticsLabel(L.t('btn_undo')));
      await t.pumpAndSettle();
      expect(view().field.fieldKey(), before.fieldKey());
      await performMove();
      await t.pump(const Duration(milliseconds: 453));
      expect(key('nut-transfer'), findsOneWidget);
      expect(key('nut-transfer-thread'), findsOneWidget);
      await capture('nuts-expert-seat-fixed');
      await t.pumpAndSettle();
      expect(key('nut-transfer'), findsNothing);
      expect(
        view().field.fieldKey(),
        sealDone(pour(before, move.from, move.to)!).field.fieldKey(),
      );
    }
  });
}
