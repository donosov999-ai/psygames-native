/* psygames-hub-contents · VER 3 · 02.10.2026 */
/**
 * СОСТАВ РАЗВИЛОК — ОДИН СПИСОК НА ЭКРАН И НА ЗНАЧОК.
 *
 * 🔴 ЧТО СЛУЧИЛОСЬ. Отзыв тестировщицы 05.09.2026, дословно: «написано например
 * один а по факту там два стоит и так абсолютно во всех профилях». Замер по
 * исходнику в тот же день: расходятся 6 развилок из 16, 24 пары профиль×развилка.
 * Чистый пример — «Зрительная память»: на значке 2, внутри 3.
 *
 * Причина — ДВА ИСТОЧНИКА ПРАВДЫ, и оба были по-своему правы:
 *   · значок на карточке каталога считал игры по полю `mergedInto`;
 *   · экран развилки рисовал СВОЙ рукописный список, набранный прямо в JSX.
 *
 * ⚠️ И ЭТО НЕ БЫЛО ОПЕЧАТКОЙ, КОТОРУЮ МОЖНО ПОДПРАВИТЬ. У игры ОДИН родитель
 * (`mergedInto`), а появляться она вправе в НЕСКОЛЬКИХ развилках: «матрица
 * памяти» принадлежит охвату (`span_group`), но законно стоит и в «Зрительной
 * памяти». Пока состав развилки выводился из родителя, значок обязан был врать —
 * не из-за ошибки в цифре, а из-за того, что считал не то множество.
 *
 * Поэтому `mergedInto` остаётся, но у него ровно одна работа: КАКАЯ РАЗВИЛКА
 * ОТКРЫВАЕТ ЭТУ ИГРУ ПРОФИЛЮ (правило `filterAllowedGames`: развилка открыта,
 * если открыта хоть одна игра за ней; его стережёт `hub-membership.test.ts`).
 * А ЧТО ЛЕЖИТ ВНУТРИ РАЗВИЛКИ — здесь, в одном месте, и читают отсюда оба:
 * экран (`HubScreen`, `span.tsx`, `attention-conflict.tsx`, `sudoku-hub.tsx`) и
 * значок (`app/index.tsx`). Разойтись им больше нечем.
 *
 * ⚠️ КЛЮЧ — МАРШРУТ РАЗВИЛКИ, А НЕ ЕЁ `id`. Не из вкуса: гейт «второго списка
 * хабов в коде нет» (`sudoku-hub.test.ts`) считает файл, называющий два и больше
 * `id` развилок, забытой копией списка — и был бы прав. Маршрут здесь всё равно
 * первичен: по маршрутам отбирает `filterAllowedGames`, по ним же собраны
 * карточки внутри и вложенные развилки.
 */
import type React from 'react';
import type { Ionicons } from '@expo/vector-icons';
import { visibleSuiteCards } from './gameSuites';
import { ALL_PROFILES_ALL_GAMES } from './accessPolicy';
import movedPuzzleHubs from './movedPuzzleHubs.json';
import nativeNestedModes from './nativeNestedModes.json';
import { rankedGames, putFirst } from './profileOrder';

import { NATIVE_ONLY_ROUTES } from '@/src/constants/nativeOnlyGames';

export interface HubSubGame {
  /** Куда уводит карточка. */
  route: string;
  icon: React.ComponentProps<typeof Ionicons>['name'];
  /** Ключи словаря — имя и описание берём те же, что у карточки в каталоге. */
  nameKey: string;
  descKey: string;
  /** Короткая подпись «чем эта парадигма отличается». Необязательна. */
  typeKey?: string;
  standaloneOnly?: boolean;
  /**
   * КАРТОЧКА НАБОРА (`src/constants/gameSuites.ts`): под ней несколько парадигм,
   * режим выбирается плашками внутри игры. `route` тогда — вход по умолчанию, но
   * ведёт карточка на первый ОТКРЫТЫЙ профилю режим, а подпись-тип собирается из
   * имён открытых режимов. Разбор — в шапке реестра.
   */
  suiteId?: string;
}

/**
 * ЧТО ЧЕЛОВЕК УВИДИТ ВНУТРИ КАЖДОЙ РАЗВИЛКИ. Ключ — маршрут развилки из каталога.
 *
 * Порядок строк — порядок на экране, он задан осознанно и правится здесь.
 */
export const HUB_CONTENTS: Record<string, HubSubGame[]> = {
  /* ——— Память ——— */
  '/games/span': [
    {
      route: '/games/digit-span',
      icon: 'keypad',
      nameKey: 'digitSpan',
      descKey: 'digitSpanDesc',
      typeKey: 'spanTypeDigit',   // «Цифры · forward + backward» — словарь LanguageContext
    },
    /**
     * КАРТОЧКА НАБОРА «Позиции» — решение Дениса 05.09.2026. Под ней три экрана:
     * матрица памяти (регулярная сетка), кубики Корси (нерегулярные блоки) и
     * spatial-span (та же сетка, обратный порядок). Матрица переехала сюда из
     * «Зрительной памяти»: два из трёх — тесты охвата, и меряют они одно.
     * Разбор и вскрытый по дороге дубль — в шапке `src/constants/gameSuites.ts`.
     */
    {
      route: '/games/memory-matrix',
      icon: 'grid',
      nameKey: 'suitePositions',
      descKey: 'suitePositionsDesc',
      suiteId: 'suite_positions',
    },
    /**
     * Три «охвата с нагрузкой» — добавлены 04.09.2026. Отличие от первых трёх в том,
     * что запоминать приходится НЕ в тишине: между стимулами человек читает, слушает
     * или считает. Именно так объём памяти меряют в клинике, и именно это ближе к
     * жизни, где ничего не запоминается в вакууме.
     */
    { route: '/games/listening-span', icon: 'headset', nameKey: 'listeningSpan', descKey: 'listeningSpanDesc', typeKey: 'spanTypeListening' },
    { route: '/games/reading-span', icon: 'book', nameKey: 'readingSpan', descKey: 'readingSpanDesc', typeKey: 'spanTypeReading' },
    /**
     * N-back — тот же объём удерживаемого в голове, только ряд не кончается:
     * держать надо не «сколько запомнил», а «что было N шагов назад». Стояла
     * отдельной карточкой до 04.09.2026 — при том, что меряет ровно это.
     */
    { route: '/games/n-back', icon: 'sync', nameKey: 'nBack', descKey: 'nBackDesc', typeKey: 'spanTypeNBack' },
    /**
     * «Парные картинки» пришли 12.09.2026 из расформированной «Зрительной
     * памяти» (вариант А, задача 43bc1ca2). Резали по МЕХАНИКЕ, а не по
     * материалу: здесь всё про «удержать сейчас», и `skillVisualMemory` у
     * парных картинок тот же, что у всех трёх экранов набора «Позиции».
     *
     * ⚠️ Второй вход к «Матрице памяти» при этом СНЯТ, а не потерян: экран
     * живёт в наборе «Позиции» выше. Прежде он стоял в двух развилках сразу —
     * это было законно и специально описано в шапке файла; теперь развилки,
     * дававшей второй вход, просто нет.
     */
    { route: '/games/picture-pairs', icon: 'copy', nameKey: 'picturePairs', descKey: 'picturePairsDesc' },
    { route: '/games/targets', icon: 'locate', nameKey: 'targets', descKey: 'targetsDesc', typeKey: 'acTypeTargets' },
    { route: '/games/ospan', icon: 'calculator', nameKey: 'ospan', descKey: 'ospanDesc' },
    { route: '/games/mnemonics', icon: 'bulb', nameKey: 'mnemonics', descKey: 'mnemonicsDesc' },
    // Решение Дениса 02.01.2027: обе игры — про «запомни и повтори», стоят в семье «Повтори ряд»
    // своими строками. «Трекер» пришёл из «Поиска», «Быстрый счёт» был третьим режимом «Корси».
    { route: '/games/quick-count', icon: 'flash', nameKey: 'quickCount', descKey: 'quickCountDesc' },
    { route: '/games/object-tracker', icon: 'locate', nameKey: 'objectTracker', descKey: 'objectTrackerDesc' },
    { route: '/games/picture-order', icon: 'albums', nameKey: 'spanPictureOrder', descKey: 'spanPictureOrderDesc' },
    { route: '/games/card-order', icon: 'copy', nameKey: 'spanCardOrder', descKey: 'spanCardOrderDesc' },
  ],

  '/games/mnemonics-hub': [
    { route: '/games/memory-palace', icon: 'home', nameKey: 'memoryPalace', descKey: 'memoryPalaceDesc' },
    { route: '/games/faces-names', icon: 'person', nameKey: 'facesNames', descKey: 'facesNamesDesc' },
    { route: '/games/word-pairs', icon: 'link', nameKey: 'wordPairs', descKey: 'wordPairsDesc' },
    /**
     * RMET «Прочти эмоции» — 12.09.2026, вариант «б» (задача 4332ce4e).
     * ⚠️ Слабое место названо Денису ДО решения: `skillKey: 'skillSocial'` —
     * единственный такой во всём каталоге, ни одна из развилок не берёт игру
     * по навыку. Сходится по МАТЕРИАЛУ: лица и глаза, как у «Лиц и имён».
     * Наберётся ещё социальных — из них двоих выйдет развилка «Люди».
     */
    { route: '/games/rmet', icon: 'eye', nameKey: 'rmet', descKey: 'rmetDesc' },
  ],

  '/games/chess-hub': [
    { route: '/games/scholars-mate', icon: 'flash', nameKey: 'scholarsMate', descKey: 'scholarsMateDesc', typeKey: 'chessTypeTactics' },
    { route: '/games/chess-blind', icon: 'apps', nameKey: 'chessBlind', descKey: 'chessBlindDesc', typeKey: 'chessTypeBlind' },
    // «Найди ход» (01.10.2026, задача 04e0a67e): только нативный экран, веб-двойника нет —
    // адрес в `nativeOnlyGames.ts`, экран в `flutter/lib/games/find_move`.
    { route: '/games/find-move', icon: 'search', nameKey: 'findMove', descKey: 'findMoveDesc', typeKey: 'chessTypeTactics' },
    // «Шахматный пасьянс» (01.10.2026, задача 66b3d2ac): тоже только нативный экран —
    // адрес в `nativeOnlyGames.ts`, экран в `flutter/lib/games/solitaire_chess`.
    { route: '/games/solitaire-chess', icon: 'extension-puzzle', nameKey: 'solitaireChess', descKey: 'solitaireChessDesc', typeKey: 'chessTypeSolitaire' },
    // «Конь и ферзи» (01.10.2026, задача 39ad8924): только нативный экран —
    // адрес в `nativeOnlyGames.ts`, экран в `flutter/lib/games/knights_queens`.
    { route: '/games/knights-queens', icon: 'extension-puzzle', nameKey: 'knightsQueens', descKey: 'knightsQueensDesc', typeKey: 'chessTypeKnightsQueens' },
    { route: '/games/puzzles?mode=Signpost', icon: 'navigate', nameKey: 'puzzlesSignpost', descKey: 'puzzlesSignpostDesc' },
    { route: '/games/puzzles?mode=Pegs', icon: 'disc', nameKey: 'puzzlesPegs', descKey: 'puzzlesPegsDesc' },
    { route: '/games/puzzles?mode=Inertia', icon: 'diamond', nameKey: 'puzzlesInertia', descKey: 'puzzlesInertiaDesc' },
  ],

  /* ——— Внимание ——— */
  '/games/attention-conflict': [
    /**
     * 🔴 ПЯТЬ КАРТОЧЕК ВМЕСТО ДЕСЯТИ — ПЕРВИЧНОЕ ОБЪЕДИНЕНИЕ 05.09.2026.
     * Решение Дениса по кадрам хаба: «1 и 2 слить в одно, режимом; 3 4 5 6 — тоже;
     * 7 и 8 — тоже. Делаем как Шульте». Разбор — в шапке `gameSuites.ts`.
     */
    { route: '/games/stroop', icon: 'color-palette', nameKey: 'suiteStroop', descKey: 'suiteStroopDesc', suiteId: 'suite_stroop' },
    { route: '/games/flanker', icon: 'arrow-forward', nameKey: 'suiteArrows', descKey: 'suiteArrowsDesc', suiteId: 'suite_arrows' },
    { route: '/games/cpt', icon: 'timer', nameKey: 'suiteStream', descKey: 'suiteStreamDesc', suiteId: 'suite_stream' },
    // У WCST правило не объявляется — сливать с другими пробами не нужно.
    { route: '/games/wcst', icon: 'grid', nameKey: 'wcst', descKey: 'wcstDesc', typeKey: 'acTypeWcst' },
    /**
     * 🔴 ЧЕТЫРЕ ПРИБАВЛЕНИЯ 12.09.2026 — расформированы развилки «Торможение» и
     * «Риск», плюс «Корректура» пришла из «Поиска». Задачи 80eb49c9, 4dce5eb9,
     * 9dc01150. Причина у всех трёх одна: у развилок не было владельца, а оси
     * родственные — здесь уже меряют, как человек держит правило против помехи.
     *
     * Posner НЕ в набор «Торможения»: три его режима меряют удержание и отмену
     * действия, а Posner — выигрыш во времени от подсказки-метки. Тот же довод,
     * по которому одиночными оставлены «Мишени» и WCST.
     */
    { route: '/games/inhibition', icon: 'hand-left', nameKey: 'suiteInhibition', descKey: 'suiteInhibitionDesc', suiteId: 'suite_inhibition' },
    { route: '/games/posner', icon: 'navigate', nameKey: 'posner', descKey: 'posnerDesc' },
    { route: '/games/prl', icon: 'shuffle', nameKey: 'suiteDecisions', descKey: 'suiteDecisionsDesc', suiteId: 'suite_decisions' },
    // Корректурная проба Бурдона всегда была тестом концентрации, а не словарём:
    // механика — удержание внимания на однообразном материале. Экран НЕ режем,
    // филворды едут вместе с ним (решение Дениса 12.09.2026).
  ],

  '/games/search-hub': [
    { route: '/games/logical-fleet', icon: 'boat', nameKey: 'logicalFleet', descKey: 'logicalFleetDesc' },
    { route: '/games/visual-search', icon: 'scan', nameKey: 'visualSearch', descKey: 'visualSearchDesc' },
    /*
     * ⚠️ КЛЮЧИ `findDiff*`, А НЕ `findDifferences*`. Второй пары в словаре нет
     * вовсе, и человек видел на карточке буквально «findDifferences» —
     * подтверждено на собранном вебе 12.09.2026, и в русском, и в английском.
     * Нашёл чат «Поиск»; сторожит теперь `hub-keys-exist`.
     */
    { route: '/games/find-differences', icon: 'copy', nameKey: 'findDiff', descKey: 'findDiffDesc' },
    { route: '/games/mahjong', icon: 'grid', nameKey: 'mahjong', descKey: 'mahjongDesc' },
    { route: '/games/schulte', icon: 'apps', nameKey: 'schulteTable', descKey: 'schulteTableDesc' },
    /**
     * SDMT и SET пришли 12.09.2026 из расформированной «Гибкости» (задача
     * 8f0b0428). Довод из определения самой развилки — «найти нужное среди
     * похожего»: у SDMT ключ символ→цифра вверху и таблица внизу, глаза бегают
     * между ними, и `skillKey` у него `skillProcessingSpeed`; у SET надо найти
     * тройку среди похожих карточек — тот же зрительный перебор.
     */
    { route: '/games/sdmt', icon: 'swap-horizontal', nameKey: 'sdmt', descKey: 'sdmtDesc' },
    { route: '/games/set-game', icon: 'apps', nameKey: 'setGame', descKey: 'setGameDesc' },
    { route: '/games/proofreading', icon: 'create-outline', nameKey: 'proofreading', descKey: 'proofreadingDesc' },
    // «Кто спрятался?» — карточка жила только в файле состава у двух профилей, в реестре её не
    // было: у остальных одиннадцати игра была недостижима (задача 4a5bb886).
    { route: '/games/hidden-character', icon: 'eye-off', nameKey: 'hiddenCharacter', descKey: 'hiddenCharacterDesc' },
    { route: '/games/puzzles?mode=Map', icon: 'map', nameKey: 'puzzlesMap', descKey: 'puzzlesMapDesc' },
    { route: '/games/puzzles?mode=Dominosa', icon: 'apps', nameKey: 'puzzlesDominosa', descKey: 'puzzlesDominosaDesc' },
  ],

  /* ——— Логика ——— */
  '/games/sudoku-hub': [
    { route: '/games/counting-circles', icon: 'ellipse', nameKey: 'diogenCircles', descKey: 'diogenCirclesRule' },
    {
      route: '/games/sudoku',
      icon: 'apps',
      nameKey: 'sudoku',
      descKey: 'sudokuDesc',
      typeKey: 'sudokuTypeClassic',   // «Одна сетка · 57 ступеней» — словарь LanguageContext
    },
    { route: '/games/sudoku-samurai', icon: 'grid', nameKey: 'samuraiTitle', descKey: 'samuraiDesc', typeKey: 'sudokuTypeSamurai' },
    { route: '/games/sudoku-fractal', icon: 'git-network', nameKey: 'fractalTitle', descKey: 'fractalDesc', typeKey: 'sudokuTypeFractal' },
    /**
     * Небоскрёбы и неравенства — РЕЖИМЫ классической доски (задача 70b58bbe):
     * карточка ведёт на тот же экран с ?mode=…, у каждого своя мини-лестница на
     * 8 ступеней и свой счётчик. Партии пишутся под game_type='sudoku' с
     * mode='towers-N'/'unequal-N' — это режимы одной доски, как killer, а не
     * отдельные доски с прогрессом (за то и различие с самураем/фракталом).
     */
    { route: '/games/sudoku?mode=towers', icon: 'business', nameKey: 'sudokuTowersTitle', descKey: 'sudokuTowersHubDesc', typeKey: 'sudokuTypeTowers' },
    { route: '/games/sudoku?mode=unequal', icon: 'swap-vertical', nameKey: 'sudokuUnequalTitle', descKey: 'sudokuUnequalHubDesc', typeKey: 'sudokuTypeUnequal' },
    /**
     * «Киллер» и «Свободно» — ещё два режима той же доски (задача 55b97845, 01.10.2026). На
     * веб-экране они жили в переключателе режимов; нативный экран перехватил /games/sudoku, и
     * в приложении до них стало не дойти — поэтому теперь у них карточки, как у небоскрёбов.
     */
    { route: '/games/sudoku?mode=killer', icon: 'add-circle', nameKey: 'sudokuModeKiller', descKey: 'sudokuKillerHubDesc', typeKey: 'sudokuTypeKiller' },
    { route: '/games/sudoku?mode=free', icon: 'shuffle', nameKey: 'sudokuModeFree', descKey: 'sudokuFreeHubDesc', typeKey: 'sudokuTypeFree' },
    /**
     * «Судоку для малышей» (задача d87a4605, 02.10.2026): доски 4×4 и 6×6, звери вместо цифр,
     * своя мини-лестница (flutter/lib/games/sudoku/junior.dart). Экран только нативный —
     * поэтому маршрут ещё и в NATIVE_ONLY_GAMES, иначе профиль карточку не пропустит.
     */
    { route: '/games/sudoku?mode=junior', icon: 'paw', nameKey: 'sudokuJuniorTitle', descKey: 'sudokuSkinAnimals', typeKey: 'sudokuTypeJunior' },
    /**
     * «Кошки» (Queens / Star Battle) — решение Дениса 24.09.2026: «в развилку
     * «Судоку» пятой карточкой». Экран рождается сразу нативным
     * (flutter/lib/games/cats): веб-страницы у игры нет и не нужно — веб живёт только
     * внутри приложения, где адрес перехватывает нативный экран.
     * ⚠️ descKey здесь — это ПРАВИЛО игры: каркас приложения показывает его по адресу
     * сам (flutter/lib/shell/game_rules.dart), и гейт every_game_has_rules требует его
     * у каждой перехваченной игры.
     */
    { route: '/games/cats', icon: 'paw', nameKey: 'catsTitle', descKey: 'catsDesc', typeKey: 'catsType' },
    { route: '/games/puzzles?mode=Unruly', icon: 'ellipse', nameKey: 'puzzlesUnruly', descKey: 'puzzlesUnrulyDesc' },
    { route: '/games/puzzles?mode=Singles', icon: 'remove-circle', nameKey: 'puzzlesSingles', descKey: 'puzzlesSinglesDesc' },
    { route: '/games/puzzles?mode=Undead', icon: 'skull', nameKey: 'puzzlesUndead', descKey: 'puzzlesUndeadDesc' },
    { route: '/games/puzzles?mode=Keen', icon: 'calculator', nameKey: 'puzzlesKeen', descKey: 'puzzlesKeenDesc' },
    { route: '/games/puzzles?mode=Solo', icon: 'apps-outline', nameKey: 'puzzlesSolo', descKey: 'puzzlesSoloDesc' },
    { route: '/games/puzzles?mode=Towers', icon: 'business', nameKey: 'puzzlesTowers', descKey: 'puzzlesTowersDesc' },
    { route: '/games/puzzles?mode=Unequal', icon: 'swap-vertical', nameKey: 'puzzlesUnequal', descKey: 'puzzlesUnequalDesc' },
    { route: '/games/puzzles?mode=Filling', icon: 'color-fill', nameKey: 'puzzlesFilling', descKey: 'puzzlesFillingDesc' },
    { route: '/games/puzzles?mode=Tents', icon: 'triangle', nameKey: 'puzzlesTents', descKey: 'puzzlesTentsDesc' },
    { route: '/games/puzzles?mode=Rectangles', icon: 'square-outline', nameKey: 'puzzlesRectangles', descKey: 'puzzlesRectanglesDesc' },
    { route: '/games/puzzles?mode=Palisade', icon: 'browsers', nameKey: 'puzzlesPalisade', descKey: 'puzzlesPalisadeDesc' },
    { route: '/games/puzzles?mode=Mosaic', icon: 'grid-outline', nameKey: 'puzzlesMosaic', descKey: 'puzzlesMosaicDesc' },
    { route: '/games/puzzles?mode=Pattern', icon: 'grid', nameKey: 'puzzlesPattern', descKey: 'puzzlesPatternDesc' },
    { route: '/games/puzzles?mode=Range', icon: 'eye', nameKey: 'puzzlesRange', descKey: 'puzzlesRangeDesc' },
    { route: '/games/puzzles?mode=Light%20Up', icon: 'bulb', nameKey: 'puzzlesLightUp', descKey: 'puzzlesLightUpDesc' },
    { route: '/games/puzzles?mode=Magnets', icon: 'magnet', nameKey: 'puzzlesMagnets', descKey: 'puzzlesMagnetsDesc' },
    { route: '/games/sudoku-linked', icon: 'swap-vertical', nameKey: 'sudokuLinked', descKey: 'sudokuLinkedDesc', standaloneOnly: true },
    { route: '/games/sudoku-hex-flower', icon: 'flower-outline', nameKey: 'sudokuHexFlower', descKey: 'sudokuHexFlowerDesc', standaloneOnly: true },
    { route: '/games/sudoku-parity-polyomino', icon: 'grid', nameKey: 'sudokuParityPolyomino', descKey: 'sudokuParityPolyominoDesc', standaloneOnly: true },
  ],


  /**
   * ⚠️ ПЕРЕЛИВАЛКА НАМЕРЕННО СТОИТ И В «БАШНЯХ», И ЗДЕСЬ. Это законно (см. шапку):
   * родитель у игры один, показываться она вправе в нескольких развилках.
   * В «Башнях» она за то, что ход ограничен правилом и считать надо наперёд;
   * здесь — за то, что ограничивает ВМЕСТИМОСТЬ ёмкости.
   */
  /**
   * «Ментальная ротация» (решение Дениса 09.09.2026): три пробы на вращение в уме.
   * Два упражнения лаборатории живут на одном экране и различаются `?mode=` — как режимы
   * судоку; карточка каталога у них одна (`spatial_lab`), развилка показывает две.
   */
  /*
   * ГОЛОВОЛОМКИ ТЭТХЭМА: один экран `/games/puzzles`, режим в параметре `?mode=`.
   * ⚠️ Строка `visibleHubCards` сама открывает `?mode=…`, когда профилю открыт голый
   * путь `/games/puzzles`, — своей записи в каталоге режимам не нужно.
   */

  /**
   * 🔴 ПЯТЬ, А НЕ ТРИ (решение Дениса 11.09.2026). Две последние — из папки `unfinished`
   * канона Тэтхэма, шестого раздела коллекции, которого нет на его сайте. Взяты за
   * ПРОСТРАНСТВЕННУЮ ось: «Клоцки» — планирование перестановок на тесной доске,
   * «Сокобан» — необратимость хода (бочку, загнанную в угол, не вытащить).
   * Обе играются тапом, крестовина не нужна: замер `interpret_move` — у `slide.c` это
   * LEFT_BUTTON/DRAG/RELEASE, у `sokoban.c` клик задаёт направление относительно игрока.
   * ⚠️ Число карточек закреплено ЛИТЕРАЛОМ в `hub-not-empty-in-every-profile.test.ts` —
   * меняя состав, правь и его, иначе проба покраснеет (так и задумано).
   * Движки, лестница Сокобана и запрет своих параметров у Клоцков — `tatham-bridge/names.ts`.
   */
  '/games/spatial-hub': [
    { route: '/games/arrow-clearance', icon: 'git-network', nameKey: 'arrowClearanceTitle', descKey: 'arrowClearanceRules' },
    { route: '/games/program-robot', icon: 'navigate', nameKey: 'diogenRobot', descKey: 'diogenRobotRule' },
    { route: '/games/rolling-maze', icon: 'cube', nameKey: 'diogenRollingMaze', descKey: 'diogenRollingMazeRule' },
    { route: '/games/mental-rotation', icon: 'cube', nameKey: 'mentalRotation', descKey: 'mentalRotationDesc' },
    { route: '/games/spatial-lab?mode=twiddle', icon: 'sync-circle', nameKey: 'spatialTwiddle', descKey: 'spatialTwiddleDesc' },
    { route: '/games/spatial-lab?mode=net', icon: 'git-network', nameKey: 'spatialNet', descKey: 'spatialNetDesc' },
    { route: '/games/puzzles?mode=Slide', icon: 'albums', nameKey: 'puzzlesSlide', descKey: 'puzzlesSlideDesc' },
    { route: '/games/puzzles?mode=Sokoban', icon: 'cube-outline', nameKey: 'puzzlesSokoban', descKey: 'puzzlesSokobanDesc' },
    /**
     * ЧЕТЫРЕ ПРИБАВЛЕНИЯ 12.09.2026. Три первых — расформированная развилка
     * «Маршруты» (задача 81486a4a): дорожная карта движков Тэтхэма у того же
     * владельца прямо ведёт заимствования В ЭТИ экраны (Loopy и Bridges → «Одна
     * линия», Rectangles → «Точки»), так что оставить их отдельно значило бы
     * разрезать одну задачу между двумя чатами.
     * «Навигатор» — из расформированной «Зрительной памяти» (задача 43bc1ca2):
     * `skillKey` у него `skillSpatial`, единственный такой во всей той тройке.
     */
    { route: '/games/dots-connect', icon: 'ellipse', nameKey: 'dotsConnect', descKey: 'dotsConnectDesc' },
    { route: '/games/one-line', icon: 'analytics', nameKey: 'oneLine', descKey: 'oneLineDesc' },
    { route: '/games/trail-making', icon: 'git-network', nameKey: 'trailMaking', descKey: 'trailMakingDesc' },
    { route: '/games/navigator', icon: 'navigate', nameKey: 'navigator', descKey: 'navigatorDesc' },
    { route: '/games/puzzles?mode=Galaxies', icon: 'planet', nameKey: 'puzzlesGalaxies', descKey: 'puzzlesGalaxiesDesc' },
    { route: '/games/puzzles?mode=Loopy', icon: 'git-network', nameKey: 'puzzlesLoopy', descKey: 'puzzlesLoopyDesc' },
    { route: '/games/puzzles?mode=Pearl', icon: 'ellipse-outline', nameKey: 'puzzlesPearl', descKey: 'puzzlesPearlDesc' },
    { route: '/games/puzzles?mode=Slant', icon: 'chevron-forward', nameKey: 'puzzlesSlant', descKey: 'puzzlesSlantDesc' },
    { route: '/games/puzzles?mode=Bridges', icon: 'git-merge', nameKey: 'puzzlesBridges', descKey: 'puzzlesBridgesDesc' },
    { route: '/games/puzzles?mode=Train%20Tracks', icon: 'train', nameKey: 'puzzlesTracks', descKey: 'puzzlesTracksDesc' },
    { route: '/games/puzzles?mode=Untangle', icon: 'share-social', nameKey: 'puzzlesUntangle', descKey: 'puzzlesUntangleDesc' },
    { route: '/games/puzzles?mode=Net', icon: 'git-network-outline', nameKey: 'puzzlesNet', descKey: 'puzzlesNetDesc' },
    { route: '/games/puzzles?mode=Netslide', icon: 'shuffle', nameKey: 'puzzlesNetslide', descKey: 'puzzlesNetslideDesc' },
    { route: '/games/puzzles?mode=Twiddle', icon: 'sync-circle', nameKey: 'puzzlesTwiddle', descKey: 'puzzlesTwiddleDesc' },
    { route: '/games/puzzles?mode=Sixteen', icon: 'repeat', nameKey: 'puzzlesSixteen', descKey: 'puzzlesSixteenDesc' },
    { route: '/games/puzzles?mode=Fifteen', icon: 'swap-horizontal', nameKey: 'puzzlesFifteen', descKey: 'puzzlesFifteenDesc' },
    { route: '/games/puzzles?mode=Flip', icon: 'contrast', nameKey: 'puzzlesFlip', descKey: 'puzzlesFlipDesc' },
    { route: '/games/puzzles?mode=Cube', icon: 'cube', nameKey: 'puzzlesCube', descKey: 'puzzlesCubeDesc' },
    { route: '/games/puzzles?mode=Black%20Box', icon: 'cube-outline', nameKey: 'puzzlesBlackBox', descKey: 'puzzlesBlackBoxDesc' },
  ],
  '/games/sorting-hub': [
    { route: '/games/goods-sort', icon: 'basket', nameKey: 'goodsSort', descKey: 'goodsSortDesc' },
    { route: '/games/water-sort', icon: 'flask', nameKey: 'waterSort', descKey: 'waterSortDesc' },
    { route: '/games/ball-sort', icon: 'ellipse', nameKey: 'ballSort', descKey: 'ballSortDesc' },
    { route: '/games/nut-sort', icon: 'settings', nameKey: 'nutSort', descKey: 'nutSortDesc' },
    { route: '/games/cake-sort', icon: 'cafe', nameKey: 'cakeSort', descKey: 'cakeSortDesc' },
    { route: '/games/pizza-sort', icon: 'pizza', nameKey: 'pizzaSort', descKey: 'pizzaSortDesc' },
    // «Расстановка» (24.12.2026): только нативный экран, `flutter/lib/games/cake_place`.
    { route: '/games/block-puzzles', icon: 'grid', nameKey: 'blockPuzzles', descKey: 'blockPuzzlesDesc' },
    { route: '/games/falling-blocks', icon: 'layers', nameKey: 'fallFamily', descKey: 'fallRule_numbers' },
    { route: '/games/number-chains', icon: 'grid', nameKey: 'numberChains', descKey: 'numberChainsRule' },
    { route: '/games/number-slide', icon: 'grid', nameKey: 'numberSlide', descKey: 'numberSlideRule' },
    { route: '/games/cake-place', icon: 'grid', nameKey: 'cakePlace', descKey: 'cakePlaceDesc' },
    /**
     * 🔴 БАШНИ ВЛИТЫ СЮДА ЦЕЛИКОМ (решение Дениса 06.09.2026: «всё, что в хабе
     * башни, переносим в сортировку, ханой и лондонская тоже»).
     *
     * Прежде развилки различались тем, ЧТО ограничивает ход: в башнях —
     * ПОРЯДОК (диск на диск меньше нельзя), в сортировке — ВМЕСТИМОСТЬ. Различие
     * настоящее, но для человека обе про «переложить стопку так, чтобы вышло
     * ровно», и две карточки рядом путались по названию. Переливалка и так
     * стояла в обеих — она и была швом, по которому развилки склеились.
     */
    { route: '/games/hanoi', icon: 'layers', nameKey: 'hanoi', descKey: 'hanoiDesc' },
    { route: '/games/tower-london', icon: 'git-branch', nameKey: 'towerLondon', descKey: 'towerLondonDesc' },
    { route: '/games/card-layout', icon: 'grid', nameKey: 'cardLayout', descKey: 'cardLayoutDesc' },
    { route: '/games/pentomino', icon: 'grid', nameKey: 'pentomino', descKey: 'pentominoDesc' },
    // «Косынка» (19.12.2026, решение Дениса: пасьянс — в «Сортировку»): раскладка по мастям и порядку.
    // Только нативный экран — адрес в `nativeOnlyGames.ts`, экран в `flutter/lib/games/card_solitaire`.
    { route: '/games/card-solitaire', icon: 'copy-outline', nameKey: 'cardSolitaire', descKey: 'cardSolitaireDesc' },
    { route: '/games/puzzles?mode=Flood', icon: 'water', nameKey: 'puzzlesFlood', descKey: 'puzzlesFloodDesc' },
    { route: '/games/puzzles?mode=Same%20Game', icon: 'albums', nameKey: 'puzzlesSameGame', descKey: 'puzzlesSameGameDesc' },
  ],


  /* ——— Релаксация (07.10.2026, решение Дениса b271f702: практики дня — в развилку) ——— */
  '/games/relaxation-hub': [
    { route: '/games/breathing', icon: 'flower-outline', nameKey: 'breathing', descKey: 'breathingDesc' },
    { route: '/games/pause', icon: 'body', nameKey: 'pause', descKey: 'pauseDesc' },
    { route: '/games/eye-gym', icon: 'eye', nameKey: 'eyeGym', descKey: 'eyeGymDesc' },
    // Ночной набор («Не спится») — серия слота night, не игра: запускает её экран `/warmup-night`.
    { route: '/warmup-night', icon: 'bed-outline', nameKey: 'slotNight', descKey: 'slotNightDesc' },
  ],

  /* ——— Счёт и слова ——— */
  '/games/counting-hub': [
    { route: '/games/broken-calculator', icon: 'calculator', nameKey: 'diogenCalculator', descKey: 'diogenCalculatorRule' },
    { route: '/games/counter', icon: 'list-outline', nameKey: 'suiteSum', descKey: 'suiteSumDesc', suiteId: 'suite_sum' },
    { route: '/games/math-slider', icon: 'swap-horizontal', nameKey: 'mathSlider', descKey: 'mathSliderDesc' },
    { route: '/games/mobile-balance', icon: 'git-network', nameKey: 'mobileBalance', descKey: 'mobileBalanceDesc' },
    { route: '/games/matchstick-math', icon: 'flash', nameKey: 'matchstickMath', descKey: 'matchstickMathDesc' },
    { route: '/games/number-triplets', icon: 'grid-outline', nameKey: 'numberTriplets', descKey: 'numberTripletsDesc' },
    { route: '/games/number-run', icon: 'trending-up', nameKey: 'numberRun', descKey: 'numberRunDesc' },
    { route: '/games/math-sprint', icon: 'flash', nameKey: 'mathSprint', descKey: 'mathSprintDesc' },
    { route: '/games/calendar-weekday', icon: 'calendar', nameKey: 'champCalendarTitle', descKey: 'champCalendarRule' },
    // 04.09.2026: перенесён из «Объёма памяти» по решению Дениса (отчёт a0df2925)
    /**
     * «Паттерны» пришли 12.09.2026 из расформированной «Гибкости» (вариант Г,
     * задача 8f0b0428). ⚠️ Расхождение названо Денису ДО решения и осталось:
     * материал числовой (ряд 7·14·21·28 — арифметическая прогрессия), а
     * `skillKey` у игры `skillReasoning` и `category: 'logic'`. По материалу
     * счёт, по навыку вывод правила. Не сойдётся на замере — кандидат в «Судоку».
     */
    { route: '/games/pattern', icon: 'trending-up', nameKey: 'pattern', descKey: 'patternDesc' },
    { route: '/games/puzzles?mode=Mines', icon: 'warning', nameKey: 'puzzlesMines', descKey: 'puzzlesMinesDesc' },
    { route: '/games/puzzles?mode=Guess', icon: 'color-palette', nameKey: 'puzzlesGuess', descKey: 'puzzlesGuessDesc' },
  ],

  '/games/words-hub': [
    { route: '/games/vocab-srs', icon: 'albums', nameKey: 'vocabSrs', descKey: 'vocabSrsDesc' },
    { route: '/games/semantic-sort', icon: 'funnel', nameKey: 'semanticSort', descKey: 'semanticSortDesc' },
    { route: '/games/cloze', icon: 'create', nameKey: 'cloze', descKey: 'clozeDesc' },
    { route: '/games/lexical-decision', icon: 'checkmark-done', nameKey: 'lexicalDecision', descKey: 'lexicalDecisionDesc' },
    { route: '/games/anagrams', icon: 'shuffle', nameKey: 'anagrams', descKey: 'anagramsDesc' },
    /*
     * ⚠️ Ключи `phonemic`/`phonemicDesc`, а НЕ `phonemicFluency*`: вторых в словаре
     * нет, и карточка показывала бы сам ключ. Та же болезнь, что у «Найди отличия»
     * (12.09.2026). Сторожит `hub-keys-exist`.
     */
    { route: '/games/phonemic-fluency', icon: 'chatbubbles', nameKey: 'phonemic', descKey: 'phonemicDesc' },
    /* ⚠️ Ключи `story`/`storyDesc` — см. соседний разбор выше. */
    { route: '/games/story-recall', icon: 'book', nameKey: 'story', descKey: 'storyDesc' },
  ],

  '/games/hearing-hub': [
    { route: '/games/phoneme-pairs', icon: 'git-compare', nameKey: 'phonemePairs', descKey: 'phonemePairsDesc' },
    { route: '/games/chinese-tones', icon: 'musical-note', nameKey: 'chineseTones', descKey: 'chineseTonesDesc' },
    { route: '/games/pseudoword-echo', icon: 'mic', nameKey: 'pseudowordEcho', descKey: 'pseudowordEchoDesc' },
    { route: '/games/dictation', icon: 'headset', nameKey: 'dictation', descKey: 'dictationDesc' },
    /**
     * «Ритм и высота» — 12.09.2026 (задача 4332ce4e). Довод замером, не по
     * названию: `skillKey: 'skillListening'` стоит ровно у ПЯТИ игр каталога,
     * четыре из них уже здесь, пятая стояла снаружи одна.
     * ⚠️ У карточки `sandbox: true` — динамика сырая; переезд закрывает вопрос
     * дома, но не вопрос качества.
     */
    { route: '/games/rhythm-pitch', icon: 'musical-notes', nameKey: 'rhythmPitch', descKey: 'rhythmPitchDesc' },
  ],

  /**
   * ЗОНТИК: внутри не упражнения, а две развилки. Строк на экране две — и значок
   * теперь тоже говорит «2».
   *
   * ⚠️ Раньше он говорил «11»: считался ВГЛУБЬ, до упражнений. Замысел был добрый
   * («значок про занятия, а не про меню»), а на деле это и есть жалоба
   * тестировщицы в чистом виде — обещание, которого экран не выполняет. Число на
   * значке отвечает ровно на один вопрос: сколько строк я увижу, открыв карточку.
   * Сколько занятий лежит за «Словами», скажет значок самих «Слов».
   */
  '/games/languages-hub': [
    { route: '/games/words-hub', icon: 'text', nameKey: 'wordsGroup', descKey: 'wordsGroupDesc' },
    { route: '/games/hearing-hub', icon: 'ear', nameKey: 'hearingGroup', descKey: 'hearingGroupDesc' },
  ],
};

/**
 * КАРТОЧКИ РАЗВИЛКИ, КОТОРЫЕ УВИДИТ ЭТОТ ПРОФИЛЬ. Отсюда читают И экран, И значок.
 *
 * @param hubRoute  маршрут развилки из каталога (`GameConfig.route`)
 * @param allowed   маршруты игр, открытых профилю (`filterAllowedGames(...).route`)
 */
/**
 * 🔴 СОСТАВ ХАБОВ ИЗ ФАЙЛА НАСТРОЕК — «чтобы можно было фасовать без пересборки»
 * (решение Дениса 13.09.2026).
 *
 * Файл задаёт для хаба СПИСОК МАРШРУТОВ в нужном порядке; сами карточки — их
 * иконки, ключи имени и описания, признак набора — по-прежнему берутся отсюда,
 * из заводского реестра. То есть файлом нельзя ПРИДУМАТЬ карточку, можно только
 * убрать существующую или переставить. Это нарочно: карточка без словарных
 * ключей показалась бы игроку пустым местом, а причину искали бы в другом месте.
 *
 * Наложение живёт модульной переменной, потому что `visibleHubCards` зовут из
 * шести мест, и менять им всем подпись ради конфигурации было бы дороже самой
 * задачи. Ставит его `ProfileContext` — там же, где читается файл.
 */
let переопределениеХабов: Record<string, ЭлементХаба[]> | null = null;
let priorityProfile = '';
let manuallyRankedHubs: ReadonlySet<string> = new Set();

export function установитьХабыИзФайла(
  x: Record<string, ЭлементХаба[]> | null, profile = '', custom: ReadonlySet<string> = new Set(),
): void {
  переопределениеХабов = relocateSavedCards(x);
  priorityProfile = profile;
  manuallyRankedHubs = custom;
}

/**
 * 🔴 ФАЙЛ УМЕЕТ И ОПИСАТЬ КАРТОЧКУ, А НЕ ТОЛЬКО ВЫБРАТЬ ИЗ ЗАВОДСКИХ.
 *
 * Вопрос Дениса 13.09.2026: «почему добавка в хабы — это код? это по сути фильтр
 * отображения, такой же, как отображение в профиле; почему нельзя, чтобы всё
 * правилось в редакторе?» Он прав, и прежнее ограничение было не принципом, а
 * следствием формата: файл передавал ОДИН МАРШРУТ, а карточке нужны ещё значок и
 * словарные ключи имени и описания — поэтому «придумать» её было нечем.
 *
 * Теперь элемент списка — либо маршрут строкой (заводская карточка, как раньше),
 * либо описание целиком. Ключи имени и описания — словарные, те же, что у
 * заводских карточек: подпись остаётся на двенадцати языках, а не на одном.
 * Так сорок две головоломки Тэтхэма раскладываются по развилкам БЕЗ правки кода.
 */
export type ЭлементХаба = string | {
  маршрут: string;
  значок?: string;
  /** Ключ словаря, например `puzzlesSolo`. Не текст — иначе подпись была бы одноязычной. */
  имя: string;
  описание?: string;
};

const movedOwners: Readonly<Record<string, string>> = movedPuzzleHubs;

const BASE_NESTED_GAME_OWNERS: Readonly<Record<string, string>> = {
  '/games/tent-pairs': '/games/puzzles?mode=Tents',
  '/games/strip-magnets': '/games/puzzles?mode=Magnets',
  '/games/tower-product': '/games/sudoku?mode=towers',
  '/games/colored-mines': '/games/puzzles?mode=Mines',
  '/games/square-gardens': '/games/puzzles?mode=Rectangles',
  '/games/tower-minimax': '/games/sudoku?mode=towers',
  '/games/sudoku-flame-path': '/games/sudoku-classic',
  '/games/sudoku-pinocchio': '/games/sudoku-classic',
  '/games/sudoku-clone': '/games/sudoku-classic',
  '/games/sudoku-anti-clone': '/games/sudoku-classic',
  '/games/sudoku-creasing': '/games/sudoku-classic',
  '/games/sudoku-alternating-stripes': '/games/sudoku-classic',
};

export const NESTED_GAME_OWNERS: Readonly<Record<string, string>> = {
  ...BASE_NESTED_GAME_OWNERS,
  ...Object.fromEntries(nativeNestedModes.map(mode => [mode.route, mode.parent])),
};

/** Saved playlists can still name a card under its former hub. Keep its
 * inclusion and descriptor, but never display it in both hubs. */
function relocateSavedCards(
  hubs: Record<string, ЭлементХаба[]> | null,
): Record<string, ЭлементХаба[]> | null {
  if (!hubs) return null;
  const routeOf = (entry: ЭлементХаба) => typeof entry === 'string' ? entry : entry.маршрут;
  const normalized = Object.fromEntries(Object.entries(hubs).map(([hub, items]) => [
    hub, items.filter((entry) => !movedOwners[routeOf(entry)] || movedOwners[routeOf(entry)] === hub),
  ]));
  for (const [hub, items] of Object.entries(hubs)) {
    for (const entry of items) {
      const route = routeOf(entry);
      const owner = movedOwners[route];
      // With no saved destination layout, retain its factory layout.
      if (!owner || owner === hub || !normalized[owner]) continue;
      if (!normalized[owner].some((item) => routeOf(item) === route)) normalized[owner].push(entry);
    }
  }
  return normalized;
}

/** Заводской состав хаба — нужен редактору и разбору файла, чтобы сверять маршруты. */
export function заводскиеКарточкиХаба(hubRoute: string): HubSubGame[] {
  return HUB_CONTENTS[hubRoute] ?? [];
}

/**
 * Что знает заводской файл состава: развилки, которые он курирует (есть список хоть у одного
 * профиля), и все карточки, которые он упоминает. Развилку, которую файл не курирует, профили
 * берут из реестра целиком — дописывать туда нечего; карточка, которую курируемая развилка не
 * упоминает нигде, появилась ПОСЛЕ выгрузки файла — она и есть «новая».
 */
const ЗАВОДСКОЙ_ФАЙЛ = require('@/src/constants/defaultPlaylists.json');
const КУРИРУЕТ_ЗАВОДСКОЙ_ФАЙЛ = new Set<string>();
const УПОМЯНУТО_ЗАВОДСКИМ_ФАЙЛОМ: ReadonlySet<string> = (() => {
  const все = new Set<string>();
  const обойти = (узел: unknown): void => {
    if (Array.isArray(узел)) { узел.forEach(обойти); return; }
    if (!узел || typeof узел !== 'object') return;
    for (const [ключ, значение] of Object.entries(узел as Record<string, unknown>)) {
      if (ключ === 'хабы' && значение && typeof значение === 'object') {
        for (const [развилка, список] of Object.entries(значение as Record<string, unknown>)) {
          if (Array.isArray(список)) КУРИРУЕТ_ЗАВОДСКОЙ_ФАЙЛ.add(развилка);
          if (Array.isArray(список)) for (const э of список) {
            if (typeof э === 'string') все.add(э);
            else if (э && typeof (э as { маршрут?: unknown }).маршрут === 'string') все.add((э as { маршрут: string }).маршрут);
          }
        }
      } else обойти(значение);
    }
  };
  обойти(ЗАВОДСКОЙ_ФАЙЛ);
  return все;
})();

/**
 * Карточки развилок, которые ведут не в игру, а в набор, открытый всем профилям. «Ночная» —
 * серия слота `night` («Не спится»): в реестре игр её нет, и правило профиля без этой строки
 * прятало бы карточку у всех (сторож every-native-card-visible).
 */
export const ROUTES_OPEN_TO_ALL: readonly string[] = ['/warmup-night'];

export function visibleHubCards(
  hubRoute: string,
  allowed: Set<string>,
  t: (key: string) => string,
): { card: HubSubGame; route: string; tag: string }[] {
  const заводские = HUB_CONTENTS[hubRoute] ?? [];
  const списокИзФайла = переопределениеХабов?.[hubRoute];
  /*
   * 🔴 НОВОЕ — ВО ВСЕ ПРОФИЛИ, ПРИБОРКА ПОТОМ (решение Дениса 02.10.2026: «все новые что
   * добавляем — во все профили, чтобы не было такого, что работа сделана, а её не видно нигде»).
   *
   * Файл состава выгружен 13.09, а карточки в реестре появлялись и после: «Кошки», шахматные
   * задачи, 36 режимов Тэтхэма. Файл о них не знает — и список из файла их просто не содержал:
   * замер 02.10 на 13 профилях — 40 из 117 карточек нативных развилок не видны НИГДЕ.
   * Поэтому карточка реестра, которой НЕ ЗНАЕТ НИ ОДИН файл — ни заводской (снимок всего, что было
   * на момент выгрузки), ни сохранённый владельцем, — дописывается в конец. Известную карточку
   * файл по-прежнему убирает пропуском (договор редактора состава, проба playlist-override); новую
   * — показываем всем, а убрать её у профиля — уже приборка. Новые игры при этом вносятся и в
   * заводской файл во все профили (сторож every-native-card-visible.test.ts).
   */
  const упомянутоФайлом = new Set<string>(УПОМЯНУТО_ЗАВОДСКИМ_ФАЙЛОМ);
  for (const список of Object.values(переопределениеХабов ?? {})) {
    for (const э of список) упомянутоФайлом.add(typeof э === 'string' ? э : э.маршрут);
  }
  /* Порядок берётся из файла; карточка, которой нет в заводском реестре, просто
     не находится — придумать её файлом нельзя (см. шапку выше). */
  const разобрать = (э: ЭлементХаба): HubSubGame | undefined => {
    const route = typeof э === 'string' ? э : э.маршрут;
    if (NESTED_GAME_OWNERS[route]) return undefined;
    if (typeof э === 'string') return заводские.find((c) => c.route === э);
    return { route: э.маршрут, icon: (э.значок ?? 'extension-puzzle') as HubSubGame['icon'],
             nameKey: э.имя, descKey: э.описание ?? э.имя } as HubSubGame;
  };
  const карточки = ALL_PROFILES_ALL_GAMES
    ? (() => {
        const out: HubSubGame[] = [];
        const seen = new Set<string>();
        const addCards = (cards: readonly HubSubGame[]) => {
          for (const card of cards) {
            if (seen.has(card.route)) continue;
            seen.add(card.route);
            out.push(card);
          }
        };
        const addItems = (items: readonly ЭлементХаба[]) => {
          addCards(items.map(разобрать).filter((c): c is HubSubGame => Boolean(c)));
        };
        addItems(списокИзФайла ?? []);
        for (const profile of Object.values(ЗАВОДСКОЙ_ФАЙЛ.профили ?? {})) {
          addItems((profile as { хабы?: Record<string, ЭлементХаба[]> }).хабы?.[hubRoute] ?? []);
        }
        addCards(заводские);
        return out;
      })()
    : списокИзФайла
      ? списокИзФайла
          .map(разобрать)
          .filter((c): c is HubSubGame => Boolean(c))
          .concat(КУРИРУЕТ_ЗАВОДСКОЙ_ФАЙЛ.has(hubRoute) ? заводские.filter((c) => !упомянутоФайлом.has(c.route)) : [])
      : заводские;
  /**
   * ⚠️ РЕЖИМ ДОСКИ ОТКРЫТ ВМЕСТЕ С САМОЙ ДОСКОЙ. «Небоскрёбы» живут по адресу
   * `/games/sudoku?mode=towers` — своей карточки в каталоге у них нет и быть не
   * должно, это режим классической судоку. Без этой строчки обе карточки судоку
   * исчезли бы у ВСЕХ профилей: такого маршрута в списке разрешённого нет ни у кого.
   */
  const открыто = new Set(allowed);
  /* Игра только с нативным экраном (`nativeOnlyGames.ts`) в веб-реестре `GAMES` не числится —
     и правило профиля её не пропускало ни у кого, даже у «вся библиотека». Новое — всем. */
  for (const r of NATIVE_ONLY_ROUTES) открыто.add(r);
  /* Карточка-не-игра «Ночная» (развилка «Релаксация», 07.10.2026): ночной набор по профилю не
     фильтруется нарочно (`buildNightPlaylist`) — значит и его карточка открыта всем. */
  for (const r of ROUTES_OPEN_TO_ALL) открыто.add(r);
  for (const c of карточки) {
    const без = c.route.split('?')[0];
    if (без !== c.route && открыто.has(без)) открыто.add(c.route);
  }
  const ordered = manuallyRankedHubs.has(hubRoute) ? карточки
    : putFirst(карточки, rankedGames(priorityProfile), (card) => card.route);
  return visibleSuiteCards(ordered, открыто, t);
}

/**
 * ЧИСЛО НА ЗНАЧКЕ РАЗВИЛКИ — ровно длина того списка, что человек увидит внутри.
 *
 * Обещание и есть замер: расходиться нечему, обе половины считает одна функция.
 */
export function hubBadgeCount(hubRoute: string, allowed: Set<string>): number {
  return visibleHubCards(hubRoute, allowed, (k) => k).length;
}
