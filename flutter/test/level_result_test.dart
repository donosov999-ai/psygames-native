import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/reward_effects.dart';
import 'package:psygames_flutter/shell/warmup_step_bridge.dart';

/// 🔴 АВТОПЕРЕХОД ИТОГА УРОВНЯ (задача e90a53d5). Денис 13.11: «должна же во всех играх автопереход быть».
/// Пройдено — следующая партия сама через 1,5 с, провал — «Ещё раз» сам через 2,5 с, тап — сразу;
/// «Настройки» останавливают отсчёт; в зарядке автоперехода нет (шаг ведёт мост зарядки).
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await L.load('ru');
  });
  setUp(() {
    LevelResult.autoAdvance = true;
    LevelResult.effects = true;
    GamePreset.clear();
  });
  tearDown(() {
    LevelResult.autoAdvance = false;
    LevelResult.effects = false;
    GamePreset.clear();
  });

  Future<List<String>> pump(
    WidgetTester t, {
    required bool passed,
    bool settings = true,
    bool still = false,
    bool accessible = false,
    bool ownedWarmup = false,
  }) async {
    final log = <String>[];
    final result = LevelResult(
      passed: passed,
      level: 3,
      score: '9 / 10',
      onNext: () => log.add('next'),
      onSettings: settings ? () => log.add('settings') : null,
    );
    await t.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: still,
            accessibleNavigation: accessible,
          ),
          child: child!,
        ),
        home: Scaffold(
          body: ownedWarmup
              ? WarmupSkipScope(onSkip: () {}, child: result)
              : result,
        ),
      ),
    );
    return log;
  }

  for (final layout in GameOutcomeLayout.values) {
    testWidgets('${layout.name}: separate celebration and reachable result on a short phone', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(312, 580);
      addTearDown(t.view.reset);
      LevelLadder.newScreen();
      var next = 0;
      final result = LevelResult.adapt(LevelOutcomeAdapter(
        layout: layout,
        passed: true,
        playedLevel: 1,
        earnedStars: 3,
        auto: false,
        score: 'Найдено: 6/6 · Ошибки: 0',
        details: const SizedBox(height: 410, child: Center(child: Text('Доска'))),
        playNext: () => next++,
      ));
      final content = GameShell(
        title: 'Уровни',
        field: (_, _) => layout == GameOutcomeLayout.screen
            ? result
            : const SizedBox(),
        toolbar: layout == GameOutcomeLayout.inline ? result : null,
        auxRow: const SizedBox(height: 82, key: Key('footer')),
      );
      await t.pumpWidget(MaterialApp(
        builder: (context, child) => AuroraFrame(
          theme: Theme.of(context),
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(1.4)),
            child: child!,
          ),
        ),
        home: content,
      ));
      final button = find.byKey(const Key('level-result-next'));
      expect(button, findsNothing);
      expect(find.byType(LevelAwardStars), findsNothing);
      expect(find.byType(VictorySparks), findsOneWidget);
      await t.pump(VictoryTrailTiming.celebration + const Duration(milliseconds: 1));
      await t.pump();
      expect(find.byType(VictorySparks), findsNothing);
      expect(find.byType(LevelAwardStars), findsOneWidget);
      expect(button.hitTestable(), findsOneWidget);
      expect(t.getRect(button).bottom,
          lessThanOrEqualTo(t.getRect(find.byKey(const Key('footer'))).top));
      await t.tap(button);
      expect(next, 1);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets(
    '🔴 пройдено: заголовок с уровнем, через 1,5 с — следующая партия, один раз',
    (t) async {
      final log = await pump(t, passed: true);
      expect(
        find.text(L.t('levelDone').replaceAll('{n}', '3')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('level-result-countdown')), findsOneWidget);
      await t.pump(const Duration(milliseconds: 1400));
      expect(log, isEmpty);
      await t.pump(const Duration(milliseconds: 200));
      expect(log, ['next']);
      await t.pump(const Duration(seconds: 3));
      await t.tap(find.byKey(const Key('level-result-next')));
      expect(log, ['next'], reason: 'уход с итога — один');
    },
  );

  testWidgets('🔴 провал: «Ещё раз» сам через 2,5 с, не раньше', (t) async {
    final log = await pump(t, passed: false);
    expect(find.text(L.t('sameLevelRetry')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 2400));
    expect(log, isEmpty);
    await t.pump(const Duration(milliseconds: 200));
    expect(log, ['next']);
  });

  testWidgets('shared defeat encourages a manual retry without fake stars', (t) async {
    final ladder = LevelLadder(gameId: 'test', store: MemoryLevelStore());
    await ladder.load();
    var retries = 0;
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: LevelResult.adapt(LevelOutcomeAdapter(
          passed: false,
          playedLevel: 1,
          advanceLadder: ladder,
          score: '8 / 12',
          playNext: () => retries++,
        )),
      ),
    ));
    expect(find.text(L.t('levelResultSupport')), findsOneWidget);
    expect(find.byKey(const Key('level-result-leave')), findsOneWidget);
    expect(find.byKey(const Key('level-result-stars')), findsNothing);
    await t.pump(const Duration(seconds: 5));
    expect(retries, 0);
    await t.tap(find.byKey(const Key('level-result-next')));
    await t.pump();
    expect(retries, 1);
  });

  testWidgets('тап по итогу — сразу, не дожидаясь отсчёта', (t) async {
    final log = await pump(t, passed: true);
    await t.tap(find.byKey(const Key('level-result-score')));
    expect(log, ['next']);
    await t.pump(const Duration(seconds: 3));
    expect(log, ['next']);
  });

  testWidgets('«Настройки» уводят к настройке и останавливают автопереход', (
    t,
  ) async {
    final log = await pump(t, passed: true);
    await t.tap(find.byKey(const Key('level-result-settings')));
    await t.pump(const Duration(seconds: 3));
    expect(log, ['settings']);
  });

  testWidgets('в зарядке автоперехода нет — шаг ведёт мост зарядки', (t) async {
    GamePreset.set({
      'wu': '1',
      'wuRun': 'run',
      'wuStep': '6',
      'wuAttempt': 'attempt',
    });
    final log = await pump(t, passed: true, ownedWarmup: true);
    expect(find.byKey(const Key('level-result-countdown')), findsNothing);
    expect(find.byKey(const Key('level-result-next')), findsNothing);
    expect(find.byKey(const Key('level-result-settings')), findsNothing);
    await t.tap(find.byKey(const Key('level-result')));
    await t.pump(const Duration(seconds: 4));
    expect(log, isEmpty);
  });

  testWidgets(
    'a counted win shows the shared trail, opening the map stops auto-next',
    (t) async {
      LevelResult.effects = false;
      LevelLadder.newScreen();
      final ladder = LevelLadder(
        gameId: 'probe_trail',
        store: MemoryLevelStore(),
      );
      await t.runAsync(ladder.load);
      await t.runAsync(() => ladder.win(report: false, errors: 0));
      expect(ladder.level, 2);
      var next = 0;
      await t.pumpWidget(
        MaterialApp(
          home: GameShell(
            title: 'Game',
            playLevel: (_) async {},
            field: (_, h) => SizedBox(
              height: h,
              child: LevelResult.adapt(
                LevelOutcomeAdapter(
                  passed: true,
                  playedLevel: 1,
                  playNext: () => next++,
                ),
              ),
            ),
          ),
        ),
      );
      await t.pump(VictoryTrailTiming.celebration + const Duration(milliseconds: 1));
      await t.pump();
      final open = find.byKey(const Key('level-result-open-map'));
      expect(open, findsOneWidget);
      expect(
        t.widget<Text>(find.byKey(const Key('level-result-map-current'))).data,
        '2',
      );
      await t.tap(open);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('level-map')), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
      expect(next, 0);
      await t.tap(find.byKey(const Key('level-map-play')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('level-result-countdown')), findsNothing);
      expect(next, 0);
      await t.tap(find.byKey(const Key('level-result-next')));
      expect(next, 1);
    },
  );

  testWidgets(
    'a report leaves metrics visible and has no victory map or timer',
    (t) async {
      var repeated = 0;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LevelResult.adapt(
              ReportOutcomeAdapter(
                title: 'Series recap',
                details: const Text('Block difference: 17'),
                action: GameResultAction(
                  label: 'Repeat series',
                  icon: Icons.replay,
                  onTap: () => repeated++,
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('Block difference: 17'), findsOneWidget);
      expect(find.byKey(const Key('level-result-open-map')), findsNothing);
      expect(find.byKey(const Key('level-result-countdown')), findsNothing);
      await t.tap(find.text('Block difference: 17'));
      await t.pump(const Duration(seconds: 4));
      expect(repeated, 0);
      await t.tap(find.text('Repeat series'));
      await t.tap(find.text('Repeat series'));
      expect(repeated, 1);
    },
  );

  testWidgets('a provisional win waits for the ladder write before advancing', (
    t,
  ) async {
    LevelLadder.newScreen();
    final ladder = LevelLadder(
      gameId: 'probe_pending_win',
      store: MemoryLevelStore(),
    );
    await t.runAsync(ladder.load);
    var next = 0;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LevelResult.adapt(
            LevelOutcomeAdapter(
              passed: true,
              playedLevel: 1,
              waitForWin: true,
              playNext: () => next++,
            ),
          ),
        ),
      ),
    );
    expect(
      t
          .widget<FilledButton>(find.byKey(const Key('level-result-next')))
          .onPressed,
      isNull,
    );
    expect(find.text(L.f('levelDone', {'n': '1'})), findsNothing);
    expect(find.byKey(const Key('level-result-star')), findsNothing);
    expect(find.byKey(const Key('level-result-stars')), findsNothing);
    expect(find.byType(VictorySparks), findsNothing);
    await t.pump(const Duration(seconds: 4));
    expect(next, 0);
    await t.runAsync(() => ladder.win(report: false));
    await t.pump();
    expect(find.byKey(const Key('level-result-stars')), findsNothing);
    expect(find.byType(VictorySparks), findsOneWidget);
    await t.pump(VictoryTrailTiming.celebration + const Duration(milliseconds: 1));
    await t.pump();
    expect(find.text(L.f('levelDone', {'n': '1'})), findsOneWidget);
    expect(find.byType(VictorySparks), findsNothing);
    expect(find.byKey(const Key('level-result-stars')), findsOneWidget);
    expect(find.byKey(const Key('level-result-countdown')), findsOneWidget);
    // Effects are enabled. The ordinary countdown starts the common map,
    // not the next round itself.
    await t.pump(const Duration(milliseconds: 1750));
    await t.pump();
    await t.pump(const Duration(milliseconds: 350));
    expect(find.byKey(const Key('level-advance-trail')), findsOneWidget);
    final openTarget = find.byKey(const Key('level-node-2'));
    expect(
      find.descendant(of: openTarget, matching: find.text('2')),
      findsOneWidget,
      reason: 'the already unlocked destination is numbered before arrival',
    );
    expect(
      find.descendant(
        of: openTarget,
        matching: find.byIcon(Icons.lock_rounded),
      ),
      findsNothing,
    );
    expect(next, 0);
    await t.pump(const Duration(milliseconds: 800));
    await t.pump(const Duration(milliseconds: 1200));
    await t.pump(const Duration(milliseconds: 1500));
    await t.pumpAndSettle();
    expect(next, 1);
  });

  testWidgets(
    'standalone earned stars cannot borrow an active different ladder',
    (t) async {
      LevelLadder.newScreen();
      final ladder = LevelLadder(gameId: 'other_mode', store: MemoryLevelStore());
      await ladder.load();
      await ladder.win(report: false, stars: 1);
      var continued = 0;
      await t.pumpWidget(MaterialApp(
        home: Scaffold(body: LevelResult.adapt(
          LevelOutcomeAdapter(
            passed: true,
            playedLevel: 1,
            earnedStars: 3,
            playNext: () => continued++,
          ),
        )),
      ));
      expect(find.byType(VictorySparks), findsOneWidget);
      expect(find.byType(LevelAwardStars), findsNothing);
      await t.pump(VictoryTrailTiming.celebration + const Duration(milliseconds: 1));
      await t.pump();
      expect(find.descendant(
        of: find.byKey(const Key('level-result-stars')),
        matching: find.byIcon(Icons.star_rounded),
      ), findsNWidgets(3));
      await t.pump(const Duration(seconds: 4));
      expect(find.byKey(const Key('level-advance-trail')), findsNothing);
      expect(find.byKey(const Key('level-result-open-map')), findsNothing);
      expect(continued, 0);
      await t.tap(find.byKey(const Key('level-result-next')));
      expect(continued, 1);
      expect(ladder.lastUnlock?.to, 2);
    },
  );

  testWidgets(
    'an explicit result ladder ignores another game at the same level',
    (t) async {
      LevelResult.effects = false;
      LevelLadder.newScreen();
      final actual = LevelLadder(gameId: 'actual', store: MemoryLevelStore());
      final background = LevelLadder(
        gameId: 'background',
        store: MemoryLevelStore(),
      );
      await t.runAsync(actual.load);
      await t.runAsync(background.load);
      var next = 0;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LevelResult.adapt(
              LevelOutcomeAdapter(
                passed: true,
                playedLevel: 1,
                advanceLadder: actual,
                waitForWin: true,
                playNext: () => next++,
              ),
            ),
          ),
        ),
      );
      await t.runAsync(() => background.win(report: false));
      await t.pump();
      await t.pump(const Duration(seconds: 4));
      expect(next, 0);
      expect(find.byKey(const Key('level-result-countdown')), findsNothing);
      await t.runAsync(() => actual.win(report: false));
      await t.pump();
      expect(find.byKey(const Key('level-result-countdown')), findsOneWidget);
      await t.pump(const Duration(milliseconds: 1550));
      expect(next, 1);
    },
  );

  testWidgets('a shell pause holds the victory countdown, then resumes once', (
    t,
  ) async {
    final log = await pump(t, passed: true);
    await t.pump(const Duration(milliseconds: 500));
    final release = holdGame();
    addTearDown(release);
    await t.pump(const Duration(seconds: 3));
    expect(log, isEmpty);
    release();
    await t.pump();
    await t.pump(const Duration(milliseconds: 1100));
    expect(log, ['next']);
  });

  testWidgets(
    'unavailable next level keeps the victory and leaves settings usable',
    (t) async {
      final calls = <String>[];
      Future<void> show({required bool available}) => t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LevelResult(
              passed: true,
              level: 3,
              score: '10 / 10',
              onNext: available ? () => calls.add('next') : null,
              nextUnavailable: available
                  ? null
                  : (message: 'No material', detail: '21.11'),
              onSettings: () => calls.add('settings'),
            ),
          ),
        ),
      );
      await show(available: true);
      await t.tap(find.byKey(const Key('level-result-next')));
      expect(calls, ['next']);
      // The game rechecked its queue on tap and found it empty.
      await show(available: false);
      expect(
        find.text(L.t('levelDone').replaceAll('{n}', '3')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('level-result-next')), findsNothing);
      expect(find.byKey(const Key('level-result-countdown')), findsNothing);
      expect(find.text('No material'), findsOneWidget);
      expect(find.text('21.11'), findsOneWidget);
      await t.tap(find.byKey(const Key('level-result-score')));
      await t.pump(const Duration(seconds: 3));
      expect(calls, ['next']);
      await t.tap(find.byKey(const Key('level-result-settings')));
      expect(calls, ['next', 'settings']);
    },
  );

  testWidgets(
    'Aurora: unavailable next level fits a narrow screen with large text',
    (t) async {
      LevelResult.effects = false;
      await t.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => t.binding.setSurfaceSize(null));
      var settings = 0;
      await t.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(1.5)),
            child: AuroraFrame(theme: Theme.of(context), child: child!),
          ),
          home: Scaffold(
            body: LevelResult(
              passed: true,
              level: 3,
              score: '10 / 10',
              nextUnavailable: (message: L.t('srsAllDone'), detail: '21.11'),
              onSettings: () => settings++,
            ),
          ),
        ),
      );
      expect(find.byKey(const Key('game-result')), findsOneWidget);
      expect(find.byKey(const Key('level-result-next')), findsNothing);
      expect(find.byKey(const Key('level-result-countdown')), findsNothing);
      final button = find.byKey(const Key('level-result-settings'));
      await t.ensureVisible(button);
      await t.pumpAndSettle();
      await t.tap(button);
      expect(settings, 1);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'незачётный итог показывает кубок без салюта, у провала кубка нет',
    (t) async {
      await pump(t, passed: true);
      expect(find.byKey(const Key('level-result-trophy')), findsOneWidget);
      expect(find.byType(VictorySparks), findsNothing);
      await t.pump(const Duration(milliseconds: 1200));
      await pump(t, passed: false);
      await t.pump();
      expect(find.byType(VictorySparks), findsNothing);
    },
  );

  testWidgets(
    '«Уменьшить движение» и доступная навигация оставляют статичный кубок',
    (t) async {
      for (final still in [true, false]) {
        await t.pumpWidget(const SizedBox());
        final log = await pump(t, passed: true, still: still, accessible: !still);
        expect(find.byKey(const ValueKey('reward-lottie')), findsNothing);
        expect(find.byKey(const Key('level-result-trophy')), findsOneWidget);
        expect(find.byWidgetPredicate((w) => w is GameWidget), findsNothing);
        await t.pump(const Duration(milliseconds: 1600));
        expect(log, ['next']);
      }
    },
  );

  testWidgets(
    '🔴 звёзды дорисовываются, когда игра засчитала победу ПОСЛЕ открытия итога, и берутся у выигравшей лестницы, а не у последней загруженной («Шульте»)',
    (t) async {
      LevelLadder.newScreen();
      final ladder = LevelLadder(
        gameId: 'probe_stars',
        store: MemoryLevelStore(),
      );
      await t.runAsync(ladder.load);
      // Вторая лестница на том же экране загружена ПОСЛЕ (как «Серия» у «Шульте») — current теперь она.
      await t.runAsync(
        LevelLadder(gameId: 'probe_series', store: MemoryLevelStore()).load,
      );
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LevelResult(passed: true, level: 1, onNext: () {}),
          ),
        ),
      );
      await t.pump();
      expect(
        find.byKey(const Key('level-result-stars')),
        findsNothing,
        reason: 'победа ещё не засчитана',
      );
      await t.runAsync(() => ladder.win(errors: 0, report: false));
      await t.pump();
      expect(
        find.descendant(
          of: find.byKey(const Key('level-result-stars')),
          matching: find.byIcon(Icons.star_rounded),
        ),
        findsNWidgets(3),
        reason: '0 ошибок — три звезды этой партии',
      );
      LevelResult.autoAdvance = false;
    },
  );
}
