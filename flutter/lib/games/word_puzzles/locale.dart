// These authored modes use the language selected in the interface, including
// Turkish beta. Other modules still resolve the language of their own data.
const wordPuzzleLanguages = {
  'ru',
  'en',
  'de',
  'es',
  'pt',
  'fr',
  'it',
  'zh',
  'ja',
  'ko',
  'hi',
  'ar',
  'tr',
};

String wordPuzzleLocale(String language) =>
    wordPuzzleLanguages.contains(language) ? language : 'en';

// The English ladder retains its original key. Each other bank has an
// independent level, star record and draft scope.
String wordPuzzleProgressId(String gameId, String language) {
  final locale = wordPuzzleLocale(language);
  return locale == 'en' ? gameId : '${gameId}_$locale';
}
