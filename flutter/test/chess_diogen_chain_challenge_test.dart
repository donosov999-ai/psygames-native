import 'package:bishop/bishop.dart' as bishop;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/chess_common/board.dart';
import 'package:psygames_flutter/games/chess_diogen/chain_challenge.dart';
import 'package:psygames_flutter/games/chess_diogen/chain_challenge_screen.dart';
import 'package:psygames_flutter/games/scholars_mate/screen.dart'
    show scholarsPieces, scholarsSquareIndex;
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _firstSolution = ['h5h6'];
const _secondSolution = ['d1e2', 'g2g1'];
const _shortChoice = 'd4c3';
const _bestChoice = ['d4a7', 'c3b5', 'e1f2'];

Set<int> allChainLengths(bishop.Game game, int remaining) {
  final pieces = scholarsPieces(game.fen, whiteBottom: true);
  final length = chainCycle(pieces).length;
  final found = <int>{if (length > 0) length};
  if (remaining == 0 || game.gameOver) return found;
  for (final move in game.generateLegalMoves()) {
    expect(game.makeMove(move), isTrue);
    found.addAll(allChainLengths(game, remaining - 1));
    game.undo();
  }
  return found;
}

int square(String name) => scholarsSquareIndex(name, whiteBottom: true);

void main() {
  test('the three author positions can be replayed from standard chess', () {
    final expected = [
      '8/5N1n/5k2/7K/8/8/8/8 w - - 9 62',
      '8/8/8/8/6B1/4b3/6kN/3K4 w - - 8 56',
      '8/8/8/8/2Kb4/2N5/8/4kB2 b - - 25 64',
    ];
    for (final (i, level) in chainChallenges.indexed) {
      expect(level.start().fen, startsWith(expected[i]));
      final round = ChainChallengeRound(level);
      expect(round.cycle, isEmpty, reason: level.id);
      for (final m in [_firstSolution, _secondSolution, _bestChoice][i]) {
        expect(round.play(m), isTrue, reason: m);
      }
      expect(round.won, isTrue, reason: level.id);
    }
  });

  test(
    'opposite knights can mate, so their material alone does not end a proof',
    () {
      final mate = bishop.Game(
        variant: bishop.Variant.standard(),
        fen: 'k7/n1K5/1N6/8/8/8/8/8 b - - 0 1',
      );
      expect(mate.checkmate, isTrue);
      expect(chainChallenges.first.start().gameOver, isFalse);
    },
  );

  test('exhaustive legal branches prove maxima of 4, 5, and 5', () {
    final spectra = [
      {4},
      {5},
      {4, 5},
    ];
    for (final (i, level) in chainChallenges.indexed) {
      final game = level.start();
      final original = game.fen;
      final lengths = allChainLengths(game, level.moveBudget);
      expect(lengths, spectra[i], reason: level.id);
      expect(lengths.reduce((a, b) => a > b ? a : b), level.maximum);
      expect(game.fen, original);
    }
  });

  test(
    'the short chain is legal and closed, but does not reach the maximum',
    () {
      final round = ChainChallengeRound(chainChallenges.last);
      expect(round.play(_shortChoice), isTrue);
      expect(round.cycle, hasLength(4));
      expect(round.won, isFalse);
      round.undo();
      for (final m in _bestChoice) {
        expect(round.play(m), isTrue);
      }
      expect(round.cycle, hasLength(5));
      expect(round.won, isTrue);
    },
  );

  test('extra targets and two separate cycles are rejected', () {
    final pieces = {
      square('a8'): const BoardPiece('r', white: false),
      square('b8'): const BoardPiece('k', white: false),
      square('g1'): const BoardPiece('k', white: true),
      square('h1'): const BoardPiece('r', white: true),
    };
    expect(chainCycle(pieces), isEmpty);
    final extra = {
      ...pieces,
      square('b7'): const BoardPiece('p', white: false),
    };
    expect(chainAttackTargets(extra, square('b8')), {
      square('a8'),
      square('b7'),
    });
    expect(chainCycle(extra), isEmpty);
  });

  test(
    'geometry counts both colours, first piece on a ray, and pawn directions',
    () {
      final ray = {
        square('a1'): const BoardPiece('r', white: true),
        square('a3'): const BoardPiece('p', white: true),
        square('a7'): const BoardPiece('q', white: false),
        square('h1'): const BoardPiece('b', white: false),
      };
      expect(chainAttackTargets(ray, square('a1')), {
        square('a3'),
        square('h1'),
      });
      final pawns = {
        square('e4'): const BoardPiece('p', white: true),
        square('e5'): const BoardPiece('p', white: false),
        square('d5'): const BoardPiece('n', white: true),
        square('f5'): const BoardPiece('n', white: false),
        square('d4'): const BoardPiece('b', white: false),
        square('f4'): const BoardPiece('b', white: true),
      };
      expect(chainAttackTargets(pawns, square('e4')), {
        square('d5'),
        square('f5'),
      });
      expect(chainAttackTargets(pawns, square('e5')), {
        square('d4'),
        square('f4'),
      });
    },
  );

  test('a geometrical cycle is not proof of a legal position or move', () {
    final kings = {
      square('e1'): const BoardPiece('k', white: true),
      square('e2'): const BoardPiece('k', white: false),
    };
    expect(chainCycle(kings), hasLength(2));
    // Qf4 would move from h5 like a knight.
    expect(replayChainChess(['e2e4', 'e7e5', 'd1h5', 'b8c6', 'h5f4']), isNull);
    final forged = const ChainChallenge(
      id: 'invalid',
      maximum: 2,
      moveBudget: 1,
      proof: 'e2e5',
    );
    expect(forged.start, throwsStateError);
    final round = ChainChallengeRound(chainChallenges.last);
    final initial = round.fen;
    expect(round.play('c4c5'), isFalse, reason: 'black to move');
    expect(round.fen, initial);
    expect(round.moves, isEmpty);
  });

  test('a legal board still cannot exceed the authored move budget', () {
    final round = ChainChallengeRound(chainChallenges.first);
    expect(round.play('h5h4'), isTrue);
    expect(round.remaining, 0);
    expect(round.won, isFalse);
    expect(round.legalMoves, isEmpty);
    round.undo();
    expect(round.play(_firstSolution.single), isTrue);
    expect(round.won, isTrue);
  });

  testWidgets('the trail opens its board and never rewrites the personal draft', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() => L.load('en'));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    addTearDown(GamePreset.clear);
    final state = await SharedState.open();
    final profile = SharedState.progressProfile(state.activeProfile);
    final store = SharedLevelStore(state);
    final third = ResumeStore(state, chainChallenges.last.id, 1);
    final first = ResumeStore(state, chainChallenges.first.id, 1);
    const course = 'chess_diogen_044_challenge';
    await store.writeInt('$course.level', 3);
    await store.writeInt('$course.best', 3);
    await store.writeStars(course, {2: 2});
    await third.save({'moves': _bestChoice.take(1).toList()});
    await state.set('psygames_${course}_active_$profile', '2');

    const route = '/games/find-move?mode=chess-diogen-044-challenge';
    const launch = '$route&accidental=1&lvl=1&ladderGame=chess-trail&ladderLevel=7';
    final picked = HybridApp.routeOf(launch);
    expect(picked, route);
    GamePreset.set(Uri.parse(launch).queryParameters);
    await tester.pumpWidget(
      MaterialApp(home: HybridApp.native[picked]!(state)),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('game-start-face')), findsNothing);
    expect(LevelLadder.current?.gameId, course);
    expect(LevelLadder.current?.level, 1);

    for (final name in ['h5', 'h6']) {
      final squareWidget = find.byKey(Key('chain-challenge-cell-${square(name)}'));
      await tester.ensureVisible(squareWidget);
      await tester.tap(squareWidget);
      await tester.pumpAndSettle();
    }
    expect(LevelLadder.current?.lastGuestWin?.level, 1);
    expect(first.peek(), isNull);
    expect(third.peek()?['moves'], [_bestChoice.first]);
    expect(await store.readInt('$course.level'), 3);
    expect(await store.readStars(course), {2: 2});
    expect(state.get('psygames_${course}_active_$profile'), '2');
    expect(state.get('psygames_${chainChallenges.first.id}_won_$profile'), isNull);
  });

  testWidgets('play the shorter and maximum chains, resume, and keep the lesson', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() => L.load('en'));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final state = await SharedState.open();
    final profile = state.activeProfile;
    final lesson = ResumeStore(
      state,
      'chess_diogen_044_01',
      1,
      profile: profile,
    );
    final oldDraft = {
      'moves': <int>[],
      'cells': {'0': 0, '1': 1, '5': 3, '11': 2},
    };
    await lesson.save(oldDraft);
    final lessonKey =
        'psygames_chess_diogen_044_01_won_${SharedState.progressProfile(profile)}';
    await state.set(lessonKey, '1');

    final progress = SharedLevelStore(state);
    await progress.writeInt('chess_diogen_044_challenge.level', 1);
    await progress.writeInt('chess_diogen_044_challenge.best', 3);
    final picker = find.byKey(const Key('game-level-map'));
    final score = find.byKey(const Key('chain-challenge-score'));
    final win = find.byKey(const Key('chain-challenge-win'));

    Future<void> open() async {
      await tester.pumpWidget(
        MaterialApp(
          home: ChainChallengeScreen(key: UniqueKey(), state: state),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    Future<void> move(String uci) async {
      for (final offset in [0, 2]) {
        await tap(
          find.byKey(
            Key(
              'chain-challenge-cell-${square(uci.substring(offset, offset + 2))}',
            ),
          ),
        );
      }
    }

    await open();
    await tap(picker);
    await tap(find.byKey(const Key('level-node-3')));
    await move(_shortChoice);
    expect(tester.widget<Text>(score).data, 'Chain: 4 of 5');
    expect(win, findsNothing);
    await tap(find.text('Undo move'));
    await move(_bestChoice[0]);
    await open();
    expect(LevelLadder.current?.level, 3);
    final resume = ResumeStore(
      state,
      chainChallenges.last.id,
      1,
      profile: profile,
    );
    expect(resume.peek()?['moves'], [_bestChoice[0]]);
    await move(_bestChoice[1]);
    await move(_bestChoice[2]);
    expect(win, findsOneWidget);
    expect(resume.peek()?['moves'], _bestChoice);
    final challengeKey =
        'psygames_${chainChallenges.last.id}_won_${SharedState.progressProfile(profile)}';
    expect(state.get(challengeKey), '1');
    expect(await progress.readStars('chess_diogen_044_challenge'), {3: 3});
    expect(lesson.peek(), oldDraft);
    expect(state.get(lessonKey), '1');
  });
}
