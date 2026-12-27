/// These authored ladders are available in Russian and English.
/// Other interface languages use the English words.
String wordPuzzleLocale(String language) => language == 'ru' ? 'ru' : 'en';

/// The English ladder keeps the original IDs. Russian boards have their own
/// saves, so changing the app language does not replace a player's draft.
String wordPuzzleProgressId(String gameId, String language) =>
    wordPuzzleLocale(language) == 'ru' ? '${gameId}_ru' : gameId;
