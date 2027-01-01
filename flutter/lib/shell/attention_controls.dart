import 'package:flutter/material.dart';

import 'attention_presentation.dart';
import 'game_colors.dart';
import 'game_shell.dart';
import 'tap_latency.dart';

const attentionControlRadius = 18.0;

double attentionActionHeightOf(BuildContext context) =>
    AttentionRoundBody.contains(context) ? AttentionRoundBody.actionHeight : 56;

/// Response controls reuse the chrome's roles, even over an older Classic
/// game field. Pass a signal colour only when identifying it is the task.
GameColors attentionControlColors(BuildContext context) =>
    GameShell.auroraFrameOf(context)?.extension<GameColors>() ??
    GameColors.of(context);

/// Tonal faces from the active frame. Keep neutral choices equally prominent;
/// a stronger fill must never advertise a "better" answer.
({Color face, Color ink}) attentionControlTone(BuildContext context) {
  final colors = attentionControlColors(context);
  final frame = GameShell.auroraFrameOf(context) ?? Theme.of(context);
  return frame.brightness == Brightness.light
      ? (face: colors.onCell, ink: colors.cell)
      : (
          face: Color.lerp(colors.cellAlt, colors.selected, .19)!,
          ink: colors.onCell,
        );
}

ButtonStyle attentionControlStyle(BuildContext context, {Color? signal}) {
  final colors = attentionControlColors(context);
  final tone = attentionControlTone(context);
  final frame = GameShell.auroraFrameOf(context);
  final dark = (frame ?? Theme.of(context)).brightness == Brightness.dark;
  final glass = frame == null ? null : ChromePalette.of(dark);
  final fill = signal ?? glass?.glass ?? tone.face;
  final ink = signal == null
      ? glass?.text ?? tone.ink
      : signal.computeLuminance() >= .179
      ? Colors.black
      : Colors.white;
  final radius = BorderRadius.circular(attentionControlRadius);
  final disabledFace = signal == null ? colors.cellAlt : fill;
  return FilledButton.styleFrom(
    padding: EdgeInsets.symmetric(horizontal: signal == null ? 8 : 4),
    minimumSize: Size.zero,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    elevation: 0,
    backgroundColor: fill,
    foregroundColor: ink,
    disabledBackgroundColor: disabledFace,
    disabledForegroundColor: signal == null ? colors.notesInk : ink,
    shape: RoundedRectangleBorder(borderRadius: radius),
  ).copyWith(
    elevation: glass == null
        ? null
        : WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.disabled) ||
                    states.contains(WidgetState.pressed)
                ? 0
                : 2.5,
          ),
    shadowColor: glass == null
        ? null
        : const WidgetStatePropertyAll(ChromePilot.shadow),
    side: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.focused)
          ? BorderSide(width: 2, color: ink)
          : BorderSide.none,
    ),
    backgroundBuilder: glass == null
        ? null
        : (context, states, child) {
            final disabled = states.contains(WidgetState.disabled);
            final pressed = states.contains(WidgetState.pressed);
            final focused = states.contains(WidgetState.focused);
            final contrastInk = disabled && signal == null
                ? colors.notesInk
                : ink;
            final surface = disabled ? disabledFace : fill;
            final edge = signal == null
                ? glass.gold
                : Color.lerp(signal, glass.goldSoft, .45)!;
            Color tint(Color other, double amount) =>
                _glassTint(surface, other, amount, contrastInk);
            final gloss = dark ? glass.glow : glass.glassTop;
            final shade = dark ? glass.background : ChromePilot.ringLight.last;
            final stops = disabled
                ? [tint(gloss, .13), surface, tint(shade, .14), surface]
                : pressed
                ? [
                    tint(shade, .65),
                    tint(shade, .35),
                    surface,
                    tint(gloss, .23),
                  ]
                : [
                    tint(gloss, .92),
                    tint(gloss, .62),
                    tint(gloss, .39),
                    tint(dark ? shade : glass.glow, .33),
                    tint(dark ? shade : glass.glow, .43),
                    tint(shade, .86),
                    tint(shade, 1),
                  ];
            // Ink paints below the splash and leaves the hit rectangle intact.
            return Ink(
              decoration: BoxDecoration(
                borderRadius: radius,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: stops,
                  stops: disabled || pressed
                      ? const [0, .18, .75, 1]
                      : const [0, .08, .37, .62, .86, .94, 1],
                ),
                border: Border.all(
                  color: focused
                      ? contrastInk
                      : Color.lerp(surface, edge, disabled ? .32 : .72)!,
                  width: focused ? 2 : 1.2,
                ),
              ),
              child: child,
            );
          },
  );
}

Color _glassTint(Color base, Color other, double amount, Color ink) {
  final tint = Color.lerp(base, other, amount)!;
  final a = tint.computeLuminance() + .05;
  final b = ink.computeLuminance() + .05;
  return (a > b ? a / b : b / a) >= 4.5 ? tint : base;
}

class AttentionActionRow extends StatelessWidget {
  const AttentionActionRow({
    super.key,
    required this.children,
    this.physicalOrder = false,
  });

  final List<Widget> children;
  final bool physicalOrder;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 544),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Row(
          textDirection: physicalOrder ? TextDirection.ltr : null,
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i != 0) const SizedBox(width: 8),
              Expanded(child: child),
            ],
          ],
        ),
      ),
    ),
  );
}

class AttentionAction extends StatelessWidget {
  const AttentionAction({
    super.key,
    required this.buttonKey,
    required this.onPressed,
    this.label,
    this.icon,
    this.semanticLabel,
    this.signal,
    this.latency,
  });

  final Key buttonKey;
  final VoidCallback? onPressed;
  final String? label, semanticLabel, latency;
  final IconData? icon;
  final Color? signal;

  @override
  Widget build(BuildContext context) {
    final button = SizedBox(
      height: attentionActionHeightOf(context),
      child: FilledButton(
        key: buttonKey,
        onPressed: onPressed,
        style: attentionControlStyle(context, signal: signal),
        child: Semantics(
          label: semanticLabel,
          excludeSemantics: semanticLabel != null,
          child: label == null
              ? icon == null
                    ? const SizedBox.expand()
                    : Icon(icon, size: 28)
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        Icon(icon, size: 24),
                        const SizedBox(width: 8),
                      ],
                      Text(
                        label!,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
    return latency == null
        ? button
        : TapLatency(where: latency!, child: button);
  }
}
