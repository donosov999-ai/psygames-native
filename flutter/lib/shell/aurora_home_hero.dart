import 'package:flutter/material.dart';

import 'design_template.dart';
import 'game_shell.dart';
import 'chrome_art.dart';
import 'pilot_press_response.dart';

/// 🔴 КАРТОЧКА ЗАРЯДКИ НА ГЛАВНОЙ В «АВРОРЕ» — иллюстрация во всю карточку, слева название,
/// пояснение и кнопка (лист 01 Codex, «Тренировка дня»; компактный реф главной 30.10 —
/// HOME_DESIGN_REF.md: «иллюстративная шапка без Синапса», питомец остаётся в шапке экрана).
///
/// Картинки две — тёмная и светлая (`assets/aurora_hubs/home_hero_brain_<тема>.webp`, 1280×720,
/// мозг со свечением), левая часть нарисована спокойной под текст. Текст и действие — из той же карточки `warmup`
/// модели главной, что и в Classic: своих строк и своего перехода у карточки нет.
class AuroraHomeHero extends StatelessWidget {
  const AuroraHomeHero({
    super.key,
    required this.title,
    required this.sub,
    required this.cta,
    required this.onTap,
    this.chip,
  });

  final String title;
  final String sub;
  final String cta;
  final VoidCallback onTap;

  /// Серия дней зарядки («🔥3») — та же строка `chip` карточки модели, что и в Classic
  /// (`home_model.dart`). Нет серии — нет плашки. Без неё «Аврора» прятала серию с главной.
  final String? chip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final text = auroraToken('text', dark: dark)!;
    final secondary = auroraToken('textSecondary', dark: dark)!;
    final border = auroraToken('border', dark: dark)!;
    // Кнопка — оранжевая, как на листе и как главная кнопка паузы (решение Дениса 29.10), а не
    // акцент профиля: один цвет действия «Авроры» на всё приложение.
    const onAccent = GameShell.onPauseYellow;
    return Padding(
      key: const ValueKey('aurora-home-hero'),
      padding: const EdgeInsets.only(top: 4, bottom: 16),
      // Высота — не меньше пропорций картинки, но растёт под текст: при крупном шрифте (×2)
      // название, пояснение и кнопка не обрезаются, картинка остаётся фоном (cover).
      child: LayoutBuilder(
        builder: (context, box) => ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (box.maxWidth * .43).clamp(144.0, 230.0),
          ),
          child: Material(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: border),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Image.asset(
                      dark
                          ? 'assets/aurora_game_chrome/home_training_hero_pilot.png'
                          : 'assets/aurora_game_chrome/home_training_hero_light_v2.png',
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: AlignmentDirectional.centerStart,
                            end: AlignmentDirectional.centerEnd,
                            colors: [
                              auroraToken('surface', dark: dark)!,
                              auroraToken(
                                'surface',
                                dark: dark,
                              )!.withValues(alpha: .93),
                              auroraToken(
                                'surface',
                                dark: dark,
                              )!.withValues(alpha: 0),
                            ],
                            stops: const [0, .48, .73],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (chip != null && chip!.isNotEmpty)
                    Positioned(
                      top: 14,
                      right: 14,
                      child: Semantics(
                        container: true,
                        child: DecoratedBox(
                          key: const ValueKey('aurora-home-hero-chip'),
                          decoration: BoxDecoration(
                            color: auroraToken(
                              'surface',
                              dark: dark,
                            )!.withValues(alpha: .85),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: border),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            child: Text(
                              chip!,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: text,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      16,
                      12,
                      16,
                      12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FractionallySizedBox(
                          widthFactor: 0.55,
                          child: Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 24,
                              height: 1.15,
                              fontWeight: FontWeight.w700,
                              color: text,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        FractionallySizedBox(
                          widthFactor: 0.5,
                          child: Text(
                            sub,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.3,
                              color: secondary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: 220,
                            minHeight: 48,
                          ),
                          child: PilotPressResponse(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(24),
                                image: ChromeArt.actionOn(context),
                              ),
                              child: FilledButton.icon(
                                key: const ValueKey('aurora-home-hero-start'),
                                onPressed: onTap,
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  shadowColor: Colors.transparent,
                                  foregroundColor: onAccent,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                  minimumSize: const Size(48, 48),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                ),
                                icon: const Icon(Icons.arrow_forward_rounded),
                                label: Text(
                                  cta,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
