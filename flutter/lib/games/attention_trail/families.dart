import '../../shell/hub_family.dart';
import '../../shell/hub_screen.dart' show HubModeSection;

/// Карточки раздела: состав утвердил Денис 01.01.2027. Адреса, пройденное и тропа от него не
/// зависят. Новая игра раздела ставится сюда же, иначе `test/hub_families_test.dart` краснеет.
const attentionFamilies = <HubFamily>[
  HubFamily('suiteStroop', [
    HubModeSection('suiteStroop', [
      '/games/stroop',
      '/games/stroop-extended',
      '/games/stroop-emotional',
      '/games/conflict-number-size',
      '/games/conflict-nested-shapes',
    ]),
  ]),
  HubFamily('suiteArrows', [
    HubModeSection('suiteArrows', [
      '/games/flanker',
      '/games/flanker-extended',
      '/games/simon',
      '/games/simon-extended',
      '/games/conflict-opposite',
      '/games/choice-rt',
      '/games/ant',
      '/games/posner',
    ]),
  ]),
  HubFamily('suiteInhibition', [
    HubModeSection('suiteInhibition', [
      '/games/inhibition',
      '/games/go-no-go',
      '/games/stop-signal',
      '/games/cpt',
      '/games/switching-task',
      '/games/switching-extended',
    ]),
  ]),
  HubFamily('suiteDecisions', [
    HubModeSection('suiteDecisions', [
      '/games/prl',
      '/games/iowa',
      '/games/bart',
      '/games/wcst',
      '/games/roll-and-bank',
      '/games/conflict-odd-digit',
    ]),
  ]),
];

/// Ключи стоят данными, а не вызовом `L.t`: этот список собирает их в словарь.
const attentionFamilyKeys = <String>[
  'suiteStroop',
  'suiteArrows',
  'suiteInhibition',
  'suiteDecisions',
];
