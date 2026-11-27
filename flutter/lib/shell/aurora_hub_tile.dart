import 'package:flutter/material.dart';

import 'design_template.dart';
import 'chrome_art.dart';
import 'game_colors.dart';

/// 🔴 ПЛИТКА РАЗВИЛКИ В «АВРОРЕ» — иллюстрация во всю плитку, подпись поверх.
///
/// Референс — лист 01 Codex (вкладка «Игры»): объект со свечением на тёмной сцене,
/// название и «›» снизу. Картинок по ДВЕ на развилку — тёмная и светлая (решение
/// Дениса 28.10.2026), рисует один исполнитель, чтобы стиль был единым
/// (`flutter/DESIGN_SYSTEM.md`, правило 7). Подпись — кодом: на картинке текста нет,
/// поэтому она переводится на 12 языков как все строки.
///
/// Classic эту плитку не видит: [CatalogKit.tile] зовёт её только под «Авророй».
class AuroraHubTile extends StatelessWidget {
  const AuroraHubTile({
    super.key,
    required this.asset,
    required this.title,
    required this.onTap,
    this.hubCount,
    this.iconFile,
    this.glyph = Icons.extension_outlined,
    this.starsCompleted = 0,
    this.showStars = false,
    this.description = '',
    this.skill = '',
    this.readableTitle = false,
  });

  final String? asset;
  final String? iconFile;
  final IconData glyph;
  final int starsCompleted;
  final bool showStars;
  final bool readableTitle;
  final String description, skill;
  final String title;
  final VoidCallback onTap;

  /// Число игр за развилкой.
  final int? hubCount;

  /// Развилки, для которых нарисованы картинки (`assets/aurora_hubs/<ключ>_<тема>.webp`).
  /// Ключ — адрес развилки без `/games/`.
  static const slugs = {
    'span', 'mnemonics-hub', 'chess-hub', 'attention-conflict', 'search-hub', 'sudoku-hub',
    'spatial-hub', 'sorting-hub', 'relaxation-hub', 'counting-hub', 'words-hub', 'hearing-hub',
    'languages-hub',
  };

  /// Картинка развилки под тему; `null` — для этого адреса её нет, рисуется прежняя плитка.
  static String? assetFor(String route, {required bool dark}) {
    final slug = route.startsWith('/games/') ? route.substring(7) : route;
    if (!slugs.contains(slug)) return null;
    return 'assets/aurora_hubs/${slug}_${dark ? 'dark' : 'light'}.webp';
  }

  /// Разделы каталога с картинками (`assets/aurora_sections/<раздел>_<тема>.webp`, 720×360):
  /// «Любимые разделы» главной под «Авророй» — лист 01, решение Дениса 29.10 (Q1).
  static const sectionIds = {'memory', 'attention', 'logic', 'intuition', 'action', 'recovery'};

  /// Картинка раздела под тему; `null` — для этого раздела её нет.
  static String? sectionAssetFor(String id, {required bool dark}) =>
      sectionIds.contains(id) ? 'assets/aurora_sections/${id}_${dark ? 'dark' : 'light'}.webp' : null;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final surface = auroraToken('surface', dark: dark)!;
    final text = auroraToken('text', dark: dark)!;
    final secondary = auroraToken('textSecondary', dark: dark)!;
    final border = auroraToken('border', dark: dark)!;
    return Semantics(
      button: true,
      label: [title, description, skill].where((s) => s.isNotEmpty).join('. '),
      child: DecoratedBox(decoration: ChromeArt.panel(context, square: true), child: Padding(
        padding: const EdgeInsets.all(5), child: Material(
        color: surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (asset != null) Image.asset(asset!, fit: BoxFit.cover, alignment: Alignment.topCenter)
              else Positioned.fill(bottom: 42, child: Center(child: iconFile != null
                ? FractionallySizedBox(widthFactor: .58, heightFactor: .72,
                    child: Image.asset('assets/game_icons/$iconFile', fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => Icon(glyph, size: 40, color: secondary)))
                : Icon(glyph, size: 46, color: secondary))),
              if (showStars) PositionedDirectional(top: 8, end: 8,
                child: Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(color: surface.withValues(alpha: .9), borderRadius: BorderRadius.circular(8)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.star_rounded, size: 12, color: ChromePilot.jewelStar),
                    const SizedBox(width: 2),
                    Text('$starsCompleted/15', style: TextStyle(color: text, fontSize: 10, fontWeight: FontWeight.w700)),
                  ]))),
              // Нижние ~30 % картинки нарисованы спокойными — подпись читается и без
              // затемнения, но на узкой плитке картинка уходит ниже, отсюда мягкий слой.
              if (!readableTitle) Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 56,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [surface.withValues(alpha: 0), surface.withValues(alpha: 0.88)],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: readableTitle ? 0 : 14,
                right: readableTitle ? 0 : 8,
                bottom: readableTitle ? 0 : 10,
                child: Container(
                  color: readableTitle ? surface : null,
                  padding: readableTitle
                      ? const EdgeInsetsDirectional.fromSTEB(10, 6, 6, 7)
                      : null,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: readableTitle ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: text),
                      ),
                    ),
                    if (hubCount != null)
                      Text('$hubCount',
                          key: const ValueKey('aurora-hubcount'),
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: secondary)),
                    Icon(Icons.chevron_right, size: 20, color: text),
                  ],
                ),
                  if (!readableTitle && asset == null && description.isNotEmpty)
                    Text(description, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: secondary)),
                  if (!readableTitle && asset == null && skill.isNotEmpty)
                    Text(skill, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, color: secondary)),
                ])),
              ),
            ],
          ),
        ),
      ))),
    );
  }
}
