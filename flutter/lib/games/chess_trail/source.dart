// A chess trail task describes a replayable round from an existing game.
import 'dart:math';

import '../chess_blind/game.dart';
import '../chess_blind/ladder.dart' as blind;
import '../chess_blind/positions.dart';
import '../find_move/corpus.dart';
import '../find_move/ladder.dart';
import '../knights_queens/ladder.dart';
import '../scholars_mate/deck.dart';
import '../scholars_mate/ladder.dart' as scholars;
import '../solitaire_chess/ladder.dart';
import '../../shell/trail_checkpoint.dart';

enum ChessTrailTrack {
  mate('/games/scholars-mate', 'levels', scholars.scholarsLevels),
  find('/games/find-move', 'normal', findMoveLevels),
  queens('/games/knights-queens', 'queens', kqLevels),
  tour('/games/knights-queens', 'tour', kqLevels),
  solitaire('/games/solitaire-chess', 'normal', solitaireLevels),
  memory('/games/chess-blind', 'puzzle', blind.puzzleMaxLevel);

  const ChessTrailTrack(this.route, this.mode, this.levels);
  final String route;
  final String mode;
  final int levels;
}

class ChessTrailSource {
  const ChessTrailSource({
    required this.mates,
    required this.tactics,
    required this.knightsQueens,
    required this.solitaire,
    required this.memory,
  });

  final ScholarsCorpus mates;
  final FindMoveCorpus tactics;
  final KqCorpus knightsQueens;
  final SolitaireCorpus solitaire;
  final PositionCorpus memory;

  // The guest can pass the returned native puzzles directly to its engine.
  // Version 1 keeps the selection and parameters explicit in the manifest.
  ChessTrailRound round(ChessTrailTrack track, int level) {
    if (level < 1 || level > track.levels) {
      throw RangeError.range(level, 1, track.levels);
    }
    final id = 'chess/v1/${track.route.split('/').last}/${track.mode}/$level';
    final seed = TrailCheckpoint.seedForTask(id);
    final intro = level == 1;
    late final Object game;
    late final Map<String, Object?> rules;
    late final List<Object?> content;
    switch (track) {
      case ChessTrailTrack.mate:
        final original = buildDeck(mates, level, seed: seed);
        final deck = intro ? scholarsStarterDeck(original) : original;
        game = deck;
        rules = {
          'seconds': [for (final p in deck) scholars.secondsFor(p.kind, level)],
          'missAllowance': scholars.missAllowance(level),
          'announceKind': scholars.announceKind(level),
        };
        content = [
          for (final p in deck)
            [
              p.kind.name,
              p.fen,
              p.pre,
              p.solutions,
              p.san,
              p.line,
              p.mateIn,
              p.motif,
              p.threat,
            ],
        ];
      case ChessTrailTrack.find:
        final original = findMoveDeckFor(tactics, level, seed: seed);
        final deck = intro ? findMoveStarterDeck(tactics, original) : original;
        game = deck;
        rules = {
          'seconds': findMoveSeconds,
          'cleanToPass': findMovePassClean,
          'themeShown': findMoveStep(level).themeShown,
        };
        content = [
          for (final p in deck) [p.id, p.fen, p.opponent, p.line, p.theme],
        ];
      case ChessTrailTrack.queens:
        final original = queensDeckFor(knightsQueens, level, seed: seed);
        final deck = intro ? queensStarterDeck(original) : original;
        game = deck;
        rules = {
          'seconds': kqSeconds(KqMode.queens),
          'highlight': queensHighlight(level),
          'cleanToPass': deck.length < kqDeck ? deck.length - 1 : kqPassClean,
        };
        content = [
          for (final p in deck) [p.id, p.n, p.code],
        ];
      case ChessTrailTrack.tour:
        final original = toursDeckFor(knightsQueens, level, seed: seed);
        final deck = intro ? tourStarterDeck(original) : original;
        game = deck;
        rules = {
          'seconds': [
            for (final p in deck)
              kqSeconds(KqMode.tour, free: intro ? 12 : p.board.free),
          ],
          'cleanToPass': deck.length < kqDeck ? deck.length - 1 : kqPassClean,
        };
        content = [
          for (final p in deck) [p.id, p.rows, p.cols, p.code, p.reference],
        ];
      case ChessTrailTrack.solitaire:
        final deck = solitaireDeckFor(solitaire, level, seed: seed);
        game = deck;
        rules = {
          'seconds': solitaireSeconds,
          'cleanToPass': solitairePassClean,
        };
        content = [
          for (final p in deck) [p.id, p.code],
        ];
      case ChessTrailTrack.memory:
        final round = ChessBlindGame.start(
          level: level,
          corpus: memory,
          random: Random(seed),
        );
        game = round;
        rules = {
          'exposeSeconds': round.params.exposeSec,
          'quiz': round.params.quizType.name,
          'allowedErrors': 1,
        };
        content = [
          [
            for (final p in round.start) [p.sq, p.type, p.white],
          ],
          [
            for (final m in round.moves) [m.pieceIndex, m.from, m.to],
          ],
          [
            for (final q in round.questions) [q.sq, q.type, q.white, q.options],
          ],
          [
            for (final e in round.examples) [e.left, e.shown, e.correct],
          ],
        ];
    }
    if (content.isEmpty ||
        (track == ChessTrailTrack.memory &&
            (game as ChessBlindGame).total == 0)) {
      throw StateError('No playable round for $id');
    }
    return ChessTrailRound({
      'taskId': id,
      'route': track.route,
      'params': {
        'mode': track.mode,
        'level': level,
        'seed': seed,
        'intro': intro,
      },
      'rules': rules,
      'round': content,
    }, game);
  }
}

class ChessTrailRound {
  const ChessTrailRound(this.data, this.game);
  final Map<String, Object?> data;
  final Object game;
  String get taskId => data['taskId'] as String;
}
