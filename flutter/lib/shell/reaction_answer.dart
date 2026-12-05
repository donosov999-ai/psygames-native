import 'package:flutter/material.dart';

import 'answer_controls.dart';
import 'game_shell.dart';
import 'l10n.dart';
import 'tap_latency.dart';

/// Shared footer controls for choosing the side or reporting a target.
/// Direction is physical, even when the surrounding interface is RTL.
class ReactionAnswerBar extends StatelessWidget {
  const ReactionAnswerBar({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final frame = GameShell.auroraFrameOf(context);
    final row = Directionality(
      textDirection: TextDirection.ltr,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Row(
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(child: child),
            ],
          ],
        ),
      ),
    );
    // Some game fields still use Classic under Aurora chrome. These are
    // shared controls, so their colour and shape come from the frame.
    return frame == null ? row : Theme(data: frame, child: row);
  }
}

class ReactionAnswerButton extends StatelessWidget {
  const ReactionAnswerButton.target({
    super.key,
    required this.controlKey,
    required this.onPressed,
    required this.latencySource,
  }) : left = null;

  const ReactionAnswerButton.arrow({
    super.key,
    required this.controlKey,
    required this.onPressed,
    required this.latencySource,
    required bool this.left,
  });

  final Key controlKey;
  final VoidCallback onPressed;
  final String latencySource;
  final bool? left;

  @override
  Widget build(BuildContext context) {
    final direction = left;
    return TapLatency(
      where: latencySource,
      child: SizedBox(
        height: 56,
        child: FilledButton(
          key: controlKey,
          onPressed: onPressed,
          style: answerControlStyle(context),
          child: direction == null
              ? FittedBox(
                  child: Text(
                    L.t('cptTapBtn'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                )
              : Icon(
                  direction ? Icons.arrow_back : Icons.arrow_forward,
                  size: 32,
                  semanticLabel: direction ? L.t('a11yLeft') : L.t('a11yRight'),
                ),
        ),
      ),
    );
  }
}
