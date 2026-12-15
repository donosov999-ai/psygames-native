import 'package:bishop/bishop.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:psygames_flutter/games/chess_trail/source.dart';
import 'package:psygames_flutter/games/chess_blind/game.dart';
import 'package:psygames_flutter/games/chess_blind/positions.dart';
import 'package:psygames_flutter/games/find_move/corpus.dart';
import 'package:psygames_flutter/games/find_move/game.dart';
import 'package:psygames_flutter/games/knights_queens/game.dart';
import 'package:psygames_flutter/games/knights_queens/ladder.dart';
import 'package:psygames_flutter/games/scholars_mate/check.dart';
import 'package:psygames_flutter/games/scholars_mate/deck.dart';
import 'package:psygames_flutter/games/scholars_mate/game.dart';
import 'package:psygames_flutter/games/solitaire_chess/ladder.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail_checkpoint.dart';

String read(String name) => File('assets/$name').readAsStringSync();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ChessTrailSource source;
  late List<ChessTrailRound> rounds;
  late Set<String> routes;

  List<ChessTrailRound> build() => [
    for (
      var level = 1;
      level <=
          ChessTrailTrack.values
              .map((track) => track.levels)
              .reduce((a, b) => a > b ? a : b);
      level++
    )
      for (final track in ChessTrailTrack.values)
        if (level <= track.levels) source.round(track, level),
  ];

  setUpAll(() {
    final hubs = jsonDecode(read('hubs.json')) as Map;
    final chess = (hubs['hubs'] as Map)['/games/chess-hub'] as List;
    routes = {for (final card in chess) card['route'] as String};
    source = ChessTrailSource(
      mates: ScholarsCorpus.fromJson(
        jsonDecode(read('scholars_mate/puzzles.json')) as Map<String, dynamic>,
      ),
      tactics: FindMoveCorpus.parse(read('find_move/puzzles.json')),
      knightsQueens: KqCorpus.parse(
        read('knights_queens/queens.json'),
        read('knights_queens/tours.json'),
      ),
      solitaire: SolitaireCorpus.parse(read('solitaire_chess/puzzles.json')),
      memory: PositionCorpus.parse(read('chess_blind/positions.json')),
    );
    rounds = build();
  });

  String manifest(Iterable<ChessTrailRound> entries, {String? previous}) =>
      chessTrailManifest(entries, hubRoutes: routes, previous: previous);

  test('generation is byte-stable and corresponds to the checked-in map', () {
    final file = File('lib/games/chess_trail/chess-trail.candidate.json');
    final previous = file.existsSync() ? file.readAsStringSync() : null;
    final result = manifest(rounds, previous: previous);
    expect(manifest(build(), previous: previous), result);
    if (const bool.fromEnvironment('CHESS_TRAIL_WRITE')) {
      File('${file.path}.tmp').writeAsStringSync(result);
      File('${file.path}.tmp').renameSync(file.path);
    } else {
      expect(previous, result, reason: 'Run tool/sync_chess_trail.sh --write');
    }
  });

  test(
    'an ordinary source level appears once, at the end, preserving old order',
    () {
      final added = rounds[rounds.length - 2];
      final before = manifest(rounds.where((r) => r != added));
      final after =
          jsonDecode(manifest(rounds, previous: before))['steps'] as List;
      final prefix = jsonDecode(before)['steps'] as List;
      expect(after.take(prefix.length), prefix);
      expect(after.last['taskId'], added.taskId);
      expect(after.where((r) => r['taskId'] == added.taskId), hasLength(1));
    },
  );

  test('fail closed on duplicates, withdrawn ID, changed round and route', () {
    final previous = manifest(rounds);
    final changed = ChessTrailRound({
      ...rounds.last.data,
      'round': [],
    }, rounds.last.game);
    final badRoute = ChessTrailRound({
      ...rounds.last.data,
      'route': '/games/foreign',
    }, rounds.last.game);
    expect(() => manifest([...rounds, rounds.last]), throwsStateError);
    expect(
      () => manifest(rounds.take(rounds.length - 1), previous: previous),
      throwsStateError,
    );
    expect(
      () => manifest([
        ...rounds.take(rounds.length - 1),
        changed,
      ], previous: previous),
      throwsStateError,
    );
    expect(
      () => manifest([...rounds.take(rounds.length - 1), badRoute]),
      throwsStateError,
    );
    expect(() => source.round(ChessTrailTrack.find, 0), throwsRangeError);
  });

  test(
    'first three authored tasks use the actual mate, tactic and queens engines',
    () {
      var now = 0;
      final mates = rounds[0].game as List<ScholarsPuzzle>;
      final m = ScholarsRun(level: 1, deck: mates, now: () => now);
      for (final puzzle in mates) {
        final move = puzzle.solutions.first;
        now += 100;
        m.tap(move.substring(0, 2));
        m.tap(move.substring(2, 4));
        expect(m.verdict?.ok, true);
        now += 1700;
        m.tick();
      }
      expect(m.result?.solved, mates.length);

      final tactics = rounds[1].game as List<FindMovePuzzle>;
      final failed = FindMoveRun(level: 1, deck: tactics, now: () => now);
      now += 61000;
      failed.tick();
      expect(failed.verdict?.ok, false);
      final retry = FindMoveRun(level: 1, deck: tactics, now: () => now);
      expect(retry.fen, findMovePosition(tactics.first, 0).fen);
      for (final puzzle in tactics) {
        for (var index = 0; index < puzzle.line.length; index += 2) {
          final move = puzzle.line[index];
          retry.tap(move.substring(0, 2));
          retry.tap(move.substring(2, 4));
          if (move.length > 4) retry.play(move);
        }
        expect(retry.verdict?.ok, true);
        now += 1700;
        retry.tick();
      }
      expect(retry.result?.clean, tactics.length);

      final queens = rounds[2].game as List<QueensPuzzle>;
      final q = QueensRun(level: 1, deck: queens, now: () => now);
      for (final puzzle in queens) {
        for (final cell in puzzle.board.solutions.first.difference(
          puzzle.board.givens,
        )) {
          q.tap(cell);
        }
        expect(q.verdict, KqVerdict.solved);
        now += 1700;
        q.tick();
      }
      expect(q.result?.passed, true);
    },
  );

  test('shared checkpoint addresses deterministic memory stimuli by profile and task', () async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(GamePreset.clear);
    final memory = rounds[5];
    GamePreset.set({'ladderGame': 'chess_trail', 'trailTask': memory.taskId});
    final state = await SharedState.open();
    final checkpoint = TrailCheckpoint.current(state, host: 'chess_trail')!;
    final replay = source.round(ChessTrailTrack.memory, 1);
    final game = replay.game as ChessBlindGame;
    expect(game.total, greaterThan(0));
    expect(replay.data, memory.data);
    expect(checkpoint.read(), isNull);
    await checkpoint.save({'taskId': memory.taskId, 'elapsedMs': 1100});
    final reopened = await SharedState.open();
    final again = TrailCheckpoint.current(reopened, host: 'chess_trail')!;
    expect(again.seed, checkpoint.seed);
    expect(again.read(), {'taskId': memory.taskId, 'elapsedMs': 1100});
    GamePreset.set({
      'ladderGame': 'chess_trail',
      'trailTask': rounds[0].taskId,
    });
    expect(
      TrailCheckpoint.current(reopened, host: 'chess_trail')!.read(),
      isNull,
    );
  });
}
