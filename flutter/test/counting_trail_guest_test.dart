import 'dart:io';

import 'package:flutter/material.dart' hide Step;
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/counting_trail/guest.dart';
import 'package:psygames_flutter/games/counting_trail/plan.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/game_clock_fake.dart';

import 'package:psygames_flutter/games/pattern/model.dart' as pattern;

List<int> visibleCells(WidgetTester tester) => [
  for (var i = 0; i < 9; i++)
    int.parse(
      tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(Key('cell$i')),
              matching: find.byType(Text),
            ),
          )
          .data!,
    ),
];

Future<void> solve(WidgetTester tester, Step step) async {
  if (step.route == '/games/counter') {
    for (var round = 0; round < step.rounds!; round++) {
      final target = int.parse(
        tester.widget<Text>(find.byKey(const Key('target'))).data!,
      );
      final cells = visibleCells(tester);
      final pairs = [
        for (var i = 0; i < cells.length; i++)
          for (var j = i + 1; j < cells.length; j++)
            if (cells[i] + cells[j] == target) [i, j],
      ];
      for (final i in pairs.first) {
        await tester.tap(find.byKey(Key('cell$i')));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 805));
    }
  } else {
    final rng = pattern.createRng(step.taskId);
    for (var i = 0; i < step.rounds!; i++) {
      final sequence = pattern.makeSequence(step.gameLevel, rng);
      pattern.makeOptions(
        sequence.answer,
        rng,
        tail: pattern.tailLure(sequence.items),
      );
      await tester.tap(find.byKey(Key('ответ${sequence.answer}')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 805));
    }
  }
}

Future<void> lose(WidgetTester tester, Step step) async {
  for (var i = 0; i < step.rounds!; i++) {
    await tester.pump(const Duration(seconds: 16));
    await tester.pump(const Duration(milliseconds: 705));
  }
}

Object firstFrame(WidgetTester tester) => visibleCells(tester);

void main() {
  testWidgets(
    'three authored guest wins, defeat, exit and deterministic reopen',
    (tester) async {
      await L.load('ru');
      final steps = readTrail(File(trailAsset).readAsStringSync());
      useFakeGameClock(tester);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final effects = LevelResult.effects;
      LevelResult.effects = false;
      addTearDown(() {
        LevelResult.effects = effects;
        GamePreset.clear();
      });
      const guest = 'counter';
      SharedPreferences.setMockInitialValues({
        'psygames_${guest}_level_nzt48': '12',
        'psygames_${guest}_stars_nzt48': '{"11":3}',
      });
      final state = await SharedState.open();
      final navigator = GlobalKey<NavigatorState>();
      final host = LevelLadder(
        gameId: 'test_counting_trail',
        store: SharedLevelStore(state),
        failStreakThreshold: 999,
      );
      LevelLadder.newScreen();
      await host.load();
      TransitOutcome? result;
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          home: Scaffold(
            body: Builder(
              builder: (context) => FilledButton(
                key: const Key('open-test-step'),
                onPressed: () async {
                  do {
                    result = await playStep(
                      context,
                      state,
                      host,
                      steps[host.level - 1],
                    );
                  } while (context.mounted &&
                      result == TransitOutcome.passed &&
                      host.level <= 3);
                },
                child: const Text('Play'),
              ),
            ),
          ),
        ),
      );
      Future<void> launch() async {
        result = null;
        await tester.tap(find.byKey(const Key('open-test-step')));
        await tester.pumpAndSettle();
      }

      Future<void> finish() async {
        await tester.pump();
        await tester.pump(
          LevelTransition.closeDelay + const Duration(milliseconds: 100),
        );
        await tester.pumpAndSettle();
      }

      expect(host.level, 1);
      await launch();
      final frame = firstFrame(tester);
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(result, TransitOutcome.left);
      expect(host.level, 1);

      await launch();
      expect(firstFrame(tester), frame);
      await lose(tester, steps.first);
      await finish();
      expect(result, TransitOutcome.failed);
      expect(host.level, 1);

      await launch();
      for (var step = 0; step < 3; step++) {
        expect(host.level, step + 1);
        await solve(tester, steps[step]);
        await finish();
        expect(result, TransitOutcome.passed);
        expect(host.level, step + 2);
      }
      expect((await host.stars()).keys, containsAll([1, 2, 3]));
      expect(state.get('psygames_${guest}_level_nzt48'), '12');
      expect(state.get('psygames_${guest}_stars_nzt48'), '{"11":3}');
      expect(
        state.snapshot().keys.where((key) => key.contains('_adaptive_')),
        isEmpty,
      );
    },
  );
}
