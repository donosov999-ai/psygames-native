import '../../shell/hub_screen.dart';
import 'dictation_series.dart';

const championshipLanguageCards = [
  HubCard(
    route: '/games/language-rule',
    icon: 'text',
    nameKey: 'pgChampRule',
    descKey: 'pgChampRuleDesc',
    type: null,
  ),
  HubCard(
    route: '/games/meaning-sets',
    icon: 'apps',
    nameKey: 'pgChampMeaning',
    descKey: 'pgChampMeaningDesc',
    type: null,
  ),
];

final championshipHearingCards = [
  const HubCard(
    route: '/games/listen-scene',
    icon: 'headset',
    nameKey: 'pgChampScene',
    descKey: 'pgChampSceneDesc',
    type: null,
  ),
  for (final kind in DictationSeriesKind.values)
    HubCard(
      route: kind.route,
      icon: 'headset',
      nameKey: kind == DictationSeriesKind.facts ? 'pgChampDictFacts' : 'pgChampDictWords',
      descKey: kind == DictationSeriesKind.facts ? 'pgChampEnterFact' : 'pgChampEnterWord',
      type: null,
    ),
];
