import 'package:bishop/bishop.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:psygames_flutter/games/chess_trail/source.dart';
import 'package:psygames_flutter/games/chess_trail/credit_source.dart';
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

  test('all 161 rounds still replay the frozen source fixture exactly', () {
    final fixture = jsonDecode(
      File('test/fixtures/chess-trail-161.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(rounds, hasLength(161));
    expect(rounds.map((round) => round.data).toList(), fixture['steps']);
    final ids = rounds.map((round) => round.taskId).toSet();
    expect(ids, hasLength(161));
    expect(
      rounds.every((round) => routes.contains(round.data['route'])),
      isTrue,
    );
  });

  test('161 exact source correspondences and no unsafe cross-credit', () {
    final credit = ChessCreditSource(source);
    final entries = credit.entries.toList();
    expect(credit.queues.map((queue) => queue.length), [
      40,
      24,
      24,
      24,
      24,
      25,
    ]);
    expect(credit.opening, entries.take(6).map(ChessCreditSource.idOf));
    expect(ChessCreditSource.identityOf(entries.first), rounds.first.data);
    expect(
      entries.map((entry) => entry.trailTaskId),
      rounds.map((round) => round.taskId),
    );
    expect(entries.map((entry) => entry.sourceLevelId), everyElement(isNull));
    expect(
      entries.map((entry) => entry.projectionTask.source),
      everyElement(isNull),
    );
    expect(
      entries.map((entry) => entry.projectionTask.id),
      rounds.map((round) => round.taskId),
    );
    expect(
      entries.map((entry) => entry.scope),
      everyElement(ChessCreditScope.trailOnly),
    );
    expect(
      entries.map((entry) => entry.difficultyVersion),
      everyElement('chess/v1'),
    );
    expect(entries[1].corpusItems[2][0], 'IXYen');
    expect(entries[2].gameId, 'knights_queens_queens');
    expect(entries[3].gameId, 'knights_queens_tour');
    expect(entries[2].route, entries[3].route);
    expect(entries[5].corpusItems.first.first, 'fen');
    expect(entries.last.sourceLevel, ChessTrailTrack.mate.levels);
    const audit = String.fromEnvironment('CHESS_CREDIT_AUDIT_PATH');
    if (audit.isNotEmpty) {
      File(audit).writeAsStringSync(
        const JsonEncoder.withIndent('  ')
            .convert(entries.map((entry) => entry.toJson()).toList()),
      );
    }
  });

  test(
    'tour Undo changes the clean result and repeat reconstructs the board',
    () {
      final entry = ChessCreditSource(source).at(ChessTrailTrack.tour, 1);
      final deck = entry.round.game as List<TourPuzzle>;
      var now = 0;
      final attempt = TourRun(
        level: 1,
        deck: deck,
        now: () => now,
        fixedSeconds: 54,
      );
      final path = deck.first.reference;
      attempt.tap(path[1]);
      attempt.undo();
      expect(attempt.path, [path.first]);
      for (final cell in path.skip(1)) {
        attempt.tap(cell);
      }
      expect(attempt.verdict, KqVerdict.solved);
      expect(attempt.attempts.single.clean, isFalse);
      now += 1700;
      attempt.tick();
      final repeated = ChessCreditSource(source).at(ChessTrailTrack.tour, 1);
      expect(repeated.corpusItems, entry.corpusItems);
      expect(repeated.scope, ChessCreditScope.trailOnly);
    },
  );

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
