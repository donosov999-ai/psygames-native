import 'json_asset.dart';

const wordPronunciationLanguages = {'en', 'es'};

typedef WordPronunciations = Map<String, Map<String, String>>;

/// Optional IPA for the shared translation vocabulary. It is never generated
/// from the spelling: if an entry is absent, callers leave IPA hidden.
Future<WordPronunciations> loadWordPronunciations() async {
  try {
    final json = await loadJsonAsset('assets/vocab/srs-ipa-en-es.json') as Map;
    return {
      for (final lang in wordPronunciationLanguages)
        lang: (json[lang] as Map).cast<String, String>(),
    };
  } catch (_) {
    return const {};
  }
}

String? wordIpaFor(
  WordPronunciations pronunciations,
  String lang,
  String word,
) => pronunciations[lang]?[word.trim().toLowerCase()];
