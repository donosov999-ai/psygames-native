import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/one_map.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/puzzles/shikaku_course.dart';
import 'package:psygames_flutter/games/puzzles/size_ladder.dart';
import 'package:psygames_flutter/shell/favorites.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Одна карта уровней вместо «Полегче» и «Карты уровней» (Денис, 24.12.2026).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final library = File('build/tatham/libtatham.dylib').absolute;
  final enabled = library.existsSync();
  final maps = <String, (List<PuzzleStep>, List<PuzzleMapStep>)>{};

  setUpAll(() async {
    await PuzzleModes.load();
    final engine = enabled ? TathamEngine.openPlatform(path: library.path) : null;
    for (final mode in PuzzleModes.all.values) {
      final name = mode.engineName;
      if (puzzleSizeLadder(name).isEmpty) continue;
      final main = mode.steps.isNotEmpty
          ? mode.steps
          : engine == null
          ? const <PuzzleStep>[]
          : resolveSteps(mode, engine, engine.indexOf(name));
      if (main.isNotEmpty) maps[name] = (main, puzzleOneMap(name, main));
    }
  });

  Future<PuzzleMapStore> store(String mode, Map<String, String> saved) async {
    final key = PuzzleModes.all[mode]!.levelKey;
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
      for (final e in saved.entries) 'psygames_$key${e.key}': e.value,
    });
    return PuzzleMapStore(
      await SharedState.open(), PuzzleModes.all[mode]!, maps[mode]!.$2,
    );
  }

  test('every board of both tracks stands on the map once, in its own order', () {
    expect(maps, hasLength(enabled ? 16 : 8));
    maps.forEach((mode, pair) {
      final (main, map) = pair;
      final sizes = puzzleSizeLadder(mode);
      final own = [for (final e in map) if (e.size) e.level];
      expect(own, [for (var i = 1; i <= sizes.length; i++) i], reason: mode);
      final regular = [
        for (final e in map) if (!e.size) e.level else ?e.twin,
      ];
      final added = mode == 'Rectangles' ? shikakuCourse.length : 0;
      expect(regular, [for (var i = 1; i <= main.length + added; i++) i], reason: mode);
      if (added > 0) {
        expect(map.skip(map.length - added).map((e) => e.step.templateKey),
            shikakuCourse.map((board) => board.id));
      }
      final boards = [for (final e in map) (e.step.templateKey, e.step.seed)];
      expect(boards.toSet(), hasLength(boards.length), reason: mode);
      // Карта начинается с самого маленького поля.
      expect(map.first.size, isTrue, reason: mode);
    });
  });

  test('every old level opens the same board, in all puzzles', () async {
    for (final MapEntry(key: mode, value: (main, map)) in maps.entries) {
      for (var level = 1; level <= main.length; level++) {
        final s = await store(mode, {'_level___shared__': '$level'});
        final at = (await s.readInt('x.level'))!;
        expect(map[at - 1].size ? map[at - 1].twin : map[at - 1].level, level,
            reason: '$mode regular $level');
        expect(await s.readInt('x.best'), greaterThanOrEqualTo(at));
      }
      for (var level = 1; level <= puzzleSizeLadder(mode).length; level++) {
        final s = await store(mode, {
          '_level___shared__': '1',
          '_sizes_level___shared__': '$level',
          '_size_track_nzt48': '1',
        });
        final at = (await s.readInt('x.level'))!;
        expect((map[at - 1].size, map[at - 1].level), (true, level),
            reason: '$mode easy $level');
      }
    }
  });

  test('stars of both tracks are kept, the better one wins on a shared board', () async {
    // Towers: 4de(оба) 5de(оба) 5dh 6de 6dh …
    final s = await store('Towers', {
      '_stars___shared__': '{"1":1,"3":2,"4":3}',
      '_sizes_stars___shared__': '{"1":3,"3":1}',
    });
    expect(await s.readStars('x'), {1: 3, 3: 2, 4: 1, 5: 3});
    final old = await store('Towers', {'_stars___shared__': '{"1":3,"2":2}'});
    expect(await old.readStars('x'), {1: 3, 2: 2}, reason: 'обычная дорожка без лёгкой');
  });

  // Небоскрёбы: вторая доска прежней карты есть в обеих дорожках, третья — только в обычной.
  for (final (level, params) in [(2, '5de'), (3, '5dh')]) {
    testWidgets('an unfinished board of old level $level is continued', skip: !enabled, (t) async {
      await L.load('ru');
      final engine = TathamEngine.openPlatform(path: library.path);
      expect(engine.start(engine.indexOf('Towers'), params, 77), isTrue);
      final saved = engine.saveGame()!;
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        'psygames_puzzles_towers_level___shared__': '$level',
        'psygames_puzzles_towers_stars___shared__': '{"1":3}',
      });
      final state = await SharedState.open();
      await ResumeStore(state, 'puzzles_native_puzzles_towers', 1, profile: 'nzt48')
          .save({'scope': 'level:$level', 'snapshot': saved, 'elapsedMs': 5000});
      LevelLadder.newScreen();
      GamePreset.set(const {'auto': '1'});
      addTearDown(GamePreset.clear);
      await t.runAsync(() async {
        await t.pumpWidget(MaterialApp(
          home: PuzzlesScreen(state: state, mode: 'Towers', libraryPath: library.path),
        ));
        for (var i = 0; i < 60; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await t.pump(const Duration(milliseconds: 20));
        }
      });
      expect(LevelLadder.current!.level, level);
      expect(PuzzlesScreen.debugEngine!.saveGame(), saved);
      await t.pumpWidget(const SizedBox());
    });
  }

  test('a walk writes both tracks and never lowers what was reached', () async {
    final s = await store('Towers', {
      '_level___shared__': '7',
      '_best___shared__': '9',
      '_stars___shared__': '{"1":3}',
    });
    final best = (await s.readInt('x.best'))!;
    for (var level = 1; level <= s.map.length; level++) {
      await s.writeInt('x.level', level);
      await s.writeInt('x.best', best > level ? best : level);
      expect(await s.readInt('x.level'), level);
      expect(await s.readInt('x.best'), best > level ? best : level);
    }
    final low = await store('Towers', {'_level___shared__': '7', '_best___shared__': '9'});
    await low.writeInt('x.level', 1);
    expect(await low.readInt('x.level'), 1);
    expect(await low.readInt('x.best'), best);
    expect(low.state.get('psygames_puzzles_towers_best___shared__'), '9');
  });

  test('a level without saved best still counts as reached after going down', () async {
    final s = await store('Towers', {'_level___shared__': '7'});
    final best = await s.readInt('x.best');
    await s.writeInt('x.level', 1);
    await s.writeInt('x.level', 3); // обычная дорожка, ниже прежней седьмой
    expect(await s.readInt('x.best'), best);
  });

  test('a win on a shared board is seen by both old readers', () async {
    final s = await store('Towers', {'_stars___shared__': '{"5":2}'});
    await s.writeStars('x', {...await s.readStars('x'), 1: 3});
    expect(s.state.get('psygames_puzzles_towers_stars___shared__'), '{"5":2,"1":3}');
    expect(s.state.get('psygames_puzzles_towers_sizes_stars___shared__'), '{"1":3}');
  });

  test('a fresh player has no level yet and starts from the smallest board', () async {
    final s = await store('Towers', const {});
    expect(await s.readInt('x.level'), isNull);
    expect(await s.readInt('x.best'), isNull);
    expect(await s.readStars('x'), isEmpty);
  });

  test('favourites saved with the old track stay one favourite', () async {
    SharedPreferences.setMockInitialValues({
      FavoritesStore.key:
          '[{"route":"/games/puzzles","params":{"mode":"Towers","puzzleSizeLadder":"1"},"addedAt":2},'
          '{"route":"/games/puzzles","params":{"mode":"Towers"},"addedAt":1}]',
    });
    final favourites = FavoritesStore(await SharedState.open());
    expect(favourites.load(), hasLength(1));
    expect(favourites.contains('/games/puzzles', {'mode': 'Towers'}), isTrue);
  });
}
