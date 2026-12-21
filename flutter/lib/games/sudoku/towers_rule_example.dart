/// НАГЛЯДНЫЙ пример правила «Небоскрёбов» (SDK-03, 21.12.2026).
///
/// ПОВОД — отзывы `812b1cfa…` и `9412e271…`: вариант Тэтхэма трудно отличить
/// от обычного, а правило понятно не сразу. Во всплывающих правилах примеры
/// крайних подсказок 1 и 6 уже были, но АБЗАЦАМИ (`sudokuEx_towers`). Здесь —
/// тот же пример МАЛЕНЬКОЙ СХЕМОЙ, по существующему пути мини-схем правил
/// (`rule_help.dart`): ряд 1→3→2, смотрим от левого края, видны 1 и 3,
/// двойку закрыла тройка — поэтому подсказка «2».
///
/// 🔴 ЦВЕТА — ТОЛЬКО РОЛИ ТЕМЫ И `GameColors`: храповик
/// `hardcoded_colors_ratchet_test` не даёт добавлять литералы.
library;

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/l10n.dart';

class TowersRuleExample extends StatelessWidget {
  const TowersRuleExample({super.key});

  /// Высоты ряда из примера: 1→3→2.
  static const towers = [1, 3, 2];

  /// С левого края видны 1 и 3; двойку закрыла тройка.
  static const hiddenDigit = 2;

  /// Сколько башен видно с края — подсказка у ряда.
  static const clue = 2;

  static const _unit = 15.0;
  static const _width = 26.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final roles = GameColors.of(context);
    return Semantics(
      key: const Key('towers-rule-example'),
      container: true,
      label: L.t('sudokuTowersExampleA11y'),
      child: ExcludeSemantics(
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.visibility_outlined,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 6),
                  Container(
                    key: const Key('towers-example-clue'),
                    width: _width,
                    height: _width,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: roles.boardLineStrong),
                    ),
                    child: Text(
                      '$clue',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 8),
              for (final (index, height) in towers.indexed)
                _tower(
                  context,
                  index: index,
                  height: height,
                  hidden: height == hiddenDigit && index == 2,
                  roles: roles,
                  scheme: scheme,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tower(
    BuildContext context, {
    required int index,
    required int height,
    required bool hidden,
    required GameColors roles,
    required ColorScheme scheme,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            key: Key('towers-example-bar-$index'),
            width: _width,
            height: _unit * height,
            decoration: BoxDecoration(
              color: hidden ? scheme.surfaceContainerHighest : roles.highlight,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(4),
              ),
              border: Border.all(color: roles.boardLine),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            key: hidden ? Key('towers-example-hidden-$height') : null,
            '$height',
            style: theme.textTheme.labelMedium?.copyWith(
              color: hidden ? scheme.onSurfaceVariant : scheme.onSurface,
              fontWeight: FontWeight.w700,
              decoration: hidden ? TextDecoration.lineThrough : null,
            ),
          ),
        ],
      ),
    );
  }
}
