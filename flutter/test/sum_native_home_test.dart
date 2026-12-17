import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/counter/screen.dart';
import 'package:psygames_flutter/games/number_bonds/screen.dart';
import 'package:psygames_flutter/games/sum_mixed/route.dart';
import 'package:psygames_flutter/games/sum_mixed/screen.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_hud.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/game_time_strip.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _modes = [
  ('/games/counter', 'counter', 'suiteModeSpeed'),
  ('/games/number-bonds', 'number_bonds', 'suiteModeComposition'),
  (sumMixedRoute, 'sum_mixed', 'suiteModeMixed'),
];

Widget _game(String route, SharedState state, double Function() draw) =>
    switch (route) {
      '/games/counter' => CounterScreen(state: state, rnd: draw),
      '/games/number-bonds' => NumberBondsScreen(state: state, rnd: draw),
      sumMixedRoute => SumMixedScreen(state: state, rnd: draw),
      _ => throw ArgumentError.value(route),
    };

Future<void> _waitFor(WidgetTester t, Finder f) async {
  await t.runAsync(() async {
    for (var i = 0; i < 80 && f.evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 25));
      await Future<void>.delayed(const Duration(milliseconds: 12));
    }
  });
  expect(f, findsOneWidget);
}

void main() {
  setUpAll(() => L.load('ru'));
  tearDown(GamePreset.clear);
  late SharedState state;

  setUp(() async {
    LevelLadder.newScreen();
    SharedPreferences.setMockInitialValues({
      'language': 'ru',
      'psygames_active_profile': 'nzt48',
      for (final (index, (_, id, _)) in _modes.indexed) ...{
        'psygames_${id}_level_nzt48': '4',
        'psygames_${id}_stars_nzt48': '{"1":${index + 1}}',
      },
    });
    state = await SharedState.open();
  });

  for (final (index, (route, id, label)) in _modes.indexed) {
    testWidgets('$id: real-field preview never starts a live deal', (
      t,
    ) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      GamePreset.set({...HybridApp.queryOf(route), 'hubModePicked': '1'});
      var draws = 0;
      final game = _game(route, state, () => ((++draws * 19) % 97) / 97);
      expect(
        HybridApp.native[HybridApp.routeOf(route)]!(state).runtimeType,
        game.runtimeType,
      );
      final before = state.snapshot();
      await t.pumpWidget(MaterialApp(home: game));
      final start = find.byKey(const Key('game-start'));
      final preview = find.byType(GameSetupPreview);
      final trail = find.byType(LevelSetupTrail);
      await _waitFor(
        t,
        find.byWidgetPredicate(
          (w) => w is LevelSetupTrail && w.stars[1] == index + 1,
        ),
      );
      expect(t.getRect(preview).bottom, lessThan(t.getRect(trail).top));
      expect(t.widget<LevelSetupTrail>(trail).current, 4);
      expect(t.widget<LevelSetupTrail>(trail).stars, {1: index + 1});
      expect(find.text(L.t(label)), findsOneWidget);
      Finder sample(int level) => find.byKey(ValueKey('${id.replaceAll('_', '-')}-preview-$level'));
      expect(sample(4), findsOneWidget);
      if (id == 'counter') {
        expect(t.widget<CounterField>(find.byType(CounterField)).numbers, hasLength(16));
      }
      await t.tapAt(t.getCenter(sample(4)));
      await t.pump(const Duration(seconds: 16));
      expect(find.byKey(const Key('game-time-strip')), findsNothing);
      final summary = find.byKey(const Key('counting-setup-level-rules'));
      final previous = t.widget<Text>(summary).data;
      final startRect = t.getRect(start);
      await t.drag(
        find.byKey(const Key('setup-level-trail')),
        const Offset(300, 0),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('level-node-1')).hitTestable());
      await t.pumpAndSettle();
      expect(t.widget<LevelSetupTrail>(trail).current, 1);
      expect(t.widget<Text>(summary).data, isNot(previous));
      expect(sample(4), findsNothing);
      expect(sample(1), findsOneWidget);
      if (id == 'counter') {
        expect(t.widget<CounterField>(find.byType(CounterField)).numbers, hasLength(9));
      }
      await t.drag(find.byType(Scrollable).first, const Offset(0, -180));
      await t.pumpAndSettle();
      expect(t.getRect(start), startRect);
      expect(start.hitTestable(), findsOneWidget);
      expect(draws, 0);
      expect(state.snapshot(), before);
      await t.tap(start);
      await t.pump();
      expect(preview, findsNothing);
      expect(start, findsNothing);
      expect(draws, greaterThan(0));
      final shell = t.widget<GameShell>(find.byType(GameShell));
      expect(shell.hud.firstWhere((h) => h.label == L.t('level')).value, '1');
      expect(state.get('psygames_${id}_level_nzt48'), '4');
    });

    for (final (kind, params) in [
      ('quick', {'auto': '1', 'hubModePicked': '1'}),
      ('workout', {'wu': '1'}),
      ('transit', {'ladderGame': 'probe', 'lvl': '2'}),
    ]) {
      testWidgets('$id: $kind launch bypasses the setup', (t) async {
        GamePreset.set({...HybridApp.queryOf(route), ...params});
        var draws = 0;
        await t.pumpWidget(
          MaterialApp(
            home: _game(route, state, () => ((++draws * 19) % 97) / 97),
          ),
        );
        await _waitFor(t, find.byType(GameShell));
        expect(draws, greaterThan(0));
        expect(find.byType(GameSetupPreview), findsNothing);
        expect(find.byKey(const Key('game-start')), findsNothing);
        final shell = t.widget<GameShell>(find.byType(GameShell));
        expect(
          shell.hud.firstWhere((h) => h.label == L.t('level')).value,
          kind == 'transit' ? '2' : '4',
        );
        expect(state.get('psygames_${id}_level_nzt48'), '4');
      });
    }
  }

  for (final (route, id, _) in _modes) {
    for (final workout in [false, true]) {
      testWidgets('$id: time strip follows the round (workout: $workout)', (
        t,
      ) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(320, 568);
        addTearDown(t.view.reset);
        GamePreset.set({...HybridApp.queryOf(route), if (workout) 'wu': '1'});
        var draws = 0;
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              brightness: workout ? Brightness.dark : Brightness.light,
            ),
            home: _game(route, state, () => ((++draws * 19) % 97) / 97),
          ),
        );
        final strip = find.byKey(const Key('game-time-strip'));
        final start = find.byKey(const Key('game-start'));
        await _waitFor(t, find.byType(GameShell));
        if (!workout) {
          expect(strip, findsNothing);
          await t.tap(start.hitTestable());
          await t.pump();
        }
        if (route == sumMixedRoute) {
          expect(strip, findsNothing, reason: 'rule banner is not timed play');
          await t.pump(const Duration(milliseconds: 1400));
        }
        expect(strip, findsOneWidget);
        final bounds = t.getRect(strip);
        expect(bounds.top, t.getRect(find.byType(GameHud)).bottom);
        expect(
          bounds.bottom,
          t.getRect(find.byKey(const Key('game-field'))).top,
        );
        expect(
          find.descendant(of: strip, matching: find.byType(Text)),
          findsNothing,
        );
        GameTimeProgress progress() => t.widget<GameTimeStrip>(strip).progress;
        final startTime = progress().elapsedMs;
        await t.pump(const Duration(milliseconds: 300));
        expect(progress().elapsedMs, startTime + 300);
        final release = holdGame();
        addTearDown(release);
        final beforePause = progress().elapsedMs;
        await t.pump(const Duration(seconds: 2));
        expect(progress().elapsedMs, beforePause);
        release();
        await t.pump(const Duration(milliseconds: 300));
        expect(progress().elapsedMs, beforePause + 300);
        expect(t.getRect(strip), bounds);
        expect(t.takeException(), isNull);
      });
    }
  }

  testWidgets('a large preview fits all 81 speed cells on a narrow phone', (t) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(312, 568);
    addTearDown(t.view.reset);
    await state.set(SharedState.levelKey('counter', state.activeProfile), '60');
    await t.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.4)),
        child: child!,
      ),
      home: CounterScreen(state: state),
    ));
    final preview = find.byKey(const Key('counter-preview-60'));
    await _waitFor(t, preview);
    final frame = t.getRect(preview);
    final all = List.generate(81, (i) => t.getRect(find.byKey(Key('cell$i'))));
    final rows = all.map((rect) => rect.top).toSet();
    expect(rows, hasLength(9));
    for (final row in rows) {
      expect(all.where((rect) => rect.top == row), hasLength(9));
    }
    for (final cell in all) {
      expect(frame.contains(cell.center), isTrue);
      expect(cell.bottom, lessThan(frame.bottom));
    }
    expect(t.takeException(), isNull);
  });
}
