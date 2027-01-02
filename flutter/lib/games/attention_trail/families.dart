import '../../shell/hub_family.dart';
import '../../shell/hub_screen.dart' show HubModeSection;

/// Карточки раздела: состав утвердил Денис 01.01.2027. Адреса, пройденное и тропа от него не
/// зависят. Новая игра раздела ставится сюда же, иначе `test/hub_families_test.dart` краснеет.
const attentionFamilies = <HubFamily>[
  HubFamily('suiteStroop', [
    HubModeSection('suiteStroop', ['/games/stroop', '/games/stroop-emotional']),
  ]),
  HubFamily('suiteArrows', [
    HubModeSection('suiteArrows', [
      '/games/flanker',
      '/games/simon',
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
    ]),
  ]),
  HubFamily('suiteDecisions', [
    HubModeSection('suiteDecisions', [
      '/games/prl',
      '/games/iowa',
      '/games/bart',
      '/games/wcst',
      '/games/roll-and-bank',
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

// Additional difficulty modes are grouped on the hub screen only. The shared
// trail settings continue to use attentionFamilies and the existing sources.
const _advancedRoutes = <String, String>{
  '/games/stroop': '/games/stroop-extended',
  '/games/flanker': '/games/flanker-extended',
  '/games/simon': '/games/simon-extended',
  '/games/switching-task': '/games/switching-extended',
};

final attentionDisplayFamilies = <HubFamily>[
  for (final family in attentionFamilies)
    HubFamily(
      family.titleKey,
      [
        for (final section in family.sections)
          HubModeSection(section.titleKey, [
            for (final route in section.routes) ...[
              route,
              ?_advancedRoutes[route],
            ],
          ]),
      ],
      labels: family.labels,
      prefixes: family.prefixes,
    ),
];
