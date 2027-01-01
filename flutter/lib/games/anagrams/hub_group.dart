import '../../shell/hub_screen.dart';
import '../alphabet_link/screen.dart';
import '../common_letters/screen.dart';
import '../letter_walk/screen.dart';
import '../kropki_word_pair/screen.dart';
import '../letter_weights/screen.dart';
import '../word_puzzles/locale.dart';
import '../vowel_pairs/screen.dart';
import '../word_fill/screen.dart';
import '../word_crossword/screen.dart';
import '../word_search/screen.dart';
import 'course/model.dart';
import 'letter_grids/hexa_bank.dart';
import 'mode_switch.dart';
import 'mode_thumbs.dart';
import 'word_lang.dart';

List<HubCard> wordsHubCards(String language, {String? trailLanguage}) => [
  wordConnectionsCard(trailLanguage ?? language),
  if (trailLanguage == null || trailLanguage == language) ...[
    for (final mode in WordSearchMode.values)
      if (mode.bank(language) != null) mode.card(language),
    ?commonLettersCard(language),
    ?letterWeightsCard(language),
    ?alphabetLinkCard(language),
    ?vowelPairsCard(language),
    ?kropkiWordPairCard(language),
    for (final mode in WordCrosswordMode.values)
      if (mode.bank(language) != null) mode.card(language),
    for (final mode in WordFillMode.values)
      if (mode.levelCount(language) != null) mode.card(language),
    for (final mode in LetterWalkMode.values)
      if (mode.bank(language) != null) mode.card(language),
  ],
];

HubCard wordConnectionsCard(String language) => HubCard(
  route: '/games/word-connections',
  icon: 'text',
  nameKey: 'wordConnectionsTitle',
  descKey: 'wordConnectionsRules',
  type: null,
  levelKey: wordPuzzleProgressId('word_connections', language),
);

HubModeGroup semanticSortHubGroup(String language) => HubModeGroup(
  'semanticSort',
  ['/games/semantic-sort', '/games/semantic-sort?mode=odd-word'],
  nativeHomes: true,
  modeLabels: {'/games/semantic-sort': 'classicLabel'},
  extras: [
    HubCard(
      route: '/games/semantic-sort?mode=odd-word',
      icon: 'text',
      nameKey: 'oddWordTitle',
      descKey: 'oddWordRules',
      type: null,
      levelKey: wordPuzzleProgressId('semantic_sort_odd_word_visual', language),
    ),
  ],
);

String _hubRoute(AnagramMode mode) =>
    mode == AnagramMode.classic ? '/games/anagrams' : anagramModeRoute(mode);

String _name(AnagramMode mode) => switch (mode) {
  AnagramMode.classic => 'classicLabel',
  AnagramMode.square => 'anagramSquare',
  AnagramMode.all => 'anagramAllWords',
  AnagramMode.cross => 'anagramCrossword',
  AnagramMode.guess => 'anagramGuess',
};

String _description(AnagramMode mode) => switch (mode) {
  AnagramMode.classic => 'anagramClassicIntroDesc',
  AnagramMode.square => 'anagramSquareIntroDesc',
  AnagramMode.all => 'anagramAllIntroDesc',
  AnagramMode.cross => 'anagramCrossIntroDesc',
  AnagramMode.guess => 'anagramGuessIntroDesc',
};

HubModeGroup anagramHubGroup(
  String profile, {
  String language = 'en',
  bool includeHexa = true,
}) => HubModeGroup(
  'anagrams',
  [
    for (final mode in anagramModesInOrder) _hubRoute(mode),
    '/games/anagrams?mode=links',
    '/games/anagrams?mode=linked-grid',
    '/games/anagrams?mode=honeycomb',
    if (includeHexa && hexaWordBanks.containsKey(language)) hexaWordsRoute,
  ],
  nativeHomes: true,
  modeLabels: {'/games/anagrams': _name(AnagramMode.classic)},
  modeDescriptions: {'/games/anagrams': _description(AnagramMode.classic)},
  setupLevelLimits: {
    if (includeHexa && hexaWordBanks.containsKey(language))
      hexaWordsRoute: hexaWordBanks[language]!.length,
  },
  art: {
    for (final mode in anagramModesInOrder)
      _hubRoute(mode): anagramModeThumb(mode, profile),
  },
  extras: [
    HubCard(
      route: '/games/anagrams?mode=linked-grid',
      icon: 'grid',
      nameKey: 'linkedWordGridTitle',
      descKey: 'linkedWordGridRules',
      type: null,
      levelKey: wordPuzzleProgressId('anagrams_linked_grid', language),
    ),
    HubCard(
      route: '/games/anagrams?mode=honeycomb',
      icon: 'grid',
      nameKey: 'honeycombWordTitle',
      descKey: 'honeycombWordRules',
      type: null,
      levelKey: wordPuzzleProgressId('anagrams_honeycomb', language),
    ),
    if (includeHexa && hexaWordBanks.containsKey(language))
      HubCard(
        route: hexaWordsRoute,
        icon: 'grid',
        nameKey: 'hexaWordsTitle',
        descKey: 'hexaWordsRules',
        type: null,
        levelKey: wordPuzzleProgressId(hexaWordsGameId, language),
      ),
    HubCard(
      route: '/games/anagrams?mode=links',
      icon: 'shuffle',
      nameKey: 'anagramLinksTitle',
      descKey: 'anagramLinksRules',
      type: null,
      levelKey: wordPuzzleProgressId('anagrams_links', language),
    ),
    HubCard(
      route: '/games/anagrams?course=native',
      icon: 'shuffle',
      nameKey: 'anagramNativeCourse',
      descKey: 'anagramNativeCourseDesc',
      type: null,
      levelKey: AnagramCourseConfig(
        kind: AnagramCourseKind.native,
        baseLanguage: language,
        targetLanguage: language,
      ).progressId,
    ),
    HubCard(
      route: '/games/anagrams?course=foreign',
      icon: 'translate',
      nameKey: 'anagramForeignCourse',
      descKey: 'anagramForeignCourseDesc',
      type: null,
      levelKey: AnagramCourseConfig(
        kind: AnagramCourseKind.foreign,
        baseLanguage: language,
        targetLanguage: language == 'en' ? 'es' : 'en',
      ).progressId,
    ),
    for (final mode in anagramModesInOrder)
      if (mode != AnagramMode.classic)
        HubCard(
          route: _hubRoute(mode),
          icon: 'shuffle',
          nameKey: _name(mode),
          descKey: _description(mode),
          type: null,
          levelKey: 'anagrams_${mode.name}',
        ),
  ],
);
