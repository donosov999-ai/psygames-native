import '../../shell/hub_screen.dart';
import 'mode_switch.dart';
import 'mode_thumbs.dart';
import 'word_lang.dart';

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

HubModeGroup anagramHubGroup(String profile) => HubModeGroup(
  'anagrams',
  [for (final mode in anagramModesInOrder) _hubRoute(mode)],
  nativeHomes: true,
  modeLabels: {'/games/anagrams': _name(AnagramMode.classic)},
  modeDescriptions: {'/games/anagrams': _description(AnagramMode.classic)},
  art: {
    for (final mode in anagramModesInOrder)
      _hubRoute(mode): anagramModeThumb(mode, profile),
  },
  extras: [
    const HubCard(
      route: '/games/anagrams?course=native',
      icon: 'shuffle',
      nameKey: 'anagramNativeCourse',
      descKey: 'anagramNativeCourseDesc',
      type: null,
    ),
    const HubCard(
      route: '/games/anagrams?course=foreign',
      icon: 'translate',
      nameKey: 'anagramForeignCourse',
      descKey: 'anagramForeignCourseDesc',
      type: null,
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
