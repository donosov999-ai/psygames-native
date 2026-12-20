/// КАРТИНКИ РЕЖИМОВ АНАГРАММ — общий визуальный дефолт NZT-48.
///
/// Четыре режима используют стиль `neuro` во всех профилях. Остальные
/// материальные стили остаются в ассетах, но профиль их больше не выбирает.
/// «Угадай слово» использует отдельную обложку, общую для всех профилей.
///
/// Данные — выгрузка веба (`flutter/tools/embed-anagram-modes.mjs` → `mode_thumbs.g.dart` и
/// `assets/anagram_modes/`), второй копии карты в Dart нет. «Корректура» берёт [profileThumbStyle]
/// отсюда — как веб берёт `стильПрофиля` из `anagrams/core/modeThumbs.ts`.
library;

import 'mode_thumbs.g.dart';
import 'word_lang.dart' show AnagramMode;

/// Общий стиль картинок NZT-48; параметр сохранён для совместимости вызовов.
String profileThumbStyle(String? profileId) =>
    anagramThumbProfileStyleData['nzt48'] ?? anagramThumbFallbackStyleData;

/// Картинка режима в общем стиле — путь ассета.
String anagramModeThumb(AnagramMode mode, String? profileId) =>
    mode == AnagramMode.guess
    ? 'assets/anagram_modes/guess-word.webp'
    : 'assets/anagram_modes/${mode.name}__${profileThumbStyle(profileId)}.webp';
