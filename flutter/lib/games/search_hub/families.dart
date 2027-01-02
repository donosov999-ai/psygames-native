import '../../shell/hub_family.dart';
import '../../shell/hub_screen.dart' show HubModeSection;

/// Карточки раздела: состав утвердил Денис 01.01.2027. Адреса, пройденное и тропа от него не
/// зависят. Новая игра раздела ставится сюда же, иначе `test/hub_families_test.dart` краснеет.
const searchFamilies = <HubFamily>[
  HubFamily('schulteTable', [
    HubModeSection('schulteTable', [
      '/games/schulte',
    ]),
  ]),
  HubFamily('familyFind', [
    HubModeSection('familyFind', [
      '/games/visual-search',
      '/games/visual-search?mode=hidden-scenes',
      '/games/visual-search?mode=pose-match',
      '/games/visual-search?mode=prime-addresses',
      '/games/find-differences',
      '/games/kids-find',
      '/games/monster-traits',
      '/games/monster-traits?mode=missing',
      '/games/rectangle-count',
      '/games/open-pairs',
      '/games/pointing-crowd',
      '/games/pyramid-climbers',
      '/games/proofreading',
      '/games/sdmt',
    ]),
  ]),
  HubFamily('familyPairs', [
    HubModeSection('familyPairs', [
      '/games/mahjong',
      '/games/set-game',
    ]),
  ]),
  HubFamily('familyTrack', [
    HubModeSection('familyTrack', [
      '/games/search-runner',
    ]),
  ]),
  HubFamily('submarines', [
    HubModeSection('seaDuelHunt', [
      '/games/submarines',
      '/games/submarines?duel=bot',
      '/games/submarines?duel=friend',
    ]),
    HubModeSection('logicalFleet', [
      '/games/logical-fleet',
      '/games/logical-fleet?mode=lighthouse',
      '/games/logical-fleet?mode=minesweeper',
      '/games/logical-fleet?mode=garland',
      '/games/logical-fleet?mode=shapes',
      '/games/logical-fleet?mode=retrograde',
      '/games/logical-fleet?mode=quad',
      '/games/fish-ships',
    ]),
  ]),
  HubFamily('familyPuzzles', [
    HubModeSection('puzzlesDominosa', [
      '/games/puzzles?mode=Dominosa',
      '/games/domino-hitori',
      '/games/domino-square',
      '/games/domino-construction',
      '/games/puzzles?mode=Dominosa&variant=domino-balance',
      '/games/puzzles?mode=Dominosa&variant=domino-sums',
      '/games/puzzles?mode=Dominosa&variant=domino-abc',
      '/games/puzzles?mode=Dominosa&variant=domino-loop',
      '/games/puzzles?mode=Dominosa&variant=domino-equations',
    ]),
    HubModeSection('puzzlesMap', [
      '/games/puzzles?mode=Map',
      '/games/puzzles?mode=Map&variant=map-boundaries',
      '/games/puzzles?mode=Map&variant=inland-map',
    ]),
    HubModeSection('sudokuHubOther', [
      '/games/hidden-character',
    ]),
  ]),
];

/// Ключи стоят данными, а не вызовом `L.t`: этот список собирает их в словарь.
const searchFamilyKeys = <String>[
  'schulteTable',
  'familyFind',
  'familyPairs',
  'familyTrack',
  'submarines',
  'seaDuelHunt',
  'logicalFleet',
  'familyPuzzles',
  'puzzlesDominosa',
  'puzzlesMap',
  'sudokuHubOther',
];
