import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';

/// Short, independent examples of a rule or move, not scored board solutions.
/// Each diagram is deliberately smaller than the game and shows one change.
abstract final class SpatialGuide {
  static bool has(String gameId) => _examples.containsKey(gameId);

  static void open(
    BuildContext context, {
    required String gameId,
    required String title,
    required String rule,
  }) {
    final frames = _examples[gameId];
    if (frames == null) return;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => LessonPlayerScreen(
          title: title,
          rule: rule,
          steps: [
            for (final (i, f) in frames.indexed)
              LessonStep(
                text:
                    "${L.f('teachStepOf', {'i': '${i + 1}', 'n': '${frames.length}'})} · ${f.$1}",
              ),
          ],
          board: (_, side, index) => Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: side),
              child: _Diagram(frames[index.clamp(0, frames.length - 1)].$2),
            ),
          ),
        ),
      ),
    );
  }

  // Symbols and arithmetic are language-independent. The rule and the player
  // controls use the existing game translations. ▪ marks a blocked cell.
  static const _examples = <String, List<(String, String)>>{
    'program_robot': [
      ('↑ · →', '▪  ▪  ·\n●  ·  ⚑'),
      ('↑ ×   → ✓', '▪  ▪  ·\n·  ●  ⚑'),
      ('↑ ×   → ✓', '▪  ▪  ·\n·  ·  ●'),
    ],
    'rolling_maze': [
      ('↷', '■  ·  ■\n■  ■  ■'),
      ('↷   ▪', '  ■  →  ▪\n  ■     ·'),
      ('✓   ↷   ·', '  ■  →  ·\n  ■     ·'),
    ],
    'spatial_clock_sectors': [
      ('90° + 120° + 150° = 360°', '    ↑\n    ● →\n ↙'),
      ('|90−120| + |120−120| + |150−120| = 60°', '90°   120°   150°'),
    ],
    'spatial_distances': [
      ('1', '● ─ ● · · ●\n          ·\n          ●'),
      ('1 < 3', '● ─ ● ─ ─ ●\n          ·\n          ●'),
      ('3 > 2', '● ─ ● ─ ─ ●\n          ╳\n          ●'),
    ],
    'spatial_triangle_labels': [
      ('2 = 2', '①  ·  ①\n·  ·  ·\n?  ·  ·'),
      ('90°', '①  ·  ①\n│  ·  ·\n①  ·  ·'),
    ],
    'spatial_five_rings': [
      ('+2', '0  1  2  3  4\n●  ○  ○  ○  ○'),
      ('0 → 2 → 4 → 1 → 3', '0  1  2  3  4\n●  ●  ●  ●  ●'),
    ],
    'spatial_four_lamps': [
      ('① ② ③ ④', '① ●  ▮▮▮▮\n② ○  ▮▮▮\n③ ●  ▮▮\n④ ○  ·'),
      ('●▮▮ → ③   ○▮▮▮ → ②', '● ▮▮   ○ ▮▮▮\n   ③        ②'),
    ],
    'spatial_four_winds': [
      ('3 = 2 + 1', '·  ·  ·\n3  ·  ·\n·  ·  ·'),
      ('→ 2   ↓ 1', '·  ·  ·\n3──→→\n↓  ·  ·'),
    ],
    'spatial_pinball': [
      ('↑ + / →', '·  /  3\n·  ↑  ·\n·  ●  ·'),
      ('↑ → 3', '·  /─→3\n·  ↑  ·\n·  ●  ·'),
    ],
    'spatial_polyhedron_fly': [
      ('△ → △', 'A──●──B\n ╲   ╱\n   C'),
      ('∠ → ∠', '   D\n ╱   ╲\nA──●──B\n ╲ │ ╱\n   C'),
    ],
    'spatial_pyramid': [
      ('1 + 1 = 2', '   2\n\n1    1'),
      ('2 + 1 + 1 = 4', '   2\n  ╱ ╲\n 1   1'),
    ],
    'spatial_weather_vanes': [
      ('↗ = ↑ + →', ' ↑  →  ↗'),
      ('↑ 2   → 2', ' ↑ = →\n    2'),
    ],
    'spatial_fewest_cuts': [
      ('↔', '■ ■ ■ ■\n■ ■ ■ ■'),
      ('4 = 4', '■ ■ │ ■ ■\n■ ■ │ ■ ■'),
    ],
    'spatial_ten_pieces': [
      ('↔', '■ ■ ■ ■ ■\n■ ■ ■ ■ ■'),
      ('10 × 1', '■│■│■│■│■\n─┼─┼─┼─┼─\n■│■│■│■│■'),
    ],
    'spatial_polygon_corners': [
      ('□ = 4', '┌───────┐\n│       │\n└───────┘'),
      ('2 / 7 = 3 + 4', '┌───────┐\n│ ╲     │\n└──╲────┘'),
    ],
    'spatial_triangle_cuts': [
      ('2, 4, 6, ?', '△  △  △  △'),
      ('4−2 = 6−4 = 8−6', '2  4  6  8'),
    ],
    'spatial_similar_cuts': [
      ('△ ∼ △', '△   △'),
      ('×2 → ×4', '△      ╱╲\n      ╱  ╲\n     ╱____╲'),
    ],
    'spatial_hex_reassembly': [
      ('⬡', '  ⬢ ⬢\n⬢ ⬢ ⬢'),
      ('⬡ → ⬡', '  ⬢│⬡\n⬢ ⬢│⬡'),
    ],
    'spatial_digit_reassembly': [
      ('↻ 90°', '▣ ▣ ▣\n▣'),
      ('↻ 90°', '▣ ▣\n  ▣\n  ▣'),
    ],
    'spatial_slide_pipe': [('←', 'A ─ □ ─ ┐'), ('✓', 'A ─ ─ □ ┐')],
    'spatial_keypad_swap': [('4 + 6 = 10', '4  6\n1  7'), ('⇄', '6  4\n1  7')],
    'spatial_hex_arrows': [
      ('↻ 60°', '  ↑  ↗\n↖  ●  →\n  ↓  ↘'),
      ('↑ → ↗', '   ↗\n⬡ ⬡ ⬡'),
    ],
    'flip_switch_panel': [
      ('① → ③', '○  ○  ○\n○  ○  ○'),
      ('① ② ③', '●  ●  ●\n○  ○  ○'),
    ],
    'cube_marked_route': [
      ('● → 1', '··  ●  ··\n     🎲'),
      ('● ✓   ·· ×', '     1\n··  ●  ··'),
    ],
    'cube_face_route': [
      ('4 → 4', '   🎲\n·   4   ⚑'),
      ('4 ≠ 2', '   🎲\n·   2   ⚑'),
    ],
    'navigator_column_maze': [
      ('→', '·  ▪  ·\n●  ·  ·\n·  ·  ⚑'),
      ('→ → ↓', '·  ▪  ·\n●──→──┐\n·  ·  ⚑'),
    ],
    'navigator_stone_route': [
      ('→', '●  ◆  ·\n·  ·  ◆\n·  ·  ⚑'),
      ('◆ +1', '●──◆──·\n·  ·  ◆\n·  ·  ⚑'),
    ],
    'navigator_dice_route': [
      ('🎲 3', '0  1  2  +2  4  5\n●  ·  ·   ·  ·  ·'),
      ('0 + 3 + 2 = 5', '0  1  2  +2  4  5\n·  ·  ·   ·  ·  ●'),
    ],
    'navigator_jump_sums': [
      ('+1', '2  4  3  8\n●  ·  ·  ·'),
      ('+2   2+4+8=14', '2  4  3  8\n●──●─────●'),
    ],
    'navigator_hex_cycle': [
      ('1 → 2', '⬡ ⬡ ⬡\n ● ⬡ ⬡'),
      ('2 → 3', '⬡ ⬡ ⬡ ⬡\n ● ·  ·  ●'),
    ],
    'navigator_hex_rally': [
      ('→ →   2 + 1 = 3', '⬡ → ⬡ → ⬡'),
      ('60°   3 + 0 = 3', '       ⬡\n     ↗\n⬡ → ⬡'),
    ],
    'spatial_hidden_snake': [
      ('2 ?', '·  ·  ·\n●  2  ·\n·  ·  ⚑'),
      ('2 = ● + ●', '·  ·  ·\n●  2  ·\n●  ·  ⚑'),
    ],
    'spatial_striped_snake': [
      ('1 → 2 → 3', '○  ·  ○\n·  ○  ·'),
      ('○ → ● → ○', '○──●──○\n·  ○  ·'),
    ],
    'spatial_counted_loop': [
      ('3', '·  ·  ·  ·\n·  ·  ·  ·'),
      ('3 = ● + ● + ●', '●  ●  ●  ·\n·  ·  ·  ·'),
    ],
    'spatial_prime_snakes': [
      ('3   4   5', '· · · · ·'),
      ('3 ✓   4 ×   5 ✓', '●─●─●\n\n○─○─○─○─○'),
    ],
    'spatial_arrow_loop': [
      ('→', '? → 2   1   2   3'),
      ('{1, 2, 3} → 3', '3 → 2   1   2   3'),
    ],
    'spatial_honeycomb_loops': [
      ('2', '  ⬢  ⬡\n⬡  2  ⬢\n  ⬡  ⬡'),
      ('2 = ⬢ + ⬢', '  ⬢  ⬡\n⬡  ②  ⬢\n  ⬡  ⬡'),
    ],
    'spatial_marked_hex_loop': [('↻ 2', '②  ⬡  ③'), ('1 + 1 = 2', '② → ⬡ → ③')],
    'spatial_cuboid_snakes': [
      ('3', '●─●─●\n\n·  ·  ·'),
      ('3 = 3', '●─●─●\n\n○─○─○'),
    ],
    'spatial_section_snake': [
      ('3', '· · · · ·'),
      ('3 = 1 + 1 + 1', '· ●─●─● ·'),
    ],
    'spatial_city_wall': [
      ('1 / ↔', '·  ·  ·  ·\n●  ♟  ●  ·'),
      ('1', '·  ·  ·  ·\n●──♟──●  ·'),
    ],
    'spatial_robot_loop': [('0', '🤖─①─②─③─④─⑤'), ('+5', '○─①─②─③─④─🤖')],
    'spatial_cube_number_loop': [
      ('|8−2| = 6 ≥ 5', '▣₂  ▣₈'),
      ('|8−6| = 2 < 5', '▣₈  ▣₆  ×'),
    ],
    'spatial_symmetric_line': [
      ('↔', '●───· │ ·\n    · │ ·'),
      ('3 = 3', '●───┐ │ ┌───●\n    · │ ·'),
    ],
    'spatial_unique_route': [
      ('2', '●  ·  ⚑\n·  ·  ·\n·  ·  ·'),
      ('1', '●  ▪  ⚑\n│  ▪  ↑\n└──→──┘'),
    ],
  };
}

class _Diagram extends StatelessWidget {
  const _Diagram(this.diagram);

  final String diagram;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: colors.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            diagram,
            key: const ValueKey('spatial-guide-example'),
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 24,
              height: 1.35,
              color: colors.onSecondaryContainer,
            ),
          ),
        ),
      ),
    );
  }
}
