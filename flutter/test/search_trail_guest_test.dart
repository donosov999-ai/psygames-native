import 'dart:io';

import 'package:flutter/material.dart' hide Step;
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/search_trail/guest.dart';
import 'package:psygames_flutter/games/search_trail/plan.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/game_clock_fake.dart';

import 'package:psygames_flutter/games/visual_search/model.dart'
    show vsLevelParams;
import 'package:psygames_flutter/games/visual_search/screen.dart' show VsGlyph;
import 'package:psygames_flutter/games/find_differences/model.dart' as diff;

List<VsGlyph> glyphs(WidgetTester tester) => tester
    .widgetList<VsGlyph>(
      find.descendant(
        of: find.byKey(const Key('board')),
        matching: find.byType(VsGlyph),
      ),
    )
    .toList();

Future<void> pick(WidgetTester tester, {required bool correct}) async {
  final target = tester.widget<VsGlyph>(find.byKey(const Key('sample')).last);
  final semantics = tester.ensureSemantics();
  try {
    final choices = [
      for (final (i, glyph) in glyphs(tester).indexed)
        if ((glyph.shape == target.shape) == correct &&
            !tester
                .getSemantics(find.byKey(Key('item$i')))
                .label
                .contains('found'))
          find.byKey(Key('item$i')).hitTestable(),
    ];
    await tester.tap(choices.firstWhere((f) => f.evaluate().isNotEmpty));
  } finally {
    semantics.dispose();
  }
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 620));
}

Future<void> solve(WidgetTester tester, Step step) async {
  if (step.route == '/games/visual-search') {
    for (var round = 1; round <= step.rounds!; round++) {
      final targets = vsLevelParams(step.gameLevel, round).targetCount;
      for (var i = 0; i < targets; i++) {
        await pick(tester, correct: true);
      }
    }
    return;
  }
  final surface = tester.getRect(find.byKey(const Key('сцена-право')));
  final params = diff.levelParams(step.gameLevel);
  final rng = diff.createRng(step.taskId);
  final original = diff.generateScene(
    surface.width,
    surface.height,
    params.objectCount,
    params.spriteAlphabet,
    rng,
  );
  final alternate = diff.withDifference(
    original,
    params.diffCount,
    params.spriteAlphabet,
    rng,
  );
  for (final index in alternate.diffIdx) {
    final dot = alternate.shapes[index];
    await tester.tapAt(surface.topLeft + Offset(dot.x, dot.y));
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 805));
}

Future<void> lose(WidgetTester tester, Step step) async {
  await pick(tester, correct: false);
  await pick(tester, correct: false);
  await pick(tester, correct: true);
}

Object firstFrame(WidgetTester tester) =>
    glyphs(tester).map((g) => g.shape).toList();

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
      const guest = 'visual_search';
      SharedPreferences.setMockInitialValues({
        'psygames_${guest}_level_nzt48': '12',
        'psygames_${guest}_stars_nzt48': '{"11":3}',
      });
      final state = await SharedState.open();
      final navigator = GlobalKey<NavigatorState>();
      final host = LevelLadder(
        gameId: 'test_search_trail',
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
    },
  );
}
