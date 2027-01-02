import '../../shell/hub_family.dart';
import '../../shell/hub_screen.dart' show HubModeSection;

/// Карточки раздела: состав утвердил Денис 01.01.2027. Адреса, пройденное и тропа от него не
/// зависят. Новая игра раздела ставится сюда же, иначе `test/hub_families_test.dart` краснеет.
const wordsFamilies = <HubFamily>[
  HubFamily('anagrams', [
    HubModeSection('anagrams', [
      '/games/anagrams',
      '/games/anagrams?mode=square',
      '/games/anagrams?mode=all',
      '/games/anagrams?mode=cross',
      '/games/anagrams?mode=links',
      '/games/anagrams?mode=linked-grid',
      '/games/anagrams?mode=honeycomb',
      '/games/anagrams?mode=hexa',
      '/games/anagrams?course=native',
      '/games/anagrams?course=foreign',
      '/games/anagrams?mode=shared-rack',
      '/games/anagrams?mode=twin-guess',
      '/games/anagrams?mode=clue-bank',
      '/games/anagrams?mode=link-bank',
      '/games/anagrams?mode=spare-tile',
      '/games/anagrams?mode=repeat-edit',
    ]),
  ], labels: {'/games/anagrams': 'anagrams'}),
  HubFamily('wordCrosswordFamilyTitle', [
    HubModeSection('wordCrosswordFamilyTitle', [
      '/games/word-crossword?mode=diagramless',
      '/games/word-crossword?mode=scrabble',
      '/games/word-crossword?mode=kropki',
      '/games/word-crossword?mode=x',
      '/games/word-crossword?mode=fragments',
      '/games/word-crossword?mode=jumping',
      '/games/word-crossword?mode=double',
      '/games/word-crossword?mode=snakes',
      '/games/kropki-loop-crossword',
      '/games/word-labyrinth',
      '/games/word-crossword?mode=loop',
      '/games/word-crossword?mode=clue-build',
      '/games/word-crossword?mode=letter-pairs',
      '/games/word-labyrinth?mode=directed-pairs',
    ]),
  ]),
  HubFamily('wordSearchFamilyTitle', [
    HubModeSection('wordSearchFamilyTitle', [
      '/games/word-search?mode=restore',
      '/games/word-search?mode=skip',
      '/games/letter-walk?mode=boggle',
      '/games/letter-walk?mode=cocktail',
      '/games/letter-walk?mode=tangled',
      '/games/word-search?mode=find-and-read',
      '/games/letter-walk?mode=theme-paths',
      '/games/letter-walk?mode=nested-paths',
      '/games/letter-walk?mode=knight-paths',
    ]),
  ]),
  HubFamily('familyLetters', [
    HubModeSection('familyLetters', [
      '/games/word-connections',
      '/games/common-letters',
      '/games/letter-weights',
      '/games/alphabet-link',
      '/games/vowel-letter-pairs',
      '/games/word-connections?mode=overlap',
    ]),
  ]),
  HubFamily('familyVocabulary', [
    HubModeSection('familyVocabulary', [
      '/games/vocab-srs',
      '/games/cloze',
      '/games/lexical-decision',
      '/games/semantic-sort',
      '/games/semantic-sort?mode=odd-word',
      '/games/phonemic-fluency',
      '/games/story-recall',
      '/games/semantic-sort?mode=category-overlap',
      '/games/cloze?mode=trim-phrase',
    ]),
  ], labels: {'/games/semantic-sort': 'semanticSort'}),
];

/// Ключи стоят данными, а не вызовом `L.t`: этот список собирает их в словарь.
const wordsFamilyKeys = <String>[
  'anagrams',
  'wordCrosswordFamilyTitle',
  'wordSearchFamilyTitle',
  'familyLetters',
  'familyVocabulary',
];
