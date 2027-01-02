import '../../shell/hub_family.dart';
import '../../shell/hub_screen.dart' show HubModeSection;

/// Карточки раздела: состав утвердил Денис 01.01.2027, «Быстрый счёт» и «Трекер» — 02.01.2027. Адреса, пройденное и тропа от него не
/// зависят. Новая игра раздела ставится сюда же, иначе `test/hub_families_test.dart` краснеет.
const spanFamilies = <HubFamily>[
  HubFamily('familyRepeat', [
    HubModeSection('familyRepeat', [
      '/games/digit-span',
      '/games/listening-span',
      '/games/memory-matrix',
      '/games/corsi',
      '/games/picture-order',
      '/games/card-order',
      '/games/spatial-span',
      '/games/mnemonics',
      '/games/quick-count',
      '/games/object-tracker',
    ]),
  ], labels: {'/games/spatial-span': 'spatialSpan'}),
  HubFamily('familyHold', [
    HubModeSection('familyHold', [
      '/games/n-back',
      '/games/ospan',
      '/games/reading-span',
      '/games/targets',
    ]),
  ]),
  HubFamily('picturePairs', [
    HubModeSection('picturePairs', [
      '/games/picture-pairs',
    ]),
  ]),
];

/// Ключи стоят данными, а не вызовом `L.t`: этот список собирает их в словарь.
const spanFamilyKeys = <String>[
  'familyRepeat',
  'familyHold',
  'picturePairs',
];
