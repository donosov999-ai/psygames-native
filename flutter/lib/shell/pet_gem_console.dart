import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'chrome_art.dart';
import 'l10n.dart';
import 'tab_chrome.dart';

/// Fixed companion scene. Speech is rendered outside this scene.
class PetGemConsole extends StatelessWidget {
  const PetGemConsole({
    super.key,
    required this.name,
    required this.stage,
    required this.portrait,
    required this.look,
    required this.controls,
    required this.controlLabels,
    this.playOverlay,
  });
  final Widget name, portrait, look;
  final String stage;
  final List<Widget> controls;
  final List<String> controlLabels;
  final Widget? playOverlay;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = math.min(box.maxWidth, 390.0);
      final scaler = MediaQuery.textScalerOf(context);
      final large = scaler.scale(1) > 1.25;
      final columns = large ? 2 : 4;
      final buttonWidth = (width - 16 - (columns - 1) * 6) / columns;
      var textHeight = 0.0;
      for (final label in controlLabels) {
        final p = TextPainter(
          text: TextSpan(
            text: label,
            style: const TextStyle(
              fontSize: 11.5,
              height: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
          textDirection: Directionality.of(context),
          textScaler: scaler,
        )..layout(maxWidth: math.max(30, buttonWidth - 8));
        textHeight = math.max(textHeight, p.height);
        p.dispose();
      }
      final buttonHeight = math.max(68.0, textHeight + 36);
      final rows = (controls.length / columns).ceil();
      final controlsHeight = buttonHeight * rows + (rows - 1) * 6;
      final headHeight = math.max(48.0, scaler.scale(12) * 1.2 + 24);
      final height = math.max(width, 24 + headHeight + controlsHeight + 180);
      final dark = Theme.of(context).brightness == Brightness.dark;
      return Center(
        child: SizedBox(
          width: width,
          height: height,
          child: Container(
            key: const ValueKey('pet-gem-stage'),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              image: DecorationImage(
                image: AssetImage(
                  'assets/aurora_tab_panels/pet-stage-${dark ? 'dark' : 'light'}.png',
                ),
                fit: BoxFit.cover,
                alignment: Alignment.bottomCenter,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: headHeight,
                  child: Row(
                    children: [
                      Flexible(
                        flex: 2,
                        child: Container(
                          constraints: const BoxConstraints(
                            minWidth: 44,
                            minHeight: 44,
                          ),
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface
                                .withValues(alpha: .82),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Theme.of(context)
                                  .colorScheme
                                  .outlineVariant,
                            ),
                          ),
                          child: Text(
                            stage,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        flex: 5,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            image: ChromeArt.surface(context, ChromeArt.header(dark)),
                          ),
                          child: name,
                        ),
                      ),
                      const SizedBox(width: 4),
                      SizedBox(
                        width: 44,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface
                                .withValues(alpha: .65),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: IconButton(
                            key: const ValueKey('pet-shop'),
                            tooltip: L.t('shop'),
                            onPressed: TabChromeHost.open == null
                                ? null
                                : () => TabChromeHost.open!('/shop'),
                            icon: Image.asset(
                              'assets/aurora_game_chrome/home_icons_approved/shop.png',
                              width: 28,
                              height: 28,
                              excludeFromSemantics: true,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(child: portrait),
                      if (playOverlay != null)
                        Positioned.fill(
                          left: 50,
                          right: 50,
                          top: 8,
                          child: playOverlay!,
                        ),
                    ],
                  ),
                ),
                Center(child: look),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final control in controls)
                      SizedBox(
                        width: buttonWidth,
                        height: buttonHeight,
                        child: control,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
