import 'package:flutter/material.dart';

import '../../shell/centered_game_field.dart';
import '../../shell/game_play_surface.dart';

/// Keep the board centered, with one short in-game cue below it. The full
/// explanation and the lesson stay in the standard header menu.
class SpatialHintedBoard extends StatelessWidget {
  const SpatialHintedBoard({
    super.key,
    required this.board,
    required this.hint,
    this.hintKey,
  });

  final Widget board;
  final String hint;
  final Key? hintKey;

  @override
  Widget build(BuildContext context) {
    final cue = Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Text(
        hint,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: GamePlaySurface.boardOf(context).onCell),
      ),
    );
    return CenteredGameField.list(
      children: [
        ExcludeSemantics(
          child: IgnorePointer(child: Opacity(opacity: 0, child: cue)),
        ),
        board,
        KeyedSubtree(key: hintKey, child: cue),
      ],
    );
  }
}
