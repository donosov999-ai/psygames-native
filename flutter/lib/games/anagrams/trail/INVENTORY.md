# Словесные источники для общей тропы — 15.12.2026

База: `origin/main` `3c6180cbb8475b61dad0b3946dc6dd301cd34dbc`. Это инвентарь исходников, не свидетельство состояния релиза. Опубликованный источник порядка — `flutter/assets/levels/language-trail.json` (version 1); за сборку карты и кредит отвечает каркас, языковую карту сопровождает раздел «Языки». Здесь карта не копируется и существующие данные не переписываются.

В таблице sourceLevelId отсутствует: конкретное соответствие отдельной игре не доказано. `modeId` ниже — описательный идентификатор режима текущего этапа, не согласованный wire ID каркаса. Для каждой строки контент зависит от base/target, словаря и правил подсказки; неподтверждённое соответствие остаётся `trailOnly`.

| trailTaskId | предполагаемый gameId | modeId | sourceLevelId | версия/seed | решение |
|---|---|---|---|---|---|
| anagrams/regular/market-labels | anagrams | language-trail-anagrams | нет | course v1, seed от key + target + base | trailOnly: bread, milk, rice; иной формат, чем случайная классическая партия |
| anagrams/regular/market-price-tags | anagrams | language-trail-anagrams | нет | course v1, seed от key + target + base | trailOnly: cheese, salt, coffee; иная подборка и подсказки |
| semantic-sort/regular/market-shelves | semantic_sort | language-trail-semantic-sort | нет | course v1, seed от key + target + base | trailOnly: пять подготовленных слов и категории |
| semantic-sort/regular/market-counter | semantic_sort | language-trail-semantic-sort | нет | course v1, seed от key + target + base | trailOnly: пять подготовленных слов и категории |
| lexical-decision/regular/market-shopping-list | lexical_decision | language-trail-lexical-decision | нет | course v1, seed от key + target + base | trailOnly: заданные слова и псевдослова |
| cloze/regular/market-final-order | cloze | language-trail-cloze | нет | course v1, seed от key + target + base | trailOnly: подготовленные фразы и варианты |

`vocab-srs` не входит в этот адаптер: словарь, расписание повторов и рекорды вне задания. Отдельные карточки для других хабов/неопубликованных источников требуют дополнительной инвентаризации; нельзя принимать список выше за инвентарь всех игр проекта.

Данные задач: `flutter/assets/vocab/language-trail-levels.json`; переводы: `flutter/assets/vocab/translation-vocab.json`; сборка реальных prompt: `flutter/lib/games/languages/trail/course.dart`. Контрольные SHA-256 в указанной базе: карта `e97f4212d35b252da8deaa40fffeaf37524f19665e418cd9437073a7fd265252`; банк `25018749d7f5e269e9d09238d685e1fb7f8801b0d8997959eeb9cad103c4b3b2`; переводы `7731f62a27ca9d02177fe5e23f85a00211026ccae5a88ab6e2fe4717df1685e2`. Версия `1` принадлежит карте и сама по себе не гарантирует неизменности банка или переводов.

## Отдельные режимы и отсутствие надёжного зачёта

* Классика `anagrams`: `WordBank` читает `assets/words/<язык>.json`, `ClassicGame` случайно выбирает слова и принимает весь подходящий банк длины; тема и параметры меняют выдачу. Языковая тропа использует три фиксированных слова, перевод как подсказку и целевой ответ. Номер уровня/старые звёзды не идентифицируют партию.
* `anagrams_all`: последовательность наборов `WordBank.packForLevel`; `anagrams_square`: `RingPacks.ringForLevel`, `assets/rings/<язык>.json`; `anagrams_cross`: своя сборка кроссворда. Варианты и персонализированный языковой режим требуют отдельного подтверждения точного банка, языка, раскладки и правил. Публикации выше не объявляются этими задачами.
* У отдельных `semantic_sort`, `lexical_decision` (также `lexical_decision_norm`) и `cloze` свои уровни, языковые настройки и источники/случайность. Точного соответствия приведённым авторским упражнениям не установлено.
* Победы в существующей языковой тропе читаются по ключу этапа из `LanguageTrailProgress` с профилем и языковой парой; это не доказательство победы в штатной отдельной игре. `LevelLadder`/`SharedLevelStore` хранят данные игры и профиля, но для перечисленных случаев сами по себе не доказывают идентичность корпуса и пары. Запись кредита в штатные игры не реализована до появления доказанного соответствия и контракта.

## Граница интеграции

`source.dart` выбирает только опубликованные анаграммные этапы существующего `LanguageTrailCourse`, сохраняет ключ и языковую пару и объявляет отсутствие доказанного sourceLevelId. Не генерирует карту и не пишет сохранения. Общий API каркаса ещё не влит в базу; в его рабочем черновике `TrailTask.source == null` означает отсутствие связанного источника. Подключение к этой модели и сохранение событий следует выполнить после согласования версий и валидных исходных идентичностей с каркасом и «Языками». Изменение контракта или корпуса требует повторной проверки. Заготовка не обеспечивает двусторонний зачёт и не проходит его общий приёмочный гейт.
