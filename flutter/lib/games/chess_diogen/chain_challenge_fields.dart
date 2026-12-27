part of 'chain_challenge.dart';

// Original cooperative games. Each proof starts from standard chess.
const chainChallenges = <ChainChallenge>[
  ChainChallenge(
    id: 'chess_diogen_044_challenge_01',
    moveBudget: 1,
    maximum: 4,
    proof: '''
      f2f4 g7g5 c2c3 b8a6 f4g5 g8f6 g5f6 e7f6 b1a3 a6b4 h2h4 b4a2 g2g4
      a2c1 g4g5 c1e2 f1h3 f6g5 d1c1 e2g1 h4g5 d8g5 h3d7 c8d7 h1h7 h8h7
      b2b4 g5d2 e1d2 f8b4 c3b4 b7b6 c1c7 g1e2 c7a7 a8a7 a3c2 a7a1 c2a1
      e2c3 d2d3 d7e6 a1c2 e6d5 b4b5 e8d7 c2e3 c3b5 e3d5 b5a7 d5b6 d7d6
      b6a4 d6d7 d3c3 f7f5 c3d4 d7d8 a4b2 d8c8 b2d3 h7g7 d3e1 g7g1 d4e3
      c8d7 e1d3 d7d6 e3d4 d6e6 d3e1 a7c6 d4c3 g1g6 e1d3 c6e5 c3c2 f5f4
      c2b3 g6h6 d3f4 e6d6 f4d3 d6e6 b3c2 h6h2 c2c1 h2h4 c1d2 e5d7 d2e1
      d7b8 d3e5 h4h5 e5f7 h5h1 e1f2 e6f5 f2g3 f5f6 f7h8 b8c6 g3f4 c6e7
      f4e4 h1b1 h8f7 b1f1 e4e3 e7d5 e3e2 d5f4 e2f1 f4e6 f1f2 e6g5 f2g3
      g5h7 g3g4 f6g7 g4h5 g7f6
    ''',
  ),
  ChainChallenge(
    id: 'chess_diogen_044_challenge_02',
    moveBudget: 2,
    maximum: 5,
    proof: '''
      e2e4 b8c6 g1e2 f7f6 c2c4 h7h6 e4e5 b7b6 e5f6 c8b7 f6g7 f8g7 e2d4
      e7e5 d4c6 g7f6 c6e5 b7g2 e5d7 g2h1 d7b6 f6h4 b6a8 d8d2 d1d2 h4f2
      e1e2 h1c6 a8c7 e8f7 d2h6 g8h6 c1h6 h8h6 e2d1 f2g3 a2a4 g3h2 a4a5
      c6d7 f1d3 h6h5 b2b4 h5a5 a1a5 d7e6 a5a1 e6c4 a1a7 c4d5 c7d5 f7f8
      d5f6 h2g1 f6d7 f8g7 a7a6 g7g8 a6a5 g8g7 d3f5 g1c5 d7f8 c5b4 f8d7
      b4a5 d1c2 a5e1 f5e4 e1d2 c2b2 d2h6 e4c2 h6f4 d7e5 f4e3 e5g6 e3g1
      g6f4 g1b6 c2f5 g7f7 f5c8 f7g8 b2c2 b6a5 c8d7 a5e1 c2d1 g8h7 f4d3
      e1h4 d7a4 h4e7 b1c3 h7g6 c3d5 e7a3 d5e3 a3c5 a4d7 c5e3 d3e1 g6g5
      e1f3 g5f4 f3h2 f4g3 d7g4 g3g2
    ''',
  ),
  ChainChallenge(
    id: 'chess_diogen_044_challenge_03',
    moveBudget: 3,
    maximum: 5,
    proof: '''
      e2e4 b8c6 g1e2 f7f6 c2c4 h7h6 e4e5 b7b6 e5f6 c8b7 f6g7 f8g7 e2d4
      e7e5 d4c6 g7f6 c6e5 b7g2 e5d7 g2h1 d7b6 f6h4 b6a8 d8d2 d1d2 h4f2
      e1e2 h1c6 a8c7 e8f7 d2h6 g8h6 c1h6 h8h6 e2d1 f2g3 a2a4 g3h2 a4a5
      c6d7 f1d3 h6h5 b2b4 h5a5 a1a5 d7e6 a5a1 e6c4 a1a7 c4d5 c7d5 f7f8
      d5f6 h2g1 f6d7 f8g7 a7a6 g7g8 a6a5 g8g7 d3f5 g1c5 d7f8 c5b4 f8d7
      b4a5 d1c2 a5e1 f5e4 e1d2 c2b2 d2h6 e4c2 h6f4 d7e5 f4e3 e5g6 e3g1
      g6f4 g1b6 c2f5 g7f7 f5c8 f7g8 b2c2 b6a5 c8d7 a5e1 c2d1 g8h7 f4d3
      e1h4 d7a4 h4e7 b1c3 h7g6 c3d5 e7a3 d5e3 a3c5 a4d7 c5e3 d3e1 g6g5
      e1f3 g5f4 f3h2 f4g3 d7g4 g3g2 d1e2 g2g1 e2d3 g1f2 g4e2 e3d4 d3c4
      f2e1 h2g4 d4a1 g4e3 a1d4 e3d1 d4f6 d1c3 f6d4 e2f1
    ''',
  ),
];
