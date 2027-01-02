import '../../shell/hub_screen.dart' show HubCard;
import '../conflict_new/model.dart';
import '../conflict_new/screen.dart' show conflictGameKeys, conflictGameRoutes;

/// Игры раздела сверх веб-списка: усложнённые режимы и четыре новые. Один список и на экран раздела,
/// и в «Тропу внимания»: игра, которая есть в разделе, обязана быть и в его тропе (Денис, 01.01.2027).
final attentionExtraCards = <HubCard>[
  const HubCard(route: '/games/stroop-extended', icon: 'color-palette', nameKey: 'stroopExtended', descKey: '', type: null, levelKey: 'stroop_extended'),
  const HubCard(route: '/games/flanker-extended', icon: 'arrow-forward', nameKey: 'flankerExtended', descKey: '', type: null, levelKey: 'flanker_extended'),
  const HubCard(route: '/games/simon-extended', icon: 'contrast', nameKey: 'simonExtended', descKey: '', type: null, levelKey: 'simon_extended'),
  const HubCard(route: '/games/switching-extended', icon: 'git-compare', nameKey: 'switchingExtended', descKey: '', type: null, levelKey: 'switching_task_extended'),
  for (final game in ConflictGame.values)
    HubCard(
      route: conflictGameRoutes[game]!,
      icon: switch (game) {
        ConflictGame.numberSize => 'calculator',
        ConflictGame.nestedShapes => 'grid-outline',
        ConflictGame.opposite => 'git-compare',
        ConflictGame.oddDigit => 'eye-outline',
      },
      nameKey: conflictGameKeys[game]!,
      descKey: switch (game) {
        ConflictGame.numberSize => 'conflictRuleValue',
        ConflictGame.nestedShapes => 'conflictRuleOuter',
        ConflictGame.opposite => 'conflictRuleReverse',
        ConflictGame.oddDigit => 'conflictRuleUnique',
      },
      type: null,
      levelKey: 'conflict_${game.name}',
    ),
];
