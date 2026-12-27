/// Экран настройки игры: настройки прокручиваются, «Начать» прибита снизу и видна без
/// прокрутки — как веб `GameSetupBar` (отчёт 02.09.2026: «не мотать экран вниз, чтобы
/// запустить»). Нужен, когда на настройке есть выбор режима: на 320×568 она выше поля.
library;

import 'package:flutter/material.dart';

import 'game_preset.dart';
import 'l10n.dart';
import 'leaderboard_panel.dart';
import 'level_ladder.dart';
import 'level_map.dart';

/// Personal entry is never inserted into a workout, transit, or quick launch.
bool showPersonalGameHome(bool ready) =>
    ready && !GamePreset.autostart && !GamePreset.isTransit;

/// A pre-game surface for passive native previews or catalog artwork.
/// A preview must render data only; never mount a live game here.
class GameSetupPreview extends StatelessWidget {
  const GameSetupPreview({
    super.key,
    required this.art,
    required this.fallback,
    this.previewHeight = height,
    this.artFit = BoxFit.contain,
    this.squareArt = false,
  });

  final String? art;
  final Widget fallback;
  final double previewHeight;
  final BoxFit artFit;
  final bool squareArt;
  static const double height = 146;

  /// Same preview window for every trail, including the Sudoku reference.
  static const double trailHeight = 224;

  @override
  Widget build(BuildContext context) {
    if (squareArt && art != null) {
      return LayoutBuilder(
        builder: (_, box) {
          final side = box.maxWidth.clamp(0.0, 320.0).toDouble();
          return Center(
            child: SizedBox(width: side, child: _card(side)),
          );
        },
      );
    }
    return _card(previewHeight);
  }

  Widget _card(double height) => Card(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: SizedBox(
      width: double.infinity,
      height: height,
      child: Center(
        child: art == null
            ? fallback
            : Image.asset(
                art!,
                fit: artFit,
                width: artFit == BoxFit.cover ? double.infinity : null,
                height: artFit == BoxFit.cover ? double.infinity : null,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    ),
  );
}

/// Common opening of a native game home: preview, then the real level map.
/// A free mode keeps its preview but supplies no trail.
class GameSetupLead extends StatelessWidget {
  const GameSetupLead({
    super.key,
    required this.slug,
    required this.icon,
    this.art,
    this.preview,
    this.previewHeight = GameSetupPreview.height,
    this.trail,
    this.artFit = BoxFit.contain,
    this.squareArt = false,
  });

  factory GameSetupLead.ranked({
    Key? key,
    required String slug,
    required IconData icon,
    String? art,
    Widget? preview,
    double previewHeight = GameSetupPreview.height,
    required LevelLadder ladder,
    required ValueChanged<int> onPick,
  }) => GameSetupLead(
    key: key,
    slug: slug,
    icon: icon,
    art: art,
    preview: preview,
    previewHeight: previewHeight,
    trail: LadderSetupTrail(
      ladder: ladder,
      current: ladder.level,
      onPick: onPick,
    ),
  );

  final String slug;
  final IconData icon;
  final String? art;
  final Widget? preview;
  final double previewHeight;
  final Widget? trail;
  final BoxFit artFit;
  final bool squareArt;

  @override
  Widget build(BuildContext context) {
    final mode = Theme.of(context).brightness.name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GameSetupPreview(
          art: preview == null
              ? art ?? 'assets/hub_art/$mode/$slug.webp'
              : null,
          previewHeight: previewHeight,
          artFit: artFit,
          squareArt: squareArt,
          fallback: preview == null
              ? Icon(icon, size: 44)
              : IgnorePointer(child: preview!),
        ),
        if (trail != null) ...[const SizedBox(height: 12), trail!],
        if (trail case final LadderSetupTrail t) RankHomeCard(ladder: t.ladder),
        const SizedBox(height: 16),
      ],
    );
  }
}

/// Fits a representative game field in its setup card, without a nested scroll area.
class CompactGameExample extends StatelessWidget {
  const CompactGameExample({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: box.maxWidth,
        child: Padding(padding: const EdgeInsets.all(12), child: child),
      ),
    ),
  );
}

class SetupScroll extends StatelessWidget {
  const SetupScroll({
    super.key,
    required this.height,
    required this.children,
    required this.onStart,
    this.shellOwnsStart = false,
  });

  /// Высота поля — числом от каркаса.
  final double height;
  final List<Widget> children;
  final VoidCallback? onStart;

  /// Newer homes use the common fixed start action from `GameShell`.
  final bool shellOwnsStart;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Column(
      children: [
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              child: Column(mainAxisSize: MainAxisSize.min, children: children),
            ),
          ),
        ),
        if (!shellOwnsStart)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
            child: FilledButton(onPressed: onStart, child: Text(L.t('start'))),
          ),
      ],
    ),
  );
}

/// Ряд выбора режима: подпись и плашки, выбранная отмечена.
class SetupChoice<T> extends StatelessWidget {
  const SetupChoice({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onPick,
  });

  final String label;

  /// (значение, подпись, ключ плашки).
  final List<(T, String, String)> options;
  final T value;
  final ValueChanged<T> onPick;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 6),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (v, text, key) in options)
            ChoiceChip(
              key: Key(key),
              label: Text(text),
              selected: v == value,
              onSelected: (_) => onPick(v),
            ),
        ],
      ),
    ],
  );
}
