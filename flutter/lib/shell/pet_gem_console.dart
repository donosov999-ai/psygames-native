import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'chrome_art.dart';
import 'game_colors.dart';
import 'l10n.dart';
import 'tab_chrome.dart';
import 'web_theme.dart';

/// Одно из четырёх главных действий под лапами.
class PetAction {
  const PetAction({
    required this.id,
    required this.emoji,
    required this.title,
    required this.semantics,
    required this.onTap,
    this.hint,
    this.badge,
    this.alert = false,
    this.primary = false,
  });

  /// Ключ виджета: его ищут тесты и подсказки.
  final String id;
  final String emoji, title, semantics;
  final String? hint;

  /// Ярлычок над кнопкой: цена еды или отметка «уже чистый».
  final String? badge;

  /// Очков не хватает — цена красная.
  final bool alert;
  final bool primary;

  /// `null` — сейчас нажать нельзя.
  final VoidCallback? onTap;
}

/// Fixed companion scene. Speech is rendered outside this scene.
class PetGemConsole extends StatelessWidget {
  const PetGemConsole({
    super.key,
    required this.name,
    required this.stage,
    required this.portrait,
    required this.look,
    required this.actions,
  });
  final Widget name, portrait, look;
  final String stage;
  final List<PetAction> actions;

  static const _maxFont = 14.0, _minFont = 11.0;
  static const _inset = 4.0, _emoji = 25.0;

  static TextStyle _titleStyle(BuildContext context, double size) =>
      DefaultTextStyle.of(context).style.merge(
        TextStyle(fontSize: size, height: 1.15, fontWeight: FontWeight.w800),
      );

  /// Самый крупный кегль, при котором ни одно слово не рвётся и подпись не длиннее двух строк.
  /// Он один на все четыре кнопки: разнобой размеров читается как разная важность.
  /// Третье — уместились ли подписи; при самом мелком кегле могут и не уместиться.
  static (double, double, bool) _fit(
    BuildContext context,
    List<PetAction> actions,
    double width,
  ) {
    final scaler = MediaQuery.textScalerOf(context);
    var height = 0.0;
    for (var size = _maxFont; ; size -= .5) {
      var fits = true;
      height = 0;
      for (final a in actions) {
        final p = TextPainter(
          text: TextSpan(text: a.title, style: _titleStyle(context, size)),
          textAlign: TextAlign.center,
          textDirection: Directionality.of(context),
          textScaler: scaler,
        )..layout();
        // Ширину самого длинного слова меряем до переноса: после него движок отдаёт ширину обрывка.
        final word = p.minIntrinsicWidth;
        p.layout(maxWidth: width);
        if (word > width || p.computeLineMetrics().length > 2) fits = false;
        height = math.max(height, p.height);
        p.dispose();
      }
      if (fits || size <= _minFont) return (size, height, fits);
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = math.min(box.maxWidth, 390.0);
      final scaler = MediaQuery.textScalerOf(context);
      final large = scaler.scale(1) > 1.25;
      double widthOf(int columns) => (width - 12 - (columns - 1) * 5) / columns;
      (double, double, bool) fit(int columns) => _fit(
        context,
        actions,
        math.max(30, widthOf(columns) - _inset * 2 - 2),
      );
      var columns = large ? 2 : 4;
      var (font, textHeight, fits) = fit(columns);
      // На узком экране длинное слово («Погладить») в четверть ширины не входит — тогда два ряда.
      if (!fits && columns == 4) {
        columns = 2;
        (font, textHeight, fits) = fit(columns);
      }
      final buttonWidth = widthOf(columns);
      final buttonHeight = math.max(
        72.0,
        textHeight + scaler.scale(_emoji) * 1.2 + _inset * 2 + 8,
      );
      final rows = (actions.length / columns).ceil();
      final controlsHeight = buttonHeight * rows + (rows - 1) * 12;
      final headHeight = math.max(48.0, scaler.scale(12) * 1.2 + 24);
      final height = math.max(width, 24 + headHeight + controlsHeight + 180);
      final dark = Theme.of(context).brightness == Brightness.dark;
      return Center(
        child: SizedBox(
          width: width,
          height: height,
          child: Container(
            key: const ValueKey('pet-gem-stage'),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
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
                          alignment: Alignment.center,
                          child: Text(
                            stage,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14,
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
                  child: portrait,
                ),
                // Имя облика лежало прямо на узоре пьедестала и терялось.
                Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: WebTheme.of(context).surface.withValues(alpha: .86),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(start: 14),
                      child: look,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 5,
                  runSpacing: 12,
                  children: [
                    for (final action in actions)
                      SizedBox(
                        width: buttonWidth,
                        height: buttonHeight,
                        child: _PetActionButton(
                          action,
                          style: _titleStyle(context, font),
                        ),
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

/// Гранёная рамка остаётся по краю, а подпись лежит на ровной плашке: по узору её было не прочесть.
class _PetActionButton extends StatelessWidget {
  const _PetActionButton(this.action, {required this.style});
  final PetAction action;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final web = WebTheme.of(context);
    final scheme = Theme.of(context).colorScheme;
    final enabled = action.onTap != null;
    final plate = action.primary ? ChromeArt.actionFill(context) : web.surface;
    final ink = action.primary ? ChromePilot.onGoldAction : web.text;
    return Semantics(
      button: true,
      enabled: enabled,
      label: action.semantics,
      hint: action.hint,
      excludeSemantics: true,
      onTap: action.onTap,
      child: GestureDetector(
        key: ValueKey(action.id),
        behavior: HitTestBehavior.opaque,
        onTap: action.onTap,
        child: Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: ChromeArt.panel(context, square: true),
              child: Padding(
                padding: const EdgeInsets.all(PetGemConsole._inset),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: plate.withValues(alpha: .95),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Opacity(
                          opacity: enabled ? 1 : .55,
                          child: Text(
                            action.emoji,
                            style: const TextStyle(
                              fontSize: PetGemConsole._emoji,
                              height: 1.2,
                            ),
                          ),
                        ),
                        Text(
                          action.title,
                          textAlign: TextAlign.center,
                          style: style.copyWith(color: ink),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (action.badge case final badge?)
              Positioned(
                top: -9,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    key: ValueKey('${action.id}-badge'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: web.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: action.alert ? scheme.error : web.border,
                      ),
                    ),
                    child: Text(
                      badge,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                        color: action.alert ? scheme.error : web.text,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
