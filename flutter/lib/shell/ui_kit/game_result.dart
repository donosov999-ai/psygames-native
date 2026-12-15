import 'package:flutter/material.dart';

import '../design_template.dart';
import '../game_colors.dart';
import 'aurora_button.dart';
import 'outcome_plate.dart';

/// A non-interactive snapshot of the just-played field. Unlike arbitrary
/// result details (which may contain rewards), this can sit under the effect.
class VictoryReviewBoard extends StatelessWidget {
  const VictoryReviewBoard({super.key, required this.child, this.animationField});

  final Widget child;
  final Widget? animationField;

  @override
  Widget build(BuildContext context) => child;
}

/// Действие экрана итога: подпись, значок, нажатие. Ключ — для проб и отчёта.
class GameResultAction {
  const GameResultAction({
    required this.label,
    required this.icon,
    required this.onTap,
    this.key,
    this.trailing = false,
  });

  final String label;

  /// Значок справа («Следующий уровень ›»).
  final bool trailing;
  final IconData icon;
  final VoidCallback? onTap;
  final Key? key;
}

/// Плашка показателя: «Уровень 24 → 25», «Получено +24 балла».
class GameResultStat {
  const GameResultStat({
    required this.icon,
    required this.label,
    required this.value,
    this.iconColor,
    this.key,
  });

  final IconData icon;
  final String label;
  final String value;
  final Key? key;

  /// Цвет значка; по умолчанию — `reward` «Авроры».
  final Color? iconColor;
}

/// 🏁 ОБЩИЙ ЭКРАН ИТОГА ПАРТИИ «АВРОРЫ» — лист 15 (две правые колонки), задача 46dc791d.
///
/// Один компонент на все игры: игра передаёт исход, тексты, показатели, снимок поля и действия —
/// вид, порядок и цвета задаёт каркас. Состав листа:
///   · сверху картинка (питомец; по умолчанию — значок исхода), заголовок и строка-пояснение;
///   · победа: плашка показателей («Уровень 24 → 25», «+24 балла»);
///   · снимок поля (необязательно);
///   · главная оранжевая кнопка («Следующий уровень» / «Повторить»), под ней до двух в ряд
///     («Ещё раз», «К играм») и одна во всю ширину («Разобрать с учителем»).
///
/// Победа и поражение различаются картинкой, пояснением и составом: у победы пояснение голубое (`selected`,
/// «Отличная работа!») и плашка показателей, у поражения пояснение — причина цветом текста («Лимит ошибок
/// исчерпан»). Заголовок — цвет текста в обоих случаях, как на листе.
/// Тексты передаёт игра (они уже в её словаре) — компонент новых ключей не заводит.
class GameResultPanel extends StatelessWidget {
  const GameResultPanel({
    super.key,
    required this.won,
    required this.title,
    required this.primary,
    this.titleKey,
    this.subtitle,
    this.hero,
    this.showHero = true,
    this.metric,
    this.kicker,
    this.stats = const [],
    this.board,
    this.pair = const [],
    this.extra = const [],
    this.profileGlass = false,
    this.transparent = false,
  });

  /// Исход партии.
  final bool won;
  final bool profileGlass;
  final bool transparent;
  final String title;
  final Key? titleKey;

  /// Пояснение: «Отличная работа!» или причина поражения.
  final String? subtitle;

  /// Картинка сверху (питомец). Нет — значок исхода.
  final Widget? hero;
  final bool showHero;
  final OutcomeMetric? metric;
  final String? kicker;

  final List<GameResultStat> stats;

  /// Снимок поля.
  final Widget? board;

  /// Главное действие (оранжевая кнопка). Отсутствует, например, если сессия
  /// закончилась и следующая станет доступна позже.
  final GameResultAction? primary;

  /// До двух действий в ряд под главной.
  final List<GameResultAction> pair;

  /// Действия во всю ширину — ниже ряда.
  final List<GameResultAction> extra;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final roles = GameColors.aurora(Theme.of(context).brightness);
    final text = auroraToken('text', dark: dark)!;
    final secondary = auroraToken('textSecondary', dark: dark)!;

    Widget button(
      GameResultAction a, {
      bool primary = false,
      bool compact = false,
    }) => AuroraButton(
      key: a.key,
      label: a.label,
      icon: a.icon,
      onTap: a.onTap,
      primary: primary,
      compact: compact,
      trailing: a.trailing,
      profileGlass: profileGlass,
      wrapLabel: true,
    );

    return ColoredBox(
      color: transparent ? Colors.transparent : auroraToken('background', dark: dark)!,
      child: SafeArea(
        child: Padding(
          key: const Key('game-result'),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: OutcomePlate(
            success: won,
            profileGlass: profileGlass,
            child: ResultSections(
              content: [
                if (kicker != null)
                  Text(
                    kicker!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: secondary),
                  ),
                if (showHero)
                  Center(
                    child: SizedBox(
                      height: hero == null ? 112 : null,
                      child:
                          hero ??
                          Icon(
                            won
                                ? Icons.emoji_events_rounded
                                : Icons.replay_circle_filled_rounded,
                            key: Key(
                              won
                                  ? 'game-result-hero-won'
                                  : 'game-result-hero-lost',
                            ),
                            size: 94,
                            color: won ? roles.reward : roles.muted,
                          ),
                    ),
                  ),
                const SizedBox(height: 8),
                Text(
                  title,
                  key: titleKey ?? const Key('game-result-title'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                    color: text,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    key: const Key('game-result-subtitle'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      color: won ? roles.selected : secondary,
                    ),
                  ),
                ],
                if (metric case final value?) ...[
                  const SizedBox(height: 12),
                  OutcomeFigure(metric: value, success: won),
                ],
                if (stats.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _StatsCard(stats: stats, dark: dark, reward: roles.reward),
                ],
                if (board != null) ...[
                  const SizedBox(height: 14),
                  Center(child: board!),
                ],
              ],
              primary: primary == null ? null : button(primary!, primary: true),
              secondary: [
                if (pair.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final (i, a) in pair.take(2).indexed) ...[
                        if (i > 0) const SizedBox(width: 10),
                        Expanded(child: button(a, compact: pair.length > 1)),
                      ],
                    ],
                  ),
                ],
                for (final a in extra) ...[
                  const SizedBox(height: 10),
                  button(a),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The review may exceed the space left after the header and game controls.
/// Scroll it independently so the primary outcome action remains reachable.
class ResultSections extends StatelessWidget {
  const ResultSections({
    super.key,
    required this.content,
    this.primary,
    this.secondary = const [],
  });

  final List<Widget> content;
  final Widget? primary;
  final List<Widget> secondary;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final pinSecondary = box.maxHeight >= 275 && secondary.length <= 2 &&
          MediaQuery.textScalerOf(context).scale(16) <= 24;
      Widget column(List<Widget> children) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      );
      if (!box.hasBoundedHeight) {
        return column([...content, ?primary, ...secondary]);
      }
      return column([
        Flexible(
          child: SingleChildScrollView(
            child: column([
              ...content,
              if (!pinSecondary) ...secondary,
            ]),
          ),
        ),
        if (primary != null) ...[const SizedBox(height: 8), primary!],
        if (pinSecondary) ...secondary,
      ]);
    },
  );
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({
    required this.stats,
    required this.dark,
    required this.reward,
  });

  final List<GameResultStat> stats;
  final bool dark;
  final Color reward;

  @override
  Widget build(BuildContext context) {
    final text = auroraToken('text', dark: dark)!;
    final secondary = auroraToken('textSecondary', dark: dark)!;
    return Container(
      key: const Key('game-result-stats'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: auroraToken('raised', dark: dark),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: auroraToken('border', dark: dark)!),
      ),
      child: Row(
        children: [
          for (final (i, s) in stats.indexed) ...[
            if (i > 0)
              Container(
                width: 1,
                height: 40,
                margin: const EdgeInsets.symmetric(horizontal: 12),
                color: auroraToken('border', dark: dark),
              ),
            Expanded(
              child: Row(
                key: s.key,
                children: [
                  Icon(s.icon, size: 40, color: s.iconColor ?? reward),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, color: secondary),
                        ),
                        Text(
                          s.value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: text,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
