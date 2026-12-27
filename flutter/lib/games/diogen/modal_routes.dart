import 'package:flutter/material.dart';

import '../../shell/shared_state.dart';
import '../counter/growth_grid_screen.dart';
import '../counter/number_groups_screen.dart';
import '../counter/number_star_screen.dart';
import '../counter/shooting_gallery_screen.dart';
import '../diogen/segment_multiplication_screen.dart';
import '../math_slider/arithmetic_grid_screen.dart';
import '../math_slider/bracket_extrema_screen.dart';
import '../math_slider/equal_expression_strips_screen.dart';
import '../math_slider/expression_challenges_screen.dart';
import '../math_slider/expression_strips_screen.dart';
import '../math_slider/optic_glasses_screen.dart';
import '../math_slider/paired_expressions_screen.dart';
import '../math_slider/prime_combinations_screen.dart';
import '../pattern/increasing_walk_screen.dart';
import '../puzzles/domino_balance/screen.dart' as domino_balance;
import '../puzzles/domino_sums/screen.dart' as domino_sums;
import '../puzzles/map_boundaries/screen.dart' as map_boundaries;
import '../puzzles/mine_variants/screen.dart' as mine_variants;
import '../puzzles/mine_variants/hex_mine_loop_screen.dart';
import '../chess_diogen/screen.dart' as chess_diogen;
import '../chess_diogen/chain_challenge_screen.dart';
import '../chess_diogen/board.dart';
import '../counter/number_groups.dart';
import '../math_slider/expression_challenges.dart';
import 'modal_catalog.dart';
import 'modal_entry.dart';

Widget _buildMode(String id, SharedState state) => switch (id) {
  'growth_grid' => const GrowthGridScreen(),
  'number_groups_hex' => const NumberGroupsScreen(layout: GroupLayout.hexagons),
  'number_groups_polygons' => const NumberGroupsScreen(
    layout: GroupLayout.polygons,
  ),
  'number_star' => const NumberStarScreen(),
  'shooting_gallery' => const ShootingGalleryScreen(),
  'segment_multiplication' => const SegmentMultiplicationScreen(),
  'arithmetic_grid' => const ArithmeticGridScreen(),
  'bracket_extrema' => const BracketExtremaScreen(),
  'equal_expression_strips' => const EqualExpressionStripsScreen(),
  'approximate_pi' => const ExpressionChallengesScreen(
    challenge: ExpressionChallenge.pi,
  ),
  'arithmetic_target' => const ExpressionChallengesScreen(
    challenge: ExpressionChallenge.consecutivePrimes,
  ),
  'expression_strips' => const ExpressionStripsScreen(),
  'optic_glasses' => const OpticGlassesScreen(),
  'paired_expressions' => const PairedExpressionsScreen(),
  'prime_combinations' => const PrimeCombinationsScreen(),
  'increasing_walk' => const IncreasingWalkScreen(),
  'domino_balance' => const domino_balance.DominoBalanceScreen(),
  'domino_sums' => const domino_sums.DominoSumsScreen(),
  'domino_abc' => const domino_sums.DominoSumsScreen(
    mode: domino_sums.DominoPlacementMode.abc,
  ),
  'domino_loop' => const domino_sums.DominoSumsScreen(
    mode: domino_sums.DominoPlacementMode.loop,
  ),
  'domino_equations' => const domino_sums.DominoSumsScreen(
    mode: domino_sums.DominoPlacementMode.equations,
  ),
  'map_boundaries' => const map_boundaries.MapBoundariesScreen(),
  'inland_map' => const map_boundaries.MapBoundariesScreen(inland: true),
  'magic_mines' => const mine_variants.MineVariantScreen(magic: true),
  'number_neighbors' => const mine_variants.MineVariantScreen(magic: false),
  'hex_mine_loop' => const HexMineLoopScreen(),
  'chess_diogen_018' => chess_diogen.ChessDiogenScreen(
    state: state,
    mode: ChessDiogen.knight,
  ),
  'chess_diogen_071' => chess_diogen.ChessDiogenScreen(
    state: state,
    mode: ChessDiogen.queens,
  ),
  'chess_diogen_044' => chess_diogen.ChessDiogenScreen(
    state: state,
    mode: ChessDiogen.chain,
  ),
  'chess_diogen_044_challenge' => ChainChallengeScreen(state: state),
  'chess_diogen_111' => chess_diogen.ChessDiogenScreen(
    state: state,
    mode: ChessDiogen.arrows,
  ),
  _ => throw StateError('Unregistered puzzle mode: $id'),
};

final diogenModalRoutes = <String, Widget Function(SharedState)>{
  for (final mode in diogenModalModes)
    mode.route: (state) => DiogenModeScope(
      mode: mode,
      state: state,
      child: _buildMode(mode.id, state),
    ),
};

/// Кнопка внутри игры открывает режим тем же путём, что адрес: общий вход с дорожкой уровней,
/// урок и правила. Собирать экран режима в обход этого входа нельзя.
Future<void> openDiogenMode(BuildContext context, String id) async {
  final state = await SharedState.open();
  if (!context.mounted) return;
  final mode = diogenModalModes.singleWhere((mode) => mode.id == id);
  await Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => diogenModalRoutes[mode.route]!(state)),
  );
}
