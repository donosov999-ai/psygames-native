import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'board.dart';
import 'model.dart';

/// Render the board the selected set will open with, using the same shelf
/// and public level data as the game, without creating a game session.
class GoodsSetupField extends StatelessWidget {
  const GoodsSetupField({
    super.key,
    required this.level,
    required this.profile,
  });

  final GoodsLevel level;
  final String? profile;

  @override
  Widget build(BuildContext context) {
    // Fit the whole cabinet even when the interactive version needs scrolling.
    final height = math.max(320.0, level.rows * 120.0);
    return Padding(
      padding: const EdgeInsets.all(6),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: 430,
          height: height,
          child: GoodsField(
            level: level,
            board: level.freshBoard(),
            fieldHeight: height,
            shelf: shelfForProfile(profile),
            obstacles: level.obstacles,
            covered: level.covered,
            frozenRow: level.frozenRow,
            selection: null,
            interactive: false,
            canDrop: (_, _) => false,
            onPickItem: (_) {},
            onTapNiche: (_) {},
            onDrop: (_, _) {},
          ),
        ),
      ),
    );
  }
}
