import 'package:flutter/material.dart';

import 'aurora_scope.dart';
import 'game_colors.dart';

/// A common answer baseline. The field always gets the same height, including
/// rounds with on-board input or a temporarily absent response. Taller controls
/// (the top row of Choice RT) can extend into the field, but still receive
/// pointer events because this stack spans both the field and the dock.
class AttentionRoundBody extends StatelessWidget {
  const AttentionRoundBody({super.key, required this.field, this.toolbar});

  static const actionHeight = 64.0;
  static const dockHeight = actionHeight + 8 + 12;

  final Widget field;
  final Widget? toolbar;

  static bool contains(BuildContext context) =>
      context.findAncestorWidgetOfExactType<AttentionRoundBody>() != null;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Column(
        children: [
          Expanded(child: field),
          const SizedBox(
            height: dockHeight,
            width: double.infinity,
            key: Key('attention-response-dock'),
          ),
        ],
      ),
      if (toolbar != null)
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Align(
            alignment: Alignment.bottomCenter,
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 544),
              child: toolbar!,
            ),
          ),
        ),
    ],
  );
}

/// Same passive canvas for the attention hub's live tasks. The inset is paint
/// only: it never shrinks the signal or intercepts a response (including
/// Go/No-Go, where the whole field is the input).
class AttentionPlayfield extends StatelessWidget {
  const AttentionPlayfield({super.key, required this.child, this.maxSize});

  final Widget child;
  final Size? maxSize;

  static bool contains(BuildContext context) =>
      context.findAncestorWidgetOfExactType<AttentionPlayfield>() != null;

  @override
  Widget build(BuildContext context) {
    final roles =
        AuroraFrame.of(context)?.extension<GameColors>() ??
        GameColors.of(context);
    final surface = Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          left: 12,
          right: 12,
          top: 6,
          bottom: 6,
          child: IgnorePointer(
            child: DecoratedBox(
              key: const Key('attention-playfield-surface'),
              decoration: BoxDecoration(
                color: roles.cell,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: roles.boardLine),
              ),
            ),
          ),
        ),
        Align(alignment: Alignment.center, child: child),
      ],
    );
    final size = maxSize;
    if (size == null) return surface;
    // Only the passive card shrinks; the answer dock and shell keep their sizes.
    return LayoutBuilder(
      builder: (context, bounds) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: size.width + 24,
            maxHeight: (bounds.maxHeight * .88)
                .clamp(0.0, size.height + 12)
                .toDouble(),
          ),
          child: surface,
        ),
      ),
    );
  }
}

const _routeIllustrations = <String, String>{
  'stroop': 'ink-tiles',
  'stroop-emotional': 'ink-tiles',
  'flanker': 'arrow-tokens',
  'simon': 'arrow-tokens',
  'choice-rt': 'arrow-tokens',
  'ant': 'arrow-tokens',
  'cpt': 'target-stream',
  'switching-task': 'target-stream',
  'inhibition': 'go-stop',
  'go-no-go': 'go-stop',
  'stop-signal': 'go-stop',
  'wcst': 'sorting-cards',
  'posner': 'target-windows',
  'prl': 'deck-backs',
  'bart': 'risk-balloon',
  'iowa': 'deck-backs',
  'roll-and-bank': 'ivory-die',
};

class AttentionIllustration extends StatelessWidget {
  const AttentionIllustration({
    super.key,
    required this.asset,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.fallback,
  });

  final String asset;
  final double? width, height;
  final BoxFit fit;
  final Widget? fallback;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/attention_studio/$asset.png',
    width: width,
    height: height,
    fit: fit,
    excludeFromSemantics: true,
    errorBuilder: (context, error, stack) =>
        fallback ?? const SizedBox.shrink(),
  );
}

/// Illustration plus real static example. Artwork never becomes a stimulus or
/// shows up during a timed trial. The games that render their own object art
/// already show it in their preview, so they don't get a duplicate picture.
class AttentionPreviewPlate extends StatelessWidget {
  const AttentionPreviewPlate({
    super.key,
    required this.slug,
    required this.example,
    this.objectArt = false,
  });

  final String slug;
  final Widget example;
  final bool objectArt;

  @override
  Widget build(BuildContext context) {
    final art = _routeIllustrations[slug];
    if (art == null || objectArt) return example;
    return LayoutBuilder(
      builder: (context, size) {
        if (!size.hasBoundedWidth || size.maxWidth < 200) return example;
        final side = (size.maxWidth * .30).clamp(64.0, 108.0).toDouble();
        return Row(
          children: [
            AttentionIllustration(
              key: ValueKey('attention-art-$slug'),
              asset: art,
              width: side,
              height: side,
            ),
            const SizedBox(width: 10),
            Expanded(child: Center(child: example)),
          ],
        );
      },
    );
  }
}
