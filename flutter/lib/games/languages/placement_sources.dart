/// Author-hosted tests. Passing only a public locale code to WikiVocab
/// keeps PsyGames profile IDs, history, and answers inside the application.
const wikiVocabLanguageIds = {
  'ar': 'stan1318',
  'de': 'stan1295',
  'en': 'stan1293',
  'es': 'stan1288-es',
  'fr': 'stan1290',
  'hi': 'hind1269-hin',
  'it': 'ital1282',
  'ja': 'nucl1643',
  'ko': 'kore1280',
  'pt': 'port1283',
  'ru': 'russ1263',
  'zh': 'mand1415-zho',
};

Uri? wikiVocabUrl(String language) {
  final id = wikiVocabLanguageIds[language];
  if (id == null) return null;
  return Uri.https('vocabtest.org', '/instructions.html', {
    'id': id,
    'test': 'wikivocab',
    'totalTrials': '60',
    'interface': 'touch',
    'showButtons': 'true',
    'displayTime': '2000',
  });
}

Uri? openVltUrl(String language) =>
    language == 'en' ? Uri.https('www.englishcentral.com', '/vocab') : null;

/// Browser implementation by Gáspár Lukács. Also hosts Dutch, which the
/// PsyGames catalog does not currently teach.
Uri? lexTaleUrl(String language) => switch (language) {
  'de' || 'en' || 'zh' => Uri.https('gasparl.github.io', '/lextale/'),
  _ => null,
};

/// The institute hosts its tests and keeps a revision history by language.
Uri? ittVocabularyUrl(String language) => switch (language) {
  'ar' ||
  'de' ||
  'en' ||
  'es' ||
  'fr' ||
  'it' ||
  'ja' ||
  'ko' ||
  'pt' ||
  'ru' ||
  'zh' => Uri.https('itt-leipzig.de', '/about-the-vocabulary-tests-2-2/', {
    'lang': 'en',
  }),
  _ => null,
};
