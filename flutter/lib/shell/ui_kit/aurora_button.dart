import 'package:flutter/material.dart';

import '../aurora_glass.dart';
import '../design_template.dart';
import '../game_colors.dart';

/// Кнопка «Авроры» — лист 15: главная оранжевая с тёмным текстом, прочие обведённые на поверхности.
/// Высота 52 (кнопки «Авроры» ≥ 48, `PROJECT_REF.md`), скругление 14, подпись в одну строку.
/// Оранжевый — `GameColors.aurora(...).highlight` тёмной темы (на листе он один в обеих темах, решение Дениса
/// 29.10 15:03), текст на нём — `onStrong` тёмной темы: свой литерал не заводим (храповик цветов).
class AuroraButton extends StatelessWidget {
  const AuroraButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.primary = false,
    this.compact = false,
    this.trailing = false,
    this.wrapLabel = false,
    this.profileGlass = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  /// Главная (оранжевая) — одна на экран.
  final bool primary;

  /// Кнопка в ряду из двух: меньше шрифт и значок.
  final bool compact;

  /// Значок справа у края, подпись по центру («Следующий уровень ›» на листе 15).
  final bool trailing;

  /// A caller with a responsive layout can allow long labels to grow the button.
  final bool wrapLabel;

  /// Shared result buttons only; standard Aurora actions keep their own style.
  final bool profileGlass;

  static const regularLabelStyle = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w700,
  );

  static Color get action => GameColors.auroraDark.highlight;
  static Color get onAction => GameColors.auroraDark.onStrong;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = primary
        ? (profileGlass ? ChromePalette.of(dark).onPrimary : onAction)
        : auroraToken('text', dark: dark)!;
    final radius = BorderRadius.circular(14);
    final finish = profileGlass
        ? AuroraGlass.resultAction(context, primary: primary)
        : null;
    final button = Material(
      color: profileGlass
          ? Colors.transparent
          : primary
          ? action
          : auroraToken('surface', dark: dark),
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: primary || profileGlass
            ? BorderSide.none
            : BorderSide(color: auroraToken('border', dark: dark)!),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 12,
            vertical: wrapLabel ? 8 : 0,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (trailing)
                SizedBox(width: compact ? 20 : 22)
              else
                Icon(icon, size: compact ? 20 : 22, color: fg),
              const SizedBox(width: 10),
              Flexible(
                fit: trailing ? FlexFit.tight : FlexFit.loose,
                child: Text(
                  label,
                  maxLines: wrapLabel ? null : 1,
                  overflow: wrapLabel
                      ? TextOverflow.visible
                      : TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: regularLabelStyle.copyWith(
                    fontSize: compact ? 15 : null,
                    color: fg,
                  ),
                ),
              ),
              if (trailing) ...[
                const SizedBox(width: 10),
                Icon(icon, size: compact ? 20 : 22, color: fg),
              ],
            ],
          ),
        ),
      ),
    );
    final painted = finish == null
        ? button
        : DecoratedBox(decoration: finish, child: button);
    return wrapLabel
        ? ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: painted,
          )
        : SizedBox(height: 52, child: painted);
  }
}
