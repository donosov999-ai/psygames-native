import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/hub_families.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/sudoku/levels.dart';
import 'package:psygames_flutter/games/sudoku/trail_profile.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule_controller.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/trail_settings.dart';

/// Просьба Дениса 01.01.2027: каждая игра раздела стоит в его тропе и выбирается в её настройках.
/// Вторым списком — игры, которых в тропе нет нарочно.
const _trails = <String, (String, Set<String>)>{
  '/games/spatial-hub': ('/games/spatial-trail', {}),
  '/games/sorting-hub': ('/games/sorting-trail', {}),
  // Два курса анаграмм сами — тропы.
  '/games/words-hub': (
    '/games/words-trail',
    {'/games/anagrams?course=native', '/games/anagrams?course=foreign'},
  ),
  // Забег: в обычную тропу забеги не входят.
  '/games/search-hub': ('/games/search-trail', {'/games/search-runner'}),
  '/games/counting-hub': ('/games/counting-trail', {}),
  '/games/attention-conflict': ('/games/attention-trail', {}),
  '/games/span': ('/games/span-trail', {}),
  '/games/chess-hub': ('/games/chess-trail', {}),
};

/// Чемпионатные судоку играются только отдельно.
const _sudokuAlone = {
  '/games/sudoku-linked',
  '/games/sudoku-hex-flower',
  '/games/sudoku-parity-polyomino',
};

void main() {
  late SharedState state;
  setUp(() async {
    TathamEngine.debugLibraryPath = File(
      'build/tatham/${TathamEngine.libraryName}',
    ).absolute.path;
    SharedPreferences.setMockInitialValues({
      'language': 'ru',
      'psygames_active_profile': 'free',
    });
    await L.load('ru');
    state = await SharedState.open();
    LevelTransition.resolve = (url) => HybridApp.native[HybridApp.routeOf(url)];
  });
  tearDown(() {
    TathamEngine.debugLibraryPath = null;
    LevelTransition.resolve = (_) => null;
  });

  for (final MapEntry(key: hub, value: (trail, apart)) in _trails.entries) {
    testWidgets('$trail: в настройках есть каждая игра раздела', (t) async {
      t.view.physicalSize = const Size(402, 874);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(home: HybridApp.native[trail]!(state)));
      final gear = find.byKey(const Key('hub-trail-settings'));
      for (var i = 0; i < 300 && gear.evaluate().isEmpty; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await t.pump(const Duration(milliseconds: 40));
      }
      await t.pumpAndSettle();
      await t.tap(gear);
      await t.pumpAndSettle();
      final rows = await trailSettingsRoutes(t);
      final games = {
        for (final family in familiesOf(hub)) ...family.routes,
      };
      expect(games.difference(rows), apart);
      // Сверх витрины — только режимы, которые выбирают в самой игре.
      final paths = {for (final route in games) Uri.parse(route).path};
      expect(
        rows.difference(games).where((r) => !paths.contains(Uri.parse(r).path)),
        // «Трекер» стоит в «Объёме памяти», а его ступени в «Тропе поиска» остались (02.01.2027).
        hub == '/games/search-hub' ? ['/games/object-tracker'] : isEmpty,
      );
      for (final row in await trailSettingsGames(t)) {
        // Беглость речи и пересказ включает сам игрок.
        final typing =
            '${row.key}'.contains('phonemic-fluency') ||
            '${row.key}'.contains('story-recall');
        expect(row.value, !typing, reason: '${row.key}');
      }
      expect(t.takeException(), isNull);
    });
  }

  // У этих разделов семей нет: сверяем с карточками, которые раздел показывает сверх веб-списка.
  // 02.01.2027 пять новых игр в тропы не попали, а проба семей этого не видела.
  for (final (hub, trail) in [
    ('/games/hearing-hub', '/games/hearing-trail'),
    ('/games/languages-hub', '/games/languages-trail'),
    ('/games/chess-hub', '/games/chess-trail'),
  ]) {
    testWidgets('$trail: новые карточки раздела тоже в настройках', (t) async {
      final screen = HybridApp.native[hub]!(state) as HubScreen;
      final extra = {
        for (final card in screen.additionalCards)
          if (!RegExp(r'-(trail|hub|3d|runner)$').hasMatch(card.route)) card.route,
      };
      expect(extra, isNotEmpty, reason: hub);
      t.view.physicalSize = const Size(402, 874);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(home: HybridApp.native[trail]!(state)));
      final gear = find.byKey(const Key('hub-trail-settings'));
      for (var i = 0; i < 300 && gear.evaluate().isEmpty; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await t.pump(const Duration(milliseconds: 40));
      }
      await t.pumpAndSettle();
      await t.tap(gear);
      await t.pumpAndSettle();
      expect(extra.difference(await trailSettingsRoutes(t)), isEmpty);
    });
  }

  testWidgets('«Тропа судоку»: своя строка у каждой игры, кроме трёх чемпионатных', (t) async {
    final levels = (await t.runAsync(SudokuLevels.load))!;
    final profile = (await t.runAsync(() => openSudokuTrail(state, levels)))!;
    final rows = {
      for (final game in profile.roster.games)
        for (final mode in profile.roster.modes[game.id] ?? [game]) mode.id,
    };
    final games = {
      for (final family in familiesOf('/games/sudoku-hub')) ...family.routes,
    };
    expect(games.difference(rows), _sudokuAlone);
    expect(profile.canConfigure, isTrue);
  });

  group('режим внутри игры выключается отдельно', () {
    const tasks = ['a/1', 'b/1', 'a+/1', 'b/2', 'a/2', 'a+/2'];
    String mode(String id) => id.split('/').first;
    TrailProfileScheduleController<String> open() =>
        TrailProfileScheduleController(
          store: TrailProfileScheduleStore(state, hub: 'probe'),
          profile: state.activeProfile,
          catalog: tasks,
          idOf: (id) => id,
          gameOf: (id) => mode(id)[0],
          modeOf: mode,
          games: const [(id: 'a', label: 'А'), (id: 'b', label: 'Б')],
          modes: const <String, List<TrailSettingsGame>>{
            'a': [(id: 'a', label: 'А'), (id: 'a+', label: 'А+')],
          },
          defaultGames: const ['a', 'b'],
        );

    test('его ступени уходят, остальные стоят как стояли, выбор переживает перезапуск', () async {
      final schedule = open();
      // За круг — каждая строка настроек по разу, семьи чередуются.
      expect(schedule.route, ['a/1', 'b/1', 'a+/1', 'a/2', 'b/2', 'a+/2']);
      await schedule.apply(
        schedule.saved.withChoices(
          selectedGames: const ['a', 'b'],
          offModes: const ['a+'],
          levelsPerGame: null,
        ),
      );
      expect(schedule.route, ['a/1', 'b/1', 'a/2', 'b/2']);
      expect(schedule.isEnabledTask('a+/1'), isFalse);
      expect(schedule.isEnabledTask('a/2'), isTrue);
      expect(open().route, ['a/1', 'b/1', 'a/2', 'b/2']);
    });

    test('прежние настройки без этого списка читаются как раньше', () async {
      final schedule = open();
      await schedule.apply(
        schedule.saved.withChoices(
          selectedGames: const ['a'],
          levelsPerGame: null,
        ),
      );
      expect(state.snapshot().values.join(), isNot(contains('"off"')));
      expect(open().route, ['a/1', 'a+/1', 'a/2', 'a+/2']);
    });
  });
}
