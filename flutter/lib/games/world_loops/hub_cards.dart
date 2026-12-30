import 'package:flutter/widgets.dart';

import '../../shell/hub_screen.dart';
import 'boards.dart';
import 'families.dart';
import 'mode.dart';
import 'screen.dart';

/// Карточки, лесенки и живые поля режимов для окна выбора любого хаба.
List<HubCard> worldCards(List<WorldMode> modes) => [
  for (final mode in modes)
    HubCard(
      route: mode.route,
      icon: worldIcon(mode),
      nameKey: mode.titleKey,
      descKey: mode.ruleKey,
      type: null,
      levelKey: mode.gameId,
    ),
];
Map<String, int> worldLimits(List<WorldMode> modes) => {
  for (final mode in modes) mode.route: worldLevels(mode),
};
Map<String, Widget> worldExamples(List<WorldMode> modes) => {
  for (final mode in modes)
    mode.route: WorldLoopPreview(
      mode,
      key: ValueKey('hub-mode-field-${mode.route}'),
    ),
};
