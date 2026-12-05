/// Languages with a shipped recognition bank. Keep in sync with the assets.
const wordRecognitionLanguages = {
  'ar',
  'de',
  'en',
  'es',
  'fr',
  'hi',
  'it',
  'ja',
  'ko',
  'pt',
  'ru',
  'zh',
};

String? wordRecognitionAsset(String language) =>
    wordRecognitionLanguages.contains(language)
    ? 'assets/vocab/word-recognition-$language.csv'
    : null;
