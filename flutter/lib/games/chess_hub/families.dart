import '../../shell/hub_family.dart';
import '../../shell/hub_screen.dart' show HubModeSection;

/// Карточки раздела: состав утвердил Денис 01.01.2027. Адреса, пройденное и тропа от него не
/// зависят. Новая игра раздела ставится сюда же, иначе `test/hub_families_test.dart` краснеет.
const chessFamilies = <HubFamily>[
  HubFamily('familyChessTasks', [
    HubModeSection('familyChessTasks', [
      '/games/scholars-mate',
      '/games/find-move',
      '/games/find-move?mode=chess-diogen-044',
      '/games/find-move?mode=chess-diogen-044-challenge',
      '/games/scholars-mate?mode=mate-bank',
      '/games/find-move?mode=mate-bank',
    ]),
  ]),
  HubFamily('chessBlind', [
    HubModeSection('chessBlind', [
      '/games/chess-blind',
    ]),
  ]),
  HubFamily('familyChessPieces', [
    HubModeSection('familyChessPieces', [
      '/games/knights-queens',
      '/games/knights-queens?mode=chess-diogen-018',
      '/games/knights-queens?mode=chess-diogen-071',
      '/games/solitaire-chess',
    ]),
  ]),
  HubFamily('familyBoards', [
    HubModeSection('familyBoards', [
      '/games/puzzles?mode=Pegs',
      '/games/puzzles?mode=Signpost',
      '/games/puzzles?mode=Signpost&variant=chess-diogen-111',
      '/games/puzzles?mode=Inertia',
    ]),
  ]),
];

/// Ключи стоят данными, а не вызовом `L.t`: этот список собирает их в словарь.
const chessFamilyKeys = <String>[
  'familyChessTasks',
  'chessBlind',
  'familyChessPieces',
  'familyBoards',
];
