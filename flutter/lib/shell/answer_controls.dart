import 'package:flutter/material.dart';

import 'game_colors.dart';
import 'game_shell.dart';
import 'l10n.dart';

/// The answer control uses the chrome's palette even if an older field still
/// uses the Classic presentation under Aurora.
ButtonStyle answerControlStyle(
  BuildContext context, {
  EdgeInsets padding = EdgeInsets.zero,
}) {
  final frame = GameShell.auroraFrameOf(context);
  final roles = frame?.extension<GameColors>() ?? GameColors.of(context);
  return FilledButton.styleFrom(
    padding: padding,
    backgroundColor: frame == null ? null : roles.cell,
    foregroundColor: frame == null ? null : roles.onCell,
    side: frame == null ? null : BorderSide(color: roles.boardLine),
    shape: frame == null
        ? null
        : RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  );
}

class AnswerInputWidth extends StatelessWidget {
  const AnswerInputWidth({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: child,
      ),
    ),
  );
}

/// Full-width grid, aligned with [AnswerInputWidth]. It does not reflow the
/// digits into a different order on narrow screens.
class StandardNumericKeypad extends StatelessWidget {
  const StandardNumericKeypad({
    super.key,
    required this.keys,
    required this.keyFor,
    required this.onPress,
  });

  final List<String> keys;
  final Key Function(String) keyFor;
  final ValueChanged<String> onPress;

  @override
  Widget build(BuildContext context) {
    const gap = 6.0;
    final height = (MediaQuery.sizeOf(context).height * .075).clamp(48.0, 62.0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var start = 0; start < keys.length; start += 3) ...[
          if (start != 0) const SizedBox(height: gap),
          Row(
            textDirection: TextDirection.ltr,
            children: [
              for (var i = start; i < start + 3 && i < keys.length; i++) ...[
                if (i != start) const SizedBox(width: gap),
                Expanded(
                  child: SizedBox(
                    height: height,
                    child: FilledButton(
                      key: keyFor(keys[i]),
                      onPressed: () => onPress(keys[i]),
                      style: answerControlStyle(context),
                      child: keys[i] == '⌫'
                          ? Icon(
                              Icons.backspace_outlined,
                              size: 24,
                              semanticLabel: L.t('a11yErase'),
                            )
                          : FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                keys[i],
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}
