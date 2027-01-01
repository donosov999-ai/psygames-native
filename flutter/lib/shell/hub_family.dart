import 'hub_screen.dart';

/// Семья на витрине раздела: карточка, внутри которой лежат игры нескольких прежних карточек.
/// Состав утверждает Денис. Меняется только витрина: адреса, пройденное и тропы раздела берут
/// игры как прежде, из его групп и карточек.
class HubFamily {
  const HubFamily(this.titleKey, this.sections, {this.labels = const {}, this.prefixes = const {}});

  final String titleKey;

  /// Разделы внутри карточки. Первая игра первого раздела даёт карточке обложку.
  final List<HubModeSection> sections;

  /// Имя игры внутри семьи там, где прежнее осмысленно только под своей карточкой («Классика»).
  final Map<String, String> labels;

  /// Имя игры перед именем режима: «Цепочки чисел · Легко».
  final Map<String, String> prefixes;

  Iterable<String> get routes => sections.expand((section) => section.routes);

  /// Только то, что есть у человека: словесных игр на его языке может не быть.
  HubFamily only(bool Function(String route) has) => HubFamily(titleKey, [
    for (final section in sections)
      if (section.routes.any(has))
        HubModeSection(section.titleKey, section.routes.where(has).toList()),
  ], labels: labels, prefixes: prefixes);

  /// Карточка семьи из прежних групп [from]: у каждой игры остаются её вход, лесенка, поле и подписи.
  HubModeGroup group(Iterable<HubModeGroup> from) {
    final order = routes.toList();
    final mine = order.toSet();
    Map<String, T> pick<T>(Map<String, T> Function(HubModeGroup) of) => {
      for (final group in from)
        for (final MapEntry(:key, :value) in of(group).entries)
          if (mine.contains(key)) key: value,
    };
    Set<String> where(bool Function(HubModeGroup group, String route) test) => {
      for (final group in from)
        for (final route in group.routes)
          if (mine.contains(route) && test(group, route)) route,
    };
    return HubModeGroup(
      titleKey,
      order,
      pickerProgression: order,
      sections: sections.length > 1 ? sections : const [],
      extras: [
        for (final group in from)
          for (final card in group.extras)
            if (mine.contains(card.route)) card,
      ],
      modeLabels: {...pick((g) => g.modeLabels), ...labels},
      modePrefixes: prefixes,
      modeDescriptions: pick((g) => g.modeDescriptions),
      modeDetails: pick((g) => g.modeDetails),
      modeExamples: pick((g) => g.modeExamples),
      art: pick((g) => g.art),
      setupLevelLimits: pick((g) => g.setupLevelLimits),
      unrankedRoutes: where((g, route) => g.unrankedRoutes.contains(route)),
      setupOnPlayRoutes: where((g, route) => g.opensSetupOnPlay(route)),
      showSetupShortcut: from.any((g) => g.showSetupShortcut && g.routes.any(mine.contains)),
      previewAboveModes: true,
      previewRoutes: where((g, route) =>
          g.previewAboveModes && (g.previewRoutes?.contains(route) ?? true)),
      nativeHomeRoutes: where((g, route) => g.nativeHomes || g.nativeHomeRoutes.contains(route)),
    );
  }
}
