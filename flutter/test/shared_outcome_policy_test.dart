import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/aurora_glass.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/crystal_palette.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/gem_palette_material.dart';
import 'package:psygames_flutter/shell/gem_palette_presets.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/ui_kit/aurora_button.dart';
import 'package:psygames_flutter/shell/warmup_step_bridge.dart';

void main() {
  setUp(
    () => GamePreset.set({
      'wu': '1',
      'wuRun': 'test-run',
      'wuStep': '1',
      'wuAttempt': 'test-attempt',
    }),
  );
  tearDown(GamePreset.clear);

  for (final goal in <bool?>[true, false, null]) {
    testWidgets('shared narrow workout result: goal=$goal, no game retry', (
      t,
    ) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 640);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      final gate = WarmupResultGate();
      final step = ValueNotifier<WarmupStepInfo?>(
        const WarmupStepInfo(idx: 1, total: 2, title: 'Sprint'),
      );
      var retries = 0;
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: WarmupSkipScope(
              onSkip: () {},
              stepInfo: step,
              continuation: gate,
              child: LevelResult.adapt(
                ReportOutcomeAdapter(
                  title: 'Old game-specific title',
                  goalMet: goal,
                  awardStars: goal == null ? 3 : null,
                  score: 'legacy localized score',
                  metric: const OutcomeMetric(
                    value: '0 / 12',
                    label: 'Correct',
                  ),
                  action: GameResultAction(
                    label: 'Local retry',
                    icon: Icons.replay,
                    onTap: () => retries++,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('Old game-specific title'), findsNothing);
      expect(find.text('legacy localized score'), findsNothing);
      expect(find.text('Local retry'), findsNothing);
      expect(find.text('0 / 12'), findsOneWidget);
      expect(
        find.text(
          L.t(switch (goal) {
            true => 'outcomeGoalMet',
            false => 'outcomeGoalMissed',
            null => 'outcomeStepCompleted',
          }),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('level-result-sparks')), findsNothing);
      expect(
        find.byIcon(Icons.star_rounded),
        findsNWidgets(goal == null ? 3 : 0),
      );
      var advances = 0;
      final done = gate
          .wait(const Duration(seconds: 2), credit: 14)
          .then((_) => advances++);
      await t.pump();
      expect(find.text('+14'), findsOneWidget);
      final staleTap = gate.value!;
      await t.tap(find.byKey(const Key('warmup-result-continue')));
      await t.pump();
      staleTap();
      await t.pump(const Duration(seconds: 3));
      await done;
      expect(advances, 1);
      expect(retries, 0);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      step.dispose();
      gate.dispose();
    });
  }

  testWidgets('timer and a stale tap share one completion', (t) async {
    final gate = WarmupResultGate();
    final first = gate.wait(const Duration(milliseconds: 50));
    final oldTap = gate.value!;
    expect(identical(first, gate.wait(const Duration(seconds: 3))), isTrue);
    await t.pump(const Duration(milliseconds: 50));
    await first;
    oldTap();
    expect(gate.value, isNull);
    gate.dispose();
  });

  testWidgets(
    'inline board defeat keeps its detail and uses the shared accent',
    (t) async {
      GamePreset.clear();
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 640);
      addTearDown(t.view.reset);
      final semantics = t.ensureSemantics();
      var retries = 0;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const Expanded(child: SizedBox(key: Key('board'))),
                LevelResult.adapt(
                  LevelOutcomeAdapter(
                    passed: false,
                    playedLevel: 90,
                    layout: GameOutcomeLayout.inline,
                    details: const Text('Error limit reached'),
                    nextKey: const Key('retry-board'),
                    playNext: () => retries++,
                  ),
                ),
                const SizedBox(height: 64, key: Key('game-footer')),
              ],
            ),
          ),
        ),
      );
      expect(find.text(L.t('outcomeLevelMissed')), findsOneWidget);
      expect(find.bySemanticsLabel(L.t('outcomeLevelMissed')), findsOneWidget);
      expect(find.text(L.t('sameLevelRetry')), findsNothing);
      expect(find.text('Error limit reached'), findsOneWidget);
      final card = find.byKey(const Key('game-outcome-centered-defeat'));
      expect(card, findsOneWidget);
      expect(find.byKey(const Key('game-outcome-inline')), findsNothing);
      expect(t.getCenter(card), const Offset(160, 320));
      expect(
        t.getRect(card).bottom,
        lessThan(t.getRect(find.byKey(const Key('game-footer'))).top),
      );
      final retry = find.byKey(const Key('retry-board'));
      expect(t.widget<AuroraButton>(retry).primary, isTrue);
      await t.tap(retry);
      expect(retries, 1);
      semantics.dispose();
    },
  );

  testWidgets('defeat and both actions follow the live frame palette', (
    t,
  ) async {
    GamePreset.clear();
    await t.runAsync(GemPaletteEngine.initialize);
    expect(GemPaletteEngine.available, isTrue);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 640);
    addTearDown(t.view.reset);
    final palette = ValueNotifier<CrystalPalette?>(null);
    final routes = <Set<String>>[
      {'test-board'},
      {},
    ];
    var exits = 0;
    final result = LevelResult.adapt(
      LevelOutcomeAdapter(
        passed: false,
        playedLevel: 90,
        layout: GameOutcomeLayout.inline,
        details: const Text('Error limit reached'),
        playNext: () {},
        leave: () => exits++,
      ),
    );
    Future<void> open(Brightness brightness, Set<String> ready) async {
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: ValueListenableBuilder(
            valueListenable: palette,
            builder: (context, value, child) => Theme(
              data: ThemeData(
                brightness: brightness,
                extensions: [const UiTemplateTheme(UiTemplate.aurora), ?value],
              ),
              child: AuroraGameScope(
                route: 'test-board',
                ready: ready,
                child: child!,
              ),
            ),
            child: Scaffold(body: result),
          ),
        ),
      );
    }

    Finder keyed(String key) => find.byKey(Key(key));
    BoxDecoration plate() =>
        t
                .widget<DecoratedBox>(
                  find
                      .descendant(
                        of: keyed('game-outcome-centered-defeat'),
                        matching: find.byType(DecoratedBox),
                      )
                      .first,
                )
                .decoration
            as BoxDecoration;
    BoxDecoration action(String key) {
      expect(t.widget<AuroraButton>(keyed(key)).profileGlass, isTrue);
      return t
              .widget<DecoratedBox>(
                find
                    .descendant(
                      of: keyed(key),
                      matching: find.byType(DecoratedBox),
                    )
                    .first,
              )
              .decoration
          as BoxDecoration;
    }

    for (final brightness in Brightness.values) {
      for (final ready in routes) {
        palette.value = null;
        await open(brightness, ready);
        final fallback = AuroraGlass.chrome(brightness == Brightness.dark);
        expect(plate(), fallback);
        final originalRetry = action('level-result-next');
        final originalExit = action('level-result-leave');
        expect(originalRetry, isNot(originalExit));
        for (final stone in ['sapphire', 'emerald']) {
          final old = plate();
          final recipe = extraGemPresets.firstWhere((p) => p.id == stone);
          final selected = CrystalPalette(enabled: true, recipe: recipe);
          palette.value = selected;
          await t.pump();
          expect(plate().image!.colorFilter, selected.chromeSurface());
          expect(plate().image!.image, fallback.image!.image);
          expect(plate(), isNot(old));
          expect(action('level-result-next'), isNot(originalRetry));
          expect(action('level-result-leave'), isNot(originalExit));
          expect(
            action('level-result-next'),
            isNot(action('level-result-leave')),
          );
          expect(t.takeException(), isNull);
        }
      }
    }
    await t.tap(keyed('level-result-leave'));
    expect(exits, 1);
    await t.pumpWidget(const SizedBox.shrink());
    palette.dispose();
  });
}
