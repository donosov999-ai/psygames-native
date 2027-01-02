import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/authored_trails/registry.dart';
import 'package:psygames_flutter/games/hidden_character/model.dart' as hidden;
import 'package:psygames_flutter/games/kids_find/model.dart' as kids;
import 'package:psygames_flutter/games/mahjong/model.dart' as mahjong;
import 'package:psygames_flutter/games/mahjong/screen.dart' show MahjongBoard;
import 'package:psygames_flutter/games/monster_traits/model.dart' as monsters;
import 'package:psygames_flutter/games/object_tracker/circle.dart';
import 'package:psygames_flutter/games/proofreading/model.dart' as proof;
import 'package:psygames_flutter/games/search_trail/plan.dart' as search;
import 'package:psygames_flutter/games/sdmt/model.dart' as sdmt;
import 'package:psygames_flutter/games/submarines/model.dart' as sea;
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/seeded_random.dart';
import 'package:psygames_flutter/shell/trail_checkpoint.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/game_clock_fake.dart';
import 'support/tracker_play.dart';

const _search = HubTrailKind.search;
const _profile = 'nzt48';
Finder _key(String key) => find.byKey(ValueKey(key));

class _MahjongLayoutsBundle extends CachingAssetBundle {
  @override
  Future<String> loadString(String key, {bool cache = true}) =>
      key == 'assets/levels/mahjong_layouts.json'
          ? Future.value(File(key).readAsStringSync())
          : rootBundle.loadString(key, cache: cache);

  @override
  Future<ByteData> load(String key) => rootBundle.load(key);
}

class _GuestRun {
  _GuestRun(this.t, this.route, this.personalGame, {this.level = 1});

  final WidgetTester t;
  final String route, personalGame;
  final int level;
  final navigator = GlobalKey<NavigatorState>();
  late search.Step current;
  late SharedState state;
  late TrailCheckpoint checkpoint;
  late String personalKey;

  Future<void> mount() async {
    useFakeGameClock(t);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    final effects = LevelResult.effects;
    LevelResult.effects = false;
    addTearDown(() {
      GamePreset.clear();
      LevelResult.effects = effects;
    });
    await L.load('ru');
    final plan = search.readTrail(File(search.trailAsset).readAsStringSync());
    current = plan.firstWhere(
      (row) => row.route == route && row.gameLevel == level,
    );
    personalKey = SharedState.levelKey(personalGame, _profile);
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': _profile,
      personalKey: '3',
      if (route == '/games/mahjong')
        for (final rule in ['layers2', 'layers3', 'layers4', 'layers5', 'hidden', 'timelimit'])
          LevelRules.seenKey('mahjong', rule): '1',
      AuthoredTrailProgress.key(_profile, _search.host): jsonEncode({
        for (final row in plan.takeWhile((row) => row.taskId != current.taskId))
          row.taskId: 3,
      }),
    });
    state = await SharedState.open();
    checkpoint = TrailCheckpoint.forTask(
      state,
      profile: _profile,
      host: _search.host,
      id: current.taskId,
    );
    await t.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: _search.screen(state),
        builder: route == '/games/mahjong'
            ? (_, child) => DefaultAssetBundle(
                bundle: _MahjongLayoutsBundle(), child: child!,
              )
            : null,
      ),
    );
    await ready(_key('hub-trail-preview-task-${current.taskId}'));
    await t.pumpAndSettle();
  }

  Future<void> ready(Finder target) async {
    await t.runAsync(() async {
      for (var tries = 0; tries < 70 && target.evaluate().isEmpty; tries++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await t.pump(const Duration(milliseconds: 25));
      }
    });
    expect(target, findsOneWidget);
  }

  Future<void> tap(String key) async {
    await t.tap(_key(key));
    await t.pump();
  }

  Future<void> start(String gameMarker) async {
    await ready(_key('authored-trail-start'));
    expect(_key('authored-trail-start').hitTestable(), findsOneWidget);
    await tap('authored-trail-start');
    await ready(_key(gameMarker));
    await t.pump(const Duration(milliseconds: 350));
    expect(GamePreset.str('trailTask'), current.taskId);
  }

  Future<void> reopen(String gameMarker) async {
    navigator.currentState!.pop();
    await t.pumpAndSettle();
    await ready(_key('hub-trail-preview-task-${current.taskId}'));
    await start(gameMarker);
  }

  Future<void> expectVictory() async {
    bool? won() {
      final result =
          find.byType(LevelResult).evaluate().firstOrNull?.widget
              as LevelResult?;
      return result?.report?.goalMet ?? (result?.passed == true ? true : null);
    }

    for (var tries = 0; tries < 20 && won() == null; tries++) {
      await t.pump(const Duration(milliseconds: 25));
    }
    expect(won(), isTrue);
    bool credited() => AuthoredTrailProgress.read(
      state,
      _profile,
      _search.host,
    ).containsKey(current.taskId);
    for (var frame = 0; frame < 60 && !credited(); frame++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(credited(), isTrue);
    expect(checkpoint.read(), isNull);
    expect(state.get(personalKey), '3');
  }
}

void main() {
  testWidgets('Proofreading restores its found targets, spent hint, and time', (
    t,
  ) async {
    final game = _GuestRun(t, '/games/proofreading', 'proofreading');
    await game.mount();
    final board = proof.ProofGame(
      level: 1,
      fixedAlphabet: 'ABCDEFGHIJKLMNOPQRSTUVWXYZ',
      rnd: TrailSeededRandom(game.current.taskId),
    )..begin();
    final targets = board.grid.targetIndices.toList()..sort();
    await game.start('proof-cell-0');
    await game.tap('proof-cell-${targets.first}');
    await game.tap('proof-hint');
    await game.reopen('proof-cell-0');
    expect(game.checkpoint.read()!['found'], [targets.first]);
    expect(game.checkpoint.read()!['hints'], 1);
    expect(game.checkpoint.read()!['hintCell'], targets[1]);
    for (final i in targets.skip(1)) {
      await game.tap('proof-cell-$i');
    }
    await game.expectVictory();
  });

  testWidgets(
    'Object tracking resumes positions and motion time before selection',
    (t) async {
      final game = _GuestRun(t, '/games/object-tracker', 'object_tracker');
      await game.mount();
      await game.start('поехали');
      await game.tap('tracker-gentle-action');
      await game.tap('поехали');
      await game.tap('шаг');
      await game.tap('шаг');
      final before = game.checkpoint.read()!;
      expect(before['timeMs'], 500);
      await game.reopen('шаг');
      final restored = game.checkpoint.read()!;
      expect(restored['timeMs'], before['timeMs']);
      expect(restored['objects'], before['objects']);
      for (var k = 0; k < trackerCirclesToWin; k++) {
        // Пошаговый режим ждёт нажатия и перед вторым кругом.
        if (_key('поехали').evaluate().isNotEmpty) await game.tap('поехали');
        while (_key('шаг').evaluate().isNotEmpty) {
          await game.tap('шаг');
        }
        final circle = TrackerCircle.deal(game.current.taskId, 1, k);
        for (final i in trackerPicks(circle, right: true)) {
          await game.tap('шарик$i');
        }
        if (k == 0) {
          // Вышел, увидев ответ, — вернулся к следующему кругу, взятый не потерян.
          await game.reopen('поехали');
          expect(game.checkpoint.read()!['circle'], 1);
          expect((game.checkpoint.read()!['sum'] as List).first, 1);
        }
      }
      await t.pump(const Duration(milliseconds: 1300));
      await game.expectVictory();
    },
  );

  testWidgets('Mahjong restores the matched pair and its actual Undo history', (
    t,
  ) async {
    final game = _GuestRun(t, '/games/mahjong', 'mahjong');
    await game.mount();
    final data = File('assets/levels/mahjong_layouts.json').readAsStringSync();
    final layout = mahjong.MahjongLayouts.fromJson(data).forLevel(1);
    final board = mahjong.dealSolvable(
      layout!.places,
      36,
      rnd: TrailSeededRandom(game.current.taskId).nextDouble,
    );
    await game.start('плитка0');
    for (final i in board.peelOrder.first) {
      await game.tap('плитка$i');
    }
    expect(game.checkpoint.read()!['matched'], 1);
    await game.reopen('плитка${board.peelOrder[1][0]}');
    expect(game.checkpoint.read()!['matched'], 1);
    expect(game.checkpoint.read()!['trailHistory'] as List, hasLength(1));
    await game.tap('mahjong-undo');
    expect(game.checkpoint.read()!['matched'], 0);
    for (final pair in board.peelOrder) {
      for (final i in pair) {
        await game.tap('плитка$i');
      }
    }
    await game.expectVictory();
  });

  testWidgets('🔴 шаг «Маджонга», начатый на прежней раскладке, доигрывается на ней', (t) async {
    final layouts = mahjong.MahjongLayouts.fromJson(
      File('assets/levels/mahjong_layouts.json').readAsStringSync(),
    );
    const level = 20;
    final former = layouts.formerLevel(level)!;
    expect(layouts.forLevel(level)!.layout.id, isNot(former.layout.id));
    final game = _GuestRun(t, '/games/mahjong', 'mahjong', level: level);
    await game.mount();
    final tiles = mahjong.dealSolvable(
      former.places, 36, rnd: TrailSeededRandom(game.current.taskId).nextDouble,
    ).tiles;
    final rows = [
      for (final x in tiles) {'id': x.id, 'x': x.x, 'y': x.y, 'layer': x.layer, 'symbol': x.symbol},
    ];
    await game.checkpoint.save({
      'level': level, 'tiles': rows, 'pairsTotal': tiles.length ~/ 2, 'matched': 0, 'errors': 0,
      'score': 0, 'shufflesUsed': 0, 'undosUsed': 0, 'elapsed': 30, 'trailVersion': 1,
      'trailTiles': rows, 'trailHistory': <Object?>[], 'trailSelected': null,
    });
    await game.start('плитка0');
    final board = t.widget<MahjongBoard>(find.byType(MahjongBoard));
    expect([for (final x in board.tiles) (x.x, x.y, x.layer, x.symbol)],
        [for (final x in tiles) (x.x, x.y, x.layer, x.symbol)]);
  });

  testWidgets(
    'Find the Odd One restores a solved board without double counting',
    (t) async {
      final game = _GuestRun(t, '/games/kids-find', 'kids_find');
      await game.mount();
      kids.FindBoard boardAt(int n) => kids.FindBoard.deal(
        1,
        TrailSeededRandom('${game.current.taskId}/board/$n'),
      );
      await game.start('kf-board');
      final first = boardAt(0);
      await game.tap('kf-item-${(first.target + 1) % first.items.length}');
      await game.tap('kf-item-${first.target}');
      final before = game.checkpoint.read()!;
      expect(before['phase'], 'right');
      expect(before['errors'], 1);
      await game.reopen('kf-board');
      await t.pump(const Duration(milliseconds: 480));
      expect(game.checkpoint.read()!['board'], 1);
      expect(game.checkpoint.read()!['errors'], 1);
      for (var n = 1; n < kids.findBoards; n++) {
        await game.tap('kf-item-${boardAt(n).target}');
        await t.pump(const Duration(milliseconds: 480));
      }
      await game.expectVictory();
    },
  );

  testWidgets('SDMT resumes the same symbol, count and time before a win', (
    t,
  ) async {
    final game = _GuestRun(t, '/games/sdmt', 'sdmt');
    await game.mount();
    final params = sdmt.levelParams(1);
    final legend = sdmt.buildKeymap(
      params.symbolCount,
      sdmt.createRng('${game.current.taskId}/legend'),
    );
    Future<void> answer(int n) {
      final rnd = sdmt.createRng('${game.current.taskId}/stimulus/$n');
      final digit = legend[(rnd() * legend.length).floor()].digit;
      return game.tap('цифра$digit');
    }

    await game.start('пад');
    await answer(0);
    await answer(1);
    await t.pump(const Duration(seconds: 2));
    await game.reopen('пад');
    expect(game.checkpoint.read()!['hits'], 2);
    expect(
      game.checkpoint.read()!['elapsedMs'] as int,
      greaterThanOrEqualTo(2000),
    );
    for (var n = 2; n < params.targetHits; n++) {
      await answer(n);
    }
    expect(game.checkpoint.read()!['errors'], 0);
    await t.pump(Duration(seconds: params.durationSec + 1));
    await game.expectVictory();
  });

  testWidgets('Sea Battle reopens the same hits and confirms a real victory', (
    t,
  ) async {
    final game = _GuestRun(t, '/games/submarines', 'submarines');
    await game.mount();
    final board = sea.SubBoard.deal(1, TrailSeededRandom(game.current.taskId));
    final cells = board.sea.ships.values.expand((ship) => ship).toList();
    final (row, col) = cells.first;
    await game.start('sub-board');
    await game.tap('sub-cell-$row-$col');
    expect(_key('sub-hit-$row-$col'), findsOneWidget);
    await game.reopen('sub-board');
    expect(_key('sub-hit-$row-$col'), findsOneWidget);
    for (final (row, col) in cells.skip(1)) {
      await game.tap('sub-cell-$row-$col');
    }
    await game.expectVictory();
  });

  testWidgets('Monster traits keeps the chosen card and time before grading', (
    t,
  ) async {
    final game = _GuestRun(
      t,
      '/games/monster-traits',
      'monster_traits',
      level: 12,
    );
    await game.mount();
    final round = monsters.TraitRound.deal(
      12,
      TrailSeededRandom(game.current.taskId),
    );
    final first = round.target.first;
    await game.start('mt-card-0');
    await t.pump(const Duration(seconds: 2));
    await game.tap('mt-card-$first');
    final before = game.checkpoint.read()!;
    expect(before['selected'], [first]);
    final left = before['seconds'] as int;
    expect(left, lessThan(monsters.traitLevelFor(12).seconds!));
    await game.reopen('mt-card-0');
    final restored = game.checkpoint.read()!;
    expect(restored['selected'], [first]);
    expect(restored['seconds'] as int, lessThanOrEqualTo(left));
    for (final candidate in round.target.skip(1)) {
      await game.tap('mt-card-$candidate');
    }
    await game.expectVictory();
  });

  testWidgets(
    'Missing monsters restores a partial study timer and selected answers',
    (t) async {
      final game = _GuestRun(
        t,
        '/games/monster-traits?mode=missing',
        monsters.missingLadderKey,
      );
      await game.mount();
      final studyMs = monsters.missingLevelFor(1).studyMs;
      await game.start('mm-study');
      await t.pump(const Duration(milliseconds: 1250));
      await game.reopen('mm-study');
      final left = game.checkpoint.read()!['remainingMs'] as int;
      expect(left, lessThan(studyMs - 1000));
      await t.pump(Duration(milliseconds: left + 50));
      await game.ready(_key('mm-shown'));

      for (var trial = 0; trial < monsters.missingTrials; trial++) {
        if (trial > 0) {
          await t.pump(Duration(milliseconds: studyMs + 30));
          await game.ready(_key('mm-shown'));
        }
        final round = monsters.MissingRound.deal(
          1,
          TrailSeededRandom('${game.current.taskId}/board/$trial'),
        );
        for (final monster in round.goneMonsters) {
          final i = round.options.indexOf(monster);
          await game.tap('mm-option-$i');
          if (trial == 0) {
            await game.reopen('mm-shown');
            expect(game.checkpoint.read()!['picked'], [i]);
          }
        }
        await game.tap('mm-check');
        await t.pump(const Duration(milliseconds: 1150));
      }
      await game.expectVictory();
    },
  );

  testWidgets(
    'Who Is Hidden restores the question, exclusions and selected suspect',
    (t) async {
      final game = _GuestRun(t, '/games/hidden-character', 'hidden_character');
      await game.mount();
      final round = hidden.HiddenRound.deal(
        1,
        TrailSeededRandom(game.current.taskId),
      );
      final feature = round.features.first;
      await game.start('hc-suspect-0');
      await game.tap('hc-ask-${feature.name}');
      final note = t.widget<Text>(_key('hc-note')).data;
      await game.reopen('hc-suspect-0');
      final saved = game.checkpoint.read()!;
      expect(saved['questions'], [hidden.askAbout(feature)]);
      expect(saved['chosen'], isNull);
      expect(t.widget<Text>(_key('hc-note')).data, note);
      expect(_key('hc-ask-${feature.name}'), findsNothing);
      await game.tap('hc-suspect-${round.target}');
      await game.expectVictory();
    },
  );
}
