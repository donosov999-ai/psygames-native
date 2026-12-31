import 'model.dart';

KropkiWordPair _shortPair(
  List<String> words, {
  bool down = false,
  bool dark = false,
}) => KropkiWordPair(
  width: 4,
  height: 4,
  dots: down
      ? const {
          (before: (row: 1, column: 0), down: false, dark: false),
          (before: (row: 1, column: 1), down: false, dark: false),
        }
      : const {
          (before: (row: 0, column: 1), down: true, dark: false),
          (before: (row: 1, column: 1), down: true, dark: false),
        },
  words: words,
  garlandHeight: down ? 2 : 1,
  garlandWidth: down ? 1 : 2,
  garlandDots: {(before: (row: 0, column: 0), down: down, dark: dark)},
);

KropkiWordPair _longPair(List<String> words) => KropkiWordPair(
  width: 5,
  height: 4,
  dots: const {
    (before: (row: 0, column: 1), down: false, dark: false),
    (before: (row: 0, column: 3), down: true, dark: false),
  },
  words: words,
  garlandHeight: 2,
  garlandWidth: 1,
  garlandDots: const {(before: (row: 0, column: 0), down: true, dark: false)},
);

final kropkiWordPairBanks = {
  'en': [
    _shortPair(['EAR', 'TEA']),
    _shortPair(['INK', 'PIN'], down: true),
    _shortPair(['ART', 'CAR'], dark: true),
    _shortPair(['APE', 'TAP'], down: true, dark: true),
    _longPair(['ARE', 'EAR']),
  ],
  'ru': [
    _shortPair(['ЛЕС', 'МЕЛ']),
    _shortPair(['КОТ', 'СОК'], down: true),
    _shortPair(['РАК', 'ЖАР'], dark: true),
    _shortPair(['КИТ', 'ЛИК'], down: true, dark: true),
    _longPair(['ТОК', 'КТО']),
  ],
};
