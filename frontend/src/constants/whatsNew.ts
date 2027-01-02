/**
 * whatsNew — история версий для пользователя: модалка «Что нового» после
 * обновления + экран истории в настройках (запрос Дениса 23.07).
 *
 * Поддерживается руками при каждом релизе: короткие человеческие пункты
 * (не коммиты). ru/en — история версий техническая, на остальных языках
 * показывается en (переводить каждый релиз на 12 языков нереально).
 * Историю не обрезаем: человек может пропустить несколько обновлений.
 */
export interface WhatsNewEntry {
  version: string;        // '1.148.0'
  date: string;           // '2026-07-24'
  archiveOnly?: true;     // Announced, but not distributed; never a recent release.
  ru: string[];
  en: string[];
}

export const WHATS_NEW: WhatsNewEntry[] = [
  {
    version: '2.75.31',
    date: '2027-01-02',
    en: [
      'More than a hundred new games and modes: words, counting, routes, sorting, memory, attention, chess and languages.',
      'Moves have sound: pick up, carry, place, collect. Try Klondike, the ball tubes and Sudoku.',
      'Vibration follows the game: a right move, a mistake and a win each feel different.',
      'New games are part of the trails in their sections.',
    ],
    ru: [
      'Больше ста новых игр и режимов: слова, счёт, маршруты, сортировка, память, внимание, шахматы и языки.',
      'Ходы звучат: взял, перенёс, положил, собрал. Послушай в «Косынке», пробирках с шариками и «Судоку».',
      'Вибрация подстроена под игру: верный ход, ошибка и победа ощущаются по-разному.',
      'Новые игры вошли в тропы своих разделов.',
    ],
  },
  {
    version: '2.75.30',
    date: '2027-01-02',
    en: [
      'Games now have their own sounds: cards rustle, tiles click, balls drop. There is sound where there was only vibration before, and the win screen plays a sound.',
      'CPT shows which letter is the target for the whole round, and every cell in Dominosa has a border.',
      '3D runs tell you what to do first. In the Schulte run the big buttons pick the row, then the column.',
      'After an update, this list opens by itself again in the BugFix window.',
    ],
    ru: [
      'У игр появились свои звуки: карты шелестят, фишки стучат, шарики капают. Звук есть и там, где раньше была только вибрация, а победа звучит на экране итога.',
      'В CPT всю партию видно, какую букву ловить, а в «Домино» у каждой клетки есть рамка.',
      '3D-забеги подсказывают, что сделать сначала. В забеге Шульте большие кнопки выбирают строку, потом столбец.',
      'После обновления этот список снова открывается сам, в окне BugFix.',
    ],
  },
  {
    version: '2.75.29',
    date: '2027-01-02',
    en: [
      'Level map themes from the shop now work. Put one on and its picture appears behind the level map. All 12 are there.',
      'Sound packs now change the sounds of answers, wins and runs. Each pack has its own vibration.',
      'You can listen to a sound pack in the shop before you buy it. Tap the button next to its name.',
    ],
    ru: [
      'Темы карты уровней из магазина теперь работают. Наденьте тему, и за картой уровней появится её картинка. Доступны все 12.',
      'Звуковые наборы теперь меняют звуки ответов, победы и забегов. У каждого набора своя вибрация.',
      'Звуковой набор можно послушать в магазине до покупки: нажмите кнопку рядом с названием.',
    ],
  },
  {
    version: '2.75.28',
    date: '2027-01-02',
    en: [
      'Quick Count and Object Tracker have two modes: in a grid and scattered. Each mode has its own levels and stars.',
      'Both games are now in Memory Span, on the “Repeat the sequence” card. Your levels are saved.',
      'Every game you turned on now comes up in a trail within one round. Passed levels no longer come back after Skip or a change of profile.',
      'After a break the game can invite you back, once a day at most. You can turn this off in Settings.',
    ],
    ru: [
      'В «Быстром счёте» и «Трекере объектов» теперь два режима: «Сетка» и «Вразброс». У каждого свои уровни и звёзды.',
      'Обе игры стоят в разделе «Объём памяти», в карточке «Повтори ряд». Ваши уровни сохранились.',
      'В тропу входит каждая включённая игра: за один круг встречаются все. Пройденные уровни больше не открываются снова после «Пропустить» или смены профиля.',
      'После перерыва игра может позвать вас продолжить, не чаще одного раза в день. Выключить это можно в настройках.',
    ],
  },
  {
    version: '2.75.27',
    date: '2027-01-02',
    en: [
      'Mahjong has a 3D board. Tiles you can take are bright, the rest are grey. There are hints now, and undo has no limit.',
      'Object Tracker is livelier: three rounds per level and you need to win two. Up to 16 balls, and new obstacles from level 12. Mark the last target and the answer is in, no button.',
      'Stars in Goods Sort and Tower of Hanoi now depend on how many moves you make.',
      'Workout reminders can now be turned on on Android. Tapping a reminder opens your workout.',
    ],
    ru: [
      'В «Маджонге» объёмная доска: плитки, которые можно снять, яркие, остальные серые. Появилась подсказка, а отменять ходы можно без ограничений.',
      '«Трекер объектов» стал живее: в уровне три раунда, взять нужно два. До 16 шариков, с 12-го уровня появляются помехи. Отметили последнюю цель — ответ принят, кнопка не нужна.',
      'Звёзды в «Сортировке товаров» и «Ханойской башне» теперь зависят от числа ходов.',
      'Напоминания о зарядке теперь включаются и на Android. Нажатие на напоминание открывает «Зарядку».',
    ],
  },
  {
    version: '2.75.26',
    date: '2027-01-02',
    en: [
      'Eight sections are simpler: 38 cards instead of 122. Every game is still there, grouped inside its card, with filters and search.',
      'Every card opens the same way: pick a game, see its level and press Start. Your levels and stars are unchanged.',
      'Trail settings now list every game, grouped the same way. Turn any game or mode on or off.',
      'Number Run moved to the 3D runs in Counting and keeps its levels. Games that shared a name now have their own, and pentomino puzzles are named in your language.',
    ],
    ru: [
      'Восемь разделов стали проще: 38 карточек вместо 122. Все игры на месте: они внутри карточек, с группами и поиском.',
      'Каждая карточка открывается одинаково: выберите игру, посмотрите уровень и нажмите «Начать». Уровни и звёзды прежние.',
      'В настройках тропы есть каждая игра раздела, по тем же группам. Любую игру и любой режим можно включить или выключить.',
      '«Числовой забег» переехал в 3D-забеги раздела «Счёт», его уровни на месте. Игры с одинаковыми названиями теперь зовутся по-разному.',
    ],
  },
  {
    version: '2.75.25',
    date: '2027-01-01',
    en: [
      'Attention Conflict: the field and buttons no longer jump between rounds, and answer buttons have a new glass look.',
      'Vocab SRS has “My words”. Add your own pairs and they come first in the next session.',
      'In Targets, a second life you bought now works: the game asks if you want to go on. Your level stays as earned.',
      'Anagrams and Spatial Span now save your score and time. Stars in Cake Sort, Pizza and tube sorting depend on your moves.',
    ],
    ru: [
      '«Конфликт внимания»: поле и кнопки больше не прыгают между раундами, у кнопок ответов новый стеклянный вид.',
      'В «Словаре SRS» появились «Мои слова». Добавьте свои пары, и они придут первыми в ближайшем занятии.',
      'В «Мишенях» работает купленная вторая жизнь: игра спросит, продолжать ли. Уровень остаётся заработанным.',
      '«Анаграммы» и «Пространственный ряд» сохраняют очки и время. Звёзды в «Тортах», «Пицце» и переливалках зависят от числа ходов.',
    ],
  },
  {
    version: '2.75.24',
    date: '2027-01-01',
    en: [
      'The Sudoku section is simpler: six cards instead of thirty-five. All sudoku is in one card, with groups and a search inside.',
      'The trail and 3D runs now sit at the top of every section and start with one tap. New Puzzle Trail: 169 puzzles and over 1,600 levels.',
      'Synapse grows up: new players start with a kitten. He has six care bars and says a kind word after each round.',
      'Reminders for your workout and “Shall we continue?” after a break. Turn them on in Settings: once a day at most, and silent.',
    ],
    ru: [
      'Раздел «Судоку» стал проще: шесть карточек вместо тридцати пяти. Всё судоку лежит в одной, внутри разделы и поиск.',
      'Тропа и 3D-забеги теперь вверху каждого раздела, запуск в одно касание. Новая «Тропа пазлов»: 169 головоломок, больше 1600 уровней.',
      'Синапс растёт: у новых игроков он котёнок. Появились шесть шкал ухода, а после партии он поддержит словом.',
      'Напоминания о зарядке и «Продолжим?» после перерыва. Включаются в Настройках, приходят не чаще раза в день и без звука.',
    ],
  },
  {
    version: '2.75.23',
    date: '2027-01-01',
    en: [
      'After a game, the section opens where you left it. Long families such as “Sudoku with a twist” now have a mode search.',
      'Less clutter: one Workout card on the home screen, the 10 and 15 min choices are easy to read, and rules always close with “Got it”.',
      'Language games bring new words every day and full rounds. Word Sort has exactly two baskets on the first levels.',
      'In Targets and Go/No-Go, the answer mark no longer covers the field.',
    ],
    ru: [
      'Вышли из игры — раздел открывается там же, где вы были. В больших семьях, например «Судоку с условиями», появился поиск режима.',
      'Меньше лишнего: «Зарядка» на главной стоит одной карточкой, «10 мин» и «15 мин» хорошо видны, правила всегда закрываются кнопкой «Понятно».',
      'Языковые игры каждый день приносят новые слова, раунды полные. В «Сортировке слов» на первых уровнях ровно две корзины.',
      'В «Мишенях» и Go/No-Go отметка ответа больше не закрывает поле.',
    ],
  },
  {
    version: '2.75.22',
    date: '2027-01-01',
    en: [
      'Sudoku opens on the level you have reached. After Skip on an old level it could open near the start. Your progress was kept.',
      'In workouts, Corsi Blocks are now a clear 3×3 grid, just like in the game itself.',
    ],
    ru: [
      '«Судоку» открывается на уровне, до которого вы дошли. Раньше после «Пропустить» на старом уровне она могла открыться почти в начале. Пройденное сохранено.',
      'В зарядке «Кубики Корси» теперь таблицей 3×3, как в самой игре.',
    ],
  },
  {
    version: '2.75.21',
    date: '2026-12-31',
    en: [
      'More than 400 new puzzles and modes. The Sudoku section has six new families: “Sudoku with a twist”, shading, digits, loops and paths, rooms and more. There are 65 new modes in Space.',
      'Synapse the cat is redrawn: feed, wash, pet and play with him, choose a coat colour. He now greets you in the victory window too.',
      'New languages: Traditional Chinese, Vietnamese, Indonesian, Polish and Thai. Turkish now has all rules and lessons.',
      'The counter at the top of a game is shown in full, for example 0/12. English phrases left over in ten languages are now translated.',
    ],
    ru: [
      'Больше 400 новых головоломок и режимов. В «Судоку» шесть новых семей: «Судоку с условиями», закраска, числа, петли и пути, комнаты и другие. В «Пространстве» 65 новых режимов.',
      'Синапс нарисован заново: его можно кормить, мыть, гладить, играть с ним и выбирать цвет шерсти. Теперь он встречает и в окне победы.',
      'Новые языки: традиционный китайский, вьетнамский, индонезийский, польский и тайский. На турецкий переведены все правила и уроки.',
      'Счётчик вверху игры виден целиком, например 0/12. В десяти языках переведены фразы, которые оставались на английском.',
    ],
  },
  {
    version: '2.75.20',
    date: '2026-12-29',
    en: [
      'New games: Block Puzzles, Falling Blocks, Number Chains, Number Shift, Arrow clearance and FreeCell.',
      'Battleship: play a bot or a friend. Goods sorting has a Daily order and a Workshop, and dot connecting has two new modes.',
      'Sudoku: after Skip, a win takes you forward instead of back to an earlier level, and the board you started is kept.',
      '3D Runners now have the shared results screen with stars and a level map. 31 puzzles have step-by-step lessons, and many Space games look new.',
    ],
    ru: [
      'Новые игры: «Блок-пазлы», «Падающие блоки», «Цепочки чисел», «Сдвиг чисел», «Выход стрелок» и «Свободная ячейка».',
      '«Морской бой» — с ботом или вдвоём. В сортировке товаров — «Заказ дня» и «Мастерская», в «Соедини точки» — два новых режима.',
      '«Судоку»: после «Пропустить» победа ведёт дальше, а не на прежний уровень, и начатая партия не теряется.',
      'У 3D-забегов — общий итог со звёздами и карта уровней. У 31 головоломки — пошаговые уроки, многие игры «Пространства» выглядят по-новому.',
    ],
  },
  {
    version: '2.75.19',
    date: '2026-12-27',
    en: [
      '74 new puzzles and modes: number, word, Sudoku, domino, map, chess and spatial challenges. Each one comes with a rules guide.',
      'About 1,300 new word levels in 13 languages, and new levels in eight trails. Everything you have completed stays completed.',
      'Ages 4–6 now have their own short workouts: odd one out, colours and shapes, picture pairs and 4×4 animal Sudoku.',
      'Brighter covers in the dark theme, and new tiles for 3D Runners.',
    ],
    ru: [
      '74 новые головоломки и режима: числа, слова, судоку, домино, карты, шахматы и пространство. К каждой есть разбор правил.',
      'Около 1 300 новых словесных уровней на 13 языках и новые уровни в восьми тропах. Всё пройденное сохраняется.',
      'Для детей 4–6 лет появились свои короткие зарядки: найди другую, цвета и формы, пары и судоку 4×4 со зверями.',
      'Обложки в тёмной теме стали ярче, у 3D-забегов новые плитки.',
    ],
  },
  {
    version: '2.75.18',
    date: '2026-12-26',
    en: [
      'New: 3D Runners. 122 familiar exercises on a 3D road: pick the answer and drive through its gate. Look for the 3D Runners card inside the sections.',
      'Every run is a level with stars. Finish one and go straight to the next, or choose any level by number.',
      'The announcer’s voice is now about half as loud.',
      'Turkish is available.',
    ],
    ru: [
      'Новое: 3D-забеги. 122 знакомых упражнения на 3D-дороге: выбирай ответ и проезжай через арку. Карточка «3D-забеги» есть внутри разделов.',
      'Каждый забег — уровень со звёздами. Прошёл один — сразу следующий, или выбери любой по номеру.',
      'Голос диктора стал примерно вдвое тише.',
      'Появился турецкий язык.',
    ],
  },
  {
    version: '2.75.17',
    date: '2026-12-26',
    en: [
      '“Show solution” now plays every move through to the finished board in Klotski, Inertia and Flood.',
      'Sudoku helpers: a counter of remaining digits, automatic clean-up of notes, and hints that explain the move.',
      'Longer trails: more levels in Space and Targets: Reaction. Your progress and stars stay as they were.',
      'The coach’s voice now also sounds between levels on more trails, after wins and losses.',
    ],
    ru: [
      '«Показать решение» теперь доигрывает все ходы до готового поля в «Клоцках», «Инерции» и «Заливке».',
      'Помощники в «Судоку»: счётчик оставшихся цифр, чистка лишних пометок и подсказка с объяснением хода.',
      'Тропы стали длиннее: больше уровней в «Пространстве» и «Мишенях: реакция». Пройденное и звёзды сохраняются.',
      'Голос тренера звучит между уровнями и там, где раньше молчал: после победы и поражения.',
    ],
  },
  {
    version: '2.75.16',
    date: '2026-12-25',
    en: [
      'Rules come first: a short window explains a new game when you open it, and every lesson starts with the rule.',
      'A coach’s voice cheers you on after rounds, on trails and in warm-ups. You can change or mute it in the sound settings.',
      'New game in Sorting: Plate Placement, 60 levels.',
      'New levels in Goods Sort, Cake Sort, Pizza, Tower of London and Tower of Hanoi, plus new steps on the Sorting trail.',
    ],
    ru: [
      'Сначала правила: при первом входе в игру короткое окно объясняет, что делать, и любой урок начинается с правила.',
      'Голос тренера поддерживает после партии, на тропе и в зарядке. Сменить или выключить его можно в настройках звука.',
      'Новая игра в «Сортировке»: «Расстановка», 60 уровней.',
      'Новые уровни в «Сортировке товаров», «Тортах», «Пицце», «Башне Лондона» и «Ханойской башне», новые шаги в тропе «Сортировка».',
    ],
  },
  {
    version: '2.75.15',
    date: '2026-12-24',
    en: [
      'Records in Schulte: Attention, N-back and Digit Span: see your best level, your place among friends and the full table.',
      'Classic Sudoku and Tatham’s Sudoku are now one 48-level map. Your progress and stars are kept.',
      'The Sudoku trail now has ten games by default: sudoku games and Cats. Add others in the trail settings.',
    ],
    ru: [
      'Рекорды в играх «Шульте: внимание», N-back и «Запомни цифры»: лучший уровень, место среди друзей и общая таблица.',
      'Классическое судоку и «Судоку Тэтхэма» теперь одна карта на 48 уровней. Прогресс и звёзды сохранились.',
      'В тропе «Судоку» по умолчанию десять игр: судоку и «Кошки». Другие можно добавить в настройках тропы.',
    ],
  },
  {
    version: '2.75.13',
    date: '2026-12-24',
    en: [
      'In 16 logic puzzles, easy boards are now the first levels of one level map. Your progress and stars are kept.',
      'In Nut Sort, nuts sit straight on the bolt and no longer show through each other.',
      'BugFix has a clearly visible Close button.',
    ],
    ru: [
      'В 16 логических головоломках лёгкие поля стали первыми уровнями одной карты. Прогресс и звёзды сохранились.',
      'В «Сортировке гаек» гайки ровно сидят на болте и не просвечивают друг сквозь друга.',
      'В окне BugFix появилась заметная кнопка «Закрыть».',
    ],
  },
  {
    version: '2.75.12',
    date: '2026-12-22',
    en: [
      'BugFix opens full screen, with feedback and recent updates in one place.',
      'Fixed a crash on iPhone while opening pages inside the app.',
    ],
    ru: [
      'BugFix открывается на весь экран: здесь отзывы и последние обновления.',
      'Исправили вылет на iPhone при открытии страниц внутри приложения.',
    ],
  },
  {
    version: '2.75.11',
    date: '2026-12-22',
    en: [
      'What’s New shows the three latest available updates first. Open the version history to read older notes.',
      'Pick and reorder games for each of the four daily workouts. A game you add starts at its first level.',
      'Anagrams accept correct words automatically. Preview or skip a board before starting, and keep learning Japanese past level 10.',
      'The Words trail rotates games and increases difficulty. Open language and vocabulary settings directly from Words or Listening.',
    ],
    ru: [
      'В «Что нового» сначала видны три последних обновления. Старые заметки — в истории версий.',
      'Настраивайте игры и порядок для каждой зарядки. Добавленная игра начнётся с первого уровня.',
      'Анаграммы автоматически принимают правильный ответ. Доску можно посмотреть или пропустить. Японский курс продолжается после 10-го уровня.',
      'В тропе «Слова» игры сменяются, а задания усложняются. Настройки языка и словаря открываются прямо из «Слов» и «Слуха».',
    ],
  },
  {
    version: '2.75.10',
    date: '2026-12-22',
    en: [
      'Choose games and their order separately for morning, day, evening and night. New workout games start at level one.',
      'Anagrams accept correct words automatically. Preview or skip the board before starting. The Japanese course now continues beyond level 10.',
      'The Words trail rotates games and offers harder tasks beyond the old map. Open language and vocabulary settings from Words or Listening.',
      'Resume the next Sudoku puzzle after skipping Cats. The feedback button is back on the workout screen.',
    ],
    ru: [
      'Настраивайте игры и их порядок отдельно для утра, дня, вечера и ночи. Новая игра в зарядке начинается с первого уровня.',
      'Анаграммы принимают правильные слова автоматически. Перед стартом можно посмотреть или пропустить доску. Японский курс продолжается после 10-го уровня.',
      'В тропе «Слова» игры сменяются, а задания становятся сложнее. Настройки языка и словаря доступны в «Словах» и «Слухе».',
      'После пропуска «Кошек» можно вернуться к следующей головоломке Судоку. На экран зарядки вернулась кнопка обратной связи.',
    ],
  },
  {
    version: '2.75.9',
    date: '2026-12-21',
    archiveOnly: true,
    en: [
      'On iOS, tap a new reply from the team to open it in Dialog. Switching profiles on this installation keeps the same conversation.',
    ],
    ru: [
      'На iOS новый ответ команды открывается прямо в «Диалоге». На этом устройстве переписка сохраняется при смене профиля.',
    ],
  },
  {
    version: '2.75.8',
    date: '2026-12-21',
    en: [
      'Trails and Anagrams open the intended next task and restore unfinished answers.',
      'Try a shown move and a practice board before your first scored Tatham puzzle.',
      'Cats opens from Sudoku in one tap. Add the current game to Favorites from Pause.',
      'Bug reports keep your draft and show whether the screenshot was sent.',
    ],
    ru: [
      'В тропах и анаграммах открывается нужное задание, а незавершённый ответ восстанавливается.',
      'В головоломках Тэтхэма перед первой зачётной доской есть показ хода и тренировка.',
      'Кошки открываются из Судоку одним нажатием. Текущую игру можно добавить в избранное из паузы.',
      'Отчёт об ошибке сохраняет черновик и сообщает, отправился ли снимок экрана.',
    ],
  },
  {
    version: '2.75.7',
    date: '2026-12-20',
    en: [
      'Anagrams now include separate native-language and foreign-language courses with offline words, required translations, measured difficulty and independent progress.',
      'Meet Guess Word and Klondike solitaire, with lessons, previews and trail integration.',
      'Both Anagrams courses, Guess Word and Klondike have new covers.',
      'N-back, Schulte and Mental Rotation now use the same mode cards, level previews and working settings buttons.',
    ],
    ru: [
      'В «Анаграммах» появились отдельные тропы родного и иностранного языка: офлайн-слова, обязательные переводы, измеримая сложность и независимый прогресс.',
      'Добавлены «Угадай слово» и «Косынка» с учебкой, превью и интеграцией в тропы.',
      'У обеих троп «Анаграмм», «Угадай слово» и «Косынки» новые обложки.',
      'N-back, Шульте и «Ментальная ротация» теперь используют одинаковые карточки режимов, превью уровней и рабочие кнопки настроек.',
    ],
  },
  {
    version: '2.75.6',
    date: '2026-12-19',
    en: [
      'N-back now offers nine modes with 60 levels each. New mode levels automatically join the Memory trail.',
      'All N-back modes use the same grid width on small and large boards, with scrolling when space is limited.',
    ],
    ru: [
      'В N-back теперь девять режимов по 60 уровней. Новые уровни режимов автоматически попадают в тропу «Объём памяти».',
      'Во всех режимах N-back сетки имеют одинаковую ширину на малых и больших полях; при нехватке места поле прокручивается.',
    ],
  },
  {
    version: '2.75.5',
    date: '2026-12-18',
    en: [
      'When you show a puzzle solution, the app now clearly says that the attempt does not count. Start over to solve it yourself.',
    ],
    ru: [
      'При показе решения головоломки теперь явно написано, что эта попытка не засчитана. Начните заново, чтобы решить самостоятельно.',
    ],
  },
  {
    version: '2.75.4',
    date: '2026-12-18',
    en: [
      'Skip in every hub trail now opens the next game at the same level. The skipped game returns in the next round without rewards or lost progress.',
      'Start stays centered, and Skip is the rightmost action. Crowded toolbars scroll without removing game controls.',
    ],
    ru: [
      'Во всех тропах «Пропустить» открывает следующую игру на том же уровне. Пропущенная игра вернётся на следующем круге без наград и потери прогресса.',
      '«Начать» остаётся по центру, а «Пропустить» — крайней справа. Переполненная панель прокручивается без удаления игровых кнопок.',
    ],
  },
  {
    version: '2.75.3',
    date: '2026-12-18',
    en: [
      'Word trail steps now open the standard games, with baskets, drag-and-drop and the shared pause controls in Word Sorting.',
      'Bilingual SRS sessions correctly show both languages after reopening, and game setup screens have a working favorite button.',
    ],
    ru: [
      'Шаги тропы слов открывают обычные игры: у «Сортировки слов» есть корзины, перетаскивание и общая панель паузы.',
      'В SRS после повторного входа видны оба языка, а на экране настройки игры работает кнопка «В избранное».',
    ],
  },
  {
    version: '2.75.2',
    date: '2026-12-17',
    en: [
      'Levels, stars, records and unfinished games now stay with you when you switch profiles. Existing progress is merged using your best results.',
      'The new unified trail on Home brings games from every hub together. Favorites remember the current game setup.',
      'Hub trails have new covers and a working Skip button in Aurora; favorite games show readable names.',
      'All profiles share the same game layouts and defaults, including Word Sorting baskets and the 3×3 Corsi grid.',
    ],
    ru: [
      'Уровни, звёзды, рекорды и незавершённые партии сохраняются при смене профиля. Старый прогресс объединяется по лучшим результатам.',
      'Единая тропа на Главной собирает игры всех хабов. Избранное сохраняет текущие настройки игры.',
      'У троп новые обложки, в Aurora работает «Пропустить», а в избранном видны понятные названия игр.',
      'Во всех профилях одинаковые поля и настройки по умолчанию: корзины в «Сортировке слов» и сетка 3×3 в Корси.',
    ],
  },
  {
    version: '2.75.1',
    date: '2026-12-16',
    en: [
      'Choose which games appear in each hub trail and how often they switch. Your current challenge stays where it is.',
      'The celebration, result screen and the cat’s walk to the next level are now separate stages.',
      'Logic puzzles make better use of screen space, and Klotski and Sokoban have new boards.',
    ],
    ru: [
      'Выбирайте игры в тропах и настройте, через сколько уровней они меняются. Текущее задание остаётся на месте.',
      'Анимация на доске, итог и переход котика к следующему уровню теперь показаны отдельно.',
      'Поля логических головоломок лучше используют экран; «Клоцки» и «Сокобан» получили новое оформление.',
    ],
  },
  {
    version: '2.75.0',
    date: '2026-12-15',
    en: [
      'Discover a level trail at the top of each of the 13 game hubs. The regular games are still there.',
      'Preview your current challenge before you start. Win to watch the cat move and unlock the next level, or retry the same challenge.',
    ],
    ru: [
      'Во всех 13 хабах первая карточка открывает общую тропу уровней. Обычные игры остались на месте.',
      'Перед стартом можно посмотреть текущее задание. После победы котик ведёт к следующей ступени, а после поражения можно повторить ту же задачу.',
    ],
  },
  {
    version: '2.74.24',
    date: '2026-12-13',
    en: [
      'Explore shared level maps in Interference, Spatial Skills and Memory Span.',
      'Corsi Blocks starts in Grid mode. Classic is still available, and Quick Count has grids up to 9×9.',
      'Targets levels 16–30 grow to 9×9. Match both the colour and the number.',
    ],
    ru: [
      'В «Конфликте внимания», «Пространстве» и «Объёме памяти» появились общие карты уровней.',
      'Корси по умолчанию открывается в режиме «Сетка». Классика доступна по выбору, а «Быстрый счёт» — на полях до 9×9.',
      'В «Мишенях» уровни 16–30 расширены до 9×9. Найдите совпадения и по цвету, и по числу.',
    ],
  },
  {
    version: '2.74.23',
    date: '2026-12-12',
    en: [
      'Spot the Meowdoku tower on the Sudoku trail and meet its guardian when you reach level 93.',
      'The arcade announcer now has game-specific defeat lines and a general fallback.',
    ],
    ru: [
      'На тропе Судоку появилась башня Мяудоку. На переходе к 93-му уровню вас встретит её хранитель.',
      'У аркадного диктора появились именные реплики поражения и общая фраза для остальных игр.',
    ],
  },
  {
    version: '2.74.22',
    date: '2026-12-11',
    en: [
      'An English arcade announcer calls out retries, wins and selected workout milestones.',
      'Turn the announcer off separately in Settings → Sound & haptics.',
    ],
    ru: [
      'Английский аркадный диктор озвучивает повторы, победы и отдельные события зарядки.',
      'Диктора можно отдельно выключить в настройках «Звук и вибрация».',
    ],
  },
  {
    version: '2.74.21',
    date: '2026-12-11',
    en: [
      'The level defeat screen follows your profile colours, with distinct Retry and Exit buttons.',
      'Workout results show the game score and earned shop points separately.',
      'Continue to the next workout exercise directly from the result screen.',
    ],
    ru: [
      'Экран поражения оформлен в цветах профиля. Кнопки «Ещё раз» и «Выйти» легко отличить.',
      'В итогах зарядки игровой счёт и начисленные очки магазина показаны отдельно.',
      'После упражнения в зарядке можно перейти к следующему шагу сразу с экрана результата.',
    ],
  },
  {
    version: '2.74.20',
    date: '2026-12-10',
    en: [
      'Find eight puzzle games in Sudoku, including Nonograms, Magnets, Tents and Mosaic.',
      'Each of the eight puzzles has two introductory steps and 12 regular levels.',
      'The Sudoku trail starts with 534 challenges. The first 90 keep their order, and saved progress is preserved.',
    ],
    ru: [
      'В хаб «Судоку» переехали восемь головоломок, в том числе Японский кроссворд, Магниты, Палатки и Мозаика.',
      'У каждой из восьми игр — две вводные ступени и 12 обычных уровней.',
      'В тропе Судоку — 534 задания. Первые 90 остаются на месте, сохранённый прогресс не меняется.',
    ],
  },
  {
    version: '2.74.19',
    date: '2026-12-10',
    en: [
      'Start on smaller boards in 15 Sudoku hub games and modes, then move to the regular levels.',
      'Sudoku levels 81–180 now allow a second mistake. Twelve shorter tracks have more levels, and Diagonal Killer no longer shows redundant sums.',
      'Open the redesigned Shop from Progress.',
      'Meowdoku has 200 new puzzles across levels 51–150.',
      'Open Today’s Plan from Home and compare repeat assessment results.',
      'More games use the shared settings screen; nonograms show whether each move is correct.',
    ],
    ru: [
      'В 15 играх и режимах хаба «Судоку» можно начать с маленького поля и постепенно выйти на обычные уровни.',
      'На уровнях 81–180 Судоку теперь две жизни. Расширены 12 коротких лестниц, убраны лишние суммы в диагональном «Киллере».',
      'Обновлённый магазин открывается из вкладки «Прогресс».',
      'В Мяудоку — 200 новых досок на уровнях 51–150.',
      'С Главной открывается «План на сегодня», а повторные замеры можно сравнивать.',
      'Больше игр получили единый экран настроек; в японском кроссворде сразу видно, верен ли ход.',
    ],
  },
  {
    version: '2.74.18',
    date: '2026-12-06',
    en: [
      'Play any game full screen: tap the icon in the header, return to the standard view from the pause menu; each game remembers your choice',
      'Every game now has a lesson under the cap icon',
      'Sorting, word review, Stroop, Switching, Schulte, SET, OSpan and N-back start gently: level 1 offers a walkthrough or a practice run',
      'Schulte speed mode adds stars and replay; English dictation gets an optional warm-up',
    ],
    ru: [
      'Любую игру можно развернуть на весь экран: значок в шапке, обычный вид — из паузы; каждая игра помнит выбор',
      'У каждой игры появился урок под значком шапочки',
      'Мягкий старт в сортировках, повторении слов, «Струпе», «Переключении», Шульте, SET, OSpan и N-back: на 1-м уровне — разбор или пробный заход',
      'В режиме скорости Шульте — звёзды и повтор; в английском диктанте — разминка по желанию',
    ],
  },
  {
    version: '2.74.17',
    date: '2026-12-04',
    en: [
      'Browse games as tiles or a list, switch between the full catalogue and your profile selection, and sort without losing hubs',
      'Reopen recently played games from compact shortcuts and see your four most-played games on Home',
      'The mobile app no longer flashes the update notice on launch; read the notes in What’s new',
    ],
    ru: [
      'В каталоге появился выбор между плитками и списком, всеми играми и подборкой по профилю; сортировка сохраняет хабы',
      'Недавние игры собраны в ряд иконок, а на «Главной» появился топ-4 по числу партий',
      'При запуске мобильного приложения больше не всплывает веб-окно обновления; заметки остались в разделе «Что нового»',
    ],
  },
  {
    version: '2.74.16',
    date: '2026-12-03',
    en: [
      'Schulte Tables add levels 19–58 with up to four independent sequences, letters and pictograms',
      'Try new N-back practices, including color, sound, backward blocks and arithmetic',
      'Profile ranks now continue past Cyberbrain up to level 100',
    ],
    ru: [
      'В таблицах Шульте появились уровни 19–58: до четырёх независимых рядов, буквы и пиктограммы',
      'В N-back добавлены тренировки с цветом, звуком, обратным порядком и арифметикой',
      'Ранги профиля продолжаются после «Кибермозга» до 100-го уровня',
    ],
  },
  {
    version: '2.74.15',
    date: '2026-12-03',
    en: [
      'N-back has boards up to 9×9, changing look-back depth and new look-alike repeats on later levels',
      'Preview and resume unfinished Picture Pairs and Memory Palace sessions',
      'Start the Night Workout directly from Relaxation',
    ],
    ru: [
      'В N-back появились поля до 9×9, смена глубины и новые ложные совпадения на поздних уровнях',
      'Парные картинки и Дворец памяти показывают незавершённую партию перед продолжением',
      'Ночная зарядка запускается прямо из раздела «Расслабление»',
    ],
  },
  {
    version: '2.74.14',
    date: '2026-12-03',
    en: [
      'Game setup screens show a real board or task example before you start',
      'N-back makes the current number of steps to look back easier to see',
      'Workouts show completed, skipped and current steps on one progress bar',
    ],
    ru: [
      'Перед стартом на экранах игр видно настоящее поле или пример задания',
      'В N-back заметнее, на сколько ходов назад нужно смотреть',
      'Полоса зарядки показывает пройденные, пропущенные и текущий шаг',
    ],
  },
  {
    version: '2.74.13',
    date: '2026-12-03',
    en: [
      'More games open with a preview, settings and a level path before play',
      'Level wins show earned stars, sparks and Synapse walking to the next level',
      'Workouts have clearer controls; Word Sort starts in Baskets mode',
      'Pipes and Word Pairs report time actually played',
      'Home shows recently played games and daily check-in rewards',
    ],
    ru: [
      'У большего числа игр появились предпросмотр, настройки и карта уровней до старта',
      'После победы видны звёзды, салют и переход Синапса к следующему уровню',
      'В зарядке понятнее управление; «Сортировка слов» запускается в режиме «Корзины»',
      '«Трубы» и «Пары слов» показывают фактическое время игры',
      'На главной видны недавно сыгранные игры и ежедневные награды за вход',
    ],
  },
  {
    version: '2.74.12',
    date: '2026-11-30',
    en: [
      'Counting has six game families with quick start and individual mode settings',
      'Bilingual vocabulary shows both words at once and offers four answers in your base language',
      'Math Scale has larger numbers on the marker and a softer highlight',
    ],
    ru: [
      'В «Счёте» шесть минихабов с быстрым запуском и настройками каждого режима',
      'В билингво оба слова снова видны одновременно, а четыре ответа даны на базовом языке',
      'На «Математической шкале» число над меткой крупнее, а её цвет спокойнее',
    ],
  },
  {
    version: '2.74.11',
    date: '2026-11-30',
    en: [
      'Choose from all profiles on one screen, with optional age and audience filters',
      'Frequently played games and their categories move higher in your profile. All games stay available',
      'Set an optional weekly goal instead of seeing a recurring streak prompt',
    ],
    ru: [
      'Все профили на одном экране, с необязательными фильтрами по возрасту и аудитории',
      'Часто запускаемые игры и их разделы поднимаются в вашем профиле. Все игры остаются доступны',
      'Вместо повторяющегося окна серии можно выбрать добровольную цель на неделю',
    ],
  },
  {
    version: '2.74.10',
    date: '2026-11-30',
    en: [
      'Counting shows all three Make the Sum modes, both Number Run modes, and related exercises together without merging their progress',
      'Mahjong has colorful tiles again and restores the same board, score, and remaining moves after you leave',
      'Visual Search groups the two Monster modes; Sea Battle has a new board with distinct miss, hit, and sunk-ship markers',
      'Pick a Connect the Chain or Navigator mode before playing and replay unlocked levels from the horizontal path',
      'Take more time to see earned stars and watch Synapse reach the next level; vocabulary reviews do not award level stars',
    ],
    ru: [
      'В «Счёте» видны три режима «Собери сумму» и два режима «Числового забега»; родственные упражнения стоят рядом, прогресс раздельный',
      'В Маджонге снова цветные фишки; после выхода восстанавливаются та же доска, счёт и запас отмен и перемешиваний',
      'В «Поиске глазами» два режима «Монстров» под одной карточкой; у «Морского боя» новое поле с различимыми промахами, попаданиями и потопленными кораблями',
      'Выбирайте режим «Соедини цепочку» или «Навигатора» до начала партии и переигрывайте открытые уровни с горизонтальной дорожки',
      'Больше времени, чтобы увидеть звёзды и переход Синапса; обычное повторение слов не начисляет звёзды уровня',
    ],
  },
  {
    version: '2.74.9',
    date: '2026-11-29',
    en: [
      'Spatial and Counting puzzles have grouped mode pickers with separate progress',
      'Sum targets are larger; Tents and Undead have new game pieces',
      'Vocabulary has 1,500 offline cards in 12 languages and redesigned SRS for kids and adults',
      'Synapse walks to newly unlocked levels and earned stars stay visible',
      'Profiles reorder games and hubs; Workouts suggests a program for the time of day',
      'Improved puzzle walkthroughs; revealing an answer does not complete a level',
    ],
    ru: [
      'В «Пространстве» и «Счёте» родственные игры объединены, прогресс каждого режима сохранён',
      'В «Собери сумму» цель крупнее; в «Палатках» и «Нежити» новые фигурки',
      '1500 офлайн-карточек на 12 языках и новый дизайн SRS для детей и взрослых',
      'Синапс ведёт к открытому уровню, заработанные звёзды остаются на карте',
      'Профили меняют порядок игр; зарядка предлагает программу по времени суток',
      'Разборы улучшены; показ решения не засчитывает уровень',
    ],
  },
  {
    version: '2.74.8',
    date: '2026-11-29',
    en: [
      'Clear the Road now has detailed cars, parking lanes and a highlighted exit',
      'Game boards are better centered, and Odd or Even has clearer tiles in both themes',
      'Share vocabulary progress across language games and SRS, with offline word recognition',
      'Replay completed Sudoku levels and see the next level on the map after a win',
    ],
    ru: [
      'В «Освободи путь» теперь детализированные машины, разметка парковки и подсветка выезда',
      'Игровые поля выровнены по центру, а клетки «Чёт–нечёт» лучше различимы в обеих темах',
      'Прогресс слов общий для языковых игр и SRS, распознавание слов работает офлайн',
      'В Судоку можно переиграть пройденные уровни, а после победы карта показывает следующий',
    ],
  },
  {
    version: '2.74.7',
    date: '2026-11-29',
    en: [
      'In Sudoku, choose a level before playing and replay completed levels without losing progress',
      'A Sudoku win celebrates on the board, then the level map shows where you go next',
      'Game controls are more consistent, and Math Sprint checks complete answers automatically',
    ],
    ru: [
      'В Судоку можно выбрать уровень перед стартом и переиграть пройденное без потери прогресса',
      'Судоку отмечает победу на доске, а затем показывает переход на карте уровней',
      'Управление в играх стало единообразнее, а Матспринт проверяет полный ответ автоматически',
    ],
  },
  {
    version: '2.74.6',
    date: '2026-11-29',
    en: [
      'Choose a starting set in 12 languages and carry vocabulary progress across language games and SRS',
      'Vocabulary SRS keeps bilingual settings and existing review schedules',
      'The word recognition test works without an internet connection',
      'Listening games let you retry audio before answering when a prompt does not play',
    ],
    ru: [
      'Выбирайте стартовый набор на 12 языках: прогресс по словам общий для языковых игр и SRS',
      'Словарь SRS сохраняет настройки билингво и прежнее расписание повторов',
      'Тест на распознавание слов работает без интернета',
      'Если задание в слуховой игре не прозвучало, звук можно повторить до ответа',
    ],
  },
  {
    version: '2.74.5',
    date: '2026-11-28',
    en: [
      'All five main tabs now use the same header, bottom navigation, and profile background',
      'Choose the crystal color and background together in Appearance settings',
    ],
    ru: [
      'У всех пяти главных вкладок теперь общие шапка, нижняя панель и фон профиля',
      'Цвет кристаллов и фон можно настроить в одном разделе оформления',
    ],
  },
  {
    version: '2.74.4',
    date: '2026-11-27',
    en: [
      'Choose an illustrated workout by time of day and see its exercises in a compact grid',
      'The Games catalogue shows illustrated hubs in two columns again',
      'Synapse is easier to see, and game help and the red report icon are larger',
    ],
    ru: [
      'У зарядок по времени суток появились иллюстрации и компактная сетка упражнений',
      'В каталоге «Игры» снова видны иллюстрированные хабы в две колонки',
      'Синапса лучше видно, а справка и красный жук в играх стали крупнее',
    ],
  },
  {
    version: '2.74.3',
    date: '2026-11-27',
    en: [
      'Answer feedback no longer shifts the game board or keyboard',
      'In workouts, skip an exercise or swap it for another of the same kind',
      'In Sudoku, a purchased second life lets a completed puzzle count toward the next level',
    ],
    ru: [
      'Галочка и крестик больше не сдвигают игровое поле и клавиатуру',
      'В зарядке можно пропустить упражнение или заменить его другим того же типа',
      'В судоку купленная вторая жизнь позволяет завершить головоломку и перейти на следующий уровень',
    ],
  },
  {
    version: '2.74.2',
    date: '2026-11-21',
    en: [
      'Vocabulary SRS has 927 entries in 12 languages, including modern terms, and remembers your bilingual settings',
      'New words are mixed; English and Spanish cards include pronunciation and phonetic transcription',
      'Cloze has more English and Spanish sentences and lets you listen to the complete sentence after answering',
    ],
    ru: [
      'В словаре SRS 927 карточек на 12 языках, включая современные термины; настройки билингво сохраняются',
      'Новые слова перемешаны; для английских и испанских карточек доступны озвучка и транскрипция',
      'В Cloze больше фраз на английском и испанском; после ответа можно прослушать фразу целиком',
    ],
  },
  {
    version: '2.74.1',
    date: '2026-11-20',
    en: [
      'Games no longer appear twice outside their hubs',
      'A large green check or red cross now appears in the centre of the game screen',
    ],
    ru: [
      'Игры больше не дублируются отдельными плитками вне хабов',
      'Большой зелёный ✓ или красный ✗ теперь появляется по центру игрового экрана',
    ],
  },
  {
    version: '2.74.0',
    date: '2026-11-20',
    en: [
      'All 131 games and modes now show clear green/red answer feedback with shared sound and haptics',
      'Vocabulary SRS shows the target and native languages together; every profile can access every game',
    ],
    ru: [
      'Во всех 131 игре и режиме теперь есть понятный зелёный/красный отклик на ответ, общие звук и вибрация',
      'Словарь SRS показывает оба языка одновременно; во всех профилях доступны все игры',
    ],
  },
  {
    version: '2.73.0',
    date: '2026-11-18',
    en: [
      'Space now uses the shared section screen: three columns, large artwork, search and levels, just like the other hubs',
      'The fresh-games shelf has been updated on its usual schedule',
    ],
    ru: [
      '«Пространство» теперь использует общий экран разделов: три колонки, крупные иллюстрации, поиск и уровни, как в других хабах',
      'Витрина новых игр обновлена по обычному расписанию',
    ],
  },
  {
    version: '2.72.0',
    date: '2026-11-17',
    en: [
      'Math Scale: a compact ruler, a live value above the marker and a clear answer review',
      'Quick Count and Cloze show clear right/wrong feedback; Anagrams restore setup and letter dragging',
      'Sudoku Killer and Free are visible in every profile; Synapse speech is more compact; Posner and ANT warmup fields are aligned',
    ],
    ru: [
      '«Математическая шкала»: компактная линейка, живое значение над маркером и понятный разбор ответа',
      '«Быстрый счёт» и «Пропуски» показывают понятный отклик на ответ; в «Анаграммах» снова есть настройка и протяжка по буквам',
      '«Судоку»: «Киллер» и «Свободно» видны во всех профилях; реплики Синапса компактнее; поля Posner и ANT в зарядке выровнены',
    ],
  },
  {
    version: '2.71.0',
    date: '2026-11-13',
    en: [
      'Hubs in three columns with large artwork; Classic rows show the artwork too',
      'Make the Sum: Counter and Number Bonds are one game with Speed, Composition and Mixed modes',
      'The round timer pauses while the mode sheet is open',
    ],
    ru: [
      'Разделы в три колонки с крупными картинками, в «Классике» — картинки в строках',
      '«Собери сумму»: «Считалка» и «Числовые пары» — одна игра, режимы «Скорость», «Состав», «Вперемешку»',
      'Таймер стоит, пока открыт выбор режима',
    ],
  },
  {
    version: '2.70.0',
    date: '2026-11-13',
    en: [
      'Shared level result: stars, a win animation, the next level starts by itself',
      'Swipe across tiles in Counter, Number Bonds, Fillwords and Anagrams',
      'Attention Conflict: BART, Iowa, Simon, ANT and 5 more games in their sets',
      'Schulte: Free mode is back — Gorbov, letters, reverse order',
      'Digit Span shows the whole number; Quick Count is slower on early levels',
      'Colors and Shapes: drag cards; level map before you start',
    ],
    ru: [
      'Общий итог уровня: звёзды, анимация, следующий уровень стартует сам',
      'Протяжка пальцем в «Считалке», «Числовых парах», «Филвордах», «Анаграммах»',
      '«Конфликт внимания»: BART, Iowa, Simon, ANT и ещё 5 игр в наборах',
      'Шульте: режим «Свободно» — Горбов, буквы, обратный порядок',
      '«Запомни цифры» — весь ряд сразу; «Быстрый счёт» медленнее',
      '«Цвета и формы» — перетаскивание; карта уровней до старта',
    ],
  },
  {
    version: '2.56.65',
    date: '2026-11-13',
    en: [
      'Word Sort: words pick up instantly and Next starts the next level right away (same in Cloze, Verbal Fluency, Story Recall, Vocabulary); Anagrams: drag across the letter wheel; feedback shows sending progress; Aurora look for Memory Palace, Faces and Names, Word Pairs and Reading Emotions',
    ],
    ru: [
      '«Сортировка слов»: слово хватается сразу, «Дальше» сразу начинает следующий уровень (так же в «Пропусках», «Беглости речи», «Пересказе», «Словаре»); анаграммы — колесо букв ведётся пальцем; отзыв показывает ход отправки; «Аврора» в «Дворце памяти», «Лицах и именах», «Парах слов», «Прочти эмоцию»',
    ],
  },
  {
    version: '2.56.64',
    date: '2026-11-13',
    en: [
      'Number Run is now 3D: a bridge road over the sea, 3D numbers, answer tiles and arches, a redesigned scoreboard and task card',
    ],
    ru: [
      '«Числовой забег» стал объёмным: дорога-мост над морем, 3D-цифры, плитки и арки ответов, табло и задание по новому дизайну',
    ],
  },
  {
    version: '2.56.63',
    date: '2026-11-12',
    en: [
      'Pause: the night step keeps a dark frame in Aurora, voice prompts follow the sound switch',
    ],
    ru: [
      '«Пауза»: ночной шаг в «Авроре» держит тёмную рамку, голос подсказок слушается тумблера звука',
    ],
  },
  {
    version: '2.56.62',
    date: '2026-11-11',
    en: [
      'Teacher cabinet: sign in with Apple or Google on iPhone too',
    ],
    ru: [
      'Кабинет преподавателя: на iPhone теперь вход через Apple и Google',
    ],
  },
  {
    version: '2.56.61',
    date: '2026-11-11',
    en: [
      'Level map: games with levels share one path map — named sectors, stars for every level; open it from the pause menu',
      'Word Sort: new Baskets mode — drop cards into baskets by dragging or with two taps',
      'Aurora: backgrounds, frames and colours you bought now show on Home',
      'Teacher cabinet in Settings: connect to a teacher with an invite link and choose exactly what they see from your training (sign in with Google or an email link; on iPhone — email link)',
    ],
    ru: [
      'Карта уровней: у игр с уровнями общая карта-тропинка — секторы со своими названиями, звёзды за каждый уровень; открывается из паузы',
      '«Сортировка слов»: новый режим «Корзины» — карточки в корзины протяжкой или двумя тапами',
      '«Аврора»: купленные фоны, рамки и цвета теперь видны на Главной',
      'Кабинет преподавателя в настройках: подключитесь к преподавателю по ссылке-приглашению и сами выберите, что он видит из ваших тренировок (вход через Google или ссылку на почту; на iPhone — по ссылке на почту)',
    ],
  },
  {
    version: '2.56.60',
    date: '2026-11-05',
    en: [
      'The Aurora look is now the default, with a gem colour for each profile — rose, black diamond, sapphire, amber and more. Classic stays one tap away in Settings',
    ],
    ru: [
      'Вид «Аврора» теперь по умолчанию — у каждого профиля свой камень: розовый, чёрный бриллиант, сапфир, янтарь и другие. «Классика» — в один тап в настройках',
    ],
  },
  {
    version: '2.56.59',
    date: '2026-11-04',
    en: [
      'Feedback: the message is sent exactly as written in the field — a shortened text no longer reverts to an older one',
      'Games tab: the header shows the same count as Settings and the store — 131 games and modes',
    ],
    ru: [
      'Отзыв: сообщение уходит ровно таким, как в поле — сокращённый текст больше не подменяется прежним',
      'Вкладка «Игры»: в шапке то же число, что в настройках и магазине — 131 игра и режим',
    ],
  },
  {
    version: '2.56.58',
    date: '2026-11-04',
    en: [
      'Pause in every game with levels: “Easier level” and “Harder level”',
      'Mental rotation: the board no longer jumps after an answer, the review fits on screen',
      'Klotski (Slide): a “drag the block” hint until your first move',
      'One feedback bug per screen: in games it sits in the header; Workout and section menus now have it too',
      'Pause / Workout practices: a single pause button — the shared one',
    ],
    ru: [
      'Пауза в каждой игре с уровнями: «Уровень проще» и «Уровень сложнее»',
      'Ментальная ротация: поле больше не прыгает после ответа, разбор помещается на экране',
      'Клоцки: подсказка «тяни блок» до первого хода',
      'Один жук отзыва на экран: в играх — в шапке; на «Зарядке» и в меню разделов он теперь тоже есть',
      'Практики «Пауза / Зарядка»: одна кнопка паузы — общая',
    ],
  },
  {
    version: '2.56.57',
    date: '2026-11-02',
    en: [
      'Settings: compact sections for appearance, sound, Synapse, language, backups and help; Classic remains available',
      'Goods Sort: items land precisely in their new shelf position with a soft settling effect',
      'Victory sparks appear after the last item lands; rapid taps, pause and undo cancel stale effects',
      'Game rules, stars and saved progress remain unchanged; experimental sound and haptics stay off',
    ],
    ru: [
      'Настройки: компактные разделы оформления, звука, Синапса, языка, копий и помощи; Classic сохранён',
      'Сортировка товаров: точное попадание на новое место полки и мягкое приземление',
      'Искры победы после приземления; быстрые нажатия, пауза и отмена не оставляют старых эффектов',
      'Правила, звёзды и сохранения прежние; экспериментальные звуки и вибросигналы пока выключены',
    ],
  },
  {
    version: '2.56.56',
    date: '2026-11-01',
    en: [
      'Workout: compact time-of-day gems connected to the selected programme',
      'Pet: name, speech, shop and four care actions together inside the scene',
      'Play with a toy beside your pet without leaving the screen; this does not count as a workout',
      'Progress: pull to refresh; gentler catalogue entry and improved large-text layouts',
      'Settings: optional crystal presets for all profiles, hue, lightness and saturation; dark text and icons on pale stones',
    ],
    ru: [
      'Зарядка: компактные камни времени суток соединены с выбранной программой',
      'Питомец: имя, реплика, магазин и четыре действия ухода внутри одной сцены',
      '«Поиграть»: игрушка рядом с питомцем без перехода в каталог и без зачёта тренировки',
      'Прогресс: обновление жестом; мягкое появление каталога и улучшения крупного текста',
      'Настройки: палитры кристаллов по профилям, оттенок, светлота и насыщенность; тёмные надписи на светлом камне',
    ],
  },
  {
    version: '2.56.55',
    date: '2026-11-01',
    en: [
      'Aurora: jewel Home, Games, Workout, Progress and Pet screens with matching headers and bottom tabs',
      'Games stay in a square grid; Workout keeps your real programmes and durations',
      'Gentle screen-entry effects, a new Pet entrance and animated item moves; respects Reduce Motion',
      'Summary and History both keep their button backgrounds; improved music continuity between tabs',
    ],
    ru: [
      'Аврора: драгоценное оформление главной, игр, зарядки, прогресса и питомца; единые шапки и нижние вкладки',
      'Каталог остаётся квадратным; зарядка сохраняет настоящие программы и выбор длительности',
      'Мягкие эффекты входа, появление питомца и движение товаров; учитывается уменьшение анимации',
      'Подложки у обеих кнопок «Сводка» и «История»; музыка больше не обрывается при смене вкладок меню',
    ],
  },
  {
    version: '2.56.54',
    date: '2026-10-31',
    en: [
      'Warm-up opened from the Home card now keeps the bottom tabs',
    ],
    ru: [
      '«Зарядка», открытая с главной, больше не прячет нижние вкладки',
    ],
  },
  {
    version: '2.56.53',
    date: '2026-10-31',
    en: [
      '“Aurora” look: game buttons moved from the board to the bottom bar — easier to reach: Replay sound in 4 listening games, Undo / Where is the mistake / Hint in Knights and Queens, Hint in 3 chess puzzles',
      '“Aurora” look: the pause background now fills the whole screen',
    ],
    ru: [
      'Оформление «Аврора»: кнопки игры переехали с поля в нижнюю панель — до них проще дотянуться: «Повторить звук» в 4 играх на слух, «Отменить», «Где ошибка», «Подсказка» в «Конях и ферзях», «Подсказка» в 3 шахматных задачах',
      'Оформление «Аврора»: фон паузы теперь на весь экран',
    ],
  },
  {
    version: '2.56.52',
    date: '2026-10-31',
    en: [
      '“Aurora” look: one bottom bar for all games — gem Pause everywhere; Undo, Hint, Notes and Color buttons get the same gems in every game',
      '“Aurora” look: in 8 more games “Restart” moved from the bottom bar into the pause',
      '“Aurora” home: “Quick access” title above the tiles and “All games ›” next to “Daily practices”',
    ],
    ru: [
      'Оформление «Аврора»: нижняя панель одна для всех игр — пауза-камень везде; «Отменить», «Подсказка», «Заметки» и «Цвет» — одинаковые камни в каждой игре',
      'Оформление «Аврора»: ещё в 8 играх «Заново» переехало из нижней панели в паузу',
      'Главная «Авроры»: заголовок «Быстрый доступ» над плитками и «Все игры ›» у «Практик дня»',
    ],
  },
  {
    version: '2.56.51',
    date: '2026-10-31',
    en: [
      '“Aurora” look: new game frame “glass and gems” — painted header and bottom bar, glowing background; Sudoku first: see-through board and gem buttons',
      '“Aurora” look: in 40 more games “Restart” moved from the bottom bar into the pause',
    ],
    ru: [
      'Оформление «Аврора»: новая игровая рамка «стекло и камни» — нарисованные шапка и нижняя панель, сияющий фон; первым — Судоку: прозрачное поле и кнопки-камни',
      'Оформление «Аврора»: ещё в 40 играх «Заново» переехало из нижней панели в паузу',
    ],
  },
  {
    version: '2.56.50',
    date: '2026-10-30',
    en: [
      '“Aurora” look: difficulty choice in the pause is one row of three tiles; the selected one is highlighted',
      '“Aurora” look: Sudoku’s “Restart” moved from the bottom bar into the pause',
    ],
    ru: [
      'Оформление «Аврора»: выбор сложности в паузе — одним рядом из трёх плашек, выбранная подсвечена',
      'Оформление «Аврора»: у Судоку «Заново» переехало из нижней панели в паузу',
    ],
  },
  {
    version: '2.56.49',
    date: '2026-10-30',
    en: [
      '“Aurora” look: one standard game screen for every game — glass header and bottom bar with round buttons, “Teacher and rules” under one button',
      '“Aurora” look: new pause — “Start over” and “Continue” side by side, rules fold out on tap',
    ],
    ru: [
      'Оформление «Аврора»: единый игровой экран для всех игр — стеклянные шапка и нижняя панель с круглыми кнопками, «Разбор и правила» под одной кнопкой',
      'Оформление «Аврора»: новая пауза — «Начать заново» и «Продолжить» рядом, правила раскрываются по нажатию',
    ],
  },
  {
    version: '2.56.48',
    date: '2026-10-30',
    en: [
      '“Aurora” look: quick-access captions on the home screen are shown in full; TalkBack reads each tile once',
    ],
    ru: [
      'Оформление «Аврора»: подписи «быстрого доступа» на главной видны целиком; TalkBack читает плитку один раз',
    ],
  },
  {
    version: '2.56.47',
    date: '2026-10-30',
    en: [
      '“Aurora” look: the profile switch moved up next to the title; streak, coins, achievements, friends and leagues are now one row of quick-access tiles',
      '“Aurora” look: “All games ›” next to the recommendations; the active bottom tab is underlined',
    ],
    ru: [
      'Оформление «Аврора»: смена профиля — рядом с названием; серия, баллы, достижения, друзья и лиги — один ряд «быстрого доступа»',
      'Оформление «Аврора»: «Все игры ›» у рекомендаций; активная вкладка внизу подчёркнута',
    ],
  },
  {
    version: '2.56.46',
    date: '2026-10-30',
    en: [
      'Workout from the home screen no longer hangs on a white screen — the workout choice opens right away',
      '“Aurora” look: recommendation tiles show the game’s own colour icon',
    ],
    ru: [
      'Зарядка с главной больше не зависает на белом экране — выбор зарядки открывается сразу',
      'Оформление «Аврора»: на плитках рекомендаций — цветной значок самой игры',
    ],
  },
  {
    version: '2.56.45',
    date: '2026-10-30',
    en: [
      '“Aurora” look: a compact home screen — recommendations, daily practices and favourite sections as small tiles, four in a row',
      '“Aurora” look: the bottom bar shows five tabs with captions; the active tab is orange',
      'Home: “Today” fits in one line; the play sign ▶ is shown only where a game starts right away',
    ],
    ru: [
      'Оформление «Аврора»: компактная главная — рекомендации, практики дня и любимые разделы маленькими плитками, по четыре в ряд',
      'Оформление «Аврора»: внизу пять вкладок с подписями, активная — оранжевая',
      'Главная: «Сегодня» — одной строкой; знак ▶ только там, где игра запускается сразу',
    ],
  },
  {
    version: '2.56.44',
    date: '2026-10-30',
    en: [
      '“Aurora” look: Visual Search and Counting games are redesigned',
      'Feedback: under each of your messages you can see whether it was received, is in progress or fixed',
      'Game sets: switching between tiles of a set no longer piles up screens — one “back” returns to the section',
    ],
    ru: [
      'Оформление «Аврора»: игры «Поиска глазами» и «Счёта» перерисованы',
      'Отзывы: под каждым своим сообщением видно — получено, в работе или исправлено',
      'Наборы игр: переход между плашками набора больше не копит экраны — одно «назад» возвращает в развилку',
    ],
  },
  {
    version: '2.56.43',
    date: '2026-10-29',
    en: [
      '“Aurora” look: your favourite sections on Home are illustrated tiles — tap one to open Games filtered to that section',
      '“Aurora” look: the Sudoku board, cells and number keys are redesigned',
    ],
    ru: [
      'Оформление «Аврора»: любимые разделы на главной — плитки с картинками; нажатие открывает «Игры» с этим разделом',
      'Оформление «Аврора»: поле «Судоку», клетки и клавиши цифр перерисованы',
    ],
  },
  {
    version: '2.56.42',
    date: '2026-10-29',
    en: [
      '“Aurora” look in games: the game actions under the board are tiles with captions next to the yellow pause; “Continue” on the pause screen is orange',
      '“Aurora” look: games that are already redesigned use the Aurora game colours',
      'The profile list shows the number of games again',
    ],
    ru: [
      'Оформление «Аврора» в играх: действия игры под полем — плитки с подписями рядом с жёлтой паузой; «Продолжить игру» в паузе — оранжевая',
      'Оформление «Аврора»: уже перерисованные игры берут цвета «Авроры»',
      'В списке профилей снова видно число игр',
    ],
  },
  {
    version: '2.56.41',
    date: '2026-10-29',
    en: [
      '“Aurora” look in games: the back arrow sits left of the game name, the yellow round pause is at the bottom left next to the game actions, and the pause screen is redesigned — your progress, rules and both ways out are in one place',
      'Sudoku: Killer and Free modes have their own icons',
      'Proofreading word search: the last word is selected again even when your finger brushes a corner cell on a diagonal',
    ],
    ru: [
      'Оформление «Аврора» в играх: стрелка назад — слева от названия, жёлтая круглая пауза — внизу слева рядом с действиями игры, пауза перерисована: счётчики, правила и оба выхода в одном месте',
      '«Судоку»: у режимов «Киллер» и «Свободно» свои значки',
      'Филворды «Корректуры»: последнее слово снова выделяется, даже если палец на диагонали задел угловую клетку',
    ],
  },
  {
    version: '2.56.40',
    date: '2026-10-29',
    en: [
      '“Aurora” look: the Games tab shows how many games and modes search can find, and settings are one tap away',
      '“Aurora” look: Search and Counting games use the shared game colours; the classic look is unchanged',
      'Puzzles: each of the 21 descriptions now says where to tap and what the second action does, in 10 languages, with the button name exactly as on the board',
      'Memory span: rules reviewed in 7 languages',
      'SDMT: the help says it is the same game as in the morning workout — there it is a 60-second measurement, here it is practice',
    ],
    ru: [
      'Оформление «Аврора»: во вкладке «Игры» видно, сколько игр и режимов находит поиск, настройки — одним касанием',
      'Оформление «Аврора»: игры «Поиска» и «Счёта» берут общие цвета игр; привычный вид не меняется',
      'Головоломки: во всех 21 описании сказано, где нажимать и что делает второе действие, на 10 языках, название кнопки — как на поле',
      '«Объём памяти»: правила вычитаны на 7 языках',
      'SDMT: справка говорит, что это та же игра, что в утренней «Зарядке» — там замер на 60 секунд, здесь тренировка',
    ],
  },
  {
    version: '2.56.39',
    date: '2026-10-28',
    en: [
      '“Aurora” look: Home opens with PsyGames, Synapse and settings at the top, then your mode, the workout card and three counters — streak, points and level, achievements. “Continue” shows the game’s own icon',
      '“Aurora” look: in the Games tab the filter is a row of chips; skills are behind the button on the right',
      'Sudoku, Samurai, Fractal, Abyss and Cats boards use the shared game colours in “Aurora”; the classic look is unchanged',
      'Tower of Hanoi: if you are stuck, the game offers a next-move hint or the full walkthrough',
    ],
    ru: [
      'Оформление «Аврора»: на главной сверху PsyGames, Синапс и настройки, ниже режим, карточка зарядки и три счётчика — серия, баллы с уровнем, достижения. В «Продолжить» — значок самой игры',
      'Оформление «Аврора»: во вкладке «Игры» фильтр — строка чипов, навыки — за кнопкой справа',
      '«Судоку», «Самурай», «Фрактал», «Бездна» и «Кошки» в «Авроре» берут общие цвета игр; привычный вид не меняется',
      '«Ханойская башня»: если застрял, игра предложит подсказку следующего хода или весь разбор',
    ],
  },
  {
    version: '2.56.38',
    date: '2026-10-28',
    en: [
      'New look “Aurora” to try: Settings → Interface template. Game sections in the Games tab and on Home get new illustrated tiles, and Home opens with a Workout card featuring Synapse. The classic look stays the default',
      'Profiles: “50+ Prevention” is now “50+ Active Mind”; profile descriptions no longer promise health effects, and Standard lists its real 12 trainers',
      'Cloud backup: unneeded labels are gone; after a restore, simply close and reopen the app',
      'Android: works on devices with 16 KB memory pages',
    ],
    ru: [
      'Новое оформление «Аврора» — можно попробовать: Настройки → Шаблон интерфейса. Разделы во вкладке «Игры» и на главной — новые иллюстрированные плитки, а главная открывается карточкой зарядки с Синапсом. Привычный вид остаётся по умолчанию',
      'Профили: «50+ профилактика» теперь «50+ Активный ум»; в описаниях профилей нет обещаний для здоровья, а у «Стандарта» указаны его настоящие 12 тренажёров',
      'Облачное сохранение: лишние пометки убраны; после восстановления достаточно закрыть и снова открыть приложение',
      'Android: работает на устройствах со страницами памяти 16 КБ',
    ],
  },
  {
    version: '2.56.37',
    date: '2026-10-24',
    en: [
      'Account settings: sign out or delete your account without first enabling cloud backups',
      'Account deletion still requires separate confirmation and does not erase local game progress',
    ],
    ru: [
      'Настройки аккаунта: выйти или удалить аккаунт можно без предварительного включения облачного бэкапа',
      'Удаление аккаунта по-прежнему требует отдельного подтверждения и не стирает локальный игровой прогресс',
    ],
  },
  {
    version: '2.56.36',
    date: '2026-10-21',
    en: [
      'Profiles: all 13 are open to everyone — no codes, prices or locks',
      'Sudoku: finishing the whole level ladder now leads to generated boards matched to your level',
      'Warm-up: Back on a step that started after the countdown now leaves the warm-up instead of showing an old screen',
      'Reading span: in a warm-up you answer by tapping word tiles — no keyboard; sentences now come in 10 more languages',
      'Attention games: after a passed level the button says “Next — level N”, not just “Again”; Simon keeps its target frame steady',
      'Tower of Hanoi: the goal is shown on the board',
      'Tower of London: your board is centred, the target is a small picture above it',
      'Dictation: a wrong letter now shows in red where you typed it',
      'OSpan: the keyboard no longer autocorrects your answer',
      'Roll and bank: top levels on a 60 track against a bot that plays the exact best strategy',
    ],
    ru: [
      'Профили: все 13 открыты всем — без кодов, цен и замков',
      '«Судоку»: после всей лестницы уровней — доски от генератора под ваш уровень',
      'Зарядка: «Назад» на шаге после отсчёта выходит из зарядки, а не показывает старый экран',
      '«При чтении»: в зарядке ответ — нажатием на плитки со словами, без клавиатуры; предложения теперь ещё на 10 языках',
      'Игры на внимание: после пройденного уровня кнопка «Дальше — уровень N», а не только «Ещё раз»; рамка цели в Simon больше не прыгает',
      '«Ханойская башня»: цель видна прямо на поле',
      '«Башня Лондона»: ваша доска по центру, образец — мелко над ней',
      '«Диктант»: неверная буква видна красным на месте курсора',
      'OSpan: клавиатура больше не исправляет ответ',
      '«Рискни и сохрани»: верхние ступени — трасса 60 и бот, играющий по точной лучшей стратегии',
    ],
  },
  {
    version: '2.56.35',
    date: '2026-10-21',
    en: [
      'Sudoku section: after a win the header shows the level you just played, not the next one',
    ],
    ru: [
      'Раздел «Судоку»: после победы в шапке — сыгранный уровень, а не следующий',
    ],
  },
  {
    version: '2.56.34',
    date: '2026-10-21',
    en: [
      'Feedback: voice messages work again — the app asks for the microphone when you record',
      'Cats: fewer hints on harder levels — 3, then 2, then 1',
      'Fractal Sudoku: the centre cells show the grid beneath again — tap one to dive in',
    ],
    ru: [
      'Отзыв: голосовое сообщение снова записывается — приложение спрашивает доступ к микрофону при записи',
      '«Кошки»: на трудных ступенях подсказок меньше — 3, потом 2, потом 1',
      '«Фрактальная судоку»: центральные клетки снова показывают сетку под ними — касание ведёт внутрь',
    ],
  },
  {
    version: '2.56.33',
    date: '2026-10-21',
    en: [
      'Sudoku: the ladder now continues past step 180 into other games — Cats and seven Tatham grids (Towers, Unequal, Keen, Solo, Undead, Singles, Filling), steps 181–212',
      'Sudoku: a hint bought in the Shop now counts for your level step, like a free one — in classic Sudoku and Samurai',
      'Sudoku section: the rules of Towers, Odd-Even and Cats are shown where you look for them — under “?” and in the walkthrough',
      'Shop, Pet, Friends, onboarding, profile switcher and What’s new are now built by the app itself and no longer wait for the web layer',
    ],
    ru: [
      '«Судоку»: лестница продолжается после 180-й ступени в других играх — «Кошки» и семь сеток Тэтхэма (Небоскрёбы, Неравенства, Keen, Solo, Undead, Singles, Filling), ступени 181–212',
      '«Судоку»: подсказка, купленная в магазине, тоже засчитывается в ступень, как бесплатная — в классике и «Самурае»',
      'Раздел «Судоку»: правила «Небоскрёбов», «Чёт-нечета» и «Кошек» видны там, где их ищут, — под «?» и в разборе',
      '«Магазин», «Питомец», «Друзья», знакомство, переключатель профилей и «Что нового» теперь собирает само приложение — без ожидания веб-слоя',
    ],
  },
  {
    version: '2.56.32',
    date: '2026-10-20',
    en: [
      'Sudoku: a hint is help, not a practice attempt — a board solved with a hint now counts for your level step; the adaptive rating does not change. A practice attempt is only when the board’s answers were shown',
      'Sudoku: no more “practice attempt” warning before a hint',
      'Practices (breathing, eyes, pause): phase names are shown in full, the panel keeps its height on narrow screens with large text, the eye exercise field is larger',
    ],
    ru: [
      '«Судоку»: подсказка — это помощь, а не учебная попытка. Доска, решённая с подсказкой, засчитывается в ступень лестницы; рейтинг адаптивного режима не меняется. Учебная — только когда показаны ответы самой доски',
      '«Судоку»: перед подсказкой больше нет окна «Учебная попытка»',
      'Практики (дыхание, глаза, пауза): названия фаз видны полностью, панель держит высоту на узком экране с крупным шрифтом, поле упражнений для глаз стало больше',
    ],
  },
  {
    version: '2.56.31',
    date: '2026-10-18',
    ru: [
      'Поддержка прогресса Судоку в настройках облака: отдельное разрешение на 24 часа для выбранного режима',
      'Получение исправления уровня через приложение без переноса файлов; старую партию заменяем только с вашего согласия, сохраняя местную копию',
      'Защита от повторного применения и восстановления после обрыва записи; открытие уровня не начисляет победу, баллы или покупки',
    ],
    en: [
      'Sudoku progress support in cloud settings: separate 24-hour permission for the selected mode',
      'Receive a level fix in the app without transferring files; replacing a saved game requires your approval and keeps a local safety copy',
      'Protection against duplicate fixes and interrupted writes; unlocking a level never adds wins, points or purchases',
    ],
  },
  {
    version: '2.56.30',
    date: '2026-10-16',
    ru: [
      'Добровольное облачное сохранение в настройках: прогресс, питомец, баллы и покупки за игровые баллы',
      'Просмотр нескольких копий и восстановление с сохранением местной страховочной копии; баллы не складываются повторно',
      'Отдельные действия для отключения облака, удаления копий PsyGames и удаления общего аккаунта; без облака приложение работает как прежде',
    ],
    en: [
      'Optional cloud backup in Settings for progress, pet details, earned points and purchases made with points',
      'Preview multiple backups and restore with a local safety copy; balances are replaced, never added together',
      'Separate controls for turning cloud off, deleting PsyGames copies and deleting the shared account; offline use stays available',
    ],
  },
  {
    version: '2.56.29',
    date: '2026-10-16',
    ru: [
      'Подготовлен общий модуль резервных копий: настройки, прогресс, питомец и покупки за игровые баллы',
      'Добавлена защита от повторной отправки и перезаписи прогресса при конфликте копий',
      'Облачное подключение в этой сборке ещё выключено; игры и локальные резервные копии работают как прежде',
    ],
    en: [
      'Prepared the shared backup module for settings, progress, pet details and purchases made with earned points',
      'Added safeguards against duplicate uploads and conflicting progress copies',
      'Cloud connection remains disabled in this build; games and local backups continue to work as before',
    ],
  },
  {
    version: '2.56.28',
    date: '2026-10-15',
    ru: [
      'Учебная попытка теперь отмечается во время игры, а не только после завершения',
      'Судоку предупреждает перед подсказкой, раскрывающей ответ: такая попытка не повышает уровень и рейтинг',
      'Отмена подсказки и карандашные пометки сохраняют самостоятельный зачёт; учебная отметка видна и после восстановления партии',
    ],
    en: [
      'Practice attempts are now marked during play, not only on the result screen',
      'Sudoku warns before an answer-revealing hint: practice attempts do not raise your level or rating',
      'Cancelling a hint and using pencil notes preserve independent progress; practice status remains visible after restoring a round',
    ],
  },
  {
    version: '2.56.27',
    date: '2026-10-13',
    ru: [
      'Питомец: повторная загрузка изображений после восстановления локального сервера, без перезапуска игры',
      'Зарядка: завершение и повтор привязаны к своей попытке; запоздавший ответ не переключает новую тренировку',
      'Нативные экраны больше не подменяются старой веб-страницей при задержке данных: доступны повтор загрузки и выход на главную',
    ],
    en: [
      'Pet images retry after local server recovery without restarting the game',
      'Warmup results and retries belong to their own attempt; late replies cannot switch a new workout',
      'Native screens no longer fall back to old web pages when data is delayed: retry loading or return home',
    ],
  },
  {
    version: '2.56.26',
    date: '2026-10-11',
    ru: [
      'Кнопка отзыва: жук и подпись bugFX; плавающая кнопка доступна и на игровых экранах, её можно перетаскивать или скрыть в настройках',
      'Зарядка: полноценные тренировки продолжаются со следующего уровня после успешного прохождения; замеры и фиксированные задания остаются без изменений',
      'Тренировочный прогресс сохраняется отдельно от личной лестницы; пропуски, поражения и разбор с раскрытыми ответами не повышают уровень',
    ],
    en: [
      'Feedback: a bug icon and bugFX label; the floating button is also available in games, can be dragged and hidden in settings',
      'Warmup: full training rounds continue at the next level after success; measurements and fixed tasks remain unchanged',
      'Training progress is saved separately from the personal ladder; skips, losses and lessons with revealed answers do not raise the level',
    ],
  },
  {
    version: '2.56.25',
    date: '2026-10-11',
    ru: [
      'Судоку: восстановленная самостоятельная попытка больше не становится учебной без раскрытых ответов; настоящие подсказки и обучение сохраняют свой статус',
      'Струп: переход после результата; «Заливка» и головоломки: понятный итог поражения и повторная попытка',
      'Торты и пицца: выбор кусочка по всей его области; стоп-сигнал: доступная кнопка ответа',
      'Исправлены зависания завершения и повторная запись результата в нескольких играх; подписи профилей переведены',
    ],
    en: [
      'Sudoku: restoring an independent attempt no longer marks it as practice without revealed answers; actual hints and lessons retain their status',
      'Stroop: continue after results; Flood Fill and puzzles: clearer loss summary and retry',
      'Cake and pizza: select a slice across its whole area; Stop Signal: accessible response button',
      'Fixed stuck completion and duplicate results in several games; profile labels are translated',
    ],
  },
  {
    version: '2.56.24',
    date: '2026-10-08',
    en: [
      'Attention Conflict: the boss fight is back — every third level you pass ends with a boss round in all 13 games, as on the web',
    ],
    ru: [
      '«Конфликт внимания»: вернулся бой с боссом — каждый третий пройденный уровень заканчивается боем во всех 13 играх, как в вебе',
    ],
  },
  {
    version: '2.56.23',
    date: '2026-10-08',
    en: [
      'Home is now calculated by the app itself and no longer waits for the web layer',
      'Pet: Synapse’s speech bubble stays fully on screen, above the pet',
    ],
    ru: [
      'Главную теперь считает само приложение — она больше не ждёт веб-слой',
      '«Питомец»: пузырь Синапса целиком в экране, над питомцем',
    ],
  },
  {
    version: '2.56.22',
    date: '2026-10-08',
    en: [
      'Stroop, PRL and Targets: choose the mode on the setup screen, as on the web — Stroop by ink or by word, PRL with levels or free play with difficulty, Targets with field or joker',
      'Sudoku: Wordoku and Animals on steps 153–160 now use rated puzzles from the bank — noticeably harder than before',
      'Word or Not: your own language is also available as a task language, and a new mode “By the norm?” — spot the non-standard form',
      'Proofread: task buttons now show pictures, styled for your profile',
      'Memory Span: the n-back hint and the Nonsense button are no longer cut off',
      'Feedback from a game now includes the level and counters you were on',
    ],
    ru: [
      'Струп, PRL и «Мишени»: режим выбирается на экране настройки, как в вебе — Струп по цвету или по слову, PRL уровнями или свободно со сложностью, «Мишени» полем или джокером',
      '«Судоку»: Wordoku и звери на ступенях 153–160 берут доски из банка с рейтингом — заметно труднее прежнего',
      '«Слово или нет?»: родной язык — тоже язык задания, и новый режим «По норме?» — найти ненормативную форму',
      '«Корректура»: на кнопках заданий — картинки в стиле профиля',
      '«Объём памяти»: подсказка n-back и кнопка «Бессмыслица» больше не обрезаются',
      'Отзыв из игры теперь сообщает уровень и счётчики, на которых его отправили',
    ],
  },
  {
    version: '2.56.21',
    date: '2026-10-08',
    en: [
      'Sudoku: Second life and extra hints can now be bought in the Shop — when your mistakes run out, spend one and finish the puzzle (classic Sudoku and Samurai)',
      'Sudoku: step 76 now allows three mistakes instead of two; steps 173–180 hide more digits',
      'Puzzles: pinch the board to zoom in up to ×4 and drag it around; one finger still makes a move',
      'Pet: Synapse comments after each game — praise for a record, the next step or a useful tip',
      'Vibration on moves in two dozen more games, as in Memory Matrix: a click for a right move, a bump for a win, a heavy buzz for a mistake',
      'Schulte Table, Mahjong and Quick Count have no top level any more: time limits from Schulte level 19 and Mahjong level 29, decoy flashes from Quick Count level 42',
      'Kegel with breathing: squeeze on the exhale and the hold after it, relax on the inhale and its hold — 8 s each',
      'Warm-up: Proofread blocks and Schulte blocks play a real three-block series; Task Switching, Stroop, Targets and other steps keep the settings the step asks for; Task Switching lets you choose what to show',
    ],
    ru: [
      '«Судоку»: «Вторую жизнь» и лишние подсказки теперь можно купить в магазине — ошибки кончились, тратишь одну и доигрываешь (классика и «Самурай»)',
      '«Судоку»: на 76-й ступени теперь три ошибки вместо двух; на ступенях 173–180 открытых цифр меньше',
      '«Головоломки»: доску можно увеличить двумя пальцами до ×4 и двигать; одним пальцем — ход, как раньше',
      '«Питомец»: Синапс говорит после партии — похвала за рекорд, следующий шаг или полезный приём',
      'Виброотклик хода ещё в двух десятках игр, как в «Матрице памяти»: щелчок — верный ход, толчок — победа, сильный толчок — ошибка',
      'У таблицы Шульте, маджонга и быстрого счёта больше нет верхнего уровня: время на таблицу с 19-го уровня Шульте и на доску с 29-го маджонга, вспышки-приманки с 42-го уровня быстрого счёта',
      'Кегель в паре с дыханием: сжатие на выдохе и задержке после него, расслабление на вдохе и задержке после вдоха — по 8 с',
      'Зарядка: «Блоки корректуры» и блоки Шульте идут настоящей серией из трёх блоков; «Переключение задач», Струп, «Мишени» и другие шаги играют с настройками шага; в «Переключении» можно выбрать, что показывать',
    ],
  },
  {
    version: '2.56.20',
    date: '2026-10-08',
    en: [
      'Sudoku: the ladder grows to 180 steps — Wordoku, Animals, Killer, our Towers and Inequalities, Doublers and Negators join it',
      'Anagrams: the mode switch is back — All words, Crossword and Square can be played again',
      'Spatial Lab: the Pipe Network card opens Pipe Network, and warm-up steps start right away; the Mental Rotation warm-up plays the intended number of trials',
      'Progress is now calculated by the app itself, without the web layer',
    ],
    ru: [
      '«Судоку»: лестница выросла до 180 ступеней — на ней Wordoku, звери, киллер, наши небоскрёбы и неравенства, удвоители и отрицательные',
      'Анаграммы: вернулся выбор режима — снова можно играть «Все слова», кроссворд и квадрат',
      '«Лаборатория пространства»: карточка «Сеть труб» открывает «Сеть труб», а шаг зарядки начинается сразу; в зарядке «Вращение» играет столько проб, сколько задумано',
      '«Прогресс» теперь считает само приложение, без веб-слоя',
    ],
  },
  {
    version: '2.56.19',
    date: '2026-10-08',
    en: [
      'Sudoku: three new rules — Schrödinger cells (digits 0–9, one cell in each row holds two digits), Doublers and Negators (hidden cells change the sums)',
      'Sudoku: the ladder grows to 152 steps — Schrödinger cells and Meow Friends join it; in Schrödinger cells you can pencil in 0',
      'Warm-up: the night set card now describes what is really in it',
      'iPhone: after the last step of a warm-up the game window closes instead of hanging',
    ],
    ru: [
      '«Судоку»: три новых правила — «клетки Шрёдингера» (цифры 0–9, в одной клетке ряда две цифры), «удвоители» и «отрицательные» (скрытые клетки меняют суммы)',
      '«Судоку»: лестница выросла до 152 ступеней — на ней «клетки Шрёдингера» и «Мяу — друзья»; в клетке Шрёдингера можно пометить карандашом «0»',
      'Зарядка: подпись ночного набора теперь говорит, что в нём на самом деле',
      'iPhone: после последнего шага зарядки окно игры закрывается, а не висит',
    ],
  },
  {
    version: '2.56.18',
    date: '2026-10-07',
    en: [
      'Proofread: a new task, Word search — find words by dragging across the letters or tapping them, with a hint and a word list',
      'Proofread on an English phone shows Latin letters (it used to show Cyrillic), and a warm-up step keeps its own grid size',
      'Number Span: the walkthrough now plays on the game’s own rows and counts answers by the game’s rule',
      'Connect the Dots and One Line: a warm-up step and the daily challenge start at the level they set, not at your saved level',
      'Shop: Second life now says right in its name that it works in Targets',
      'Sources, Leagues, Streak calendar, Collection and Achievements are calculated natively — they open faster',
    ],
    ru: [
      '«Корректура»: новое задание «Филворды» — ищите слова протягиванием по буквам или тапами, с подсказкой и списком слов',
      '«Корректура» на английском телефоне показывает латиницу (раньше была кириллица), а шаг зарядки держит свой размер поля',
      '«Цифровой ряд»: разбор идёт на рядах самой игры и засчитывает ответ по её правилу',
      '«Соедини точки» и «Одна линия»: шаг зарядки и вызов дня открывают свой уровень, а не сохранённый',
      'Магазин: «Вторая жизнь» прямо в названии говорит, что работает в «Мишенях»',
      '«Источники», «Лиги», календарь серии, «Коллекция» и «Достижения» считаются нативно — открываются быстрее',
    ],
  },
  {
    version: '2.56.17',
    date: '2026-10-07',
    en: [
      'Progress counts only the selected profile’s games, and points and streak no longer show zero right after you switch profile',
      'Progress no longer records phantom games that ran unseen behind native screens',
      'Large system font: Home cards no longer cut off their text',
      'Feedback opens right over the current screen, and a screenshot of native games is attached again',
      'Sudoku: three new rules — Cipher (some clues are letters, you work out the code with the grid), Fog of War (the board starts hidden, correct digits clear the fog) and Self-assembly (no boxes — you deduce the regions); the ladder grows to 144 steps',
      'Sudoku: Little Killer and X-sums blocks get harder steps',
      'Native Shop, What’s New and Pet tab: they open faster and follow your theme; the shop guards against a double charge',
      'Visual Search: no more level ceilings — Object Tracker, Spot the Difference, visual search and SET keep growing',
      'Visual Search and Counting are fully in English on English phones — eight screens without leftover Russian',
      'Guess the Code: the second action is called Keep, and the help follows the real input; Slant, Black Box and Unruly no longer show a raw key on that button',
      'Anagrams: on an English phone the words are now English (they were Russian for everyone), and the language can be changed in the pause menu',
      'Anagrams and Proofread: Restart in the pause menu works on all five screens',
      'First launch: the bottom Skip button is full width; on Home the link now reads All hubs',
    ],
    ru: [
      '«Прогресс» считает партии только выбранного профиля, а очки и серия больше не показывают ноль сразу после смены профиля',
      '«Прогресс» больше не записывает «призрачные» партии, которые шли незаметно под нативными экранами',
      'Крупный системный шрифт: карточки Главной больше не обрезают текст',
      'Отзыв открывается прямо поверх текущего экрана, и к нему снова прикладывается снимок нативной игры',
      '«Судоку»: три новых правила — «шифр» (часть подсказок буквами, код выводится вместе с доской), «туман войны» (доска закрыта, верные цифры расчищают туман) и «самосборка» (блоков нет, области выводит игрок); лестница выросла до 144 ступеней',
      '«Судоку»: у «малого киллера» и «X-сумм» блоки стали труднее',
      '«Магазин», «Что нового» и вкладка «Питомец» стали нативными: открываются быстрее и идут за темой; магазин защищён от двойного списания',
      '«Поиск глазами»: потолков нет — трекер, «Найди отличия», зрительный поиск и SET растут дальше',
      '«Поиск» и «Счёт» на английском телефоне — полностью по-английски: восемь экранов без русских остатков',
      '«Угадай код»: второе действие называется «Оставить», справка — по настоящему вводу; у «Косых черт», «Чёрного ящика» и Unruly на этой кнопке больше нет служебного ключа',
      'Анаграммы: на английском телефоне слова теперь английские (были русские у всех), язык слов можно сменить в паузе',
      'Анаграммы и «Корректура»: «Заново» в паузе работает на всех пяти экранах',
      'Первый запуск: нижняя кнопка «Пропустить» — во всю ширину',
    ],
  },
  {
    version: '2.56.16',
    date: '2026-10-07',
    en: [
      'Assessment: five Attention Conflict games (Posner, CPT, Flanker, Switching, BART) now count toward your result — before, they were silently treated as average',
      'Tones: 327 of 422 syllables are now real recordings instead of 99 — on Android without a Chinese voice they no longer stay silent',
      'Rhythm: taps are judged by the pattern of intervals between beats, not by when each sound ends',
      'Voice: when words play from recordings one after another, each one now finishes before the next starts',
      'Memory Span by Ear: the “turn on sound” warning no longer sticks, and game time starts with the first word',
      'Picture Pairs: look-alike pairs in the Kids profile and a duel on triples',
      'Goods Sort: ice melts with its own look, and the walkthrough leads to a win from the start on all 720 levels',
      'Stroop: the stimulus word is in your interface language, and from level 5 a line shows when the rule switches',
      'Sudoku: Little Killer, X-sums and Killer get harder steps with the exact sum corridor technique',
      'Unruly: the second action button is now labeled White instead of a raw key',
      'Spatial: game icons in the hub rows',
      'Moving between screens no longer flickers: a page appears only once it is drawn',
    ],
    ru: [
      '«Оценка»: пять игр «Конфликта внимания» (Познер, CPT, фланкер, переключение, BART) теперь идут в результат — раньше они молча считались средними',
      '«Тоны»: записью звучат 327 слогов из 422 вместо 99 — на Android без китайского голоса они больше не молчат',
      '«Ритм»: нажатия оцениваются по рисунку промежутков между ударами, а не по концу звучания',
      'Голос: когда слова идут записями подряд, каждое дозвучивает до конца, прежде чем начнётся следующее',
      '«Объём на слух»: предупреждение «включите звук» больше не залипает, время партии считается с первого слова',
      '«Парные картинки»: похожие пары в профиле «Малыши» и дуэль на тройках',
      '«Товары»: лёд тает своим видом, а «Разбор» со старта ведёт к победе на всех 720 уровнях',
      '«Струп»: слово-стимул — на языке интерфейса, а с 5-го уровня строка показывает смену правила',
      '«Судоку»: у «малого киллера», «X-сумм» и «киллера» — трудные ступени с приёмом «точный коридор суммы»',
      'Unruly: кнопка второго действия подписана «Белая», а не служебным ключом',
      '«Пространство»: иконки игр в строках развилки',
      'Переход между экранами больше не мигает: страница появляется, только когда уже нарисована',
    ],
  },
  {
    version: '2.56.15',
    date: '2026-10-07',
    ru: [
      'Новая главная: вкладки внизу, каталог «Игры» плитками с поиском, «Прогресс», календарь серии и итог оценки — быстрее и без прыжков',
      'Новая развилка «Релаксация»: дыхание, глаза, пауза и ночной набор в одном месте; внизу главной — «Все развилки»',
      'Питомец по умолчанию сидит у края и не закрывает «Сегодня», но здоровается и живёт; гулять по экрану — переключатель в Настройках',
      '«Источники», «Коллекция», «Достижения» и «Лиги» открываются нативно',
      'iOS: экран питомца больше не пустеет после возврата в приложение',
      '«Судоку»: три новых правила — «аргайл», «малый киллер» и «X-суммы»; лестница выросла до 132 ступеней',
      '«Судоку»: новое правило объясняется при первой встрече — со схемой, и всегда доступно из паузы',
      '«Судоку», «Фрактальная судоку» и «Самурай»: карта уровней — можно вернуться на любой пройденный и добрать звёзды',
      '«Судоку»: незаконченная партия в «Небоскрёбах», «Неравенствах», «Киллере» и «Свободно» продолжается с того же места',
      'Настройки стали нативными: тема, звук, вибрация, питомец, язык — и нативные игры теперь идут за выбранной темой',
      'Головоломки разложены по темам: отдельной развилки «Головоломки» больше нет, каждая головоломка — в своём разделе',
      '«Корректура» — в «Поиске глазами», «Быстрый счёт» — в «Счёте», OSpan и «Мнемоника: порядок» — в «Объёме памяти»',
    ],
    en: [
      'New Home: tabs at the bottom, a tiled Games catalog with search, Progress, streak calendar and assessment results — faster, no jumps',
      'New Relaxation hub: breathing, eyes, pause and the night set in one place; an All hubs link at the bottom of Home',
      'By default the pet sits at the edge and no longer covers Today, but still greets you and stays lively; walking around is a switch in Settings',
      'Sources, Collection, Achievements and Leagues now open natively',
      'iOS: the pet screen no longer goes blank after you switch back to the app',
      'Sudoku: three new rules — Argyle, Little Killer and X-sums; the ladder grows to 132 steps',
      'Sudoku: a new rule is explained the first time you meet it — with a diagram, and it stays one tap away in the pause menu',
      'Sudoku, Fractal Sudoku and Samurai: a level map — go back to any level you have passed and earn more stars',
      'Sudoku: an unfinished game in Towers, Futoshiki, Killer and Free resumes right where you left it',
      'Settings are native now: theme, sound, vibration, pet, language — and native games follow your chosen theme',
      'Puzzles are sorted by theme: the separate Puzzles hub is gone, every puzzle now sits in its own section',
      'Proofread moved to Visual Search, Quick Count to Counting, OSpan and Mnemonics: Sequence to Memory Span',
    ],
  },
  {
    version: '2.56.14',
    date: '2026-10-07',
    ru: [
      '«Судоку»: подсветка цифр вернулась — одинаковые цифры, строка и столбец; неверная цифра снова красная',
      '«Судоку»: неверная цифра объясняет, какое правило нарушено — для вариантов с суммами, кривыми блоками и киллера',
      '«Судоку»: боссы на каждой смене правил и не реже чем через 10 ступеней; «Самурай» и «Фрактал» — большие боссы: в бой сразу или позже',
      'N-back: на высоких уровнях глубина меняется прямо внутри партии',
      '«Парные картинки», «Матрица памяти» и «Reading Span» доведены до веб-версии: честный итог раунда, ввод слов над клавиатурой, поддержка экранного диктора',
      'Набор «Позиции»: «Кубики Корси» и «Наоборот» открываются прямо из развилки',
      'Игры «Сортировки» говорят на языке игрока; «Очередь зверей» и «Цвета и формы» теперь заставляют подумать',
      'Экран знакомства и настройки показывают настоящее число игр — 131',
      'Зарядка больше не выкидывает на главную между упражнениями',
      'Практики: крупно «что делать сейчас» с отсчётом и полной подсказкой; «Живот» вибрирует, пока держишь; новые массаж лица и режимы глаз; шар дыхания рядом с упражнением для тела; картинки — по центру рамки фаз',
    ],
    en: [
      'Sudoku: digit highlighting is back — matching digits, row and column; a wrong digit is red again',
      'Sudoku: a wrong digit now says which rule it breaks — including sum variants, jigsaw blocks and killer',
      'Sudoku: a boss at every rule change and at least every 10 steps; Samurai and Fractal are big bosses — fight now or later',
      'N-back: at high levels the depth now changes within a single game',
      'Picture Pairs, Memory Matrix and Reading Span now match the web version: a fair round result, word entry above the keyboard, screen reader support',
      'Positions set: Corsi Blocks and Backward open straight from the hub',
      'Sorting games speak your language; Animal Queue and Colours and Shapes now make you think',
      'Onboarding and Settings show the real number of games — 131',
      'Warm-up no longer drops to the home screen between exercises',
      'Practices: a big “what to do now” with a countdown and the full instruction; the abdomen exercise vibrates while you hold; new face massage and eye modes; a breathing ball next to the body exercise; pictures sit centred in the phase frame',
    ],
  },
  {
    version: '2.56.13',
    date: '2026-10-07',
    ru: [
      'Отзыв из игры снова под рукой: значок в шапке каждой игры, в паузе — сразу под «Продолжить»; кнопка «Отправить» больше не прячется под клавиатурой',
      '«Фрактал»: портал играется — прыжок к близнецу, общий карандаш и номер близнеца',
      'Головоломки Тэтхэма: разбор называет приём на каждом шаге',
    ],
    en: [
      'Feedback from a game is back at hand: an icon in every game header and right below Resume in the pause menu; Send no longer hides under the keyboard',
      'Fractal: portals are playable — jump to the twin, shared pencil marks and the twin number',
      'Tatham puzzles: the walkthrough names the technique at every step',
    ],
  },
  {
    version: '2.56.12',
    date: '2026-10-04',
    ru: [
      'После обновления показываются все изменения с последней просмотренной версии, включая пропущенные выпуски',
      'Светлую, тёмную или системную тему можно выбрать в настройках — выбор сохраняется и применяется в играх',
      'Учитель судоку объясняет на отдельной доске; ответы и подсказки делают попытку учебной, без повышения уровня',
      'Поиск игр на главной и в каталоге; полная справка и обратная связь доступны из паузы',
      'Обновлены порталы и пометки в «Бездне», разбор «Фрактала» и решатель «Товаров»',
    ],
    en: [
      'After an update, see every change since your last viewed version, including skipped releases',
      'Choose light, dark or system appearance in Settings — your choice persists and applies to games',
      'The Sudoku teacher uses a separate board; revealed answers and hints mark an attempt as practice, without level advancement',
      'Find games from Home and the catalog; full help and feedback are available in Pause',
      'Updated Abyss portals and notes, Fractal review and the Goods solver',
    ],
  },
  {
    version: '2.56.11',
    date: '2026-10-02',
    ru: [
      'Судоку, Самурай и Фрактал помнят незаконченную партию — можно уйти и вернуться',
      'Судоку больше не теряет партию от случайного «назад», «Заново» или смены дороги — сначала спросит',
      'Самурай и Фрактал: в окне выхода и «Заново» снова понятный заголовок',
    ],
    en: [
      'Sudoku, Samurai and Fractal remember an unfinished game — leave and come back',
      'Sudoku no longer loses a game to a stray Back, Restart or road change — it asks first',
      'Samurai and Fractal: the Back and Restart dialogs show a proper title again',
    ],
  },
  {
    version: '2.56.10',
    date: '2026-10-02',
    ru: [
      'В судоку можно выбрать дорогу: полегче, обычная или пожёстче — у каждой свой уровень',
      'Самурай и Фрактал больше не теряют партию от случайного «назад» или «Заново» — сначала спросят',
    ],
    en: [
      'Sudoku now has three roads — easier, normal or harder — each with its own level',
      'Samurai and Fractal no longer lose a game to a stray Back or Restart — they ask first',
    ],
  },
  {
    version: '2.56.9',
    date: '2026-10-02',
    ru: [
      'Новое: «Судоку для малышей» — доски 4×4 и 6×6, звери вместо цифр, 9 ступеней',
      '«Судоку»: бой с боссом каждые три уровня и мегабосс «Самурай» на каждом 15-м',
      '«Судоку»: звери вместо цифр на обычной доске — выберите стиль в паузе',
      '«Бездна»: вход из фрактала, выбор объёма и ступени; новая партия больше не стирает начатую',
      'Wordoku: спрятанные слова на испанском, немецком, французском, итальянском и португальском',
      '«Кошки»: короткое касание ставит ✕, долгое — открывает клетку; ошибка стоит жизни, а не оставляет кошку на доске',
      'Самурай и фрактал засчитываются со счётом, временем и ошибками; прогресс Light Up, Train Tracks, Black Box и Same Game не теряется',
    ],
    en: [
      'New: Sudoku for Little Ones — 4×4 and 6×6 boards, animals instead of digits, 9 steps',
      'Sudoku: a boss fight every three levels and a Samurai mega-boss every 15th',
      'Sudoku: animals instead of digits on the regular board — pick the style in the pause menu',
      'Abyss: entry from the fractal, choice of length and stage; a new game no longer wipes the one in progress',
      'Wordoku: hidden words in Spanish, German, French, Italian and Portuguese',
      'Cats: a short tap marks ✕, a long press reveals the cell; a wrong reveal costs a life instead of leaving a cat on the board',
      'Samurai and fractal games are recorded with score, time and mistakes; Light Up, Train Tracks, Black Box and Same Game keep their progress',
    ],
  },
  {
    version: '2.56.8',
    date: '2026-10-02',
    ru: [
      '«Судоку»: 28 новых ступеней (93–120) — немецкий шёпот, ренбан, равные суммы, палиндром, «между концами», замок и XV',
      '«Судоку»: режимы «Киллер» и «Свободно» снова в приложении',
      '«Судоку»: цена ошибки растёт к верху лестницы — внизу 5 ошибок, наверху 1',
      'Экраны «Судоку» и имена ступеней головоломок — на 12 языках',
      'Небоскрёбы: исправлена проверка неполного ряда',
    ],
    en: [
      'Sudoku: 28 new stages (93–120) — German whispers, renban, equal sums, palindrome, between lines, lockout and XV',
      'Sudoku: Killer and Free modes are back in the app',
      'Sudoku: mistakes cost more toward the top of the ladder — 5 at the bottom, 1 at the top',
      'Sudoku screens and puzzle stage names are in 12 languages',
      'Skyscrapers: the check of an incomplete row is fixed',
    ],
  },
  {
    version: '2.56.7',
    date: '2026-10-02',
    ru: [
      'В развилках снова видны все игры и режимы головоломок — 40 карточек пропадали из списков',
      'Новое: «Конь и ферзи» (восемь ферзей и обход конём), «Кто спрятался?» с вопросами «или», «Кошки» с уровнями по настоящей трудности',
      '«Тоны» на Android: слоги звучат живыми записями, линии тона вместо значков',
      '«Паттерны» больше не подсказывают ответ последним шагом',
      'Головоломки и новые игры — на 12 языках',
    ],
    en: [
      'All games and puzzle modes are back in the hubs — 40 cards had gone missing from the lists',
      'New: Knights & Queens (eight queens and the knight\'s tour), Who Is Hiding? with "or" questions, Cats with levels by real difficulty',
      'Tones on Android: syllables play as real recordings, with tone lines instead of symbols',
      'Patterns no longer give the answer away on the last step',
      'Puzzles and new games are in 12 languages',
    ],
  },
  {
    version: '2.56.6',
    date: '2026-10-02',
    ru: [
      '«Цифровой ряд», «Объём при чтении» и «Соедини цепочку» — теперь нативные экраны',
      '«Матрица памяти» перенесена заново: 10 раундов, две серии, проверка по порядку',
      '«Парные картинки»: время показа растёт с числом карт — на запоминание хватает',
      '«Корси»: игровые часы, первая вспышка через такт, рекорд как в вебе',
      '«Пространство» целиком на 12 языках',
    ],
    en: [
      'Digit Span, Reading Span and Trail Making are now native screens',
      'Memory Matrix rebuilt: 10 rounds, two series, in-order check',
      'Picture Pairs: preview time grows with the number of cards — enough time to memorize',
      'Corsi: game clock, first flash after a beat, record as on the web',
      'The Spatial section is fully in 12 languages',
    ],
  },
  {
    version: '2.56.5',
    date: '2026-10-02',
    ru: [
      'Развилка «Объём памяти», n-back и «Объём на слух» — теперь нативные экраны: быстрее и без подвисаний',
      '«Парные картинки»: режим «Свободно» — сам выбираешь число пар и время показа, прерванную партию можно продолжить',
      '«Числовой забег» переехал на новый движок',
      'У режимов в развилках появились свои иконки',
      'Кегель на iPhone: вибрация через системный мотор — ощутимее',
    ],
    en: [
      'Memory Span hub, n-back and Listening Span are now native screens: faster, no stalls',
      'Picture Pairs: Free mode — choose the number of pairs and the preview time, and resume an interrupted game',
      'Number Run moved to the new engine',
      'Modes in the hubs now have their own icons',
      'Kegel on iPhone: vibration through the system motor — easier to feel',
    ],
  },
  {
    version: '2.56.4',
    date: '2026-10-01',
    ru: [
      'Вкладка «Зарядка» снова открывается: экран выбора больше не висит на загрузке',
      'Дыхание: вибрация на вдох, задержку и выдох стала ощутимой',
    ],
    en: [
      'The Workout tab opens again: the picker no longer hangs on loading',
      'Breathing: vibration for inhale, hold and exhale is now clearly felt',
    ],
  },
  {
    version: '2.56.3',
    date: '2026-10-01',
    ru: [
      'Вернулся фирменный значок приложения — мозг на тёмном фоне',
      'Новая игра «Кошки» в разделе «Судоку»: по одной кошке в строке, столбце и цвете',
      'Судоку: на доске снова видны диагонали, области и подсказки вариантов',
      'Зарядка целиком в приложении: выбор, упражнения подряд и итог без переходов через сайт',
      'Гимнастика для глаз во весь экран, стереокартинки — портретом',
      'Дыхание звучит: свой тон и вибрация на вдох, задержку и выдох, щелчки отсчёта',
      '«Заново» в меню паузы у каждой игры — и это не считается проигрышем',
      'Вибрация стала ощутимой и во всех играх слушается переключателя в настройках',
      'Сортировка товаров: коробки схлопываются с 31-го уровня (было с 56-го), с 52-го задние ряды всегда вместе',
    ],
    en: [
      'The app icon is ours again — the brain on a dark background',
      'New game Cats in the Sudoku section: one cat per row, column and colour',
      'Sudoku: diagonals, regions and variant hints are back on the board',
      'Warm-up runs fully in the app: picking, back-to-back exercises and the summary, no detours through the site',
      'Eye gym goes full screen; stereograms in portrait',
      'Breathing now sounds: its own tone and vibration for inhale, hold and exhale, plus countdown clicks',
      'Restart in the pause menu of every game — and it does not count as a loss',
      'Vibration is now clearly felt and follows the Settings switch in every game',
      'Goods Sorting: boxes collapse from level 31 (was 56); from level 52 the back rows always come together',
    ],
  },
  {
    version: '2.56.2',
    date: '2026-10-01',
    ru: [
      'Игры говорят на языке телефона, если язык не выбран вручную',
      'Пауза и зарядка работают нативно; занятые упражнения не ставятся вместе',
      '«Доска в уме» и развилка «Шахматы» — нативно, с шахматной зарядкой',
    ],
    en: [
      'Games speak your phone language if you have not picked one',
      'Pause and warm-up run natively; overlapping exercises are not paired',
      'Board in Mind and the Chess section run natively, with a chess warm-up',
    ],
  },
  {
    version: '2.56.1',
    date: '2026-10-01',
    ru: [
      'Android: приложение снова запускается — починен пустой экран на старте',
      'Правила уровня снова видны в 16 играх',
      'Колышки, Указатели и Инерция переехали в раздел «Шахматы»',
      'Пауза и разбор останавливают время партии',
    ],
    en: [
      'Android: the app starts again — the blank screen on launch is fixed',
      'Level rules are visible again in 16 games',
      'Pegs, Signpost and Inertia moved to the Chess section',
      'Pause and walkthroughs now stop the game clock',
    ],
  },
  {
    version: '2.56.0',
    date: '2026-09-24',
    ru: [
      'Приложение переехало на новый движок: игры открываются заметно быстрее',
      'Разбор по шагам теперь в КАЖДОЙ игре — показывает решение или объясняет правило',
      'Судоку, «Пространство», сортировки и игры на реакцию работают нативно, без задержек',
      'Прогресс прежней версии переносится сам: история партий, очки и уровни',
      'Кнопка «Правила» у каждой игры, выход и пауза — на своих местах',
    ],
    en: [
      'The app moved to a new engine: games open noticeably faster',
      'Step-by-step walkthroughs in EVERY game — the solution or the rule explained',
      'Sudoku, Space, sorting and reaction games now run natively, without lag',
      'Progress from the previous version carries over: history, points and levels',
      'A Rules button in every game, with exit and pause where you expect them',
    ],
  },
  {
    version: '2.54.24',
    date: '2026-09-24',
    ru: [
      'Разбор по шагам: «Дворец памяти», «Пары слов» и «Лица и имена» объясняют сам приём на вашем материале',
      '«Мнемоника»: новый режим «Опоры» — тренировка таблицы и словарь-опора 00–99',
      '«Мысленное вращение»: фигура показывает все свои кубики, скрытых стало меньше',
      '«Распутать»: узел мельче пальца — касание притягивается к нему',
      '«Заливка»: проигрыш по ходам называет числа, а не отделывается словом «почти»',
      'Узкие телефоны: портрет «Лиц и имён» и раскладка «Ритма» больше не вылезают за экран',
    ],
    en: [
      'Walkthroughs: Memory Palace, Word Pairs and Faces & Names teach the technique itself',
      'Mnemonics: a new Pegs mode — the table itself, with a 00–99 peg list',
      'Mental Rotation: the figure shows all of its cubes, fewer stay hidden',
      'Untangle: a node smaller than a fingertip pulls your touch towards it',
      'Flood: losing on the move budget names the numbers, not “almost”',
      'Narrow phones: Faces & Names and Rhythm no longer overflow the screen',
    ],
  },
  {
    version: '2.54.23',
    date: '2026-09-23',
    ru: [
      'Игры открываются на весь экран: панели телефона больше не занимают место у поля',
      'Фрактальная судоку: кнопка «Показать решение» — ответ нижней сетки или всей судоку',
      'Самурай, фрактал и бездна: служебные кнопки одной строкой значков, доска крупнее',
      'Новый значок приложения',
    ],
    en: [
      'Games open full screen: the phone bars no longer eat space around the board',
      'Fractal sudoku: a Show solution button — the answer for one lower grid or the whole puzzle',
      'Samurai, fractal and abyss: service buttons in one row of icons, and a bigger board',
      'A new app icon',
    ],
  },
  {
    version: '2.54.22',
    date: '2026-09-17',
    ru: [
      'Судоку: цифры под доской снова видны целиком на любом экране',
      'Судоку: кнопки — одной строкой значков под полем, доска на маленьких экранах крупнее',
      'Пометки и цвет включаются значками, палитра цвета встаёт на место цифр',
    ],
    en: [
      'Sudoku: the digits under the board are fully visible again on any screen',
      'Sudoku: buttons now sit in one row of icons under the board, and the board is bigger on small screens',
      'Notes and color turn on with icons, and the color palette takes the place of the digits',
    ],
  },
  {
    version: '2.54.21',
    date: '2026-09-17',
    ru: [
      '«Где ошибка?» в «Галактиках» и «Мостах»: лишние линии и мосты обводятся красным, а уровень не сдаётся',
      '«Мосты»: сверка находит мост не на своём месте, даже когда все числа на островах сошлись',
      'Карта уровней: первая ступень больше не прячется под кнопкой «Сообщить о проблеме»',
    ],
    en: [
      "Where's the mistake? in Galaxies and Bridges: extra lines and bridges are circled in red, and the level is not given up",
      'Bridges: the check finds a bridge in the wrong place even when every island number adds up',
      'Level map: the first step no longer hides under the Send feedback button',
    ],
  },
  {
    version: '2.54.20',
    date: '2026-09-17',
    ru: [
      'Служебные кнопки всех игр — одним рядом значков под полем: подсказки, отмена, «Показать решение», «Начать заново»',
      'Головоломки: разбор по шагам в «Косых чертах», «Угадай код» и «Чёрном ящике»; нарушенное правило отмечено красным',
      '«Клоцки» засчитываются только решёнными, а ходы в головоломках считаются честно',
      'Выпадающие списки вместо рядов кнопок: языки в «Парах слов», алфавит в «Корректуре», вид заданий в «Мысленном вращении»',
    ],
    en: [
      'Service buttons in every game now sit in one row of icons under the field: hints, undo, Show solution, Start over',
      'Puzzles: step-by-step walkthroughs in Slashes, Crack the Code and Black Box; a broken rule is marked in red',
      'Klotski counts a level only when it is solved, and puzzle moves are counted fairly',
      'Drop-down lists instead of button rows: languages in Word Pairs, alphabet in Proofread, task type in Mental Rotation',
    ],
  },
  {
    version: '2.54.19',
    date: '2026-09-17',
    ru: [
      'Поле игры больше не ездит под пальцем: если всё помещается на экран, оно стоит на месте',
      'Головоломки: доска подстраивается под высоту экрана — на обычном телефоне доска и кнопки видны без прокрутки',
      'Зарядка засчитана, если сыграно 80 % игр; ночная зарядка — без очков и без серии дней',
      'Свои серии — одна карточка с выбором 5, 10 или 15 минут; «Ещё раз» повторяет сыгранную серию',
    ],
    en: [
      'The game field no longer slides under your finger: when everything fits, it stays put',
      'Puzzles: the board fits the screen height — on a typical phone the board and its buttons show without scrolling',
      'A workout counts once you play 80% of its games; the night workout has no score and no streak',
      'Your series: one card with a 5, 10 or 15-minute choice; Again repeats the series you played',
    ],
  },
  {
    version: '2.54.18',
    date: '2026-09-17',
    ru: [
      '«Чёт-нечет»: кнопка «Разбор» — игра сама показывает решение по шагам и объясняет каждый ход',
      'Разбор идёт на весь экран, как ролик: пауза, шаг назад и вперёд, в конце — новая доска',
      'Разбор начинается с вашей позиции и первым делом показывает неверно поставленные клетки',
      '«Торможение» записывает партии под своим именем: статистика не смешивается, зарядка засчитывает шаг',
    ],
    en: [
      'Odd or Even: a Walkthrough button — the game shows the solution step by step and explains every move',
      'The walkthrough plays full screen like a video: pause, step back and forward, then a new board',
      'It starts from your own position and first points out any cells placed wrong',
      'Inhibition saves rounds under its own name: stats no longer mix, and warm-ups count the step',
    ],
  },
  {
    version: '2.54.17',
    date: '2026-09-17',
    ru: [
      'В выборе зарядки — серии «Все игры» развилок: все игры одной развилки подряд одной кнопкой',
      '«Стоп» на карточке итога в зарядке переспрашивает, прежде чем остановить серию',
      '«Мысленное вращение»: новый вид заданий «Память» — фигуру показали, спрятали, узнай её повёрнутой',
      '«Быстрый счёт» и «Числовой забег»: варианты ответа больше не подсказывают ответ, «Одна линия» не показывает правила перед каждым уровнем',
    ],
    en: [
      'Warm-up now offers “All games” series for hubs: every game of one hub in a row with one tap',
      'Stop on the result card in a warm-up now asks before ending the series',
      'Mental Rotation adds a Memory task: the shape is shown, hidden, and you find it rotated',
      'Quick Count and Number Run answer options no longer give the answer away, and One Line no longer shows the rules before every level',
    ],
  },
  {
    version: '2.54.16',
    date: '2026-09-17',
    ru: [
      '«Паттерны»: варианты ответа больше не подсказывают ответ своими числами — правильный стоит на случайном месте',
      '«Числовой забег»: правила объясняют, как взять из ряда сразу несколько чисел — проведи своё число вбок прямо через них',
      'PRL: кнопка «СТОП» переехала в шапку, поле стало выше; в «Торможении» режим Go/No-Go держит те же 25 % запретных сигналов, что и отдельная игра',
      'В головоломках на маленьком телефоне нижнюю строку доски можно прокрутить выше кнопки «Сообщить о проблеме»',
    ],
    en: [
      'Patterns: the answer options no longer give the answer away by their numbers — the right one sits in a random place',
      'Number Run: the rules now explain how to collect several numbers from a row — sweep your number sideways right through them',
      'PRL: the STOP button moved to the header and the board got taller; in Inhibition the Go/No-Go mode keeps the same 25% of no-go signals as the standalone game',
      'On small phones, puzzle boards can now be scrolled so the bottom row sits above the Send feedback button',
    ],
  },
  {
    version: '2.54.15',
    date: '2026-09-17',
    ru: [
      '«Числовой забег» собрал весь хаб «Счёт»: на уровнях станции с примерами, воротами, рядами и памятью в пути, а каждый третий уровень — страж',
      'Пауза теперь держит партию в играх на внимание, а значок серии переехал на питомца — поле не прыгает посреди игры',
      '«Мысленное вращение»: новые задания «Сборка», «Недостающая часть», «Три вида» и «Срез»; в лаборатории — «Сдвиг чисел» и «Сеть со сдвигом»',
      'Справки головоломок объясняют, что значат числа и почему решение не засчитано; в «Нежити» на клавишах чудовища вместо цифр',
    ],
    en: [
      'Number Run now gathers the whole Counting hub: levels have stations with sums, gates, sequences and memory on the road, and every third level has a guardian',
      'Pause now truly holds attention games, and the streak badge moved onto the pet, so the board no longer jumps mid-game',
      'Mental Rotation adds Assembly, Missing piece, Three views and Slice tasks; the Spatial Lab adds Number Slide and Sliding Network',
      'Puzzle help explains what the numbers mean and why a solution was not accepted; Undead keys show the monsters instead of digits',
    ],
  },
  {
    version: '2.54.14',
    date: '2026-09-16',
    ru: [
      '«Числовой забег» стал сложнее: змейки и сетки чисел, стопки за столбом, стены с выбором, трамплин над большим красным числом и финальная лестница из десяти стен',
      'В головоломках кнопка «Показать решение» теперь прямо под полем, а ряд кнопок помещается даже на узком телефоне',
      'В сортировках у гаек, шариков и тортов свои слова, отказанный ход объясняет причину, у «Колышков» и «Заливки» новая лестница уровней',
      'В «Парных картинках» с 22-го уровня после ошибки карты меняются местами, а у игр на внимание карточка нового правила открывается до старта, а не посреди партии',
    ],
    en: [
      'Number Run got harder: snakes and grids of numbers, stacks behind a pole, walls with a choice, a ramp over a big red number and a final ladder of ten walls',
      'Puzzles show the Show solution button right under the board, and the button row now fits even narrow phones',
      'In sorting games nuts, balls and cakes speak their own words, a refused move explains why, and Pegs and Flood get a new level ladder',
      'In Picture Pairs cards swap places after a mistake from level 22, and attention games show the new-rule card before the start instead of mid-game',
    ],
  },
  {
    version: '2.54.13',
    date: '2026-09-16',
    ru: [
      '«Числовой забег» теперь на весь экран: дорога занимает почти весь телефон, а счёт, пауза и руль лежат прямо на ней',
      '«Запомни цифры» и «Математический спринт» получили свою клавиатуру под полем — системная больше не закрывает пол-экрана и кнопку «Проверить»',
      'У игр на внимание новые ступени сложности вместо повторяющихся уровней, в PRL счёт стоит в центре и растёт на глазах, а справки раздела переписаны простым языком',
      'OSpan засчитывает буквы, набранные подряд без пробелов. «Считалка», SDMT, «Найди отличия» и «Математическая шкала» помещаются на маленьких телефонах',
    ],
    en: [
      'Number Run is now full screen: the road fills almost the whole phone, with the score, pause and steering right on top of it',
      'Digit Span and Mental Math Sprint have their own keypad under the board, so the system keyboard no longer covers half the screen and the Check button',
      'Attention games gain new difficulty steps instead of repeated levels, PRL shows the score in the centre as it grows, and the section help is rewritten in plain words',
      'OSpan accepts letters typed without spaces. Counter, SDMT, Find Differences and Math Slider now fit small phones',
    ],
  },
  {
    version: '2.54.12',
    date: '2026-09-16',
    ru: [
      'У каждой из 42 головоломок теперь своя справка: она объясняет именно эту игру и то, куда нажимать. Раньше все головоломки показывали справку одной игры',
      '«Отменить» и «Заново» стоят прямо под полем, а не в меню паузы. Стрелки собраны крестом — вверх над рядом «влево, вниз, вправо», как на клавиатуре',
      'Доска головоломок больше не сливается с тёмной темой: «Мосты» и ещё двадцать игр снова видны целиком. Неторопливое нажатие больше не срабатывает как второе действие',
      'В «Судоку Тэтхэма» все девять цифр на доске 9×9 и своя лестница сложности; в ментальной ротации два новых режима — «Точка зрения» и «Одинаковая фигура»',
    ],
    en: [
      'Each of the 42 puzzles now has its own help: it explains that game and where to tap. Before, every puzzle showed the help of a single game',
      'Undo and Restart sit right under the board instead of the pause menu. The arrows form a cross — up above a row of left, down, right, like on a keyboard',
      'Puzzle boards no longer blend into the dark theme: Bridges and twenty other games are fully visible again. A slow tap no longer triggers the second action',
      'Tatham\u2019s Sudoku has all nine digits on the 9×9 board and its own difficulty ladder; mental rotation gains two new modes — Point of View and Same Shape',
    ],
  },
  {
    version: '2.54.11',
    date: '2026-09-13',
    ru: [
      'Поток каждого раздела теперь собран только из его игр: в шахматном не будет ни судоку, ни матрицы памяти — только доска в уме и детский мат, причём мат идёт миксом узоров: сперва узнать картинку среди девятнадцати, и каждый раз новая раздача',
    ],
    en: [
      'Each section\u2019s flow now uses only that section\u2019s games: the chess flow holds no sudoku and no memory matrix — just the blindfold board and mates, and the mates come mixed: recognise the pattern among nineteen, a fresh deal every time',
    ],
  },
  {
    version: '2.54.10',
    date: '2026-09-13',
    ru: [
      'Головоломки разложены до конца: в общем разделе осталось четыре, остальные тридцать восемь стоят там, где их ищут — петли и рельсы к порядку, галактики и частокол к счёту, прямоугольники и карта к поиску',
    ],
    en: [
      'Puzzles are fully sorted now: four stay in the general section, the other thirty-eight sit where you would look for them — loops and tracks with order, galaxies and palisade with counting, rectangles and map with search',
    ],
  },
  {
    version: '2.54.9',
    date: '2026-09-13',
    ru: [
      'Разделы приехали разложенными: сорок две головоломки больше не лежат одной кучей — числовые ушли к судоку, пространственные к вращению, поиск к поиску',
      'Зарядка у каждого профиля своя во всех четырёх временах суток и на все семь дней: это больше не общий набор на всех',
      'У каждого профиля появились свои серии-потоки на 5, 10 и 15 минут — одно умение подряд, с новым упражнением каждую минуту',
    ],
    en: [
      'Sections arrive sorted: forty-two puzzles are no longer one pile — number grids moved next to sudoku, spatial ones next to rotation, search next to search',
      'Every profile now has its own session for all four times of day and all seven days: no longer one shared set for everyone',
      'Every profile got its own flow series of 5, 10 and 15 minutes — one skill in a row, with a new exercise about every minute',
    ],
  },
  {
    version: '2.54.8',
    date: '2026-09-13',
    ru: [
      'Состав разделов и профилей теперь меняется без обновления приложения: новые подборки упражнений будут приезжать сразу, не дожидаясь следующей версии',
      'Головоломки Тэтхэма можно разложить по тематическим разделам — числовые к судоку, пространственные к вращению, поиск к поиску: сорок две штуки перестают лежать одной кучей',
    ],
    en: [
      'What each section and profile contains can now change without an app update: new sets of exercises arrive right away instead of waiting for the next version',
      'Tatham puzzles can be spread across the themed sections — number grids next to sudoku, spatial ones next to rotation, search next to search: forty-two of them stop being one pile',
    ],
  },
  {
    version: '2.54.7',
    date: '2026-09-13',
    ru: [
      'Длину зарядки теперь выбираешь во всех четырёх: утро, дневной перерыв, вечер и «не спится». Раньше кнопки 5 / 10 / 15 минут были только у утра',
      'Пять, десять и пятнадцать минут — это три РАЗНЫХ набора, а не обрезанный длинный: короткая зарядка может начинаться с другого упражнения',
      '«Не спится» больше не одно дыхание: спокойные головоломки без секундомера — трубы, судоку, ханойская башня, — и дыхание в конце. Ничего, что торопит, ночью нет',
      'Телесные практики «Пауза» открыты во всех профилях. Отдых не должен быть платным — дыхание открыто всем с прошлого года, теперь и «Пауза»',
      'Свои серии: набор упражнений с одним итогом можно собрать самому и назначить профилю — в приложении он появится рядом с «Оценкой» и FIN BRAIN',
      'Головоломки Тэтхэма в наборах перестали начинать партию с первого уровня, не дождавшись твоего: доска раздавалась раньше, чем читался достигнутый уровень',
    ],
    en: [
      'You now choose the length of every session — morning, midday break, evening and “can’t sleep”. The 5 / 10 / 15 minute buttons used to exist only for the morning one',
      'Five, ten and fifteen minutes are three DIFFERENT sets, not a trimmed long one: the short session may well start with another exercise',
      '“Can’t sleep” is no longer a single breathing drill: calm puzzles with no stopwatch — pipes, sudoku, tower of Hanoi — and breathing at the end. Nothing that hurries you at night',
      'The “Pause” body practices are open in every profile. Rest should not be paid for — breathing has been open to everyone since last year, and now Pause is too',
      'Your own series: you can assemble a run of exercises with a single result and assign it to a profile — it shows up next to Assessment and FIN BRAIN',
      'Tatham puzzles inside a set no longer start at level one before your own level is read: the board used to be dealt before the stored level arrived',
    ],
  },
  {
    version: '2.54.6',
    date: '2026-09-13',
    ru: [
      'Кнопка подсказки, которая ещё не открылась, теперь честно говорит об этом: раньше ответ появлялся, но его закрывало игровое поле — и казалось, что подсказки просто не работают',
      'В коллекции у закрытой фигурки было два числа звёзд сразу — сколько нужно всего и сколько осталось. Оставили одно: сколько осталось',
    ],
    en: [
      'A hint button that is not unlocked yet now says so where you can see it: the answer used to appear behind the game field, so hints looked simply broken',
      'A locked collection figure showed two star numbers at once — the total and what is left. Only one stays now: what is left',
    ],
  },
  {
    version: '2.54.5',
    date: '2026-09-12',
    ru: [
      'Новая игра «Числовой забег» в разделе «Счёт»: ведёшь число по дороге и на ходу решаешь, что подобрать — синее прибавляет, красное вычитает написанное',
      'В одном ряду можно собрать все пять чисел, а не выбрать одно; зелёный трамплин перебрасывает через разрыв',
      'Забег идёт двенадцать этапов подряд, без остановок и без сброса числа — около восьми с половиной минут',
    ],
    en: [
      'New game «Number Run» in the Counting section: steer a number down the road and decide on the move what to pick up — blue adds, red subtracts what is written',
      'A row lets you collect all five numbers instead of picking one; a green ramp throws you across the gap',
      'The run goes through twelve stages back to back, with no stops and no reset of your number — about eight and a half minutes',
    ],
  },
  {
    version: '2.54.4',
    date: '2026-09-12',
    ru: [
      '«Одна линия»: экран больше не уезжает под пальцем, когда ведёшь линию по графу',
      '«Одна линия»: «Отменить», «Подсказка» и «Начать заново» всегда видны — за ними больше не надо прокручивать',
      '«Одна линия»: поле подстраивается под высоту экрана, а не только под ширину; лишняя вторая кнопка паузы убрана',
      'Судоку: плитка в меню показывала 57 ступеней вместо 92 настоящих — теперь число верное',
    ],
    en: [
      'One Line: the screen no longer slides under your finger while you draw a path',
      'One Line: Undo, Hint and Restart are always visible — no more scrolling to reach them',
      'One Line: the board now fits the screen height as well as its width, and a duplicate pause button is gone',
      'Sudoku: the menu tile promised 57 steps instead of the real 92 — the number is now correct',
    ],
  },
  {
    version: '2.54.3',
    date: '2026-09-12',
    ru: [
      'Головоломки: «Показать решение» теперь показывает решение, а не карточку итога поверх него — и за просмотр ответа больше не снимают ступень',
      '«Заново» повторяет ту же головоломку, а не раздаёт другую — можно переиграть именно ту доску, на которой застрял',
      'Счёт ходов перестал расти от промахов по пустому месту и от движения курсора, а он влияет на баллы',
      '«Угадай код»: кнопка «Стереть» наконец стирает набранный ряд',
      '«Заливка» и «Инерция»: у решателя появилась кнопка «Следующий шаг» — его план можно проиграть и увидеть',
      'Четыре головоломки получили кнопку «Взять», а «Инерция» — ходы по диагонали: раньше половина ходов была недоступна',
      'Поле больше не прыгает по высоте при переходе между головоломками',
    ],
    en: [
      'Puzzles: Show solution now shows the solution instead of covering it with the result card — and looking at the answer no longer costs you a level',
      'Restart replays the same puzzle instead of dealing a new one, so you can retry the board you got stuck on',
      'The move counter no longer grows on taps that hit nothing or on cursor movement — and it feeds your score',
      'Guess: the Erase button finally erases the row you typed',
      'Flood and Inertia: the solver now has a Next step button, so its plan can be played out and seen',
      'Four puzzles gained a Select button and Inertia gained diagonal moves — half of its moves were unreachable before',
      'The board no longer jumps vertically when you switch between puzzles',
    ],
  },
  {
    version: '2.54.2',
    date: '2026-09-12',
    ru: [
      'Судоку: ряд цифр больше не уезжает за нижний край на невысоких экранах — обе строки клавиатуры видны целиком, без прокрутки',
      'Судоку: цифры стоят двумя ровными строками по пять, а не вразнобой — нужная клавиша всегда на одном и том же месте',
      'Головоломки: прерванное касание больше не засчитывается ходом — если жест перехватила прокрутка, ход не делается',
    ],
    en: [
      'Sudoku: the digit keys no longer run off the bottom on shorter screens — both rows are fully visible without scrolling',
      'Sudoku: digits now sit in two even rows of five instead of an uneven wrap — the key you want is always in the same place',
      'Puzzles: an interrupted touch no longer counts as a move — if scrolling steals the gesture, no move is made',
    ],
  },
  {
    version: '2.54.1',
    date: '2026-09-12',
    ru: [
      '«Соедини точки»: поле больше не съезжает вниз, пока ведёшь линию пальцем — касание остаётся в игре, а не уходит на прокрутку страницы',
      '«Соедини точки»: доска целиком помещается в экран на больших размерах — раньше нижний ряд уходил за край, и до него было не дотянуться',
    ],
    en: [
      'Connect the Dots: the board no longer slides down while you drag a line — the touch stays in the game instead of scrolling the page',
      'Connect the Dots: the whole board now fits the screen on larger sizes — the bottom row used to run off the edge, out of reach',
    ],
  },
  {
    version: '2.54.0',
    date: '2026-09-12',
    ru: [
      'Меню стало короче: разделов 13 вместо 18. Упражнения из мелких развилок переехали к родственным, искать стало быстрее',
      'Два раздела названы понятнее: «Объём памяти» и «Пространство»',
      'Две пробы на торможение впервые открылись — «Запрет» и «Отмена начатого». Раньше до них не было пути из меню',
      'Четыре карточки показывали служебное слово вместо названия — исправлено',
    ],
    en: [
      'The menu is shorter: 13 sections instead of 18. Exercises from small hubs moved next to their relatives, so they are quicker to find',
      'Two sections got clearer names: Memory Span and Space',
      'Two inhibition tasks are finally reachable — Forbidden one and Cancel a started move. Until now the menu had no way in',
      'Four cards showed an internal word instead of a name — fixed',
    ],
  },
  {
    version: '2.53.9',
    date: '2026-09-11',
    ru: [
      'Две новые головоломки: «Клоцки» — растолкать блоки, чтобы главный вышел наружу, и «Сокобан» — толкать бочки на метки, не загоняя их в угол',
      'Игровое поле больше не гуляет по высоте: у большинства экранов оно начинается ровно в одном и том же месте',
      '«Матрица» даёт дочитать задание до первой вспышки — теперь в обоих режимах, а не в одном',
      '«Анаграммы» показывают выбранные настройки сразу, без прокрутки до карточек',
    ],
    en: [
      'Two new puzzles: Klotski — shuffle the blocks aside so the main one can slide out, and Sokoban — push the barrels onto the targets without wedging them into a corner',
      'The playing field no longer drifts up and down: on most screens it now starts at exactly the same place',
      'Memory Matrix gives you time to read the task before the first flash — now in both modes, not just one',
      'Anagrams shows the settings you picked right away, with no scrolling down to the cards',
    ],
  },
  {
    version: '2.53.8',
    date: '2026-09-11',
    ru: [
      'Доска головоломок больше не прыгает: у всех сорока она теперь в одном и том же квадрате и одного размера',
      '«Угадай код» стало чем играть: шесть клавиш цветов, кнопка «Готово» и работающее стирание — раньше на экране не было ни одного органа управления',
      '«Раскраска карты» получила второе действие — карандашные пометки, без которых половина приёмов игры была недоступна',
      'Четырём играм сказано прямо под доской, что там тянут пальцем, а не касаются — раньше нажатие просто ничего не делало',
    ],
    en: [
      'The puzzle board no longer jumps around: all forty now sit in the same square and at the same size',
      'Guess is playable at last: six colour keys, a Done button and a working erase — the screen had no controls at all before',
      'Map Colouring gained its second action — the pencil marks that half its technique depends on',
      'Four games now say right under the board that you drag there instead of tapping — a tap simply did nothing',
    ],
  },
  {
    version: '2.53.7',
    date: '2026-09-11',
    ru: [
      'Доска головоломок больше не прыгает: у всех сорока она теперь в одном и том же квадрате и одного размера',
      '«Угадай код» стало чем играть: шесть клавиш цветов и кнопка «Готово» — раньше на экране не было ни одного органа управления',
      'Четырём играм сказано прямо под доской, что там тянут пальцем, а не касаются — раньше нажатие просто ничего не делало',
    ],
    en: [
      'The puzzle board no longer jumps around: all forty now sit in the same square and at the same size',
      'Guess is playable at last: six colour keys and a Done button — the screen had no controls at all before',
      'Four games now say right under the board that you drag there instead of tapping — a tap simply did nothing',
    ],
  },
  {
    version: '2.53.6',
    date: '2026-09-11',
    ru: [
      'В «Мостах» вернулись числа на островах — без них играть было не во что: наша отрисовка закрашивала их при перерисовке',
      'Второе действие появилось ещё у тринадцати головоломок. У «Сапёра» это пометить мину, у японского кроссворда — крестик «здесь пусто»: без них они просто не решаются',
      'В ряду цифр появилась клавиша «стереть» — раньше ошибочную цифру снимали только через меню паузы',
      'Кот больше не жуёт, когда его гладят: у мытья, поглаживания и кормления теперь свои кадры',
      'Подорвался в «Сапёре» — прямо над доской появляются «Отменить» и «Заново». Раньше оттуда можно было выйти только через паузу',
    ],
    en: [
      'Bridges got its island numbers back — the game was unplayable without them: our drawing painted over them on redraw',
      'Thirteen more puzzles gained a second action. In Minesweeper it flags a mine, in the nonogram it marks an empty cell — without it they simply cannot be solved',
      'The digit row now has an erase key — a wrong digit used to be removable only from the pause menu',
      'The cat no longer chews when you stroke it: washing, stroking and feeding now have their own frames',
      'Blow up in Minesweeper and Undo and Restart appear right above the board. Before that the only way out was the pause menu',
    ],
  },
  {
    version: '2.53.5',
    date: '2026-09-11',
    ru: [
      'В головоломках видно, как идёт партия: «отмечено 3 из 10», «соединено 6 из 25», «подсказок осталось 44». Эти счётчики движок вёл и раньше — просто не показывались',
      'Справка режима головоломок теперь верна на всех языках: раньше на десяти из двенадцати она отправляла к стрелке «назад», которой там больше нет, и молчала про долгое нажатие',
    ],
    en: [
      'Puzzles now show how the round is going: “marked 3 of 10”, “connected 6 of 25”, “44 clues left”. The engine counted all this before — it just was not shown',
      'The puzzle help text is now correct in every language: in ten of twelve it still pointed at a back arrow that no longer exists and said nothing about the long press',
    ],
  },
  {
    version: '2.53.4',
    date: '2026-09-10',
    ru: [
      'В паузе у каждой игры теперь два выхода: «Выйти из игры» — шаг назад, к выбору упражнения, и «На главную» — сразу на главный экран',
      'У восемнадцати игр выход был один и подписан «На главную», хотя уводил на шаг назад — подпись теперь совпадает с тем, что кнопка делает',
    ],
    en: [
      'Every game’s pause menu now has two exits: “Exit game” steps back to the exercise list, and “Go Home” goes straight to the main screen',
      'In eighteen games there was a single exit labelled “Go Home” that actually stepped back — the label now matches what the button does',
    ],
  },
  {
    version: '2.53.3',
    date: '2026-09-10',
    ru: [
      'Головоломки стало чем играть: цифры, второе действие и крест стрелок под доской. У шести из сорока нечем было сделать ход, «Магниты» без второго действия не решались вовсе',
      'Кнопка «Показать решение» действительно показывает решение — раньше в двух играх она не делала ничего',
      'Питомец обновился у всех: часть игроков видела старого кота. Четыре действия заботы — помыть, погладить, покормить, поиграть',
      'Языковая зарядка больше не падает на втором упражнении',
      'В паузе два разных выхода: из упражнения и сразу в главное меню',
      'Медальон в шапке показывает голову целиком у робота и созвездия, а не только у кота',
    ],
    en: [
      'The puzzles are now playable: digits, a second action and an arrow pad under the board. Six of the forty had no way to make a move; Magnets could not be solved at all',
      '“Show solution” really shows the solution — in two games it used to do nothing',
      'The pet is up to date for everyone — some players still saw the old cat. Four care actions: wash, stroke, feed, play',
      'The language workout no longer crashes on the second exercise',
      'Pause now has two separate exits: leave the exercise, or go straight to the main menu',
      'The header medallion shows the whole head for the robot and the constellation, not just the cat',
    ],
  },
  {
    version: '2.53.2',
    date: '2026-09-10',
    ru: [
      'Питомец перестал дёргаться: спящий кот больше не вскакивал каждые четыре секунды, а движение стало вдвое плавнее',
      'Гуляющий питомец больше не телепортируется при переходе между экранами',
      'Робот-питомец не просвечивает щеками — на тёмной теме они были дырами',
      'Анаграммы наконец входят в режим двух языков: раньше при английском интерфейсе режим молча не включался и счётчик показывал 1/0',
    ],
    en: [
      'The pet no longer jerks: the sleeping cat used to jump upright every four seconds, and motion is now twice as smooth',
      'The strolling pet no longer teleports when you move between screens',
      'The robot pet’s cheeks are no longer see-through — on the dark theme they were holes',
      'Anagrams finally enter bilingual mode: with an English interface the mode silently failed and the counter showed 1/0',
    ],
  },
  {
    version: '2.53.1',
    date: '2026-09-10',
    ru: [
      'Пауза теперь есть в каждой игре. Раньше в шестидесяти трёх упражнениях из восьмидесяти одного нажатие «назад» показывало картинку без единой кнопки — ни продолжить, ни выйти',
      'Кнопку паузы стало видно: вместо серой стрелки в углу — заметная кнопка с ⏸',
      'В паузе видно, как идёт партия: уровень, ходы, верно, ошибки, время',
      'Оттуда же: тихий режим одним тапом, «Отменить» и «Подсказка», уровень проще или сложнее, пропуск шага зарядки и «Сообщить о проблеме»',
      'У «Детского мата» было две кнопки выхода с разными подписями и одинаковым действием — осталась одна',
    ],
    en: [
      'Every game now has a pause menu. In sixty-three exercises out of eighty-one, pressing “back” used to show a picture with no buttons at all — no resume, no exit',
      'The pause button is now visible: a clear ⏸ button instead of a grey arrow in the corner',
      'The pause screen shows how the round is going: level, moves, correct answers, mistakes, time',
      'From the same place: quiet mode in one tap, Undo and Hint, an easier or harder level, skipping a workout step, and “Report a problem”',
      '“Scholar’s Mate” had two exit buttons with different labels and the same effect — now there is one',
    ],
  },
  {
    version: '2.53.0',
    date: '2026-09-10',
    ru: [
      'Новый раздел «Головоломки»: сорок логических головоломок Саймона Тэтхэма — судоку и его родня, закраска по подсказкам, петли и мосты, разрезание поля, аркады',
      'Зарядка: подсказка «Не понимаешь, как играть?» больше не закрывает поле в первом упражнении — из-за неё вспышки Корси проходили незаметно, а таблица символов SDMT была не видна',
      'SDMT: два значка из девяти выглядели одинаково («пламя» и «капля»), и ответ на них был угадыванием — заменили на непохожий',
      'Ряд служебных кнопок в шапке больше не наезжает на игровое поле — это было на двадцати экранах',
      'Торты и пицца: тап стал главным способом хода, перетаскивание наконец работает, ряды тарелок ровные',
      'Раздел «Поиск»: шесть игр приведены к одной геометрии, у всех появилось меню паузы',
    ],
    en: [
      'New “Puzzles” section: forty logic puzzles by Simon Tatham — sudoku and its relatives, shading by clues, loops and bridges, region cutting, arcade boards',
      'Workout: the “Not sure how to play?” hint no longer covers the board in the first exercise — it used to hide the Corsi flashes and the SDMT symbol key',
      'SDMT: two of the nine symbols looked identical (“flame” and “water”), so answering them was guesswork — replaced with a distinct one',
      'The row of tool buttons in the header no longer overlaps the game field — this affected twenty screens',
      'Cakes and pizza: tapping is now the main way to move, dragging finally works, plate rows are aligned',
      '“Search” section: six games share one geometry, and every one of them now has a pause menu',
    ],
  },
  {
    version: '2.52.12',
    date: '2026-09-09',
    ru: [
      'Исправлено падение «Что-то сломалось» при переходе между экранами — ломался переход в любую игру и развилку',
      'Судоку открыта во всех профилях: классическая доска, «Небоскрёбы» и «Неравенства» — раньше у семи профилей из тринадцати раздел открывался пустым',
      'Раздел, в котором профилю пока ничего не открыто, больше не встречает белым экраном: он объясняет, почему пусто, и выводит ко всем играм',
    ],
    en: [
      'Fixed the “Something went wrong” crash when moving between screens — it broke entering any game or section',
      'Sudoku is now open in every profile: the classic board, “Skyscrapers” and “Inequalities” — seven profiles out of thirteen used to open the section empty',
      'A section with nothing open for your profile no longer greets you with a blank screen: it explains why it is empty and takes you to all games',
    ],
  },
  {
    version: '2.52.11',
    date: '2026-09-09',
    ru: [
      'Раздел «Ментальная ротация» открыт во всех профилях полностью: вращение фигур, «Поворот чисел» и «Сеть труб» — раньше у большинства профилей раздел открывался пустым',
    ],
    en: [
      'The “Mental Rotation” section is now open in every profile in full: shape rotation, “Number Twist” and “Pipe Network” — most profiles used to open it empty',
    ],
  },
  {
    version: '2.52.10',
    date: '2026-09-09',
    ru: [
      'Технический выпуск: доставка исправлений «Ментальной ротации» — экран во весь размер, вращение и меню паузы',
    ],
    en: [
      'Technical release: delivers the Mental Rotation fixes — full-size board, rotation and the pause menu',
    ],
  },
  {
    version: '2.52.9',
    date: '2026-09-09',
    ru: [
      '«Поворот чисел» и «Сеть труб» вернулись к своему экрану: поле во весь экран, уровни — своими кнопками',
    ],
    en: [
      '“Number Twist” and “Pipe Network” are back to their own screen: full-size board, levels via their own buttons',
    ],
  },
  {
    version: '2.52.8',
    date: '2026-09-09',
    ru: [
      'Вращение вернулось во все три упражнения «Ментальной ротации»: фигура крутится, разбор ошибки показывает поворот, блок и труба поворачиваются с анимацией',
      '«Поворот чисел» и «Сеть труб»: стрелка «назад» открывает меню паузы — продолжить, заново, отменить ход, правила, на главную',
    ],
    en: [
      'Rotation is back in all three “Mental Rotation” exercises: the shape turns, the mistake review shows the turn, the block and the pipe rotate with animation',
      '“Number Twist” and “Pipe Network”: the back arrow opens a pause menu — resume, restart, undo, rules, home',
    ],
  },
  {
    version: '2.52.7',
    date: '2026-09-09',
    ru: [
      '«Поворот чисел» и «Сеть труб»: убрана лишняя полоса уровней над полем — поле снова во весь экран',
      'Ментальная ротация: разбор ошибки снова показывает, как повернулась фигура',
    ],
    en: [
      '“Number Twist” and “Pipe Network”: the extra level strip above the board is gone — the board is full-screen again',
      'Mental Rotation: the mistake review shows how the shape turned again',
    ],
  },
  {
    version: '2.52.6',
    date: '2026-09-09',
    ru: [
      'Питомец: новый цикл ходьбы, колпак держится на голове, норма — ежедневное кормление, кот объясняет свой вид словами под кнопкой кормления',
      'Главная и коллекция: карточки не режут текст при крупном шрифте, чип профиля без яркой заливки, закрытая фигурка отвечает на тап — на сколько ⭐ откроется',
      'Зарядка «Eyes & breathing» открывается на старых Android (WebView Chrome 90); карточки зарядки считают время по живым партиям',
    ],
    en: [
      'Pet: new walk cycle, the party hat stays on the head, daily feeding is the norm, the cat explains its look in words under the feed button',
      'Home and collection: cards no longer clip text at large font sizes, the profile chip lost its loud fill, a locked figure answers a tap — at how many ⭐ it opens',
      '“Eyes & breathing” opens on older Android (WebView Chrome 90); warm-up cards estimate time from real rounds',
    ],
  },
  {
    version: '2.52.5',
    date: '2026-09-09',
    ru: [
      'Раздел «Ментальная ротация»: три упражнения на вращение в уме — ротация фигур из кубиков, «Поворот чисел» (вращай блок 2×2, расставь числа) и «Сеть труб» (поверни трубы, чтобы вода дошла до каждого конца). У каждого своя лестница уровней и тропинка',
      'Детский профиль: добавлен «Дворец памяти» — метод мест, правила объясняются картинкой',
    ],
    en: [
      '“Mental Rotation” section: three exercises in turning things in your mind — cube-shape rotation, “Number Twist” (rotate a 2×2 block, order the numbers) and “Pipe Network” (turn the pipes so water reaches every end). Each has its own level ladder and path',
      'Kids profile: “Memory Palace” added — the method of loci, rules explained with a picture',
    ],
  },
  {
    version: '2.52.4',
    date: '2026-09-09',
    ru: [
      'Зарядка и оценка идут с вашего личного уровня во всех играх — фиксированных «средних» ступеней больше нет: мы меряем ваш прогресс, а не сравниваем зарядки между собой',
      'Ментальная ротация собрана заново: 50 уровней, фигуры от 4 до 13 кубиков, три вида заданий — поворот, проекция, развёртка. После промаха — разбор с плавным 3D-вращением фигуры и ручным поворотом по осям X, Y, Z',
      'Меню паузы: стрелка «назад» во время партии открывает меню — Продолжить, Заново, Правила, На главную. Поле скрыто, часы стоят. Первым подключено судоку: начать новую доску можно без проигрыша трёх жизней',
      'Торты: кусок стал крупнее (0,90 радиуса тарелки вместо 0,72), перетаскивание между тарелками заработало',
      'Гайки: шестигранник во весь столбец, отверстие сквозное — болт виден внутри гайки; сортировка товаров: полка на один товар стала узкой',
      'Сортировка: пробирки, шарики, гайки, торты и пицца открыты в подборке «Микро-релакс» — раньше их видели только полные профили',
      'Судоку с сохранённой партией: «Заново» больше не выбрасывает на экран настройки',
    ],
    en: [
      'Warm-up and assessment now run at your own level in every game — no more fixed “medium” tiers: we measure your progress, not warm-ups against each other',
      'Mental Rotation rebuilt: 50 levels, shapes of 4 to 13 cubes, three task kinds — rotation, projection, cube net. After a miss — a review with a smooth 3D turn of the shape and manual rotation around X, Y and Z',
      'Pause menu: the back arrow during a game opens a menu — Resume, Restart, Rules, Home. The board is hidden and the clock stops. Sudoku is wired first: a new board no longer costs three lives',
      'Cakes: the slice grew (0.90 of the plate radius instead of 0.72) and dragging between plates works',
      'Nuts: the hex fills the whole column and the hole goes through — the bolt is visible inside the nut; Goods Sort: a single-item shelf is now narrow',
      'Sorting: tubes, marbles, nuts, cakes and pizza are open in the “Micro-relax” set — only full profiles saw them before',
      'Sudoku with a saved game: “Restart” no longer throws you to the setup screen',
    ],
  },
  {
    version: '2.52.1',
    date: '2026-09-09',
    ru: [
      'Шарики: колбы перерисованы. У старого стекла полость была затянута белесой плёнкой, и сосуд читался одним ободком; теперь стекло по-настоящему пустое, шарики внутри видны целиком и стали крупнее',
      'Гайки: вместо полосы поверх гаек — болт с резьбой по всей длине и шестигранной головкой. Гайки стоят вплотную и завинчиваются по кругу, когда надеваются',
      'Всё из версии 2.52.0 — пометки в судоку, пятиминутная зарядка, «Доска в уме», корректура, сортировка, торты — приезжает этим обновлением: та сборка до магазинов не дошла',
    ],
    en: [
      'Marbles: the flasks are redrawn. The old glass had its cavity veiled in a whitish film, so the vessel read as a single rim; the glass is truly empty now, the marbles inside are fully visible and got larger',
      'Nuts: instead of a strip over the nuts — a bolt threaded along its whole length with a hex head. The nuts sit tight and screw on with a turn as they go on',
      'Everything from 2.52.0 — sudoku pencil marks, the five-minute warm-up, “Board in Mind”, proofreading, goods sort, cakes — arrives with this update: that build never reached the stores',
    ],
  },
  {
    version: '2.52.0',
    date: '2026-09-09',
    ru: [
      'Судоку, карандашные пометки: цифры не влезали в клетку — в ряд помещались две вместо трёх, и 7, 8, 9 оказывались за её пределами. Отсюда и «больше одной не поставить», и пляшущие мимо квадратиков цифры. Теперь в клетку встают все девять, и на выделенной клетке их видно',
      'Судоку: кнопка «Правила» рассказывает про ТЕКУЩИЙ уровень — каким приёмом берётся именно эта доска, а не игра вообще. Шапка перестала дублировать номер уровня',
      'Зарядка на пять минут длилась две с половиной. План считал себя по числам, проставленным на глаз при заведении игры, а они завышены вдвое. Теперь считает по замеру настоящих партий — пять минут стали пятью минутами',
      '«Доска в уме»: фигуру в вопросе и в разборе ошибок теперь видно — она рисуется той же картинкой, что на доске, а не бледным шрифтовым значком',
      'Корректура: буквы, которые надо искать, переехали к самому полю. Раньше они стояли в шапке, и глаз ходил через весь экран на каждой клетке',
      'Кнопки после партии стали одинаковыми во всех играх. У «Глубокого фрактала» появился выход, которого не было вовсе',
      'Сортировка товаров больше не засчитывает уровень досрочно: с 56-го уровня полки уходят в очередь и возвращаются, и пустая доска там ещё не конец',
      'Торты и Пицца: кусок берётся со всей тарелки. Раньше засчитывалась только середина, и больше трети касаний уходило в никуда',
      'Языковая зарядка даёт английский и испанский вперемешку, а русский остаётся якорем',
      'Нижние вкладки стали стеклянными — под ними видно поле',
    ],
    en: [
      'Sudoku pencil marks: the digits did not fit the cell — two per row instead of three, so 7, 8 and 9 ended up outside it. Hence both “you can only place one” and the digits dancing past the squares. All nine fit now, and they are visible on the selected cell',
      'Sudoku: the “Rules” button now explains the CURRENT level — which technique cracks this very board, not the game in general. The header no longer repeats the level number',
      'A five-minute warm-up lasted two and a half. The plan measured itself with numbers set by eye when each game was added, and those were twice too large. It now measures by real play — five minutes are five minutes',
      '“Board in Mind”: the piece in the question and in the error review is visible now — drawn with the same image as on the board, not a pale glyph',
      'Proofreading: the letters to look for moved next to the grid. They used to sit in the header, and the eye travelled across the whole screen on every cell',
      'Post-game buttons are the same shape in every game. “Deep Fractal” gained an exit it never had',
      'Goods Sort no longer credits a level early: from level 56 shelves leave into a queue and come back, so an empty board is not the end there',
      'Cakes and Pizza: a slice is picked from the whole plate. Only the middle counted before, and over a third of taps went nowhere',
      'The language warm-up mixes English and Spanish, with Russian as the anchor',
      'The bottom tabs went glass — the field shows through',
    ],
  },
  {
    version: '2.51.0',
    date: '2026-09-07',
    ru: [
      'Внизу появились вкладки: Главная · Игры · Зарядка · Прогресс · Питомец. Главная стала короче почти вдвое — на ней остался сегодняшний день и три раздела, в которые вы чаще всего играете',
      'Новая игра «Пицца»: тот же круг из шести кусков, что в «Тортах», но собирается по начинке — от пепперони до чёрной с чернилами каракатицы',
      'Зарядка выдавала английские слова тем, у кого приложение по-русски. Починено',
      'Переливалка запирала уровень сама: сосуд, полный до своей высоты, считался собранным и уезжал, а последняя порция цвета оставалась без дома. Игрок не делал ничего запрещённого — просто уровень становился непроходимым',
      'Торты: очередь входящих тарелок была пуста на всех уровнях. Теперь она работает, и лестница пошла дальше',
      'Счёт: у «Интеграла» появился знак — верх плюс, низ минус. В «Счётчике» тройки слагаемых с 26-го уровня, в «Охвате операций» — равенства с иксом и степени двойки',
      'Маджонг, Шульте и зрительный поиск больше не рисуют свою полосу счётчиков поверх общей — счётчики стоят на одном месте во всех играх',
      'Сортировка товаров: порог «ниши разной вместимости» объяснён словами на всех языках, а перетаскивание перестало подтормаживать',
      'Переливалка растёт дальше: с 34-го уровня наливать можно только по одной порции',
      '«Слуховой охват»: лишние слова в сетке стали созвучными услышанным — угадать по звучанию больше нельзя',
    ],
    en: [
      'Tabs arrived at the bottom: Home · Games · Warm-up · Progress · Pet. The home screen is nearly half as long — it keeps today plus the three sections you play most',
      'New game “Pizza”: the same circle of six slices as in “Cakes”, but matched by topping — from pepperoni to squid-ink black',
      'The warm-up served English words to people using the app in another language. Fixed',
      'Water Sort could lock a level by itself: a tube filled to its own height counted as done and left the board, while the last portion of that colour was left homeless. The player did nothing wrong — the level simply became unsolvable',
      'Cakes: the queue of incoming plates was empty on every level. It works now, and the ladder goes further',
      'Counting: the Integral got a sign — plus on top, minus below. Counter adds three-term sums from level 26, and Operation Span adds x-equations and powers of two',
      'Mahjong, Schulte and Visual Search no longer draw their own counter bar over the shared one — counters sit in one place across all games',
      'Goods Sort: the “niches of different capacity” threshold is now explained in words in every language, and dragging stopped stuttering',
      'Water Sort grows further: from level 34 you may pour only one portion at a time',
      'Listening Span: the extra words in the grid now sound like the ones you heard — guessing by sound no longer works',
    ],
  },
  {
    version: '2.50.0',
    date: '2026-09-07',
    ru: [
      'Питомец встречает при заходе и говорит, как идут дела: «Серия 4 дня, до цели 26». Один раз в день, а не каждые полминуты',
      'Появилась цель — сколько дней подряд заходить. Выбор одним нажатием: 7, 14 или 30. Вписывать ничего не нужно',
      'Цель предлагается из ваших же цифр: держали четыре дня — предложим неделю. Цифр ещё нет — ничего не выдумываем',
      'Серия оборвалась — предложим цель поменьше и не упрекнём ни словом',
      'Питомец хвалит между уровнями, но только за настоящее: личный рекорд, возвращение после перерыва, шаг к цели. За рядовой уровень молчит',
      '«Дворец памяти» падал на первом же переходе между этапами — починено',
      '«Доска в уме»: лестница выросла с 15 уровней до 25',
      'Переливалка мерила сложность не по тому решению — уровни были легче, чем обещал номер',
      'Кнопки ответа встали на одно место в «Лицах и именах», «Эхе псевдослов» и анаграммах — больше не прыгают по экрану',
      'Судоку-киллер: три кнопки сложности заменены лестницей уровней',
      'Карточка «Цель дня» теперь называется «Зачем сегодня» — чтобы не путалась с целью по дням',
    ],
    en: [
      'Your pet greets you when you open the app and says how things stand: “Streak 4, 26 to go”. Once a day, not every half minute',
      'A goal arrived — how many days in a row to show up. One tap: 7, 14 or 30. Nothing to type',
      'The goal is suggested from your own numbers: held four days — we propose a week. No numbers yet — we invent none',
      'Streak broke — we propose a smaller goal and say nothing reproachful',
      'The pet praises you between levels, but only for something real: a personal best, a comeback after a break, a step towards the goal. For an ordinary level it stays quiet',
      'Memory Palace crashed on the very first step between phases — fixed',
      'Blindfold Board: the ladder grew from 15 levels to 25',
      'Water Sort measured difficulty against the wrong solution — levels were easier than the number promised',
      'Answer buttons now sit in one place in Faces and Names, Pseudoword Echo and the Anagrams — no more jumping around the screen',
      'Killer Sudoku: three difficulty buttons replaced by a ladder of levels',
      'The “Goal for today” card is now “Why today” — so it does not clash with the day-streak goal',
    ],
  },
  {
    version: '2.49.0',
    date: '2026-09-07',
    ru: [
      'Уровни перестали повторяться: в «Объёме цифр» исчезли 47 одинаковых уровней, в «Слуховом охвате» — 51, «Диктант» рос только до седьмого уровня из пятнадцати. Теперь после запоминания идёт пауза — держать в уме дольше',
      'Маджонг и «Быстрый счёт» показывали 15 уровней, хотя на деле их 28 и 31 — экран занижал лестницу',
      'Переливалка давала три звезды за игру вдвое длиннее нужной. И появился лимит ходов с четырнадцатого уровня',
      'Правила больше не выскакивают поверх сетки, которую вы запоминаете — задело 25 игр',
      '«Дворец памяти» стало понятно, во что играть: у предметов вернулись подписи, и вы связываете с местом лампу, а не «оранжевый ромб»',
      'Шахматы: доска смотрела не с той стороны, когда вы играли за чёрных — в половине позиций',
      'Судоку: «Отменить» теперь снимает и пометки, и цвет клетки',
      'Филворды растут до двухсотого уровня, у анаграмм лестницы стали вдвое длиннее',
      '«Дворец памяти»: предметы стали настоящими вещами — 56 картинок вместо цветных фигур. Лампа выглядит лампой',
      'Судоку: раскраска девятью цветами, по цвету на цифру',
      'Слуховые игры росли только до девятого-одиннадцатого уровня из пятнадцати — «Эхо псевдослов», «Мнемоника», «Близкие звуки». Теперь до пятнадцатого',
      '«Объём цифр»: режим «весь ряд разом» не выпадал ни разу — теперь он есть, а направление ответа объявляется уже после показа',
      'Внимание и счёт растут дальше: отвлекающие объекты в поиске, непредсказуемость в таблицах Шульте, переключение правила в Струпе, квадратные уравнения в слайдере',
    ],
    en: [
      'Levels stopped repeating: Digit Span had 47 identical levels, Listening Span had 51, and Dictation only grew to level seven of fifteen. Now a pause follows the display — you hold it in mind longer',
      'Mahjong and Quick Count showed 15 levels when they actually have 28 and 31 — the screen was capping the ladder',
      'Water Sort gave three stars for a game twice as long as needed. And a move limit arrives at level fourteen',
      'Rules no longer pop up over the grid you are memorising — this affected 25 games',
      'Memory Palace now makes sense: items got their names back, so you link a lamp to a place, not “an orange diamond”',
      'Chess: the board faced the wrong way when you played Black — in half the positions',
      'Sudoku: Undo now clears pencil marks and cell colour too',
      'Fillwords grow to level two hundred, and the Anagram ladders are twice as long',
      'Memory Palace: items are real objects now — 56 pictures instead of coloured shapes. A lamp looks like a lamp',
      'Sudoku: colouring with nine colours, one per digit',
      'Hearing games only grew to level nine or eleven out of fifteen — Pseudoword Echo, Mnemonics, Similar Sounds. Now they run to fifteen',
      'Digit Span: the “whole row at once” mode never came up at all — it exists now, and the recall direction is announced only after the display',
      'Attention and Counting keep growing: distractors in visual search, unpredictability in Schulte tables, rule switching in Stroop, quadratic equations in the slider',
    ],
  },
  {
    version: '2.48.0',
    date: '2026-09-06',
    ru: [
      'Сортировка тортов чинена: на тарелках не было видно ни одного куска — играть было нечем. Спасибо тому, кто написал «а где тортики?»',
      'Шахматы в режиме потока: доска смотрела не с той стороны, когда вы играли за чёрных — в половине позиций',
      'Башни переехали в «Сортировку»: ханой и лондонская теперь рядом с переливалкой и товарами, одной развилкой меньше',
      'Разделы «Слова», «Слух», «Маршруты» и «Шахматы» открываются целиком, а не одним упражнением: раньше вы заходили в раздел и видели там одну игру из семи',
      'Сортировка товаров: витрина на два-три экрана — шкаф едет, а товары не мельчают',
    ],
    en: [
      'Cake Sort is fixed: not a single slice was visible on the plates, so there was nothing to play. Thanks to whoever wrote “where are the cakes?”',
      'Chess flow mode: the board faced the wrong way when you played Black — in half the positions',
      'Towers moved into Sorting: Hanoi and Tower of London now sit next to Water Sort and Goods Sorting, one hub fewer',
      'The Words, Hearing, Routes and Chess sections now open in full instead of with a single exercise: before, you entered a section and found one game out of seven',
      'Goods Sorting: a two-to-three screen shelf — the cabinet scrolls and the goods stay large',
    ],
  },
  {
    version: '2.47.1',
    date: '2026-09-06',
    ru: [
      'Отзывы с айфона больше не теряют текст: у части людей уезжало только первое слово, а остальное пропадало — вы видели свой текст в поле и были уверены, что он ушёл',
      '«Соедини точки»: ворота — клетка, в которую ходит только своя пара. Появляются с четырнадцатого уровня и подсказывают маршрут, а не мешают',
      'Сортировка тортов: кнопки «Отменить» и «Подсказка» были слишком низкими, палец по ним промахивался',
    ],
    en: [
      'Feedback from iPhone no longer loses your text: for some people only the first word was sent and the rest vanished — you saw your full text in the field and believed it had gone through',
      'Dots Connect: gates — a cell only its own pair may enter. They appear from level fourteen and hint at the route rather than block it',
      'Cake Sort: the Undo and Hint buttons were too short, so fingers kept missing them',
    ],
  },
  {
    version: '2.47.0',
    date: '2026-09-06',
    ru: [
      'Три новые игры в развилке «Сортировка»: «Сортировка шариков», «Сортировка гаек» и «Сортировка тортов» — торты со своим кругом из шести и очередью входящих',
      'Переливалка выросла выше потолка: низкий сосуд, камни на дне и запечатанный сосуд, который открывается, когда соберёшь нужное число цветов. Раньше с четырнадцатого уровня и до сорокового расклад был один и тот же',
      '«Соедини точки»: стены и вырезанные поля, а верхние уровни перестали быть угадайкой — их можно вывести до конца, но цепочка рассуждений длиннее',
      '«Соедини точки»: новая подсказка «Открыть одну пару» — показывает путь там, где вы застряли, и оставляет остальную доску задачей',
      'Сортировка товаров: подвижные ниши, одноцветные уровни и ниша-джокер',
      '«Найди все слова»: копилка бонусных слов, перемешивание круга и корейский — плитками из чамо, а показом слоговыми блоками',
      '«Квадрат слов»: лестницы сложности не было вовсе, теперь трудность растёт числом лишних букв в банке',
      'Анаграммы: у каждого режима своя картинка, и она разная под профиль',
      'Корейская брань не фильтровалась в детских профилях — вылечено',
    ],
    en: [
      'Three new games in the Sorting hub: Ball Sort, Nut Sort and Cake Sort — cakes with their own six-slice wheel and a queue of arrivals',
      'Water Sort now grows past its old ceiling: a short vessel, stones at the bottom and a sealed vessel that unlocks once you finish enough colours. Before, levels fourteen through forty dealt the very same board',
      'Dots Connect: walls and cut-out boards, and the top levels stopped being guesswork — they can be reasoned out to the end, only the chain of deductions is longer',
      'Dots Connect: a new hint, Reveal one pair — it shows the path where you are stuck and leaves the rest of the board as a puzzle',
      'Goods Sorting: moving slots, single-colour levels and a joker slot',
      'Find All Words: a bonus-word jar, a shuffle for the letter wheel, and Korean — jamo on the tiles, syllable blocks in the readout',
      'Word Square had no difficulty ladder at all; difficulty now grows with the number of spare letters in the bank',
      'Anagrams: every mode has its own picture, and it differs by profile',
      'Korean profanity was not filtered in children profiles — fixed',
    ],
  },
  {
    version: '2.46.0',
    date: '2026-09-06',
    ru: [
      'Анаграммы: четвёртый режим — «Кроссворд». Слова из того же набора букв вписываются в сетку и пересекаются: найденная буква открывает соседнее слово',
      'Развилка «Сортировка»: «Сортировка товаров» и «Переливалка» теперь в одном месте',
      'Филворды перестали быть квадратными: поле растёт до 12×9, и вытянутые сетки идут дальше восьмого уровня — раньше с тринадцатого выдавалось одно и то же поле',
      'Сортировка товаров: появились полки на один и на четыре товара — раньше на телефоне семь ниш из девяти были тройками',
      'Переливалка: одиннадцатый уровень был легче десятого — вылечено',
      '«Найди все слова» заговорил на семи языках: добавлены немецкий, испанский, французский, итальянский и португальский',
      'Развилки «Языки», «Маршруты» и «Шахматы» открыты во всех профилях',
      'Голосовые заметки в отзывах: на части телефонов запись приходила пустой — микрофон отдавал тишину. Теперь на таких устройствах пишем в обход, звук доезжает',
    ],
    en: [
      'Anagrams: a fourth mode — Crossword. Words from the same letter set go into a grid and cross, so a found letter opens the word beside it',
      'New Sorting hub: Goods Sorting and Water Sort now live in one place',
      'Fillwords are no longer square: the field grows to 12×9 and tall grids continue past level eight — before, level thirteen onward served the very same board',
      'Goods Sorting: shelves for one and for four items — previously seven of nine niches on a phone held three',
      'Water Sort: level eleven used to be easier than level ten — fixed',
      'Find All Words now speaks seven languages: German, Spanish, French, Italian and Portuguese added',
      'The Languages, Routes and Chess hubs are open in every profile',
      'Voice notes in feedback: on some phones the recording arrived empty — the microphone returned silence. Those devices now record through a native path and the sound gets through',
    ],
  },
  {
    version: '2.45.0',
    date: '2026-09-06',
    ru: [
      'Анаграммы: третий режим — «Все слова». Из одного набора букв ищите все слова сразу, пустые клетки показывают, сколько букв в каждом',
      'Русских раскладок 739, английских 2000 — по 6–14 слов в каждой',
    ],
    en: [
      'Anagrams: a third mode — All Words. Find every word hidden in one set of letters; the empty cells show how long each one is',
      '739 Russian puzzles and 2000 English ones, 6–14 words each',
    ],
  },
  {
    version: '2.44.0',
    date: '2026-09-06',
    ru: [
      'Анаграммы: буквы теперь по кругу, и слово ведётся пальцем одним движением. Нажимать по одной по-прежнему можно',
      'Анаграммы: новый режим «Слово-квадрат» — четыре слова по краям поля из одного банка букв, углы у соседей общие. Больше 470 раскладок',
      'Шахматы: зарядка из обоих упражнений подряд, каждое со своего уровня, на 5, 10 или 15 минут',
      '«Ментальная ротация»: варианты больше не отличаются числом кубиков — раньше задание можно было решить, просто пересчитав их, не вращая',
      '«Ментальная ротация»: эталон и варианты одного цвета — раньше одна и та же фигура была покрашена в два разных',
      'Игры на память: карточка правил больше не всплывает, пока вы держите ряд в голове. Теперь она показывается до старта — исправлено в девяти играх сразу',
    ],
    en: [
      'Anagrams: the letters now sit in a circle and the word is drawn with one swipe. Tapping them one by one still works',
      'Anagrams: a new Word Square mode — four words around the board from a single letter bank, neighbours share their corners. Over 470 puzzles',
      'Chess: a warm-up running both exercises in turn, each from its own level, for 5, 10 or 15 minutes',
      'Mental Rotation: the options no longer differ in cube count — the task used to be solvable by counting instead of rotating',
      'Mental Rotation: the reference and the options share one colour — the same figure used to be painted in two',
      'Memory games: the level-rule card no longer pops up while you are holding a sequence in mind. It now appears before the round — fixed across nine games at once',
    ],
  },
  {
    version: '2.43.0',
    date: '2026-09-06',
    ru: [
      '«Детский мат»: один список вместо трёх входов. Мат с жертвой стал таким же узором, как остальные, а «Поток · 10 мин» теперь включается к чему угодно — к лестнице, к жертве, к любому узору',
      '«Детский мат»: после подхода в любом режиме есть следующий уровень. Раньше игра упиралась в карточку итога и дальше идти было некуда',
      '«Детский мат»: доска переворачивается и в отработке узора, а не только в лестнице',
      '«Одна линия»: шары стали нормального размера — раньше они закрывали собой линии графа',
      'Филворды: подсказка показывает слово целиком. Двух клеток не хватало — путей оставалось семь, и подсказка тратилась впустую',
      'Анаграммы и «Беглость речи»: выбор языка слов отдельно от языка приложения',
      'Сортировка товаров: нижний ряд полок больше не обрезается',
    ],
    en: [
      'Scholar\'s Mate: one list instead of three entry points. Sacrifice mate is now a motif like any other, and “Flow · 10 min” applies to anything — the ladder, the sacrifice, any motif',
      'Scholar\'s Mate: every mode now leads to a next level. It used to stop at a results card with nowhere to go',
      'Scholar\'s Mate: the board flips in motif drills too, not only in the ladder',
      'One Line: the balls are a sane size again — they used to cover the graph edges',
      'Word Search: a hint now reveals the whole word. Two cells left seven possible paths, so the hint was spent for nothing',
      'Anagrams and Verbal Fluency: pick the language of the words separately from the app language',
      'Goods Sort: the bottom shelf row is no longer cut off',
    ],
  },
  {
    version: '2.42.0',
    date: '2026-09-05',
    ru: [
      '«Детский мат»: звёзды снова что-то значат. Раньше три звезды доставались почти за любой подход — теперь порог по времени узнавания и растёт с уровнем',
      'Экран, оставленный открытым, больше не считается сыгранным подходом и не понижает уровень',
      'После ошибки видно не только верный ход, но и чем наказали ваш: «верно было Qe7 · Qxf7#»',
      'Подсказка защиты больше не советует ход, после которого фигуру просто съедают',
      'На итоге вместо личного рекорда — ваша обычная скорость за последние подходы: рекорд по одному подходу это чаще везение, чем рост',
    ],
    en: [
      'Scholar\'s Mate: the stars mean something again. Three stars used to come with almost any run — the threshold is now recognition time and it grows with the level',
      'A screen left open no longer counts as a played run and no longer lowers your level',
      'After a mistake you see not only the right move but what punished yours: “Qe7 was right · Qxf7#”',
      'The defence hint no longer suggests a move that simply drops a piece',
      'The results screen shows your usual speed over recent runs instead of a personal best: a best from a single run is luck more often than progress',
    ],
  },
  {
    version: '2.41.0',
    date: '2026-09-05',
    ru: [
      '«Детский мат»: выпадающий список из 19 матов — арабский, удушающий, эполетный, Бодена, оперный и другие. Выбираешь один и отрабатываешь только его, по 1200 позиций на каждый',
      '«Охват памяти»: новый способ подачи — весь ряд цифр показывается разом, а не по одной. Это другая память: последовательный показ проговаривается про себя, а ряд целиком считывается глазами',
      'В режиме «Поток» видно, сколько осталось времени, а не номер позиции',
    ],
    en: [
      'Scholar\'s Mate: a dropdown of 19 mates — Arabian, smothered, epaulette, Boden\'s, opera and more. Pick one and drill only that, 1200 positions each',
      'Digit Span: a new way to present the row — all digits at once instead of one by one. It is a different memory: a sequence gets rehearsed silently, a whole row is read by eye',
      'Flow mode now shows the time left rather than the position number',
    ],
  },
  {
    version: '2.40.0',
    date: '2026-09-05',
    ru: [
      '«Детский мат»: узоров теперь семь, а не один. К детскому мату по ходу лестницы добавляются ферзь при коне, мат слоном, удушающий, мат дурака — и каждый назван на экране',
      'Весь подход идёт за одну сторону: доска больше не показывает чёрную позицию с белой стороны',
      'Два новых режима: «Поток» — 10 минут позиций подряд без перерывов, и «Мат с жертвой» — доступен сразу, а не с двадцать девятого уровня. И жертва доигрывается до мата, а не засчитывается первым ходом',
      'На итоге видна медиана времени и личный рекорд по уровню',
      'Гимнастика для глаз: спираль, волна и пульсирующая точка для перефокусировки, плюс вибрация в начале, на смене упражнения и в конце',
      '«Доска в уме»: чёрные фигуры больше не сливаются с тёмной плашкой выбора',
    ],
    en: [
      'Scholar\'s Mate: seven patterns instead of one. As you climb, queen-with-knight, bishop mate, smothered mate and fool\'s mate join in — and each is named on screen',
      'A whole run is played from one side: the board no longer shows a black position from White\'s point of view',
      'Two new modes: Flow — 10 minutes of positions with no breaks, and Mate with a Sacrifice — available from the start instead of level 29. And the sacrifice is now played out to mate rather than counted on the first move',
      'The results screen shows your median time and your personal best for the level',
      'Eye gym: a spiral, a wave and a pulsing dot for refocusing, plus haptics at the start, at each change of exercise and at the end',
      'Board in Mind: black pieces no longer blend into the dark selection plaque',
    ],
  },
  {
    version: '2.39.0',
    date: '2026-09-05',
    ru: [
      'Новое упражнение «Детский мат»: заученный узор на скорость. Поставить мат в один ход, защититься, увидеть угрозу — а на верхних ступенях мат с ЖЕРТВОЙ в два-три хода. Время на позицию падает с 20 секунд до 4',
      'Развилка «Шахматы»: «Доска в уме» и «Детский мат» теперь одним входом',
      'Маджонг: тупик, из которого не было выхода, встречался на каждой четвёртой партии сорокового уровня. Теперь есть честный выход и пересдача уровня, а глубина слоёв видна на всех плитках, а не только на свободных',
      '«Дворец памяти» помещается в экран: предмет и место, которые надо совместить, видны одновременно',
      'Голосовые отзывы: если микрофон записал тишину, приложение больше не говорит «спасибо» — оно предупреждает и предлагает написать текстом',
    ],
    en: [
      'New exercise, Scholar\'s Mate: a memorised pattern against the clock. Mate in one, defend, spot the threat — and on the top rungs, mate with a SACRIFICE in two or three moves. Time per position drops from 20 seconds to 4',
      'Chess hub: Board in Mind and Scholar\'s Mate now share one entrance',
      'Mahjong: a dead end with no way out hit one game in four on level 40. There is now an honest exit and a level redeal, and layer depth is visible on every tile, not just the free ones',
      'Memory Palace fits the screen: the item and the place you need to pair are visible at the same time',
      'Voice feedback: if the microphone recorded silence, the app no longer says thank you — it warns you and offers to type instead',
    ],
  },
  {
    version: '2.38.3',
    date: '2026-09-05',
    ru: ['«Пробирки»: кнопка «Заново» возвращает ту же доску, а не раздаёт новую — застрявший уровень теперь можно переиграть'],
    en: ['Test Tubes: Restart brings back the same board instead of dealing a new one — you can finally retry the level you got stuck on'],
  },
  {
    version: '2.38.2',
    date: '2026-09-05',
    ru: ['Кубики в играх на память перерисованы теми же девятью фактурами, что и шарики: стекло, мех, хром, желе, неон, камень, лёд. Выбор общий — материал выбираете один раз, форму задаёт игра'],
    en: ['Blocks in the memory games are redrawn with the same nine textures as the balls: glass, fur, chrome, jelly, neon, stone, ice. The choice is shared — pick the material once, the game picks the shape'],
  },
  {
    version: '2.38.1',
    date: '2026-09-05',
    ru: [
      'Между уровнями больше не выскакивает экран с правилами — плашка «уровень пройден» теперь закрывает его целиком',
      '«Соедини точки»: решил доску — прошёл уровень, сколько бы попыток ни ушло. Аккуратность считается звёздами',
      'Заголовок игры больше не прячется под аватаром питомца и кнопкой «Правила» — поправлено на 45 экранах',
      '«Ритм и высота»: звук наконец звучит на телефоне — он будится прямо в нажатии «Начать»',
    ],
    en: [
      'The rules screen no longer pops up between levels — the level-cleared card now covers it fully',
      'Dots Connect: solve the board and the level is cleared, however many tries it took. Neatness counts as stars',
      'The game title no longer hides under the pet avatar and the Rules button — fixed on 45 screens',
      'Rhythm & Pitch: sound finally plays on the phone — it is woken inside the Start tap itself',
    ],
  },
  {
    version: '2.38.0',
    date: '2026-09-05',
    ru: [
      'Синапс 2: у кота теперь 32 состояния вместо семи — зевает, чешется, гоняется за хвостом, чихает, потягивается, оглядывается; спит в семи разных позах, а не только клубком',
      'Забота меняет вид: не кормите — отощает, кормите каждый день — располнеет, не моете — запачкается, забросите — загрустит и побледнеет. Когда всё в порядке — показывает, насколько вырос',
      'Рост больше не подменяет кота роботом: он взрослеет сам, от котёнка до взрослого кота. Робот и Созвездие остаются в выборе на экране питомца',
      'Шарики в играх перерисованы: девять фактур — глянец, стекло, мех, матовые, хром, желе, неон, камень, мыльный пузырь. Выбор в «Одной линии» и «Трекере объектов»',
      'Маджонг: под символом теперь костяная плашка вместо плоского прямоугольника',
    ],
    en: [
      'Synapse 2: the cat now has 32 states instead of seven — yawns, scratches, chases its tail, sneezes, stretches, looks around; sleeps in seven different poses, not just curled up',
      'Care changes how it looks: skip meals and it gets thin, feed it daily and it gets round, never wash it and it gets dirty, neglect it and it turns sad and pale. When all is well it shows how much it has grown',
      'Growth no longer swaps the cat for a robot: it grows up on its own, from kitten to adult cat. Robot and Constellation remain as manual choices',
      'Game balls redrawn: nine textures — glossy, glass, fluffy, matte, chrome, jelly, neon, stone, soap bubble. Choose in One Line and Object Tracker',
      'Mahjong: an ivory tile under the symbol instead of a flat rectangle',
    ],
  },
  {
    version: '2.37.54',
    date: '2026-09-05',
    ru: ['Маджонг: этажи снова видно — верхние плитки светлее и меньше, нижние темнее, стопка читается глазами'],
    en: ['Mahjong: the layers read again — upper tiles are lighter and smaller, lower ones darker, the stack is visible'],
  },
  {
    version: '2.37.53',
    date: '2026-09-05',
    ru: ['«Пробирки» перерисованы: настоящее стекло, блики поверх жидкости, крупнее на просторном экране'],
    en: ['Test Tubes redrawn: real glass, highlights over the liquid, larger on roomy screens'],
  },
  {
    version: '2.37.52',
    date: '2026-09-05',
    ru: ['Новая игра «Пробирки» в хабе «Башни»: переливай цвета, пока в каждой пробирке не останется один'],
    en: ['New game “Test Tubes” in the Towers hub: pour the colours until each tube holds just one'],
  },
  {
    version: '2.37.51',
    date: '2026-09-05',
    ru: ['«Охват памяти»: матрица, кубики Корси и обратный порядок — теперь одна карточка «Позиции» с выбором режима'],
    en: ['Memory Span: matrix, Corsi blocks and reverse order are now one card, “Positions”, with a mode picker'],
  },
  {
    version: '2.37.50',
    date: '2026-09-05',
    ru: ['«Конфликт внимания»: десять карточек свёрнуты в пять — родственные парадигмы стали режимами внутри одной игры'],
    en: ['Attention Conflict: ten cards folded into five — related paradigms are now modes inside one game'],
  },
  {
    version: '2.37.49',
    date: '2026-09-05',
    ru: ['Питомец больше не пропадает со скриншота в отчёте об ошибке — кадры облика теперь берутся в свой origin'],
    en: ['The pet no longer vanishes from bug-report screenshots — skin frames are now pulled into our own origin'],
  },
  {
    version: '2.37.48',
    date: '2026-09-04',
    ru: ['Починена сборка: новая развилка «Торможение» не была вписана в аудит, и релиз не публиковался'],
    en: ['Build fixed: the new Response-inhibition hub was missing from the audit, so the release would not publish'],
  },
  {
    version: '2.37.47',
    date: '2026-09-04',
    ru: [
      'Питомец правда жуёт угощение и правда празднует рекорд — у этих состояний появились свои кадры',
    ],
    en: [
      'The pet really chews its treat and really celebrates a record — both states now have their own frames',
    ],
  },
  {
    version: '2.37.46',
    date: '2026-09-04',
    ru: [
      'Питомца теперь видно, как кормят: лакомство подлетает ему в рот и исчезает',
      'Живые записи слов добавились для испанского и португальского — 988 записей на пяти языках',
    ],
    en: [
      'Feeding the pet is now visible: a treat flies to its mouth and disappears',
      'Real human recordings added for Spanish and Portuguese — 988 samples across five languages',
    ],
  },
  {
    version: '2.37.45',
    date: '2026-09-04',
    ru: ['«Рекомендуем сегодня» учитывает разбор последней зарядки: если навык просел, назавтра предложит упражнение именно из него'],
    en: ['Today’s picks now use your last warm-up breakdown: if a skill dipped, tomorrow you get an exercise from exactly that skill'],
  },
  {
    version: '2.37.44',
    date: '2026-09-04',
    ru: ['N-back: буквы в слуховом потоке читает живой человек, а не системный голос'],
    en: ['N-back: the letters in the audio stream are now read by a real person, not the system voice'],
  },
  {
    version: '2.37.43',
    date: '2026-09-04',
    ru: [
      'Новая развилка «Торможение»: удержать руку, когда она уже пошла. «Конфликт внимания» разгрузился с двенадцати проб до десяти',
      'Виджет отзывов переспрашивает, если сообщение похоже на обрывок диктовки — половина ленты состояла из «I» и «The»',
    ],
    en: [
      'New hub «Response inhibition»: hold your hand back once it has started. Attention Conflict is down from twelve paradigms to ten',
      'The feedback widget now asks again when a message looks like a cut-off dictation — half the queue was «I» and «The»',
    ],
  },
  {
    version: '2.37.42',
    date: '2026-09-04',
    ru: ['Экран игры перестал вести себя как веб-страница: быстрые касания в играх на реакцию больше не увеличивают её и не сдвигают'],
    en: ['Game screens no longer behave like a web page: fast taps in reaction games can no longer zoom or shift them'],
  },
  {
    version: '2.37.41',
    date: '2026-09-04',
    ru: ['Судоку: подсказка перестала двоиться — счётчик уехал на саму кнопку, а шапка разжалась на одну капсулу'],
    en: ['Sudoku: the hint no longer appears twice — the counter moved onto the button itself, freeing up the header'],
  },
  {
    version: '2.37.40',
    date: '2026-09-04',
    ru: ['Итог зарядки говорит, где сегодня вышло лучше обычного и где просело — по навыкам, а не голыми очками. Свёрнуто: раскрывается касанием'],
    en: ['The warm-up summary now says where you beat your usual and where you dipped — by skill, not raw points. Collapsed by default, one tap to open'],
  },
  {
    version: '2.37.39',
    date: '2026-09-04',
    ru: ['«Пауза» переведена целиком: указания к телу теперь звучат на своём языке на всех двенадцати, а не только заголовки программ'],
    en: ['Pause is fully translated: the body cues now speak your language in all twelve, not just the programme titles'],
  },
  {
    version: '2.37.38',
    date: '2026-09-04',
    ru: ['Судоку: лестница выросла с 80 до 92 уровней — двенадцать готовых ступеней комбо-пояса были недоступны из игры'],
    en: ['Sudoku: the ladder now runs to 92 levels instead of 80 — twelve finished combo-belt steps were unreachable'],
  },
  {
    version: '2.37.37',
    date: '2026-09-04',
    ru: ['Сборки для iPhone снова доезжают до TestFlight: параллельные выпуски отзывали подпись друг у друга'],
    en: ['iPhone builds reach TestFlight again: parallel releases were revoking each other\u2019s signing certificate'],
  },
  {
    version: '2.37.36',
    date: '2026-09-04',
    ru: [
      '«Доска в уме»: спрашиваемая клетка теперь залита цветом, а её имя написано крупно — не приходится выискивать тонкую рамку',
      'Судоку: подсветку строки и столбца можно выключить в настройках',
    ],
    en: [
      'Board in Mind: the asked square is filled with colour and its name is printed large — no more hunting for a thin outline',
      'Sudoku: the row and column highlight can now be switched off in settings',
    ],
  },
  {
    version: '2.37.35',
    date: '2026-09-04',
    ru: [
      'Одиночки разошлись по развилкам: N-back в «Объём памяти», «Навигатор» в «Зрительную память», Story Recall в «Слова»',
      '«Гимнастика глаз» вернулась карточкой в сетку — раньше до неё можно было дойти только через «Паузу»',
    ],
    en: [
      'Stragglers moved into hubs: N-back into Memory Span, Navigator into Visual Memory, Story Recall into Words',
      'Eye Gym is back as its own card — before, the only way in was through Pause',
    ],
  },
  {
    version: '2.37.34',
    date: '2026-09-04',
    ru: [
      'Развилки открыты всем профилям: каталог стал короче, а упражнения — на месте, внутри своей развилки',
      'Внутри развилки видно только то, что открыто твоему профилю',
      'Питомец в шапке стал заметно крупнее',
    ],
    en: [
      'Hubs are now open to every profile: a shorter catalogue with the same exercises, grouped inside',
      'A hub shows only the exercises your profile has access to',
      'The pet in the header is noticeably bigger',
    ],
  },
  {
    version: '2.37.33',
    date: '2026-09-04',
    ru: [
      'Слова в аудио-упражнениях читают живые люди, а не машина: 632 записи носителей на русском, немецком и английском',
      'Кто именно читает — на экране «Источники»: имена чтецов и лицензии',
    ],
    en: [
      'Words in audio exercises are now read by real people, not a machine: 632 native-speaker recordings in Russian, German and English',
      'Who reads them is listed on the Sources screen, with names and licences',
    ],
  },
  {
    version: '2.37.32',
    date: '2026-09-04',
    ru: ['Выход жестом от левого края и «Математическая шкала» без подтверждений — доехали до магазинов'],
    en: ['Edge-swipe exit and the confirm-free Math Slider have finally shipped'],
  },
  {
    version: '2.37.31',
    date: '2026-09-04',
    ru: ['Выход жестом от левого края и «Математическая шкала» без подтверждений — доехали до сборки: два новых гейта роняли проверку типов'],
    en: ['Edge-swipe exit and the confirm-free Math Slider now actually ship — two new gates were breaking the typecheck'],
  },
  {
    version: '2.37.30',
    date: '2026-09-04',
    ru: ['Из любого упражнения теперь можно выйти жестом от левого края экрана — не тянуться к кнопке в дальнем углу'],
    en: ['Swipe in from the left edge to leave any exercise — no more reaching for the far corner button'],
  },
  {
    version: '2.37.29',
    date: '2026-09-04',
    ru: [
      '«Математическая шкала»: выбранное число стоит над шкалой, рядом с примером — палец его больше не закрывает',
      'Подтверждать оценку не нужно: отпусти ползунок, и через три секунды тишины ответ засчитается сам',
    ],
    en: [
      'Math Slider: your estimate now sits above the scale next to the expression — your finger no longer covers it',
      'No confirm tap: let go of the marker and after three seconds of stillness the answer is recorded',
    ],
  },
  {
    version: '2.37.28',
    date: '2026-09-04',
    ru: ['«Операционный охват» переехал из «Объёма памяти» в «Счёт» — там, где ведётся счёт'],
    en: ['Operation Span moved from Memory Span to Counting — where the arithmetic lives'],
  },
  {
    version: '2.37.27',
    date: '2026-09-04',
    ru: ['«Трекер объектов»: последний выбранный шар засчитывает раунд сам — отдельной кнопки подтверждения больше нет'],
    en: ['Object Tracker: the last ball you pick ends the round by itself — no separate confirm button'],
  },
  {
    version: '2.37.26',
    date: '2026-09-04',
    ru: ['Слова в «Слуховом охвате», «Минимальных парах» и «Диктанте» звучат живой записью, а не машинным голосом — 1438 записей на семи языках'],
    en: ['Words in Listening Span, Minimal Pairs and Dictation now play as real recordings instead of the machine voice — 1438 samples across seven languages'],
  },
  {
    version: '2.37.25',
    date: '2026-09-04',
    ru: [
      '«Гибкость» теперь про то, чтобы не залипать на признаке: закономерности, тройка признаков, символ-цифра',
      '«Переключение задач» и Висконсинский тест переехали в «Конфликт внимания», «Следопыт» — в «Маршруты»',
    ],
    en: [
      'Flexibility is now about not getting stuck on a feature: patterns, set, symbol-digit',
      'The Switching Task and the Wisconsin test moved to Attention Conflict, Trail Making to Routes',
    ],
  },
  {
    version: '2.37.24',
    date: '2026-09-04',
    ru: ['Новая развилка «Маршруты»: «Точки» и «Одна линия» — обе про путь, который обязан покрыть всё'],
    en: ['New “Routes” hub: Dots and One Line — both about a path that must cover everything'],
  },
  {
    version: '2.37.23',
    date: '2026-09-04',
    ru: ['«Три сети внимания» и «Устойчивое внимание» переехали в развилку «Конфликт внимания»'],
    en: ['Attention Network Test and Continuous Performance Test moved into the “Attention Conflict” hub'],
  },
  {
    version: '2.37.22',
    date: '2026-09-04',
    ru: ['Маджонг больше не «перескакивает» уровень: пока карточка итога на экране, в шапке стоит пройденный'],
    en: ['Mahjong no longer seems to skip a level: while the result card is up, the header shows the level you cleared'],
  },
  {
    version: '2.37.21',
    date: '2026-09-04',
    ru: [
      '«Ритм и высота» снова звучит на телефоне',
      'В ханойской башне диск больше не пропадает при перетаскивании',
      '«Сортировка товаров» говорит, за что засчитан уровень, если цель была не «убрать всё»',
    ],
    en: [
      'Rhythm & Pitch plays sound on the phone again',
      'In the Tower of Hanoi the disc no longer vanishes while dragging',
      'Goods Sort now says why a level counted when the goal was not “clear everything”',
    ],
  },
  {
    version: '2.37.20',
    date: '2026-09-04',
    ru: [
      'Охват памяти на слух, при чтении и со счётом переехали в развилку «Объём памяти»',
      'Слова в аудио-упражнениях зазвучат живой записью вместо машинного голоса — по мере готовности корпуса',
    ],
    en: [
      'Listening, reading and operation span moved into the “Memory Span” hub',
      'Words in audio exercises will play as real recordings instead of the machine voice, as the corpus fills in',
    ],
  },
  {
    version: '2.37.19',
    date: '2026-09-04',
    ru: [
      'Новая развилка «Башни»: ханойская башня и башня Лондона теперь рядом — обе про план на несколько ходов вперёд',
    ],
    en: [
      'New “Towers” hub: the Tower of Hanoi and the Tower of London side by side — both about planning moves ahead',
    ],
  },
  {
    version: '2.37.18',
    date: '2026-09-04',
    ru: [
      'На карточке-развилке появился значок с числом упражнений внутри — видно сразу, что это меню, а не игра',
      'В каждой категории развилки идут первыми, потом отдельные упражнения',
    ],
    en: [
      'Hub cards now carry a badge with the number of exercises inside — you see at once it is a menu, not a game',
      'In every category hubs come first, then the standalone exercises',
    ],
  },
  {
    version: '2.37.17',
    date: '2026-09-04',
    ru: [
      'Новое упражнение «Диктант»: фраза звучит, вы печатаете её целиком — опечатка не пускает дальше',
      'На итоге видно знаки в минуту, точность и слабые клавиши',
    ],
    en: [
      'New exercise “Dictation”: the phrase is read out and you type it in full — a typo blocks the way',
      'The result shows characters per minute, accuracy and your weak keys',
    ],
  },
  {
    version: '2.37.16',
    date: '2026-09-04',
    ru: [
      'Каталог собрался в развилки: Счёт, Слова, Слух, Поиск глазами, Гибкость, Решения под риском, Зрительная память, Мнемотехники и Языки',
      'Пока это предпросмотр в профиле НЗТ-48 — в остальных профилях каталог прежний',
    ],
    en: [
      'The catalogue folded into hubs: Counting, Words, Hearing, Visual Search, Flexibility, Decisions Under Risk, Visual Memory, Mnemonics and Languages',
      'For now it is a preview in the NZT-48 profile — other profiles keep the catalogue as it was',
    ],
  },
  {
    version: '2.37.15',
    date: '2026-09-04',
    ru: [
      '«Торможение» и «Мишени» переехали внутрь «Конфликта внимания» — каталог короче, а упражнения на месте',
      'Трекер объектов: движение снова идёт само, пошаговый режим стал галочкой в настройке',
    ],
    en: [
      'Inhibition and Targets moved inside Attention Conflict — a shorter catalogue, same exercises',
      'Object tracker: motion runs on its own again; the step-by-step mode is now a checkbox',
    ],
  },
  {
    version: '2.37.14',
    date: '2026-09-04',
    ru: [
      '«Доска в уме»: после ответа фишка переворачивается в настоящую фигуру — сразу видно, попал или промахнулся',
      'Словарь: новый режим «Печатать» — набираете перевод целиком, опечатка не пускает дальше (нужна настоящая клавиатура)',
    ],
    en: [
      'Blind board: after your answer the token flips into the real piece — you see at once whether you were right',
      'Vocabulary: new “Type it” mode — type the translation in full, a typo blocks the way (needs a real keyboard)',
    ],
  },
  {
    version: '2.37.13',
    date: '2026-09-04',
    ru: [
      'Новое упражнение «Тоны китайского»: слышите слог — определяете тон, дальше выбираете слог целиком',
    ],
    en: [
      'New exercise “Chinese Tones”: hear a syllable, name its tone, then pick the whole syllable',
    ],
  },
  {
    version: '2.37.12',
    date: '2026-09-04',
    ru: [
      'У китайских слов появились пиньинь и тоны — 189 слов словаря',
      '«Минимальные пары» заговорили по-китайски: 13 пар на zh/z, ch/c, sh/s и -n/-ng, с пиньинем на кнопке',
      'Новый экран «Источники» в настройках: откуда взяты данные и картинки и на каких условиях',
    ],
    en: [
      'Chinese words now have pinyin and tones — 189 words in the dictionary',
      'Minimal Pairs now speaks Chinese: 13 pairs for zh/z, ch/c, sh/s and -n/-ng, with pinyin on the button',
      'New “Sources” screen in settings: where the data and artwork come from and under what terms',
    ],
  },
  {
    version: '2.37.10',
    date: '2026-09-04',
    ru: [
      'Шапка игры: под счётчиками пропали пустые белые коробки — теперь это один ряд пилюль, а не два',
    ],
    en: [
      'Game header: the empty white boxes under the counters are gone — one row of pills instead of two',
    ],
  },
  {
    version: '2.37.9',
    date: '2026-09-04',
    ru: [
      'Голосовая заметка показывает уровень и на телефонах со старым браузером: видно сразу, слышно вас или нет',
      'Если микрофон отдаёт тишину, приложение говорит об этом во время записи, а не молчит до отправки',
    ],
    en: [
      'Voice notes now show the level on phones with an old browser: you can see at once whether you are heard',
      'If the microphone returns silence, the app says so while recording instead of staying quiet until you send',
    ],
  },
  {
    version: '2.37.7',
    date: '2026-09-04',
    ru: [
      'Судоку: цветные группы больше не пляшут — раньше подсветка строки стирала их цвет, и при каждом нажатии раскраска будто переезжала',
      'Подсветка строки и столбца в судоку стала видимой в светлой теме — до этого она не рисовала ничего',
      'Подсказка дня ведёт туда, где вы пока слабее всего',
    ],
    en: [
      'Sudoku: coloured groups no longer jump around — row highlighting used to erase their colour on every tap',
      'Row and column highlighting in sudoku is now visible in the light theme — before it drew nothing',
      'The daily hint now points to your weakest area',
    ],
  },
  {
    version: '2.37.6',
    date: '2026-09-03',
    ru: [
      'Рекорд теперь у каждого упражнения: на итоге видно свой лучший уровень и лучший среди игроков',
      'Питомец перестал просвечивать, морда больше не обрезается криво',
      'Нажатие на питомца в углу открывает его экран — с любого экрана игры',
      '«Цель дня» спрашивает одной строкой: форма разворачивается, когда её открывают',
    ],
    en: [
      'Every exercise now has a record: the result screen shows your best level and the best among players',
      'The pet is no longer see-through, and its face is not cropped off-centre',
      'Tapping the pet in the corner opens its screen from any game screen',
      'Day goal asks in one line: the form expands when you open it',
    ],
  },
  {
    version: '2.37.5',
    date: '2026-09-03',
    ru: [
      '«Доска в уме»: настоящие шахматные фигуры вместо символов шрифта и светлая классическая доска',
      'Подписи полей a–h и 1–8 теперь по краям доски, а не мелким шрифтом в углах клеток',
      'Счётчики в шапке одного цвета во всех упражнениях: ошибки красные, верные зелёные, очки и серия тёплые',
    ],
    en: [
      'Blind Board: real chess pieces instead of font symbols, and a light classic board',
      'a–h and 1–8 labels now run along the edges of the board instead of tiny corner marks',
      'Header counters share one colour scheme across all exercises: errors red, correct green, points and streak warm',
    ],
  },
  {
    version: '2.37.4',
    date: '2026-09-03',
    ru: [
      'Питомец теперь на каждом экране игры — и в настройке, и в партии, рядом с кнопкой правил',
      '«Доска в уме»: можно включить пустую доску и подписи полей a–h, 1–8, пока учитесь ориентироваться',
      'Блок «Сегодня» больше не растёт без предела: три игры и переход в статистику по нажатию',
      'У ряда с зарядкой и практиками появился заголовок',
    ],
    en: [
      'The pet is now on every game screen — setup and play alike, next to the rules button',
      'Blind Board: you can turn on an empty board and a–h, 1–8 labels while you learn the coordinates',
      'The Today block no longer grows without limit: three games and a tap to open statistics',
      'The warm-up and practices row got a heading',
    ],
  },
  {
    version: '2.37.3',
    date: '2026-09-03',
    ru: [
      'Питомец на своём экране снова виден: портрет схлопывался в ноль и его не было вовсе',
      'Облики питомца теперь обновляются сами — без ожидания новой версии приложения',
      '«Пропущенное слово»: фраз стало 40 на язык вместо 16, и подряд они больше не повторяются',
    ],
    en: [
      'The pet is visible on its own screen again: the portrait collapsed to zero and simply was not there',
      'Pet looks now update on their own — no waiting for a new app version',
      'Missing Word: 40 phrases per language instead of 16, and no more repeats in a row',
    ],
  },
  {
    version: '2.37.2',
    date: '2026-09-03',
    ru: [
      'Питомец встал вплотную к кнопке правил — раньше между ними вклинивалась кнопка самой игры',
    ],
    en: [
      'The pet now sits right next to the rules button — a game button used to wedge between them',
    ],
  },
  {
    version: '2.37.1',
    date: '2026-09-03',
    ru: [
      'Питомец вернулся на экран: в 2.37.0 он оказался под кнопкой правил и был не виден вовсе',
      '«Дворец памяти»: предметы и места теперь помещаются вместе — не надо бегать вверх-вниз, чтобы их сопоставить',
      'Там же добавлена строка о том, ЗАЧЕМ игра: раньше объясняли только, что нажимать',
    ],
    en: [
      'The pet is back on screen: in 2.37.0 it ended up under the rules button and was invisible',
      'Memory Palace: items and places now fit together — no more scrolling up and down to match them',
      'And a line about WHY the game exists: before, only the mechanics were explained',
    ],
  },
  {
    version: '2.37.0',
    date: '2026-09-03',
    ru: [
      'Питомец переехал к кнопке правил и больше не кочует по экрану — он на одном месте и в настройке игры, и в самой игре',
      'В значке видно морду крупным планом: раньше фигурка целиком давала голову размером с пятнышко',
      'Верхний ряд счётчиков перестал дёргаться — цифры больше не меняют ширину пилюли',
      'Громкость звука теперь ползунком, а не только включить-выключить',
    ],
    en: [
      'The pet moved next to the rules button and stopped wandering — same spot in game setup and in the game itself',
      'Its badge now shows a close-up of the face: the full figure made the head a tiny dot',
      'The counter row stopped jumping — digits no longer change the pill width',
      'Sound volume is a slider now, not just on/off',
    ],
  },
  {
    version: '2.36.0',
    date: '2026-09-03',
    ru: [
      'Коллекция: сундук теперь открывается — двенадцать полок, у каждой имя и цена. Видно, что уже собрано и что впереди',
      'После взятого уровня можно крутить колесо: ×1.5, ×2 или ×3 к заработанным звёздам. Рекламы в нём нет',
      '«Сортировка товаров» появилась в стартовом наборе, и товары стали крупнее: одна ниша на четыре больше не ужимает весь шкаф',
      '«Доска в уме»: вопрос называет клетку прямо — «что стоит на g8?», а не «на подсвеченной»',
      'С экрана выбора первой игры теперь есть выход, и служебные кнопки в играх перестали вылезать за край',
    ],
    en: [
      'Collection: the chest opens now — twelve shelves, each with a name and a price. You see what you have and what is ahead',
      'After a cleared level you can spin the wheel: ×1.5, ×2 or ×3 on the stars you earned. No ads in it',
      'Goods Sort joined the starter set, and the goods got bigger: one four-slot niche no longer shrinks the whole shelf',
      'Board in Mind: the question names the square — “what is on g8?” instead of “on the highlighted square”',
      'The first-game picker now has a way out, and in-game buttons stopped running off the edge',
    ],
  },
  {
    version: '2.35.0',
    date: '2026-09-03',
    ru: [
      '«Поворот фигур»: после ошибки игра больше не встаёт — кнопка «дальше» переехала в нижний ряд, откуда она не может уехать за край экрана',
      'Маджонг: слои перестали обманывать. Плитка теперь выглядит доступной ровно тогда, когда она доступна на самом деле',
      'Открывается по уровням: подсказка со 2-го, отмена хода с 3-го, наряды питомца с 8-го. Запертая кнопка не прячется — на ней видно, когда откроется',
      'Сундук коллекции: у игры появилась дальняя цель, которая видна с главной',
    ],
    en: [
      'Mental rotation: the game no longer stalls after a mistake — the “next” button moved to the bottom row, where it cannot slide off screen',
      'Mahjong: layers stopped lying. A tile now looks available exactly when it actually is',
      'Unlocks by level: hints from level 2, undo from 3, pet outfits from 8. A locked button is not hidden — it shows when it opens',
      'Collection chest: a long-term goal that is visible from the home screen',
    ],
  },
  {
    version: '2.34.5',
    date: '2026-09-03',
    ru: [
      'Счётчики в шапке теперь правильно читаются вслух: подпись стоит на самой кнопке',
      'После взятого уровня видно, сколько звёзд стало в копилке, а не только сколько начислено',
    ],
    en: [
      'Header counters are announced correctly by screen readers now',
      'After a cleared level you see the new star balance, not just what was earned',
    ],
  },
  {
    version: '2.34.4',
    date: '2026-09-03',
    ru: [
      'Судоку: границы клеток перестали пропадать и «гулять» — теперь линия ровно в один пиксель, а границы блоков ещё и другого цвета',
      '«Поворот фигур»: варианты ответа встали по центру экрана, а после ошибки до кнопки «дальше» можно дотянуться',
      '«Слежение за объектом»: в щадящем режиме после каждого шага виден след — откуда объект пришёл',
      '«Доска в уме»: фигуры крупнее',
      '«Соедини цепочку»: на поле написано, что линии могут пересекаться',
      'Фрактальная судоку: объяснение красной цифры показывается каждый раз, а не один раз за партию',
    ],
    en: [
      'Sudoku: cell borders stopped vanishing and wandering — the line is exactly one pixel now, and block borders differ in colour too',
      'Mental rotation: the answer options are centred, and the “next” button is reachable after a mistake',
      'Object tracking: in reduced-motion mode each step now leaves a trail showing where the object came from',
      'Blindfold board: bigger pieces',
      'Trail making: the field now says lines may cross',
      'Fractal sudoku: the red-digit explanation shows every time, not once per game',
    ],
  },
  {
    version: '2.34.3',
    date: '2026-09-03',
    ru: [
      'Счётчики в шапке больше не прячутся и не прыгают: вместо слов — значки, время короткое (4:55 вместо 295.3с)',
      'Нажми на любой счётчик — всплывёт, что это за число',
    ],
    en: [
      'Header counters no longer hide or jump: icons instead of words, short time (4:55 instead of 295.3s)',
      'Tap any counter to see what the number means',
    ],
  },
  {
    version: '2.34.2',
    date: '2026-09-02',
    ru: [
      'Техническая версия: приложение выходит на iPhone — на пользователя ничего не влияет',
    ],
    en: [
      'Technical release: the iPhone build now ships — nothing changes for you',
    ],
  },
  {
    version: '2.34.1',
    date: '2026-09-02',
    ru: [
      'Техническая версия: починена выкладка сборки для iPhone — на пользователя ничего не влияет',
    ],
    en: [
      'Technical release: fixed the iPhone build upload — nothing changes for you',
    ],
  },
  {
    version: '2.34.0',
    date: '2026-09-02',
    ru: [
      'Экран больше не ездит под пальцем: в играх, где нужно вести линию или тащить предмет, страница пыталась прокручиваться одновременно с ходом',
      'Верхняя и нижняя панели перестали вылезать за край на узких телефонах — счёт, «Правила» и «Перемешать» больше не срезаются',
      'Маджонг: ряды не прыгают при снятии пары у края доски',
      'Сортировка товаров: перетаскивание доводит ход до конца, а полка при сборке тройки светится золотом вместо белой вспышки',
      'Шкаф выглядит цельным: сплошные участки стали деревом, а не пустыми плитками',
      '«Прикидка на числовой прямой»: выбранное число подняли над ползунком — раньше его закрывал палец',
      '«Ритм и высота»: кнопку «Тап» видно заранее, а без замера задержки теперь можно просто начать игру',
      '«Одна линия»: фигуры перестали быть вариациями одного четырёхугольника',
      'Кнопка «Начать» теперь всегда внизу экрана — не нужно каждый раз мотать настройку до конца',
      'Новая иконка приложения на всех пяти платформах',
    ],
    en: [
      'The screen no longer scrolls under your finger while you drag or draw a line',
      'Top and bottom bars stopped running off the edge on narrow phones',
      'Mahjong: rows no longer jump when you clear a pair at the edge of the board',
      'Goods sort: dragging now completes the move, and a matched shelf glows gold instead of flashing white',
      'The cabinet looks solid: filled sections are wood now, not blank tiles',
      'Number-line estimation: the chosen value moved above the slider, out from under your finger',
      'Rhythm and pitch: the Tap button is visible up front, and you can start without the latency check',
      'One line: figures are no longer variations of a single quadrilateral',
      'The Start button now sits at the bottom of the screen — no more scrolling to the end every time',
      'New app icon on all five platforms',
    ],
  },
  {
    version: '2.33.0',
    date: '2026-09-02',
    ru: [
      'Приложение вышло на iPhone: с этой версии сборка идёт сразу на пять платформ — Android, iPhone, Mac, Windows и Linux',
      'В «Сортировке товаров» замок покрывается трещинами по мере отсчёта — видно, что он вот-вот откроется',
      'Подсказка теперь светится, а не просто обведена рамкой — её видно боковым зрением',
      'Уровень заканчивается разбором сцены: полки разъезжаются, и только потом приходит итог',
    ],
    en: [
      'The app is on iPhone now: from this version every release builds for five platforms at once — Android, iPhone, Mac, Windows and Linux',
      'In Goods Sort the timed lock cracks as it counts down — you can see it is about to open',
      'A hint now glows instead of just being outlined — visible from the corner of your eye',
      'A cleared level takes the scene apart: the shelves slide away, and only then the summary arrives',
    ],
  },
  {
    version: '2.32.0',
    date: '2026-09-02',
    ru: [
      'В «Сортировке товаров» три звезды наконец можно получить: раньше высшая оценка была недостижима почти на всех уровнях — порог стоял ниже, чем доска решается в принципе',
      'Оценка стала честной: сколько ходов нужно на самом деле, игра теперь считает поиском, а не прикидкой',
    ],
    en: [
      'In Goods Sort three stars are finally reachable: the top grade used to be impossible on almost every level — the threshold sat below what the board can be solved in',
      'The grade is honest now: the number of moves a board really needs is computed by search rather than guessed',
    ],
  },
  {
    version: '2.31.0',
    date: '2026-09-02',
    ru: [
      'Судоку: номер уровня и доска больше не расходятся — на 46-м уровне правда начинаются стрелки, а не остаётся термометр',
      'Термометры и стрелки перестали затирать границы клеток — сетка видна везде',
      'Во фрактальной судоку счётчик ошибок подписан словом, а при первой ошибке игра объясняет, что значит красная цифра',
      'В правиле стрелок сказано прямо: цифры на стрелке могут повторяться',
    ],
    en: [
      'Sudoku: the level number and the board no longer disagree — level 46 really starts the arrows instead of keeping thermometers',
      'Thermometers and arrows no longer erase cell borders — the grid stays visible everywhere',
      'In fractal sudoku the mistake counter now has a word, and the first mistake explains what a red digit means',
      'The arrow rule now says it plainly: digits along an arrow may repeat',
    ],
  },
  {
    version: '2.30.1',
    date: '2026-09-02',
    ru: [
      'Технический выпуск: те же правки, что и в 2.30.0 — предыдущий тег не дособрался',
    ],
    en: [
      'Maintenance release: the same changes as 2.30.0 — the previous tag did not finish building',
    ],
  },
  {
    version: '2.30.0',
    date: '2026-09-02',
    ru: [
      'Судоку и «Самурай» получили ту же шапку, что и остальные игры: уровень, ошибки, время и подсказки — плашками, а не строкой',
    ],
    en: [
      'Sudoku and Samurai now share the same header as every other game: level, mistakes, time and hints as badges rather than a text line',
    ],
  },
  {
    version: '2.29.0',
    date: '2026-09-02',
    ru: [
      'Счётчики в шапке стали одинаковыми во всех играх: те же плашки, тот же вид — раньше каждая игра рисовала их по-своему',
      'Счётчик ошибок убран из шапки: в тренажёре с подстройкой сложности ошибки — часть работы, а не провинность',
      'Где было что показать — добавлены серия, рекорд и остаток времени',
    ],
    en: [
      'Header counters now look the same in every game — each game used to draw them its own way',
      'The error counter is gone from the header: in an adaptive trainer mistakes are part of the work, not a failing',
      'Where there was something to show, streaks, personal bests and time left were added',
    ],
  },
  {
    version: '2.28.0',
    date: '2026-09-02',
    ru: [
      'В «Сортировке товаров» сложность наконец растёт вместе с уровнем: раньше шестнадцатый мог оказаться легче первого',
      'Новые правила вводятся не подряд, а по одному раз в несколько уровней — первые двадцать проходятся спокойно',
      'Досок стало больше: одна и та же фигура не повторяется несколько уровней подряд',
      'Плюс всё из 2.27.0: разгон счёта от серии, итог уровня по частям, потолок сложности в программах, товары внахлёст',
    ],
    en: [
      'In Goods Sort difficulty finally grows with the level: level sixteen could previously be easier than level one',
      'New rules now arrive one at a time every few levels — the first twenty play calmly',
      'More boards: the same shape no longer repeats for several levels in a row',
      'Plus everything from 2.27.0: streak-based score, staged level summary, difficulty cap in programmes, overlapping goods',
    ],
  },
  {
    version: '2.27.0',
    date: '2026-09-02',
    ru: [
      'Счёт разгоняется от серии: чем длиннее цепочка верных ходов, тем дороже каждый следующий — множитель виден рядом с прибавкой',
      'Итог уровня приходит по частям — звёзды, серия, награда, рекорд — а не одним кадром',
      'Программы тренировок больше не выдают задание выше освоенного: 14 игр давали новичку сразу трудный уровень',
      'В «Сортировке товаров» товары стоят внахлёст, как на настоящей полке, и стали заметно крупнее',
      'В N-back, «Блоках Корси» и «Пространственном размахе» появился личный рекорд',
    ],
    en: [
      'Score now accelerates with your streak: the longer the chain of correct moves, the more each next one is worth — the multiplier shows next to the gain',
      'The level summary arrives in parts — stars, streak, reward, record — instead of one flat frame',
      'Training programmes no longer hand out tasks above your level: 14 games used to drop beginners straight into hard settings',
      'In Goods Sort the items now overlap like on a real shelf, and became noticeably larger',
      'N-back, Corsi Blocks and Spatial Span now track your personal best',
    ],
  },
  {
    version: '2.26.1',
    date: '2026-09-02',
    ru: [
      'Технический выпуск: те же правки, что и в 2.26.0 — предыдущий тег не дособрался',
    ],
    en: [
      'Maintenance release: the same changes as 2.26.0 — the previous tag did not finish building',
    ],
  },
  {
    version: '2.26.0',
    date: '2026-09-02',
    ru: [
      'В «Сортировке товаров» шкаф занимает поле целиком — раньше треть экрана уходила в пустоту',
      'Особенности уровня (примёрзший ряд, строгая укладка, скрытый товар) стали значками в шапке вместо строки текста',
      'Появилось правило «Скрытая информация»: с шестнадцатого уровня часть товара прячется под «?», и теперь игра об этом предупреждает',
      'Набор «Зверята» назывался служебным кодом — исправлено на всех двенадцати языках',
    ],
    en: [
      'In Goods Sort the cabinet now fills the field — a third of the screen used to go to empty space',
      'Level quirks (frozen row, strict placement, hidden goods) became header icons instead of a line of text',
      'New rule “Hidden information”: from level sixteen some goods hide behind a “?”, and the game now says so',
      'The “Critters” set was showing an internal code as its name — fixed in all twelve languages',
    ],
  },
  {
    version: '2.25.1',
    date: '2026-09-02',
    ru: [
      'Технический выпуск: те же правки, что и в 2.25.0 — предыдущий тег не дособрался',
    ],
    en: [
      'Maintenance release: the same changes as 2.25.0 — the previous tag did not finish building',
    ],
  },
  {
    version: '2.25.0',
    date: '2026-09-02',
    ru: [
      'В «Сортировке товаров» шкаф стал шире, а товары крупнее — особенно заметно на большом экране',
      'Приложение теперь собирается и для Linux, а для iPhone появилась пробная сборка под симулятор',
    ],
    en: [
      'In Goods Sort the cabinet got wider and the goods bigger — most noticeable on a large screen',
      'The app now builds for Linux too, and an iPhone simulator build joined the pipeline',
    ],
  },
  {
    version: '2.24.0',
    date: '2026-09-02',
    ru: [
      'Шапка стала ниже и уже во всех тренажёрах: отступы теперь одни на все игры, поле получило место обратно',
      'В «Сортировке товаров» четыре счётчика вместо шести, а отмена, подсказка и перемешать переехали вниз — под большой палец',
    ],
    en: [
      'The header got shorter and narrower across every exercise: spacing is now shared by all games, and the board got its room back',
      'Goods Sort shows four counters instead of six, and undo, hint and shuffle moved to the bottom — within thumb reach',
    ],
  },
  {
    version: '2.23.0',
    date: '2026-08-31',
    ru: [
      'Сортировка товаров: набор «Микс» больше не завален почти одинаковыми молочными бутылками — их девять уехали в «Молочное», где различать оттенки и есть смысл игры',
      'Незрячим: полка теперь называет своё состояние — «заперта», «откроется через 3 хода», «примёрзла», — а не только товары на ней',
    ],
    en: [
      'Goods Sort: the Mix set is no longer crowded with near-identical milk bottles — nine of them moved to Dairy, where telling shades apart is the point',
      'Screen reader: a shelf now announces its state — “locked”, “opens in 3 moves”, “frozen” — instead of only the goods on it',
    ],
  },
  {
    version: '2.22.1',
    date: '2026-08-30',
    ru: [
      'Технический выпуск: те же правки зарядки, что и в 2.22.0 — предыдущий тег не дособрался',
    ],
    en: [
      'Maintenance release: the same warm-up fixes as 2.22.0 — the previous tag did not finish building',
    ],
  },
  {
    version: '2.22.0',
    date: '2026-08-30',
    ru: [
      'Зарядка: кнопка «Пропустить упражнение» наконец работает — раньше она нажималась и не делала ничего',
      'Зарядка больше не выдаёт задание выше вашего уровня: программа подтягивает на шаг вперёд, а не бросает сразу на двадцать слов',
      'Практика для глаз развернулась на весь экран — точка ходит широко, а не в узкой полосе',
    ],
    en: [
      'Warm-up: the “skip exercise” button finally works — it used to press and do nothing',
      'The warm-up no longer hands you a task above your level: the programme pulls you one step ahead instead of dropping twenty words at once',
      'The eye practice now fills the screen — the dot travels wide instead of along a narrow strip',
    ],
  },
  {
    version: '2.21.0',
    date: '2026-08-30',
    ru: [
      'Игра стала хвалить за серию: с третьего верного хода подряд у места действия всплывает слово, и оно растёт вместе с серией — «Точно!», «Отлично!», «Великолепно!»',
    ],
    en: [
      'Games now praise a streak: from the third correct move in a row a word pops up where you acted, growing with the streak — “Nice!”, “Great!”, “Superb!”',
    ],
  },
  {
    version: '2.20.0',
    date: '2026-08-30',
    ru: [
      'Игра теперь отвечает на ход: звук, серия подряд в шапке и реакция питомца пришли в десятки тренажёров, где раньше верное действие проходило молча',
      'Итог партии появляется по частям — сначала звёзды, потом числа, потом кнопки, — а не вываливается одним кадром',
      'Зарядка: кнопки под практикой собраны в ряд по центру, картинка больше не схлопывается в полосу',
    ],
    en: [
      'Games now answer your move: sound, a running streak in the header and the pet reacting arrived in dozens of exercises where a correct action used to pass in silence',
      'The result screen arrives in parts — stars, then numbers, then buttons — instead of landing all at once',
      'Warm-up: the buttons under the practice are gathered in a centred row, and the picture no longer collapses into a strip',
    ],
  },
  {
    version: '2.19.0',
    date: '2026-08-30',
    ru: [
      'Питомец переехал в шапку ВСЕХ тренажёров, и верхняя панель стала одинаковой везде — раньше она выглядела по-своему почти в каждой игре',
    ],
    en: [
      'The pet now sits in the header of EVERY exercise, and the top bar looks the same everywhere — it used to differ in almost every game',
    ],
  },
  {
    version: '2.18.0',
    date: '2026-08-30',
    ru: [
      'Поле «Матрицы памяти» больше не жмётся в уголок: клетки выросли примерно вдвое и занимают экран целиком',
      'Питомец в шапке сел в рамку-медальон, и рамка меняет цвет вместе с его настроением — видно даже краем глаза',
    ],
    en: [
      'The Memory Matrix board no longer huddles in a corner: cells roughly doubled and now fill the screen',
      'The header pet moved into a medallion frame whose colour follows its mood — visible from the corner of your eye',
    ],
  },
  {
    version: '2.17.1',
    date: '2026-08-30',
    ru: [
      'Технический выпуск: тот же набор правок, что и в 2.17.0 — сборка предыдущего тега не дошла до конца',
    ],
    en: [
      'Maintenance release: same changes as 2.17.0 — the previous tag did not finish building',
    ],
  },
  {
    version: '2.17.0',
    date: '2026-08-30',
    ru: [
      'Четыре игры с сеткой — «Матрица памяти», N-back, «Блоки Корси», «Пространственный размах» — стали живыми: клетки объёмные и загораются, у ответа есть значок, а не только цвет, поле выросло на весь экран',
      'В шапке появился питомец: он радуется верному ходу и грустит на ошибке. Вместо очков и счётчика ошибок — серия подряд и ваш личный рекорд',
    ],
    en: [
      'Four grid games — Memory Matrix, N-back, Corsi Blocks and Spatial Span — came alive: cells have depth and light up, answers carry a shape and not just a colour, and the board finally fills the screen',
      'A pet joined the header: it cheers a correct move and sulks on a miss. Points and the error counter gave way to your current streak and personal best',
    ],
  },
  {
    version: '2.16.0',
    date: '2026-08-30',
    ru: [
      'Лимит ходов в «Сортировке товаров» теперь и правда заканчивает уровень: раньше можно было ходить сколько угодно, а счётчик в шапке предупреждает цветом, когда ходы на исходе',
    ],
    en: [
      'The move limit in Goods Sort now actually ends the level — before, you could keep playing forever — and the counter warns you by colour when moves are running out',
    ],
  },
  {
    version: '2.15.0',
    date: '2026-08-30',
    ru: [
      'Решатель сортировки товаров стал вдвое дешевле на глубоком переборе: подсказка и проверка «доска ещё разбирается» отвечают увереннее там, где раньше сдавались',
    ],
    en: [
      'The Goods Sort solver got twice as cheap on deep search: hints and the “this board is still solvable” check now answer where they used to give up',
    ],
  },
  {
    version: '2.14.0',
    date: '2026-08-30',
    ru: [
      'Сортировка товаров больше не падает при переходе на новый уровень. Ошибка «доска собрана неверно» приходила там, где форма полки меняла число ниш, а размер сетки оставался прежним',
      'Двенадцать новых плюшевых зверят отдельным набором «Зверята»: слонёнок, котёнок, корги, панда, совёнок, тигрёнок, осьминожек, ленивец, ёжик, китёнок, лягушонок и динозаврик',
      'Лисёнок из наборов убран — по просьбе из отзыва',
    ],
    en: [
      'Goods Sort no longer crashes when a new level starts. The “board assembled wrong” error appeared where the shelf shape changed the number of slots while the grid size stayed the same',
      'Twelve new plush critters in their own “Critters” set: baby elephant, kitten, corgi puppy, panda, owlet, tiger cub, octopus, sloth, hedgehog, baby whale, frog and baby dinosaur',
      'The fox is out of the sets — as asked in a report',
    ],
  },
  {
    version: '2.13.1',
    date: '2026-08-30',
    ru: [
      'Приправа Бездны: узел теперь отдаёт цифру наверх ровно на объявленной доле решённого. Раньше порог считался до того, как приправа выкапывала лишние подсказки, и узел открывался чуть раньше обещанного',
    ],
    en: [
      'Spice of the Abyss: a node now floats its digit up at exactly the share it promises. The threshold used to be computed before the spice dug out extra givens, so nodes opened a little early',
    ],
  },
  {
    version: '2.13.0',
    date: '2026-08-30',
    ru: [
      'Лестница уровней стала двусторонней ещё в десяти тренажёрах: раньше они умели только повышать, и после серии неудач человек упирался в уровень, который ему не даётся. Теперь третий провал подряд мягко опускает на ступень ниже — переигровка пройденного при этом не наказывается',
      'У «Фрактала: Бездна» появилась приправа глубины: на нижнем слое включаются термометры и клетки-суммы, а подсказок становится меньше — решение остаётся единственным, это проверяется на каждой доске',
      'У профиля «Языки / Полиглот» теперь свои фон главной и стиль карты уровней — он был единственным без них. Заодно четыре темы карт, которые выглядели почти одинаково, разведены по-настоящему',
    ],
    en: [
      'Ten more trainers got a two-way ladder: they used to only go up, so after a losing streak you were stuck on a level that was too hard. Now a third loss in a row gently steps you down — replaying a cleared level is never punished',
      '“Fractal: The Abyss” gained the spice of the deep: the bottom layer switches on thermometers and sum cages while giving fewer digits — the solution stays unique, and that is verified on every board',
      'The “Languages / Polyglot” profile finally has its own home background and level-map style — it was the only one without them. Four map themes that looked nearly identical are now actually different',
    ],
  },
  {
    version: '2.12.0',
    date: '2026-08-29',
    ru: [
      '«Глаза и дыхание» заговорила на 12 языках: планировщик, каталог и экран практики — на языке приложения, названия всех наборов переведены. Подсказки шагов пока по-английски там, где перевод ещё едет',
    ],
    en: [
      '“Eyes & breathing” now speaks 12 languages: the planner, catalog and practice screen follow the app language, all set names are translated. Step cues stay in English where translation is still on its way',
    ],
  },
  {
    version: '2.11.0',
    date: '2026-08-29',
    ru: [
      'Практика «Глаза и дыхание» стала управляемой: «Пропустить» и «+30 сек» рядом с паузой, в таймере — номер шага «2/36 · 1:36», кнопка старта ныряет при чтении каталога и не закрывает карточки, а на итоге видно, какие практики пройдены',
    ],
    en: [
      'The “Eyes & breathing” practice is now steerable: “Skip” and “+30 sec” next to pause, the timer shows step position “2/36 · 1:36”, the start button dives away while you read the catalog, and the result lists which practices you completed',
    ],
  },
  {
    version: '2.10.0',
    date: '2026-08-29',
    ru: [
      'На экране практики «Глаза и дыхание» — крупный таймер до конца урока прямо у заголовка; в режиме погружения он не исчезает, а лишь приглушается. И блоки планировщика выровнены по верху',
    ],
    en: [
      'The practice screen of “Eyes & breathing” got a large end-of-lesson timer right by the title; in immersive mode it dims instead of vanishing. Planner blocks are top-aligned',
    ],
  },
  {
    version: '2.9.0',
    date: '2026-08-29',
    ru: [
      '«Глаза и дыхание» причёсана: длительность/контекст/подсказка — крупными кнопками по-русски, кнопка старта — компактная капсула со сводкой «что запускаю» и больше не ложится на карточки, у режима «Маршрут» появилось пояснение, служебные надписи убраны',
    ],
    en: [
      '“Eyes & breathing” polished: duration/context/guidance are large localized chips, the start button is a compact capsule with a summary and no longer covers the cards, the “Route” mode got an explanation, service labels removed',
    ],
  },
  {
    version: '2.8.0',
    date: '2026-08-29',
    ru: [
      '«Глаза и дыхание» запоминает твой формат: режим, длительность, обстановку, подсказку и выбранные практики — настроил один раз, дальше страница открывается твоей конфигурацией',
    ],
    en: [
      '“Eyes & breathing” remembers your format: mode, duration, context, guidance and chosen practices — set it once and the page opens with your configuration',
    ],
  },
  {
    version: '2.7.1',
    date: '2026-08-29',
    ru: [
      'Зарядка прокачана: выбор длины 5/10/15 минут вернулся (и запоминается), недельная сетка тренировок снова работает — ядро-снимок теперь по ПН/ЧТ/ВС, в остальные утра тренировка дня',
      'На карточке набора виден полный состав игр до старта, «Мозг сегодня» честно сравнивает снимок со снимком, а застрявшую игру можно пропустить кнопкой в шапке',
      'ИИ-разбор «Мозг сегодня» ожил — после зарядки текст теперь пишет ИИ по твоим цифрам',
    ],
    en: [
      'Warm-up powered up: the 5/10/15-minute choice is back (and remembered), the weekly training grid works again — the snapshot core now runs Mon/Thu/Sun, other mornings are the day’s training',
      'The set card shows the full game list before you start, “Brain today” honestly compares snapshot to snapshot, and a stuck game can be skipped from the header',
      'The AI “Brain today” write-up is live — after a warm-up the text is now written by AI from your numbers',
    ],
  },
  {
    version: '2.6.0',
    date: '2026-08-29',
    ru: [
      'Мишени: после трёх поражений подряд уровень честно опускается на ступень — как в остальных играх с лестницей. Подняться обратно быстрее, чем застрять на непосильном',
    ],
    en: [
      'Targets: after three defeats in a row the level honestly steps down — like other ladder games. Climbing back is faster than being stuck above your head',
    ],
  },
  {
    version: '2.5.0',
    date: '2026-08-29',
    ru: [
      'Отчёты о проблемах стали зорче: каждый теперь несёт последние 20 шагов по приложению и 10 ошибок консоли — починки будут находить причину быстрее',
    ],
    en: [
      'Problem reports got sharper: each now carries your last 20 in-app steps and 10 console errors — fixes will find the cause faster',
    ],
  },
  {
    version: '2.4.0',
    date: '2026-08-29',
    ru: [
      'Бездна прокачана: карандаш для пометок-кандидатов, схема слоёв на выборе похода (видно, сколько пазлов прячется на каждой глубине) и порталы — пары досок одного слоя, связанные общей цифрой: вывод существует только между ними',
    ],
    en: [
      'The Abyss powered up: a pencil for candidate marks, a layer map on trek selection (see how many puzzles hide at each depth) and portals — sibling boards linked by a shared digit: the deduction exists only between them',
    ],
  },
  {
    version: '2.3.0',
    date: '2026-08-29',
    ru: [
      'Судоку выросло до 92 уровня: комбо-пояс! Два правила на одной доске разом — термометры + ход коня (81–84), сэндвич + чёт/нечет (85–88), клетки-суммы + диагонали (89–92). Каждая пара знакома по одиночным уровням — теперь они складываются',
    ],
    en: [
      'Sudoku grows to level 92: the combo belt! Two rules on one board at once — thermometers + knight’s move (81–84), sandwich + parity (85–88), cages + diagonals (89–92). Each pair is familiar from single levels — now they stack',
    ],
  },
  {
    version: '2.2.0',
    date: '2026-08-29',
    ru: [
      'Витрина тем в магазине: наборы рисованных цифр судоку, 11 тем карты уровней, фоны главной и значки профилей — теперь можно купить оформление любого профиля за ⭐ и носить в своём. Свой стиль остаётся бесплатным',
      'Голосовые на старых устройствах: если системный WebView устарел и записывал тишину, теперь запись идёт микрофоном устройства напрямую — голос доезжает',
    ],
    en: [
      'Theme showcase in the shop: hand-drawn sudoku digit sets, 11 level-map themes, home backgrounds and profile badges — you can now buy any profile’s look for ⭐ and wear it in yours. Your own style stays free',
      'Voice notes on older devices: if the system WebView is outdated and used to record silence, recording now goes straight through the device microphone — your voice gets through',
    ],
  },
  {
    version: '2.1.0',
    date: '2026-08-29',
    ru: [
      'Ставка «Всё или ничего» в магазине: поставь 300 ⭐ и заходи 7 дней подряд — заберёшь 600. Пропустишь день — ставка сгорит, и Щит серии её не спасёт. Для тех, кому наград уже некуда девать',
    ],
    en: [
      '“All or Nothing” wager in the shop: stake 300 ⭐ and check in 7 days in a row to take 600. Miss a day and the stake burns — the Streak Shield won\'t save it. For those with nowhere left to spend rewards',
    ],
  },
  {
    version: '2.0.0',
    date: '2026-08-28',
    ru: [
      'PsyGames 2.0! Окно диалогов: в отзывах появилась вкладка «Диалог» — вся переписка с разработчиком как в мессенджере: твои сообщения, наши ответы и починки с версией. Спасибо NZT-48 — он спросил «а где окно диалогов?» раньше, чем мы его построили',
    ],
    en: [
      'PsyGames 2.0! Dialog window: the feedback sheet gained a “Dialog” tab — your whole conversation with the developer like a messenger: your messages, our replies and fixes with versions. Thanks to NZT-48 — he asked “where is the dialog window?” before we built it',
    ],
  },
  {
    version: '1.255.2',
    date: '2026-08-28',
    ru: [
      'Закрыт весь класс «игра открылась не тем, чем ждал»: незаконченные партии теперь всегда сверяются со входом — у самурая метка мега-босса стала свойством партии, а не двери',
    ],
    en: [
      'Closed the whole “game opened as something else” class: unfinished games now always match the entry — the samurai mega-boss badge belongs to the match, not the door',
    ],
  },
  {
    version: '1.255.1',
    date: '2026-08-28',
    ru: [
      'Починено: обычная судоку больше не утаскивает в незаконченные «Небоскрёбы»/«Неравенства» — их партии ждут за своими карточками. Спасибо Валентине за настойчивость!',
    ],
    en: [
      'Fixed: regular sudoku no longer drags you into unfinished Towers/Futoshiki — their games wait behind their own cards. Thanks to Valentina for persisting!',
    ],
  },
  {
    version: '1.255.0',
    date: '2026-08-28',
    ru: [
      'Лестница судоку выросла с 57 до 80 уровней: пояс ALS (58–65), пояс цепей (66–79) и «доска-легенда» на вершине — настоящие экстремальные доски с честными подписями пояса',
    ],
    en: [
      'The sudoku ladder grew from 57 to 80 levels: the ALS belt (58–65), the chains belt (66–79) and the “legend board” at the top — genuinely extreme boards with honest belt labels',
    ],
  },
  {
    version: '1.254.1',
    date: '2026-08-28',
    ru: [
      'Починено: судоку могла открыться «небоскрёбами Ур.45/8» — уровень обычной лестницы протекал в мини-лестницу. Спасибо Валентине за мгновенный сигнал!',
    ],
    en: [
      'Fixed: sudoku could open as “skyscrapers Lv.45/8” — the main ladder level leaked into the mini-ladder. Thanks to Valentina for the instant report!',
    ],
  },
  {
    version: '1.254.0',
    date: '2026-08-28',
    ru: [
      'Лиги выросли вдвое в высоту: над «Вершиной» — четыре новые фазы (Супер, Ультра, Легенда, Предел) с рангами внутри и своими трофеями. Отдельный поклон Валентине — её темп сломал старую лестницу',
      'Жетоны снова имеют вес: способности и косметика подорожали, а в магазине появилась престиж-полка для самых упорных (Оникс, Комета, Бриллиант, Бесконечный)',
    ],
    en: [
      'Leagues doubled in height: above Peak there are four new phases (Super, Ultra, Legend, Limit) with ranks inside and their own trophies. A special bow to Valentina — her pace broke the old ladder',
      'Tokens matter again: abilities and cosmetics cost more, and the shop gained a prestige shelf for the most devoted (Onyx, Comet, Diamond, Infinite)',
    ],
  },
  {
    version: '1.253.1',
    date: '2026-08-28',
    ru: [
      'Подбор игр для новичка — идея Валентины: три вопроса (настроение, время, склонность) — и приложение показывает три игры «под тебя» и твой профиль. Спасибо, Валентина!',
    ],
    en: [
      'Game picker for newcomers — Valentina’s idea: three questions (mood, time, taste) and the app shows three games picked for you plus your profile. Thank you, Valentina!',
    ],
  },
  {
    version: '1.252.1',
    date: '2026-08-28',
    ru: [
      'Новая игра «Фрактал: Бездна» — судоку, вложенная в судоку до трёх слоёв. Проваливайся по пунктирным клеткам до дна, решай — цифры всплывают наверх. Три объёма партии: от Разведки (десяток сеток) до Бездны (~2900 вложенных пазлов, марафон на недели)',
      'Вход — с экрана Фрактальной судоку или из раздела судоку. Партия сохраняется сама: возвращайся в любой момент',
    ],
    en: [
      'New game “Fractal: The Abyss” — a sudoku nested in a sudoku up to three layers deep. Dive through the dashed cells to the bottom, solve — digits float up. Three game sizes: from Scouting (a dozen grids) to The Abyss (~2900 nested puzzles, a weeks-long marathon)',
      'Enter from the Fractal Sudoku screen or the sudoku section. The game saves itself: come back anytime',
    ],
  },
  {
    version: '1.251.2',
    date: '2026-08-28',
    ru: [
      'Фрактальная судоку: инструменты (цифры/пометки/цвет) переехали наверх к «Отменить» — нижняя панель стала вдвое ниже, доска — заметно крупнее',
      'Клавиши цифр компактнее, лишние отступы убраны — поле больше не спорит с клавиатурой за место',
    ],
    en: [
      'Fractal sudoku: the tools (digits/notes/color) moved up next to Undo — the bottom panel is half as tall, the board is noticeably bigger',
      'Digit keys are more compact and extra gaps are gone — the board no longer fights the keypad for space',
    ],
  },
  {
    version: '1.251.0',
    date: '2026-08-28',
    ru: [
      'Починено: небоскрёбы, неравенства и killer после победы показывали пустой экран — теперь у каждого режима есть экран итога',
      'Починено: во фрактальной судоку «назад» переставал работать после захода в нижнюю сетку — из игры было не выйти',
      'Фрактальная судоку: карта стала интерактивной — коснись клетки с номером, и подсветится её нижняя сетка (и наоборот), второе касание открывает сетку',
      'В клетках корня теперь живут «призраки» — миниатюры вложенных сеток: видно, что под клеткой идёт своя судоку и как она продвигается',
    ],
    en: [
      'Fixed: skyscrapers, inequalities and killer showed a blank screen after winning — every mode now has a result screen',
      'Fixed: in fractal sudoku the back button stopped working after visiting a lower grid — you could not leave the game',
      'Fractal sudoku: the map is now interactive — tap a numbered cell and its lower grid lights up (and vice versa), a second tap opens the grid',
      'Root cells now hold “ghosts” — live miniatures of the nested grids: you can see a sudoku going on beneath the cell and how far it got',
    ],
  },
  {
    version: '1.250.0',
    date: '2026-08-28',
    ru: [
      'Фрактальная судоку: панель цифр всегда под рукой (больше не листать вниз), решённая нижняя сетка показывает свою цифру на карте, правила переписаны по шагам. Спасибо Валентине за замечания!',
      'Правила сэндвича — заново и проще, плюс подсказка «нажми на число у края»; пример в справке по центру',
      'Каталог помнит, где ты был: возврат из игры больше не выкидывает наверх списка',
    ],
    en: [
      'Fractal sudoku: the digit pad is always at hand (no more scrolling down), a solved lower grid shows its digit on the map, rules rewritten step by step. Thanks to Valentina for the feedback!',
      'Sandwich rules — rewritten simpler, plus a hint “tap an edge number”; the help example is centered',
      'The catalog remembers where you were: returning from a game no longer throws you to the top',
    ],
  },
  {
    version: '1.249.0',
    date: '2026-08-28',
    ru: [
      'Судоку: каждый 15-й уровень — МЕГА-БОСС: приглашение в самурая (пять сцепленных досок, партия на час с сохранением). Отказ ничего не отнимает — уровень уже засчитан',
    ],
    en: [
      'Sudoku: every 15th level is a MEGA-BOSS — an invitation to Samurai (five interlocked grids, an hour-long run with save & resume). Declining costs nothing — your level is already counted',
    ],
  },
  {
    version: '1.248.1',
    date: '2026-08-28',
    ru: [
      'Голосовые отзывы: если запись выходит немой из-за устаревшего системного WebView, приложение теперь называет настоящую причину и шаг — обновить «Android System WebView» в Play (раньше советовало проверить разрешение, которое и так выдано)',
    ],
    en: [
      'Voice feedback: when a recording comes out silent because of an outdated system WebView, the app now names the real cause and the fix — update “Android System WebView” in Play (it used to suggest checking a permission that was already granted)',
    ],
  },
  {
    version: '1.248.0',
    date: '2026-08-28',
    ru: [
      'Темы профилей: карта уровней в каждой игре получила подложку в духе твоего профиля — один и тот же луг с тропинкой у шахматиста графитовый, у детей витражный, у НЗТ-48 рентгеновский (11 тем)',
    ],
    en: [
      'Profile themes: every game’s level map got an underlay in your profile’s mood — the same meadow path is graphite for chess, stained-glass for kids, X-ray for NZT-48 (11 themes)',
    ],
  },
  {
    version: '1.247.0',
    date: '2026-08-28',
    ru: [
      'Лидерборд вырос до девяти игр: «Иди/стой» (реакция чистой партии), Ханой (время при минимуме ходов) и Счёт (десять раундов без ошибки) — со своими таблицами топа и рекорд-строкой на итоге',
    ],
    en: [
      'Leaderboard grew to nine games: Go/No-Go (clean-run reaction), Hanoi (time at minimum moves) and Counter (ten flawless rounds) — each with its own top list and a record line on the result screen',
    ],
  },
  {
    version: '1.246.0',
    date: '2026-08-28',
    ru: [
      'Рекорды видны везде, где собираются: все шесть игр лидерборда показывают на итоге строку «свой · лучший среди игроков» (реакция, тропинка, спаны, корси — раньше слали рекорды молча)',
      'Без сети строка честно показывает личный рекорд',
    ],
    en: [
      'Records now show where they are collected: all six leaderboard games display “yours · best among players” on the result screen (reaction, trails, spans, corsi used to submit silently)',
      'Offline the line honestly falls back to your personal best',
    ],
  },
  {
    version: '1.245.0',
    date: '2026-08-27',
    ru: [
      'Маджонг: с 10-го уровня каждый третий — «скрытые лица»: под накрытыми плитками «?», планировать приходится под неизвестность',
      'Зарядка: впереди каждый день идёт ядро-снимок из 5 игр в неизменной постановке — утренняя зарядка теперь сама и есть быстрый замер',
      'Полная оценка профиля ужата с 19 до 16 минут: внимание-тест вдвое короче (спад виден ко второй минуте), шарик — без пустых минут',
    ],
    en: [
      'Mahjong: from level 10 every third level has hidden faces — “?” under covered tiles, so you plan under uncertainty',
      'Warm-up: a 5-game snapshot core now leads every day in a fixed setup — your morning warm-up doubles as a quick measurement',
      'Full assessment trimmed from 19 to 16 minutes: the attention test is half as long (the decline shows by minute two), the balloon task loses its idle minutes',
    ],
  },
  {
    version: '1.244.0',
    date: '2026-08-27',
    ru: [
      'Судоку: два новых режима в развилке — «Небоскрёбы» (6×6, подсказки на краях: сколько зданий видно) и «Неравенства» (знаки между клетками, цепочки сравнений). У каждого своя лестница на 8 ступеней',
      'Судоку: решатель выучил цепочки неравенств и нижнюю границу небоскрёбов — сложность обоих режимов посчитана честно, по замеру',
    ],
    en: [
      'Sudoku: two new modes in the hub — Towers (6×6, edge clues: how many buildings you can see) and Futoshiki (signs between cells, chains of comparisons). Each has its own 8-step ladder',
      'Sudoku: the solver learned inequality chains and the towers lower bound — both modes are graded honestly, by measurement',
    ],
  },
  {
    version: '1.243.1',
    date: '2026-08-27',
    ru: [
      'Судоку: сложность больше не проседает на стыках вариантов — обещание уровня не бывает ниже предыдущего',
      'Судоку: джигсо стал вершиной лестницы (54–57), термо-клетки — перед ним; описания правил обновлены на всех языках',
    ],
    en: [
      'Sudoku: difficulty no longer dips at variant seams — a level never promises less than the one before',
      'Sudoku: jigsaw is now the summit (54–57) with thermo-cages before it; rule descriptions updated in every language',
    ],
  },
  {
    version: '1.243.0',
    date: '2026-08-27',
    ru: [
      'Сортировка товаров: с 16-го уровня приходит скрытая информация — под верхними товарами «?», планировать приходится вслепую и пересматривать план по ходу',
      'Судоку: термо-варианты получили честные полосы сложности (недостижимые ступени убраны замером), джигсо и термо-клетки чаще попадают в свою полосу',
      'Оценка: починены пять метрик (переключение, шар, узор, цифровой ряд, символы) и все игры батареи стартуют в фиксированной конфигурации — сравнение с нормами снова осмысленно',
    ],
    en: [
      'Goods sorting: from level 16 hidden information arrives — “?” under top items, so you plan blind and revise as you reveal',
      'Sudoku: thermo variants got honest difficulty bands (unreachable tiers removed by measurement), jigsaw and thermo-cages hit their band more often',
      'Assessment: five metrics fixed (switching, balloon, pattern, digit span, symbols) and every battery game starts in a fixed configuration — norm comparison is meaningful again',
    ],
  },
  {
    version: '1.242.5',
    date: '2026-08-27',
    ru: [
      'Зарядка: рамка времени и стрелки сжатия перекрашены в зелёный — фиолетовые сливались с картинкой тела',
      'Зарядка: окончание практики — стандартный экран результата, как у остальных игр (время, минуты, наборы, «Ещё раз» и «Домой»)',
    ],
    en: [
      'Warm-up: the timing frame and squeeze arrows are now green — purple blended into the body artwork',
      'Warm-up: the session ending is the standard result screen like every other game (time, minutes, sets, Retry and Home)',
    ],
  },
  {
    version: '1.242.4',
    date: '2026-08-27',
    ru: [
      'Служебный выпуск: доставка предыдущих двух версий срезалась проверкой качества на нашей стороне; в самом приложении ничего не менялось',
    ],
    en: [
      'Service release: delivery of the previous two versions was cut by a quality check on our side; nothing changed in the app itself',
    ],
  },
  {
    version: '1.242.3',
    date: '2026-08-27',
    ru: [
      'Зарядка теперь в общем дизайне приложения: те же цвета, карточки и шрифт в светлой и тёмной теме',
      'Светлая тема приложения раньше не доходила до зарядки — экран оставался тёмным; исправлено',
    ],
    en: [
      'The warm-up now follows the app-wide design: same colors, cards and font in light and dark themes',
      'The app light theme previously never reached the warm-up — the screen stayed dark; fixed',
    ],
  },
  {
    version: '1.242.2',
    date: '2026-08-27',
    ru: [
      'Экран зарядки открывается без ошибки при загрузке (гидрация)',
      'Кнопки «Пауза», «Выйти» и «Закрыть» во время практики стали крупнее — 48 пикселей, порог касания',
    ],
    en: [
      'The warm-up screen opens without a load-time error (hydration)',
      'The Pause, Exit and Close buttons during practice are larger now — 48 px, the tap-target threshold',
    ],
  },
  {
    version: '1.242.1',
    date: '2026-08-27',
    ru: [
      'Завершённая зарядка теперь записывается: до этого пройденная до конца сессия уходила в историю как выход без записи',
      'Возврат из фона снова запускает практику — раньше она оставалась на паузе навсегда',
      'После завершения показывается итог и «Ещё раз», а не старый экран выбора',
    ],
    en: [
      'A finished warm-up is now recorded: until now a fully completed session went into history as an exit without recording',
      'Returning from the background resumes the practice again — it used to stay paused forever',
      'After finishing you get the result and “Again”, not the old picker screen',
    ],
  },
  {
    version: '1.242.0',
    date: '2026-08-27',
    ru: [
      'Зарядка перенесена из «Умного будильника» целиком: её планировщик, её картинки, её траектория взгляда, её параллельный режим — а не пересобранная копия',
      'Гимнастика глаз снова водит взглядом за движущейся точкой: в пересобранной версии на её месте оказалась фигура дыхания',
      'Пауза приложения останавливает и практику: свернули или вышли — время стоит',
    ],
    en: [
      'The warm-up now comes whole from the Smart Alarm: its planner, its artwork, its gaze path, its parallel mode — not a rebuilt copy',
      'Eye gym leads the gaze along a moving dot again; the rebuilt version had a breathing figure in its place',
      'Pausing the app pauses the practice: minimise or step away and the clock stops',
    ],
  },
  {
    version: '1.241.0',
    date: '2026-08-27',
    ru: [
      'Зарядка получила картинки: тело с подсвеченной зоной, снимки поз, фигура дыхания — раньше на месте картинки стоял один значок',
      'Время шага теперь идёт рамкой вокруг картинки, а у практик со сжатием и отпусканием рамка многоугольная: сторона = фаза',
      'Секунды текущего шага видно прямо у его названия',
    ],
    en: [
      'The warm-up got its artwork: a body with the working zone lit, posture photos, a breathing figure — there used to be a single glyph instead',
      'Step time now runs as a frame around the artwork; for squeeze-and-release practices the frame is a polygon: one side per phase',
      'Seconds left in the current step are shown right next to its name',
    ],
  },
  {
    version: '1.240.3',
    date: '2026-08-27',
    ru: [
      '«Слепые шахматы» стали «Доской в уме»: позиции теперь из настоящих партий, а не случайная россыпь фигур — на случайной расстановке тренировать было нечего',
      'В режиме розыска больше не бывает партий, где вопросов меньше трёх',
    ],
    en: [
      'Blindfold Chess is now Board in Mind: positions come from real games instead of a random scatter of pieces — a random placement had nothing to train',
      'The search mode no longer produces games with fewer than three questions',
    ],
  },
  {
    version: '1.240.2',
    date: '2026-08-27',
    ru: [
      'Ханойская башня: цель по ходам была завышена — на поздних уровнях показывалось 4095 вместо 47, и три звезды давались за любое решение. Теперь минимум считается честно',
      'Ханойская башня стала видна: доска во весь экран, диски разного цвета по размеру и крупнее, стержни читаются как предмет',
    ],
    en: [
      'Tower of Hanoi: the move target was inflated — later levels showed 4095 instead of 47, and three stars were given for any solution. The minimum is now computed honestly',
      'Tower of Hanoi is finally visible: full-height board, discs coloured by size and larger, pegs read as objects',
    ],
  },
  {
    version: '1.240.1',
    date: '2026-08-27',
    ru: [
      'Заставка между уровнями могла уронить игру на некоторых экранах — награда за пройденный уровень больше не пропадает',
    ],
    en: [
      'The between-levels screen could crash the game on some screens — the reward for finishing a level no longer disappears',
    ],
  },
  {
    version: '1.240.0',
    date: '2026-08-26',
    ru: [
      'Экран между уровнями стал наградой: девять новых городов — шахматный, сладкий, книжный, розовый и другие; свой город профиля приходит вехой',
      'Переход держится дольше — успеваешь рассмотреть картину, а не только заметить её',
    ],
    en: [
      'The between-levels screen is now a reward: nine new cities — chess, candy, book, rose and more; your profile city returns as a milestone',
      'The transition lasts longer — enough time to actually look at the artwork',
    ],
  },
  {
    version: '1.239.3',
    date: '2026-08-26',
    ru: [
      'Экран перехода между уровнями: картинка занимала половину экрана и обрывалась — теперь кроет его целиком',
    ],
    en: [
      'Level transition screen: the artwork covered only half the screen and cut off — now it fills it completely',
    ],
  },
  {
    version: '1.239.2',
    date: '2026-08-26',
    ru: [
      'Фон профиля наконец кроет весь экран — раньше он рисовался в натуральную величину и обрывался полосой',
    ],
    en: [
      'The profile background finally covers the whole screen — it used to render at its natural size and cut off as a strip',
    ],
  },
  {
    version: '1.239.1',
    date: '2026-08-26',
    ru: [
      'Фон профиля заливает весь экран, а не полосу сверху — и на телефоне тоже',
      '«Пауза» переименована в «Глаза и дыхание»: главное вынесено в заголовок',
    ],
    en: [
      'The profile background fills the whole screen instead of a strip at the top — on phones too',
      'Pause is now called Eyes & breathing: what matters moved into the title',
    ],
  },
  {
    version: '1.239.0',
    date: '2026-08-26',
    ru: [
      'Фон профиля теперь заливает весь экран, а не полосу сверху — и на телефоне тоже',
      '«Пауза» переименована в «Глаза и дыхание»: главное вынесено в заголовок, а не спрятано в мелкой строке',
    ],
    en: [
      'The profile background now fills the whole screen instead of a strip at the top — on phones too',
      'Pause is now called Eyes & breathing: what matters moved into the title instead of hiding in small print',
    ],
  },
  {
    version: '1.238.0',
    date: '2026-08-26',
    ru: [
      'У каждого профиля свой фон главной: у «Предпринимателей» утренний город, у «Шахматиста» солнечная доска, у «Микро-релакса» шёлк',
      'Значки профилей перерисованы и стали читаемыми в мелком размере; надпись PsyGames больше не тонет в тёмной плашке',
      '«Гимнастика глаз» и «Дыхание» слились в одну кнопку «Пауза» — обе остались практиками внутри неё, а третьей встал «Вызов дня»',
      'Судоку: новый вариант «Небоскрёбы» — цифра это высота здания, подсказка с края говорит, сколько зданий видно',
    ],
    en: [
      'Every profile now has its own home background: a morning city for Entrepreneurs, a sunlit board for the Chess Player, silk for Micro-relax',
      'Profile badges redrawn to stay readable at small sizes, and the PsyGames wordmark no longer sinks into a dark plate',
      'Eye gym and Breathing merged into a single Pause button — both remain practices inside it, and Daily challenge took the third slot',
      'Sudoku: a new Towers variant — a digit is a building height, and the edge clue says how many buildings are visible',
    ],
  },
  {
    version: '1.237.0',
    date: '2026-08-26',
    ru: [
      "Новое упражнение «Пауза»: дыхание, глаза, лицо, расслабление и подвижность — короткий телесный отдых без оценок",
      "Судоку: уровень больше не обещает сложность, которую не может выдать — доска чаще соответствует своей ступени",
      "Судоку: доска с двумя решениями больше не пройдёт — вы не потеряете жизнь за верный ход",
      "«Сортировка слов» перестала повторять слова: раньше одно могло выпасть дважды за партию",
    ],
    en: [
      "New exercise «Pause»: breathing, eyes, face, relaxation and mobility — a short body rest with no scoring",
      "Sudoku: a level no longer promises a difficulty it cannot deliver — boards match their rung far more often",
      "Sudoku: a board with two solutions can no longer slip through — you won't lose a life for a correct move",
      "Word Sort stopped repeating words: one could previously appear twice in a single round",
    ],
  },
  {
    version: '1.236.0',
    date: '2026-08-23',
    ru: [
      "Судоку: классика выдаётся мгновенно — было до трёх секунд ожидания",
      "Судоку с термометрами и джигсо: вдвое меньше ждать, а верхние уровни стали по-настоящему сложными",
      "«Соединение точек»: первые шесть уровней решаются рассуждением, а не перебором",
      "«Чтение с удержанием»: предложения не повторяются, пока не кончится запас",
    ],
    en: [
      "Sudoku: classic boards appear instantly — it used to take up to three seconds",
      "Sudoku with thermometers and jigsaw: half the wait, and top levels are genuinely hard now",
      "Dot Connect: the first six levels are solved by reasoning, not by trying options",
      "Reading Span: sentences no longer repeat until the pool runs out",
    ],
  },
  {
    version: '1.235.0',
    date: '2026-08-23',
    ru: [
      "«Шахматы вслепую» перестали быть памятью на случайные фигуры. Теперь это три задания подряд на ОДНОЙ позиции из настоящей партии: сравнить два поля по цвету, понять, дойдёт ли конь за столько-то ходов, вспомнить, что стояло на поле. Разница во времени между заданиями и показывает, чего вам стоит правило хода и чего — держать позицию в голове",
      "Позиции взяты из базы реальных партий: на случайной расстановке памяти не за что зацепиться, и такая проба меряет только объём",
      "Доски во время вопросов на экране нет — она живёт в голове, иначе это не проверка визуализации",
      "Маджонг: 34 разные раскладки вместо семи, нарисованных формулой. И главное — раздача теперь собирается так, что доска гарантированно разбирается: мёртвых раскладов больше нет по построению, а не по проверке",
    ],
    en: [
      "Blindfold Chess is no longer memory for random pieces. It is now three tasks in a row on ONE position from a real game: compare two squares by colour, tell whether a knight gets there in so many moves, recall what stood on a square. The time difference between tasks is what shows the cost of the move rule and the cost of holding the position in your head",
      "The positions come from a database of real games: on a random placement memory has nothing to grip, and such a test measures only raw capacity",
      "There is no board on screen during the questions — it lives in your head, otherwise it is not a visualization test",
      "Mahjong: 34 different layouts instead of seven drawn by formula. And more importantly, deals are now built so the board is guaranteed to clear: dead boards are gone by construction, not by a check",
    ],
  },
  {
    version: '1.234.0',
    date: '2026-08-23',
    ru: [
      "Шесть упражнений мерили не то, что обещали. Чем выше был уровень, тем меньше становилась величина, ради которой упражнение существует: в Струпе на верхних уровнях почти не оставалось обычных проб, без которых интерференцию не с чем сравнить. Теперь сложность растёт темпом и объёмом, а не подменой состава проб",
      "«Стоп-сигнал» назывался торможением и торможения не измерял: у быстрого человека сигнал успевал остановить его в 14% случаев, у медленного в 99% — то есть игра мерила скорость руки. Теперь задержка подстраивается под вас и сходится к половине удачных торможений у любого",
      "Внимание (CPT): первые три уровня нельзя было пройти в принципе — за отведённое время физически не набиралось нужного числа проб. Исправлено",
      "Внимание (CPT): целей на деле было втрое меньше обещанного, а описание игры говорило про обратную задачу — «жми на всё кроме X», чего игра никогда не делала",
      "Серии Шульте и корректурки появились в «Зарядке» рядом с «Оценкой» и FIN BRAIN. Серию корректурки до этого нельзя было запустить ниоткуда, кроме кнопки внутри самой игры",
    ],
    en: [
      "Six exercises were not measuring what they promised. The higher the level, the smaller the very quantity the exercise exists for: in Stroop the upper levels left almost no ordinary trials, and without them interference has nothing to compare against. Difficulty now grows through pace and volume, not by swapping the mix of trials",
      "Stop-signal was called inhibition and did not measure inhibition: a fast person was stopped in 14% of trials, a slow one in 99% — the game measured hand speed. The delay now adapts to you and converges to half successful stops for anyone",
      "Attention (CPT): the first three levels could not be passed at all — the allotted time physically did not fit the required number of trials. Fixed",
      "Attention (CPT): there were three times fewer targets than stated, and the game description described the opposite task — «tap everything except X», which the game never did",
      "The Schulte and proofreading series now sit in Warm-up next to Assessment and FIN BRAIN. The proofreading series previously could not be started from anywhere but a button inside the game itself",
    ],
  },
  {
    version: '1.233.0',
    date: '2026-08-23',
    ru: [
      "Корректурка пошла серией из трёх режимов на ОДНОМ поле: сперва найти букву, потом найти в той же сетке слова, потом — только слова нужной категории. Разница во времени между режимами показывает, чего вам стоит разбить строку на слова и чего стоит понять их смысл",
      "В режиме «Смысл» на поле лежат и нужные слова, и чужие — причём такой же длины. Иначе достаточно было бы найти любое слово, не думая о смысле",
    ],
    en: [
      "Proofreading now runs as a series of three modes on ONE field: first find a letter, then find words in the same grid, then only words of a given category. The time difference between modes shows what it costs you to split a string into words, and what it costs to grasp their meaning",
      "In the «meaning» mode the grid holds both the wanted words and foreign ones — of the same length. Otherwise finding any word would be enough, with no thinking about meaning",
    ],
  },
  {
    version: '1.232.0',
    date: '2026-08-23',
    ru: [
      "«Оценка» и FIN BRAIN переехали в «Зарядку»: обе — не игра, а набор игр подряд с одним итогом, то есть ровно то, чем зарядка и является. Раньше это были два входа в один и тот же механизм",
      "Шульте научился идти серией: три блока на ОДНОМ поле — сперва по порядку, потом с чередованием двух рядов, потом поиск пары с нужной суммой. Разница во времени между блоками и показывает, чего вам стоит переключение и удержание в уме",
      "«Цифровой ряд»: третий режим — вводить цифры по возрастанию; подача голосом вместо экрана; взятая длина и рекорд видны прямо в партии, а не только в конце; в свободной игре можно менять темп показа",
      "«Ментальная ротация»: два новых задания — угадать вид фигуры сверху и понять, какой куб сложится из выкройки. После промаха фигура сама проворачивается до правильного ответа, шаг за шагом — видно, почему он правильный",
      "«Ментальная ротация»: две фигуры набора оказались поворотами друг друга — то есть «неправильный» вариант иногда был вторым правильным. Фигура заменена",
      "«Соединение точек»: можно посмотреть решение. Партия после этого не засчитывается — подсмотреть можно, купить прогресс нельзя",
      "n-back показывает d′ — величину, которая отделяет настоящее различение от везения. Точность в процентах смешивает попадания с угадыванием: 90% бывает и у отличной игры, и у осторожного молчуна",
      "Струп: кнопки ответа стали просто цветными плашками. Подписи возвращали в ответ чтение слова — то самое, что этот тест как раз и гасит",
    ],
    en: [
      "Assessment and FIN BRAIN moved into Warm-up: neither is a game, both are a run of games with a single result — exactly what the warm-up is. They used to be two doors into the same machine",
      "Schulte can now run as a series: three blocks on ONE field — in order, then alternating two rows, then finding a pair with a given sum. The time difference between blocks is what shows the cost of switching and of holding a number in mind",
      "Digit span: a third mode — enter the digits in ascending order; spoken digits instead of the screen; your span and record are visible during the round, not only at the end; in free play you can change the pace",
      "Mental rotation: two new tasks — pick the top view of a shape, and tell which cube a flat net folds into. After a miss the reference shape rotates itself to the right answer, step by step, so you see why it is right",
      "Mental rotation: two shapes in the set turned out to be rotations of each other — meaning a «wrong» option was sometimes a second right one. The shape was replaced",
      "Dots connect: you can reveal the solution. The round then does not count — looking is allowed, buying progress is not",
      "n-back now shows d′, the number that separates real discrimination from luck. Percent accuracy mixes hits with guessing: 90% fits both a great round and a cautious player who rarely answers",
      "Stroop: the answer buttons are plain colour patches now. The labels put word-reading back into the answer — the very thing this test is meant to suppress",
    ],
  },
  {
    version: '1.231.0',
    date: '2026-08-22',
    ru: [
      "«Одна линия» перестала быть клубком: раньше игра нарочно выбирала самую запутанную раскладку — 196 пересечений линий на доску против одного у рисованных фигур. Теперь рисунок читается, фигур сорок вместо двенадцати, а уровней восемьдесят вместо сорока восьми",
      "«Одна линия»: линия тянется за пальцем, и каждый взятый отрезок отзывается тиком",
      "Маджонг: копий одного рисунка стало четыре, как в настоящем наборе — раньше на верхних уровнях их было двенадцать, и пара находилась взглядом мгновенно",
      "Судоку показывает приём ИМЕННО этой доски, а не ярлык по номеру уровня: слово «extreme» стояло на двадцати четырёх уровнях подряд и на шести разных правилах",
      "«Мишени»: купленная вторая жизнь больше не открывает уровни — доиграть она помогает, а прогресс за неё не покупается",
      "«Спан цифр» останавливался после двух ошибок за всю партию вместо двух на одной длине — из-за этого спан замерялся короче настоящего",
      "Батарея оценки берёт партию, сыгранную в предписанных настройках: раньше «Спан цифр» назад на трудной шёл в отчёт как прямой на средней и сравнивался с чужой нормой",
    ],
    en: [
      "One Line stopped being a tangle: the game used to deliberately pick the most crossed layout — 196 line crossings per board against one in the hand-drawn figures. The drawing is readable now, there are forty figures instead of twelve and eighty levels instead of forty-eight",
      "One Line: the line follows your finger, and every segment you take answers with a click",
      "Mahjong: four copies of each design, as in a real set — the upper levels used to have twelve, and a pair was spotted instantly",
      "Sudoku shows the technique THIS board actually needs instead of a label derived from the level number: the word «extreme» covered twenty-four levels in a row and six different rules",
      "Targets: a purchased second life no longer unlocks levels — it helps you finish the round, it does not buy progress",
      "Digit span used to stop after two errors in the whole game instead of two at the same length, which measured the span shorter than it is",
      "The assessment battery now takes a round played in the prescribed setup: digit span backward on hard used to enter the report as forward on medium and be compared against the wrong norm",
    ],
  },
  {
    version: '1.230.0',
    date: '2026-08-22',
    ru: [
      "Маджонг перестал быть плоским: раньше на втором уровне лежали десять плиток в один слой — это не маджонг, там нечего разбирать. Теперь горка с первого уровня, семь разных силуэтов (черепаха, пирамида, крепость, мост, паук, бабочка, ромб) и полный набор в 144 плитки к сороковому",
      "Маджонг показывает, сколько пар ещё можно собрать: каждая третья партия упиралась в мёртвую доску, и игра об этом никак не сообщала",
      "«Соедини точки» стала настоящей игрой: поле от 5×5 к 10×10, четырнадцать цветов вместо восьми, и уровень засчитывается только когда линии закрыли всю доску",
      "«Одна линия»: двадцать четыре рисованные фигуры вместо двенадцати, и первая — не треугольник из трёх точек, а настоящий узор",
      "Новый режим «Филворды» в «Корректурной пробе»: поле букв, слово выделяется пальцем, уровень закрыт, когда разобрана каждая буква",
      "Судоку выше сорок первого уровня: доска теперь гарантированно берётся логикой без перебора, а двадцать уровней подряд перестали быть неотличимыми друг от друга",
      "Судоку больше не замирает молча на тяжёлых уровнях — пока доска собирается, экран говорит об этом и не отнимает кнопку «назад»",
      "Самурай перестал наказывать вслепую: почти половина неверных цифр отнимала жизнь, не оставляя на доске ни одной пометки",
      "«Вызов дня» больше не играет первый уровень у всех — уровень успевает загрузиться до старта",
      "Тропинка уровней дотягивается до достигнутого: пройденное выше пятнадцатого можно переиграть, раньше его просто не было на карте",
      "Партии перестали теряться: при одновременной записи из двенадцати сохранялась одна",
      "Сортировка товаров: подсказка больше не показывает ход, который игра сама же отвергнет, а доска не приезжает с уже сложенной тройкой",
    ],
    en: [
      "Mahjong stopped being flat: level two used to lay out ten tiles in a single layer — that is not mahjong, there is nothing to dismantle. Now it is a proper pile from level one, with seven silhouettes (turtle, pyramid, fortress, bridge, spider, butterfly, diamond) and the full 144-tile set by level forty",
      "Mahjong shows how many pairs are still available: every third game used to reach a dead board with no word from the game",
      "Dots Connect became a real game: the grid grows from 5×5 to 10×10, fourteen colours instead of eight, and a level counts only when the lines cover the whole board",
      "One Line: twenty-four hand-drawn figures instead of twelve, and the first is a real pattern rather than a three-dot triangle",
      "A new Fillwords mode inside Proofreading: a grid of letters, words traced with a finger, the level cleared when every letter is used",
      "Sudoku above level forty-one: a board is now guaranteed to be solvable by logic without guessing, and twenty levels in a row stopped being indistinguishable",
      "Sudoku no longer freezes silently on hard levels — while the board is being built the screen says so and keeps the back button alive",
      "Samurai stopped punishing blind: nearly half of all wrong digits took a life without leaving a single mark on the board",
      "The Daily Challenge no longer plays level one for everyone — the level now loads before the game starts",
      "The level path reaches what you have achieved: anything cleared above fifteen can be replayed, it simply was not on the map before",
      "Games stopped getting lost: of twelve simultaneous saves only one survived",
      "Goods sort: the hint no longer points at a move the game itself refuses, and the board no longer arrives with a triple already made",
    ],
  },
  {
    version: '1.229.0',
    date: '2026-08-22',
    ru: [
      "«Беглость речи» не работала вообще: счёт всегда выходил нулём, а на десяти языках игра просила слова той письменностью, которую сама же и не принимала",
      "Словарь с интервальным повторением намертво вешал приложение, если у двух слов совпадал перевод",
      "Выбор языка предлагал одиннадцать, а словарей хватало на семь: четыре игры вставали, и в зарядке из такого экрана нельзя было даже выйти",
      "«Мишени»: с 21-го уровня мишень появлялась в каждом раунде — жать всегда было безошибочной стратегией; и экран поздравлял победой после полного проигрыша",
      "Кнопка «Стоп» больше не решает судьбу уровня по-своему в каждой игре: оборванная партия не двигает уровень ни вверх, ни вниз",
      "«Ритм и высота»: один пропущенный удар в середине обнулял партию, тот же пропуск в конце стоил одной шестой — теперь ошибка стоит одинаково, где бы ни случилась",
      "Настройка задержки звука перестала угадывать по неполному набору щелчков: раньше промах по первому щелчку молча отнимал две трети у каждой следующей партии",
      "Судоку-самурай перестал наказывать вслепую: почти половина неверных цифр отнимала жизнь, не оставляя на доске ни одной пометки",
      "«Пересказ»: одно ключевое слово было написано с латинской буквой внутри и не набиралось ни при какой раскладке; и безупречный пересказ мог дать «ошибку» из-за повторов в списке ключей",
      "«Тропинки»: на небольших экранах узлы налезали друг на друга в девяти раскладках из десяти — узел прятался под соседом и не нажимался",
    ],
    en: [
      "Verbal fluency did not work at all: the score always came out zero, and in ten languages the game asked for words in a script it refused to accept",
      "The spaced-repetition vocabulary froze the app outright when two words shared a translation",
      "The language picker offered eleven languages while only seven had dictionaries: four games stalled, and in a warm-up step that screen had no way out",
      "Targets: from level 21 a target appeared in every round, making «always press» a flawless strategy; and the screen congratulated you after a complete loss",
      "The Stop button no longer decides a level's fate differently in every game: an interrupted round moves the level neither up nor down",
      "Rhythm and pitch: one missed beat in the middle zeroed the round while the same miss at the end cost a sixth — a mistake now costs the same wherever it happens",
      "Audio latency calibration no longer guesses from an incomplete set of clicks: missing the first click used to silently cost two thirds of every later round",
      "Samurai sudoku stopped punishing blind: nearly half of all wrong digits took a life without leaving a single mark on the board",
      "Story recall: one keyword was spelled with a Latin letter inside and could not be typed on any keyboard; and a flawless retelling could still register an «error» because of duplicates in the key list",
      "Trails: on smaller screens nodes overlapped in nine layouts out of ten — a node hid under its neighbour and could not be tapped",
    ],
  },
  {
    version: '1.228.0',
    date: '2026-08-22',
    ru: [
      "Судоку больше не отнимает жизнь молча: если цифра не подошла, игра говорит, какое правило её не пускает — а когда доказать нечем, честно пишет, что конфликт не местный",
      "Правило «сэндвича» переписано: «сумма цифр между 1 и 9» читалось как «цифр от 1 до 9» (а их сумма всегда 45), и подсказка выглядела бессмысленной",
      "Маджонг: 4–11% раскладов были неразбираемы, и перетасовка не спасала — теперь расклад пересобирается, а неудачная перетасовка не тратится",
      "Сортировка товаров: 57 уровней из 200 выдавались без единой свободной ниши, перемешивание теряло товар, а доска могла молча встать — всё это починено, и про тупик теперь говорят вслух",
      "«Дворец памяти» отвечает на касание места, а не только предмета — порядок теперь любой",
      "«Одна линия»: линия рисуется пальцем вдоль ребра, появились двойные и односторонние рёбра, двенадцать рисованных фигур и счёт, который сползает к нулю",
    ],
    en: [
      "Sudoku no longer takes a life in silence: when a digit is refused, the game names the rule that blocks it — and when it cannot prove one, it honestly says the conflict is not local",
      "The sandwich rule was rewritten: «sum of digits between 1 and 9» read as «digits 1 through 9» (which always add to 45), making the clue look meaningless",
      "Mahjong: 4–11% of deals were unsolvable and shuffling did not help — deals are now rebuilt, and a failed shuffle is not spent",
      "Goods sort: 57 levels out of 200 shipped without a single free niche, shuffling lost goods, and the board could silently lock — all fixed, and dead ends are now announced",
      "Memory Palace responds to tapping a spot, not only an item — either order works now",
      "One Line: the line follows your finger along the edge, double and one-way edges appeared, twelve hand-drawn shapes, and a score that drains to zero",
    ],
  },
  {
    version: '1.227.0',
    date: '2026-08-22',
    ru: [
      "Сырые игры больше не попадают в зарядку и в вызов дня — вчера их убрали с витрины, но три дороги к ним остались открытыми",
    ],
    en: [
      "Raw games no longer show up in warm-ups or the daily challenge — they left the shelf yesterday, but three paths to them stayed open",
    ],
  },
  {
    version: '1.226.0',
    date: '2026-08-22',
    ru: [
      "Выключенный звук больше не игнорируется речью: упражнение честно скажет, что ему нужен звук, вместо того чтобы молчать",
      "Двойной n-back не включается без речи — раньше немой поток обнулял результат ни за что",
      "«Поиск» считается с дальтонизмом: цвета конъюнкции разведены под все три вида",
    ],
    en: [
      "Sound off is no longer ignored by speech: the exercise says it needs sound instead of going quiet",
      "Dual n-back no longer starts without speech — a mute stream used to zero your result for nothing",
      "Visual Search respects colour blindness: the conjunction colours now separate under all three types",
    ],
  },
  {
    version: '1.225.0',
    date: '2026-08-22',
    ru: [
      "«Соедини точки» наконец про точки: концы пар — кружки, путь — линия, а не залитые квадраты",
      "Струп теперь играется при дальтонизме: раньше два цвета из четырёх сливались, и верный ответ был невозможен",
      "Семь сырых игр убраны с глаз в песочницу — в наборах остаётся только отработанное",
    ],
    en: [
      "Connect the Dots is finally about dots: endpoints are circles and the path is a line, not filled squares",
      "Stroop is now playable with colour blindness: two of the four inks used to merge, making a correct answer impossible",
      "Seven raw games moved into a sandbox — the sets now hold only finished exercises",
    ],
  },
  {
    version: '1.224.0',
    date: '2026-08-21',
    ru: [
      "Судоку вернулось в «Микро-релакс», «Дети» и «Шахматист», а Корси — в «Шахматист»: их убрал с меню наш же вход-развилка",
    ],
    en: [
      "Sudoku is back in Micro-relax, Kids and Chess Player, and Corsi is back in Chess Player: our own hub entry had hidden them from the menu",
    ],
  },
  {
    version: '1.223.0',
    date: '2026-08-21',
    ru: [
      "Заголовок и подпись на экране достижений переведены на все двенадцать языков — раньше десяти из них доставался английский",
    ],
    en: [
      "The achievements screen header and footer are translated into all twelve languages — ten of them used to get English",
    ],
  },
  {
    version: '1.222.0',
    date: '2026-08-21',
    ru: [
      "Экран достижений говорил по-русски со всеми, кроме англичан — теперь на своём языке, и дата открытия по-человечески",
      "В магазине кнопка «Применить» выглядела рабочей, когда применять нечего",
    ],
    en: [
      "The achievements screen spoke Russian to everyone but English speakers — now it uses your language, and the unlock date reads like a date",
      "In the shop, the Use button looked ready when there was nothing to use",
    ],
  },
  {
    version: '1.221.0',
    date: '2026-08-21',
    ru: [
      "Семнадцать карточек показывали снимок меню вместо игры — теперь на обложке видно, во что играешь",
    ],
    en: [
      "Seventeen cards showed a screenshot of a menu instead of the game — the cover now shows what you actually play",
    ],
  },
  {
    version: '1.220.0',
    date: '2026-08-21',
    ru: [
      "Достижения: у «Тормоза стального» вместо имени поля из кода появилось человеческое описание, а длинные названия перестали обрезаться",
    ],
    en: [
      "Achievements: Iron inhibition now reads like a sentence instead of an internal field name, and long titles no longer get clipped",
    ],
  },
  {
    version: '1.219.0',
    date: '2026-08-21',
    ru: [
      "Кнопка отзыва и питомец больше не закрывают текст внизу экрана: в магазине под ними пропадала строка про очки, в лигах — заголовок и название лиги",
    ],
    en: [
      "The feedback button and the pet no longer cover text at the bottom: the shop hid its tokens line, the leagues screen hid a heading and a league name",
    ],
  },
  {
    version: '1.218.0',
    date: '2026-08-21',
    ru: [
      "Лестница между уровнями встала по центру экрана, а строка «запускаю следующий» перестала липнуть к нижней ступени",
    ],
    en: [
      "The between-levels ladder is centred now, and the “starting next level” line no longer crowds the bottom step",
    ],
  },
  {
    version: '1.217.0',
    date: '2026-08-21',
    ru: [
      "В профиле «Скорочтение» появилась мнемоника слов и чисел — по вашему отзыву: быстро прочитать и ничего не удержать не результат",
    ],
    en: [
      "The speed-reading profile now includes mnemonics for words and numbers — from your feedback: reading fast and retaining nothing is not a result",
    ],
  },
  {
    version: '1.216.0',
    date: '2026-08-21',
    ru: [
      "Голосовые отзывы: вторая попытка починить микрофон — разрешение теперь запрашивается раньше, до загрузки страницы",
    ],
    en: [
      "Voice feedback: second attempt at the microphone — the permission bridge is now attached before the page loads",
    ],
  },
  {
    version: '1.215.0',
    date: '2026-08-21',
    ru: [
      "Заставка между уровнями: питомец поднимается по лестнице снизу вверх, и рядом видны пройденные ступени, а не только последний переход",
    ],
    en: [
      "Between-levels screen: the pet now climbs the ladder upward, and the steps you already passed stay in view — not just the last hop",
    ],
  },
  {
    version: '1.214.0',
    date: '2026-08-21',
    ru: [
      "Голосовые отзывы: приложение наконец спрашивает у системы разрешение на микрофон — без него Android три недели молча отдавал тишину вместо записи",
    ],
    en: [
      "Voice feedback: the app finally asks the system for microphone permission — without it Android silently returned silence instead of a recording for three weeks",
    ],
  },
  {
    version: '1.213.0',
    date: '2026-08-21',
    ru: [
      "«Прикидка» больше не теряет партию молча: «назад» спрашивает, а пока пишешь отзыв — партия и её часы стоят",
    ],
    en: [
      "Math Slider no longer loses your game silently: back asks first, and while you write feedback the game and its clock are paused",
    ],
  },
  {
    version: '1.212.0',
    date: '2026-08-21',
    ru: [
      "Сообщения приложения снова видны: подтверждение копирования, итог переноса прогресса и разговор про обновление молчали на всех устройствах",
      "Круг друзей объясняет отказ по-человечески: свой собственный код и переполненный круг больше не выдаются за «такого кода нет»",
    ],
    en: [
      "The app's messages are visible again: copy confirmation, the result of a progress transfer and the whole update conversation were silent on every device",
      "The friends circle explains a refusal honestly: your own code and a full circle are no longer reported as “no such code”",
    ],
  },
  {
    version: '1.211.0',
    date: '2026-08-21',
    ru: [
      "Друзья по коду приглашения: назовите свой код или введите чужой — и сравнивайте рекорды со своим кругом, а не с незнакомцами",
      "Кнопку отзыва теперь можно переставить: зажмите её и ведите, место запомнится",
      "Голосовая заметка больше не пропадает, если сеть моргнула при отправке — заливка повторяется вторым путём",
      "Незаконченная партия возвращается и во фрактальной судоку с самураем — последние две игры из девяти",
    ],
    en: [
      "Friends by invite code: share your code or enter theirs, and compare records with your own circle instead of strangers",
      "The feedback button can be moved now: press and drag it, and it stays where you put it",
      "A voice note is no longer lost when the network blinks while sending — the upload retries by a second route",
      "Your unfinished game now comes back in fractal and samurai sudoku too — the last two of nine",
    ],
  },
  {
    version: '1.210.0',
    date: '2026-08-21',
    ru: [
      "Незаконченная партия снова возвращается: в девяти играх она поднималась только у профиля по умолчанию, у остальных пропадала",
      "Голосовой отзыв записывается напрямую с микрофона — обработка звука на части телефонов отдавала пустую дорожку",
      "Во фрактальной судоку появились порталы: клетка живёт в двух сетках сразу, и вывод существует только между ними",
      "За достигнутую цель дня начисляются очки — если в этот день была хотя бы одна партия",
      "Самый сложный самурай стал по-настоящему сложным: верхняя полоса теперь требует голых пар, а не как повезёт",
      "Наборы товаров открываются по уровню: до шестого они все одинаковы, и раньше открывать нечего",
    ],
    en: [
      "Your unfinished game comes back again: in nine games it was restored only for the default profile and lost for everyone else",
      "Voice feedback now records straight from the microphone — audio processing returned an empty track on some phones",
      "Fractal sudoku gained portals: one cell lives in two grids at once, and the deduction exists only between them",
      "Reaching your daily goal now earns points — provided you actually played that day",
      "The hardest samurai is genuinely hard now: the top band requires naked pairs instead of whatever turned up",
      "Goods sets unlock by level: below level six they are all identical, so there is nothing to unlock earlier",
    ],
  },
  {
    version: '1.209.0',
    date: '2026-08-20',
    ru: [
      "Судоку объясняет свои правила на доске: что такое сумма у края, зачем отмена хода и что даёт подсветка клеток",
      "Голосовой отзыв больше не пропадает молча: видно, слышит ли вас приложение, и запись не отправится немой",
      "Вечером тихо во всех играх набора, а не только в тех, на которые жаловались: у судоку убран секундомер, победный звук молчит",
      "Выбор набора товаров стало видно: миниатюры выросли втрое и перестали налезать друг на друга",
      "Самурай перестал смешивать свои партии с обычной судоку — время и уровни двух игр больше не в одной куче",
      "Шаг зарядки больше не может уронить ваш уровень: два упражнения делали это молча",
    ],
    en: [
      "Sudoku explains its own rules on the board: what the edge sums mean, why undo exists, what cell colouring does",
      "A voice note no longer vanishes silently: you can see whether the app hears you, and a silent recording will not be sent",
      "Evenings are quiet in every game of the set, not only the ones that were complained about: Sudoku drops its stopwatch, the win sound stays off",
      "The goods set picker is legible: thumbnails grew threefold and stopped overlapping",
      "Samurai no longer mixes its rounds with plain Sudoku — times and levels of the two games are separate",
      "A warm-up step can no longer drop your level: two exercises were doing it silently",
    ],
  },
  {
    version: '1.208.0',
    date: '2026-08-20',
    ru: [
      "Судоку: три дороги сложности. Выбираете до партии, у каждой свой прогресс; пройденное на тяжёлой засчитывается и на лёгкой, обратно — нет",
      "Три судоку теперь под одним входом, а не тремя карточками среди семидесяти",
      "Очки наконец есть на что потратить в самой партии: вторая жизнь, пробный заход и щит серии",
      "Белый текст на цветных плашках стал читаемым — в 68 местах он был почти белым по белому",
      "Шесть новых игр встают на паузу, пока вы пишете отзыв, и спрашивают перед выходом",
      "В «Трекере объектов» шары больше не улетают, пока открыто окно отзыва",
      "Фрактальная судоку наконец засчитывается в ветку логики — из-за одного символа в имени её партии не считались нигде",
    ],
    en: [
      "Sudoku: three difficulty roads. You pick before the game, each keeps its own progress; what you cleared on hard counts on easy, never the other way",
      "The three Sudokus now sit behind one entry instead of three cards among seventy",
      "Points are finally worth spending inside a round: second life, practice run and streak shield",
      "White text on coloured panels is readable — in 68 places it was nearly white on white",
      "Six new games now pause while you write feedback, and ask before you leave",
      "In Object Tracker the balls no longer fly on while the feedback window is open",
      "Fractal Sudoku finally counts toward the logic branch — one character in its name kept its rounds out of everything",
    ],
  },
  {
    version: '1.207.0',
    date: '2026-08-20',
    ru: [
      "Цель дня: приложение спрашивает, ради чего вы сегодня заходите, и считает партии к ней",
      "«Рекомендуем сегодня» — три упражнения с причиной у каждого, а не выбор из 71",
      "Чистая партия платит вдвое, и видно, что и сколько принесло сегодня",
      "Вкладка истории: что менялось от раза к разу, а не сколько всего сыграно",
      "Карандашные пометки теперь и в обычной судоку, и в самурае",
      "Новый вариант судоку: термометр и клетки-суммы на одной доске",
      "На тропинке под пройденными узлами — ваше лучшее время",
      "Питомец носит бабочку на шее, а не на пузе и не на хвосте",
      "Самурай больше не молчит, пока собирает доску: видно, что идёт работа",
      "Во фрактальной судоку треть досок «уровня 20» была уровнем 16 с другой надписью — теперь ступени настоящие",
      "На уровнях 26–30 фрактала треть сеток была уже виденной, просто повёрнутой",
    ],
    en: [
      "Goal of the day: the app asks what you came for today and counts rounds toward it",
      "Recommended today — three exercises, each with a reason, instead of picking from 71",
      "A clean round pays double, and you can see what earned what today",
      "History tab: what changed from time to time, not how much you played in total",
      "Pencil marks now in classic Sudoku and Samurai too",
      "A new Sudoku variant: thermometers and sum cages on one board",
      "Your best time now sits under each cleared node on the level path",
      "The pet wears its bow tie on the neck, not on the belly or the tail",
      "Samurai no longer goes silent while it builds a board",
      "In Fractal Sudoku a third of “level 20” boards were level 16 with a different label — the tiers are real now",
      "On fractal levels 26-30 a third of the grids were ones you had already seen, just rotated",
    ],
  },
  {
    version: '1.206.3',
    date: '2026-08-19',
    ru: [
      "Семь новых упражнений — в каталоге стало 71",
      "«Дворец памяти» — метод мест: маршрут, предметы, проверка вперёд и назад",
      "«Ритм и высота» — первое упражнение на слух, без слов и микрофона",
      "На тропинке видно ступень сложности словом, а не голый номер",
      "Отмена, подсказка и перемешать — отдельным рядом; низ экрана только для ответа",
      "Самурай, SET и «Сортировка товаров» спрашивают перед выходом — долгая партия не пропадает",
      "Рекорды теперь в шести играх, а не в двух; без сети видно ваш личный",
      "В «Сортировке товаров» шкаф больше не выглядит дырявым: с 3-го уровня форма вырезает ниши, и на их месте теперь доска, а не пустота",
      "Пять новых игр заговорили на вашем языке: внутри партии они знали только русский и английский",
      "«Числовая шкала»: одно подтверждение вместо двух",
      "Дневной перерыв считается с вашим набором упражнений",
      "Тропинка уровней снова видна. Она не показывалась почти нигде: карточка схлопывалась в полоску, подпись «Уровень 1 / 52» вставала по букве в столбик, питомец и звёзды пропадали. Держалось до поворота экрана — то есть у большинства всегда",
      "«Сортировка товаров» переделана: у каждого уровня своя цель, появились препятствия, товар можно тащить пальцем, есть отмена хода и подсказка. Разных уровней стало 59 вместо 13",
      "Между уровнями теперь короткая передышка с картинкой, и питомец на глазах переходит на следующий уровень",
      "Выход из игры больше не стирает партию. Раньше 20 минут маджонга исчезали от одного промаха по «назад», и вопроса не задавала ни одна из 64 игр",
      "Отмена хода — в маджонге, анаграммах, самурае и фрактальной судоку",
      "Название игры и кнопку «Начать» стало видно на 59 экранах: они были белым по светлому, и на части экранов текст физически не читался",
      "«Фрактальное судоку» было непроходимо вовсе — в корневую сетку нельзя было вводить цифры. Теперь играется целиком, уровней 30 вместо 15",
      "«Судоку-самурай»: ступени сложности стали настоящими (раньше все уровни решались одним приёмом), партия сохраняется при выходе, в клетку можно попасть пальцем",
      "В SET видно, сколько осталось на расклад. С 11-го уровня время режется с 26 секунд до 10, и уровень терялся по часам, которых никто не показывал",
      "Числа в шапках подписаны словами на 51 экране — вместо «A 12», «μ8», «Span 5»",
      "Правила уровней переведены на все 12 языков. Раньше десять языков читали объяснение новой механики по-английски",
      "Вечером и ночью звук глушится на 57 экранах: вечерний набор задуман как успокоение, а писк на каждое действие делал обратное",
      "Появился щадящий режим движения для тех, у кого от анимаций кружится голова",
      "Новый профиль «Новинки» — витрина свежего и существенно обновлённого",
    ],
    en: [
      "Seven new exercises — the catalogue now holds 71",
      "Memory Palace — the method of loci: a route, items, recall both ways",
      "Rhythm and Pitch — the first exercise for the ear, no words, no microphone",
      "The level path names the difficulty tier in words, not a bare number",
      "Undo, hint and shuffle sit in their own row; the bottom is for answering",
      "Samurai, SET and Sort the Goods ask before you leave — a long game is not lost",
      "Leaderboards cover six games now, not two — offline you see your best",
      "Sort the Goods no longer looks broken: from level 3 the shape cuts out niches, and those spots are solid wood now, not a hole",
      "Five new games now speak your language: inside a round they only knew Russian and English",
      "Number Line takes one confirmation instead of two",
      "The midday break respects your own set of exercises",
      "The level path is visible again. It was showing almost nowhere: the card collapsed to a sliver, the “Level 1 / 52” caption stacked one letter per line, and the pet and stars vanished. It lasted until you rotated the screen — for most people, forever",
      "Sort the Goods is rebuilt: every level states its own goal, obstacles appeared, goods can be dragged, and there is undo and a hint. Distinct levels went from 13 to 59",
      "Levels are now separated by a short breather with a picture, and the pet visibly walks on to the next one",
      "Leaving a game no longer wipes your board. Twenty minutes of Mahjong used to disappear from one stray tap on “back”, and none of the 64 games asked first",
      "Undo — in Mahjong, Anagrams, Samurai Sudoku and Fractal Sudoku",
      "Game titles and the Start button are readable on 59 screens: they were white on light, and on some screens the text was physically unreadable",
      "Fractal Sudoku was unwinnable outright — the root grid took no input at all. It is now fully playable, with 30 levels instead of 15",
      "Samurai Sudoku: the difficulty ladder became real (every level used to fall to a single technique), the game saves when you leave, and cells can be hit with a finger",
      "SET now shows how long is left on the current deal. From level 11 the time is cut from 26 seconds to 10, and levels were lost to a clock nobody displayed",
      "Numbers in headers are labelled with words on 51 screens — instead of “A 12”, “μ8”, “Span 5”",
      "Level rules are translated into all 12 languages. Ten languages used to read the explanation of a new mechanic in English",
      "Sound is muted on 57 screens during the evening and night warm-up: that set exists to wind down, and a beep on every action did the opposite",
      "A reduced-motion mode arrived for people who get dizzy from animation",
      "A new “What’s new” profile — a shelf for fresh and substantially reworked exercises",
    ],
  },
  {
    version: '1.204.0',
    date: '2026-08-19',
    ru: [
      'Вечерняя зарядка больше не торопит: в «Отличиях» убран обратный отсчёт, у маджонга скрыт секундомер. Вечерний набор задуман как успокоение перед сном, а таймер делал ровно обратное',
      'Не успели раунд — теряете только его. Раньше просроченный раунд заканчивал весь уровень и съедал оставшиеся попытки',
      'Пока вы пишете отзыв, игра стоит на паузе. Раньше время шло, и партия могла закончиться, пока вы про неё рассказывали',
      'В PRL наконец сказано, что происходит: угадывать не нужно. Стороны молча меняются местами, и две ошибки подряд после удачной серии означают, что правило сменилось',
      'Полки в «Сортировке товаров» больше не обрезаются снизу',
      '⚠️ Приложение всё ещё требует ВПН, и это пока не решено. Отчёты теперь сообщают нам, каким путём они доехали, — без этого разобраться не получалось',
    ],
    en: [
      'The evening warm-up no longer rushes you: Spot the Difference lost its countdown and Mahjong its stopwatch. The evening set exists to wind down, and a timer did the opposite',
      'Running out of time now costs you that round only. Before, one late round ended the whole level and ate the remaining tries',
      'The game pauses while you write feedback. Time used to keep running, so a round could end while you were describing it',
      'PRL finally says what is going on: there is nothing to guess. The sides swap silently, and two errors in a row after a good streak mean the rule has changed',
      'Shelves in Sort the Goods are no longer cut off at the bottom',
      '⚠️ The app still needs a VPN in some networks and that is not solved yet. Reports now tell us which route they took — without that we could not investigate',
    ],
  },
  {
    version: '1.203.0',
    date: '2026-08-14',
    ru: [
      'Голосовая заметка больше не пишется дольше положенного: приехала запись на 5,5 минуты при потолке в три, потому что счётчик останавливался, когда экран гас. Теперь потолок держится независимо от этого',
      '⚠️ Если ваша голосовая заметка приходит немой — это известная беда, мы её ещё ищем. Пока запись получилась без звука, приложение говорит об этом сразу: продублируйте текстом, иначе до нас ничего не дойдёт',
    ],
    en: [
      'A voice note can no longer run past its limit: one arrived at 5.5 minutes against a 3-minute cap because the counter stalled when the screen went dark. The cap now holds regardless',
      '⚠️ If your voice note arrives silent, that is a known problem we are still chasing. When a recording captures no sound the app now says so immediately — please retype it, otherwise nothing reaches us',
    ],
  },
  {
    version: '1.202.0',
    date: '2026-08-14',
    ru: [
      'В карточке профиля было написано «Все 48 тренажёров» — столько их было когда-то. Сейчас их 63, и число теперь считается само, а не вписано руками',
    ],
    en: [
      'The profile card said “All 48 trainers” — that was the count long ago. There are 63 now, and the number is counted automatically instead of being typed in',
    ],
  },
  {
    version: '1.201.0',
    date: '2026-08-14',
    ru: [
      'В магазине появилась «Бабочка» за 300 очков — на шею питомцу. Бантик при этом остаётся заколкой на голове: теперь это два разных предмета',
    ],
    en: [
      'A bow tie has appeared in the shop for 300 points — for your pet’s neck. The bow stays a hair clip on the head: they are two different items now',
    ],
  },
  {
    version: '1.200.0',
    date: '2026-08-14',
    ru: [
      'Пройденный уровень можно переиграть прямо с тропинки: нажмите на любой пройденный узел, и «Начать» запустит именно его. Звёзды хранятся по лучшему результату, так что второй заход может оценку только улучшить',
      'Провал на переигровке не понижает ваш уровень — вы сами вернулись в лёгкое, это не повод считать, что стало трудно. Выше своего рекорда тропинка не пускает',
      'Профиль ребёнка больше не подхватывает уровень взрослого. Достижения раздельные по профилям, а история раундов хранилась общей — новый профиль стартовал с чужой ступени',
    ],
    en: [
      'Any completed level can be replayed straight from the path: tap a completed node and Start will launch that one. Stars keep your best result, so a second run can only improve the rating',
      'Failing a replay does not lower your level — you chose to go back to an easier one, which is no reason to treat it as difficulty. The path will not let you jump above your record',
      'A child profile no longer inherits an adult level. Progress was per profile but round history was shared, so a fresh profile started at someone else’s step',
    ],
  },
  {
    version: '1.199.0',
    date: '2026-08-14',
    ru: [
      'Бант вернулся на голову заколкой и больше не закрывает питомцу морду. Раньше он держался на точке, которая называлась «шея», но лежала выше макушки — когда точки пересчитали честно, бант съехал на лицо',
    ],
    en: [
      'The bow is back on the head as a hair clip and no longer covers the pet’s face. It used to hang off a point called “neck” that actually sat above the skull — once the points were measured honestly, the bow slid down onto the face',
    ],
  },
  {
    version: '1.198.0',
    date: '2026-08-13',
    ru: [
      'Появилась настоящая фоновая музыка — шесть спокойных инструментальных треков по две минуты: под дыхание, под утро, под вечер, под счёт. Раньше «музыка» была четырьмя аккордами, синтезированными на лету, и в отзывах это честно назвали «3 ноты»',
      'Музыка по-прежнему выключена по умолчанию и включается в настройках. Треки идут вперемешку и тихо — фоном под упражнением, а не вместо него',
    ],
    en: [
      'Real background music at last — six calm instrumental tracks of about two minutes each: for breathing, for mornings, for evenings, for counting. What used to be called music was four chords synthesised on the fly, and a tester fairly called it “3 notes”',
      'Music is still off by default and turns on in settings. Tracks play shuffled and quiet — under the exercise, not instead of it',
    ],
  },
  {
    version: '1.197.0',
    date: '2026-08-13',
    ru: [
      'Все упражнения устроены одинаково: уровень или счётчик прохождений, тропинка с вашим питомцем и общий итог со звёздами. Раньше девять игр шли мимо: у них не копились звёзды и не считалась серия чистых',
      'Прогресс больше не теряется при сбросе или смене профиля. Достигнутые уровни хранились только одним ключом — теперь они восстанавливаются из истории ваших тренировок на этом устройстве',
      'Дыхание тоже считает пройденные подходы и показывает их на тропинке',
    ],
    en: [
      'Every exercise now works the same way: a level or a run counter, a path with your pet on it, and one shared result screen with stars. Nine games used to bypass all of that — no stars collected, no clean-run streak',
      'Progress no longer disappears when a profile is reset or switched. Levels lived behind a single key; they are now rebuilt from your own training history on this device',
      'Breathing counts completed sessions too and shows them on the path',
    ],
  },
  {
    version: '1.196.0',
    date: '2026-08-13',
    ru: [
      'Колпак наконец сидит НА голове, а не висит над ней. Заодно очки съехали на глаза, а бант — под подбородок: точки крепления были задраны к верху картинки у всех трёх обликов',
      'Маджонг стал сложнее по делу: перетасовка теперь ресурс (первые пять уровней без счёта, дальше 3 → 2 → 1 на уровень), а выше 15-го пирамида растёт в четыре и пять слоёв',
      'Итог уровня показывается ПОВЕРХ доски в маджонге, сортировке, парах, судоку, ханойской башне и других — собранное поле остаётся на экране',
      'Уровни появились там, где их не было: гимнастика глаз, пересказ, фрактальная судоку. В Iowa, RMET, словаре и беглости речи вместо уровня счётчик прохождений — это проверенные методики, крутить в них сложность нельзя',
      'Переключатель «Уровни / Свободно» на экране настроек: раньше свободная игра пряталась кнопкой под всеми настройками',
      'Возврат очков за зарядки, сорванные прошлой ошибкой',
    ],
    en: [
      'The party hat finally sits ON the head instead of floating above it. Glasses moved onto the eyes and the bow under the chin too: mount points were skewed toward the top of the frame on all three skins',
      'Mahjong is harder where it counts: the shuffle is a resource now (unlimited for the first five levels, then 3 → 2 → 1 per level), and past level 15 the pyramid grows to four and five layers',
      'The level result now appears OVER the board in Mahjong, Goods Sort, Picture Pairs, Sudoku, Tower of Hanoi and others — the board you just cleared stays on screen',
      'Levels arrived where there were none: Eye Gymnastics, Story Recall, Fractal Sudoku. Iowa, RMET, Vocabulary and Verbal Fluency count completed runs instead — those are validated tests and their difficulty must not be tampered with',
      'A “Levels / Free” switch on the settings screen: free play used to hide behind a button below every setting',
      'Points returned for warm-ups broken by an earlier bug',
    ],
  },
  {
    version: '1.195.0',
    date: '2026-08-13',
    ru: [
      'Тропинка уровней вместо строки с номерами: цепочка нейронов, пройденное горит, впереди пунктир, вехи-боссы крупнее. На текущем узле сидит ваш питомец — видно, где вы сейчас',
      'Зарядка больше не вылетает: игра запускала следующий уровень, пока зарядка уводила на следующее упражнение. Два таймера спорили за один экран',
      'Огоньки серии восстановлены: сбой чтения стирал историю дней. Прошлые дни подняты из ваших же тренировок',
      'Судоку в зарядке: проигрыш больше не запирает на одном шаге — зарядка едет дальше',
      'Гимнастика для глаз получила 15 уровней: с каждым дольше проработка и быстрее точка. Ручные настройки остались — это свободный режим',
    ],
    en: [
      'A level path instead of a row of numbers: a chain of neurons, the road behind lit up, dashes ahead, boss milestones larger. Your pet sits on the current node so you can see where you are',
      'Warm-up no longer drops out: the game started the next level while the warm-up moved on to the next exercise. Two timers fought over one screen',
      'Streak flames restored: a failed read wiped the day history. Past days were rebuilt from your own sessions',
      'Sudoku in warm-up: losing no longer traps you on one step — the warm-up moves on',
      'Eye Gymnastics now has 15 levels: each one runs longer and moves the dot faster. Manual settings stay — that is free mode',
    ],
  },
  {
    version: '1.194.0',
    date: '2026-08-13',
    ru: [
      'Фрактальная судоку: за каждой клеткой верхней сетки спрятана целая судоку. Решаете нижнюю — её цифра встаёт в корневую',
      'Сортировка товаров стала настоящей: на первом уровне пустовали две трети поля, теперь занято больше половины и типов больше',
      'Колпак питомца наконец сидит НА голове, а не висит над ней — точка крепления у кота стояла на кончиках антенн',
      'Карточки игр: на телефоне снова две колонки. Была одна растянутая, и между описанием и «Тренируем» пустовало 218 точек',
      'Описание игры свернулось в строку «Об игре» во всех 56 играх — экран открывается сразу настройками',
      'Кнопка «начать» прибита к низу в 23 играх: раньше до неё приходилось доскроллить',
      'Кнопки по всему приложению доведены до размера, при котором палец попадает: было 123 мелких из 618, стало ноль',
      'Японский переведён полностью — был наполовину. Теперь все 12 языков закрыты',
      'Иконка приложения на Windows и macOS обновлена: настольные сборки собирались из старого файла и выходили со старым логотипом',
    ],
    en: [
      'Fractal Sudoku: behind every cell of the top grid hides a whole sudoku. Solve a lower grid and its digit moves up into the root',
      'Goods Sort is a real puzzle now: level one left two thirds of the board empty; it is over half full and has more types',
      'The pet hat finally sits ON the head instead of floating above it — the cat’s mount point was on the antenna tips',
      'Game cards: two columns again on phones. One stretched column left 218 points of emptiness between the text and the badge',
      'The game description folded into an “About game” row across all 56 games — screens open straight into settings',
      'The Start button is pinned to the bottom in 23 games; you used to have to scroll down to it',
      'Buttons across the app now meet a reliable finger-tap size: 123 of 618 were below it, now none',
      'Japanese is fully translated — it was half done. All 12 languages are complete',
      'The app icon on Windows and macOS is updated: desktop builds were made from an old file and shipped the old logo',
    ],
  },
  {
    version: '1.193.0',
    date: '2026-08-12',
    ru: [
      'Судоку: цифры на клавиатуре стали крупнее, у каждой свой цвет, и сама клавиатура переехала под доску — раньше между ними была пустота почти в пол-экрана',
      'Судоку: подсказка, отмена и цвет переехали наверх, а выбор режима и справка — вниз к кнопке «играть». Игра открывается сразу настройками, описание свернулось в строку «Об игре»',
      'Судоку: цифра рядом с кружком или заливкой больше не выглядит выцветшей — она рисуется чёрным поверх любой подложки (по многократным просьбам игроков)',
      'Ханойская башня: диски можно перетаскивать пальцем. Нажатия по стержням продолжают работать',
      'На компьютере играм можно управлять с клавиатуры: цифры ставят, Backspace стирает, стрелки ходят по доске',
      'Судоку-самурай появился в каталоге игр — раньше его можно было найти только внутри обычной судоку',
      'Кнопки по всему приложению стали крупнее: 123 из 440 были меньше размера, при котором палец попадает надёжно',
      'Купленный цвет интерфейса теперь виден на главной, а не только в настройках',
      'Кнопка зарядки на главной честно подписана «Выбрать» — она открывает выбор набора, а не запускает его',
    ],
    en: [
      'Sudoku: bigger, colour-coded number keys, moved right under the board — there used to be half a screen of emptiness between them',
      'Sudoku: hint, undo and colour moved to the top bar; mode and rules moved down next to Play. The game now opens straight into settings, with the description folded into an “About game” row',
      'Sudoku: a digit sitting on a circle or a tint no longer looks washed out — it is drawn in solid black over any backdrop',
      'Tower of Hanoi: drag discs with your finger. Tapping the pegs still works',
      'On desktop you can play with the keyboard: digits enter, Backspace clears, arrows move around the board',
      'Samurai Sudoku is now in the game catalogue — previously reachable only from inside regular Sudoku',
      'Buttons across the app got bigger: 123 of 440 were below a reliable finger-tap size',
      'The interface colour you buy is now visible on the home screen, not just in settings',
      'The workout card now says “Choose” — it opens the set picker rather than starting a set',
    ],
  },
  {
    version: '1.192.0',
    date: '2026-08-12',
    ru: [
      'Приложение больше не падает, если выключить кнопку отзыва в настройках — раньше после этого не открывался ни один экран',
      'Вибрация наконец работает на Android: приложению не хватало системного разрешения, поэтому настройка включалась, а вибрации не было',
      'Судоку: в описании правил были указаны не те уровни — точки Кропки стоят на 34-м, а кривые блоки только на 50-м. Добавлены сэндвич, термометры и стрелки, о которых раньше не говорилось',
      'Режим для дальтоников теперь честно пишет, где именно он работает',
      'Из окна правил судоку снова можно отправить отзыв',
      'Гимнастика для глаз и Дыхание на главной встали ровно — раньше карточки разъезжались по высоте',
      'Названия зарядок и подписи виджета отзыва переведены на все 12 языков — раньше девять языков видели их по-английски',
    ],
    en: [
      'The app no longer crashes if you switch the feedback button off in settings — after that no screen would open at all',
      'Vibration finally works on Android: the app was missing a system permission, so the setting turned on but nothing happened',
      'Sudoku: the rules described the wrong levels — kropki dots start at 34, irregular blocks only at 50. Sandwich, thermometers and arrows were missing from the list entirely',
      'Colorblind mode now says honestly where it applies',
      'You can send feedback from the Sudoku rules window again',
      'Eye Gymnastics and Breathing cards on the home screen line up — they used to sit at different heights',
      'Warm-up names and feedback labels are translated into all 12 languages — nine languages used to see them in English',
    ],
  },
  {
    version: '1.191.0',
    date: '2026-08-12',
    ru: [
      'Вечерняя зарядка больше не вылетает: в сортировке товаров кнопки были вложены друг в друга, и от этого рвались нажатия',
      'Приложение запускается без интернета: раньше оно ждало недоступный адрес — теперь сразу берёт рабочий, а прямой перепроверяет фоном',
      'Маджонг и сортировка в зарядке перестали сбрасывать уровень: партия стартовала раньше, чем прогресс успевал загрузиться',
      'Судоку: незаконченная партия сохраняется — вышли из игры и вернулись, доска на месте. Добавлена отмена хода и раскраска клеток',
      'Судоку: в справке снова есть правила текущего варианта, а на карте уровней видно ступень сложности',
      'Гимнастика для глаз: точка внизу больше не уходит за край экрана',
      'Фонематическая беглость: серия снова запускается — набор букв не подходил под язык профиля',
      'История: буквы в поле для числа больше не прячутся за клавиатурой',
      'Новое: календарь серии тренировок, карточка «Продолжить партию» на главной, выбор первой игры при запуске',
      'На экране итога Шульте и N-back виден лучший результат среди игроков',
      'Отмена хода появилась в Ханойской башне и Башне Лондона',
      'Голосовая заметка: теперь её можно прослушать до отправки — микрофон иногда пишет шум вместо голоса',
      'Настройки: переключатели получили подписи для озвучивания экрана',
    ],
    en: [
      'The evening warm-up no longer crashes: in Goods Sort the buttons were nested inside each other, which broke taps',
      'The app starts without internet: it used to wait for an unreachable address — now it takes the working one at once and rechecks the direct one in the background',
      'Mahjong and Goods Sort stopped resetting your level in the warm-up: the round started before progress had loaded',
      'Sudoku: an unfinished game is saved — leave and come back, the board is still there. Undo and cell colouring added',
      'Sudoku: the help shows the current variant’s rule again, and the level map shows each level’s difficulty',
      'Eye gym: the dot at the bottom no longer slips off the screen',
      'Phonemic fluency: the round starts again — the letter set did not match the profile language',
      'Story recall: the number field no longer hides behind the keyboard',
      'New: a training streak calendar, a “Continue game” card on the home screen, and a first-game picker at launch',
      'Schulte and N-back result screens now show the best score among players',
      'Undo arrived in the Tower of Hanoi and the Tower of London',
      'Voice note: you can now play it back before sending — the microphone sometimes records noise instead of your voice',
      'Settings: the switches now have labels for screen readers',
    ],
  },
  {
    version: '1.190.2',
    date: '2026-08-07',
    ru: [
      'Голосовая заметка: если микрофон не отдал звук, приложение скажет об этом сразу — раньше запись уходила немой, а на экране всё выглядело удачно',
      'Приложение стало легче: из сборки убраны неиспользуемые ресурсы',
    ],
    en: [
      'Voice note: if the microphone gave no sound, the app now says so right away — recordings used to go out silent while the screen looked fine',
      'The app got lighter: unused resources are stripped from the build',
    ],
  },
  {
    version: '1.189.0',
    date: '2026-08-07',
    ru: [
      'Питомец больше не садится на кнопку «Начать» — на экранах с нижней панелью он ходит выше неё',
      'Поиск фигур: образец искомой фигуры было не видно — он рисовался белым по белому',
    ],
    en: [
      'The pet no longer sits on the Start button — on screens with a bottom bar it walks above it',
      'Visual Search: the target shape sample was invisible — it was drawn white on white',
    ],
  },
  {
    version: '1.188.0',
    date: '2026-08-07',
    ru: [
      'Судоку с правилом «соседи не отличаются на единицу» (уровни 22–25) больше не заставляет ждать: доска собиралась полторы минуты, теперь секунду',
      'Сложность по технике решения заработала ещё на трёх правилах — несоседние числа, стрелки и термометры',
    ],
    en: [
      'Sudoku with the “neighbours differ by more than one” rule (levels 22–25) no longer keeps you waiting: the board took a minute and a half to build, now about a second',
      'Technique-based difficulty now also covers three more rules — non-consecutive, arrows and thermometers',
    ],
  },
  {
    version: '1.187.0',
    date: '2026-08-07',
    ru: [
      'Судоку: сложность наконец растёт по уровням. Раньше уровень задавал число пустых клеток, а они могут заполняться совсем механически — поэтому 34-й выходил легче 12-го. Теперь уровень задаёт, какой приём решения понадобится',
      'Судоку: у каждого уровня гарантированно ровно одно решение — это проверяется при каждой сборке для всех 52 уровней, а не на глаз',
    ],
    en: [
      'Sudoku: difficulty finally grows with the level. It used to be set by the number of empty cells, which can be filled purely mechanically — that is why level 34 felt easier than 12. Now the level sets which solving technique you will need',
      'Sudoku: every level is guaranteed to have exactly one solution — checked on every build across all 52 levels, not by eye',
    ],
  },
  {
    version: '1.186.0',
    date: '2026-08-06',
    ru: [
      'Вызов дня снова засчитывает уровни: раньше он запускался как шаг зарядки, а там уровни намеренно не растут — можно было пройти идеально и остаться на первом',
      'Вечерняя зарядка больше не повторяет утреннюю игру: парные картинки заменены маджонгом',
    ],
    en: [
      'The daily challenge counts levels again: it used to launch as a workout step, where levels intentionally do not grow — you could play perfectly and stay on level one',
      'The evening workout no longer repeats a morning game: picture pairs replaced with mahjong',
    ],
  },
  {
    version: '1.185.0',
    date: '2026-08-06',
    ru: [
      'Судоку: на уровнях с кружками и квадратиками введённая цифра больше не «выцветает» — она читается сразу, не дожидаясь снятия выделения',
      'Главный экран стал компактнее: шапка занимает вдвое меньше, игры начинаются выше',
      'Кубок, магазин, статистика и настройки больше не переносятся на отдельную строку',
    ],
    en: [
      'Sudoku: on levels with circles and squares the digit you place no longer looks washed out — it reads right away, without deselecting the cell',
      'The home screen is tighter: the header takes half the space, games start higher',
      'Trophy, shop, stats and settings no longer wrap onto their own row',
    ],
  },
  {
    version: '1.184.0',
    date: '2026-08-06',
    ru: [
      'Зарядка больше не проглатывает игры: если нажать «Далее» самому, следующая игра не пропускается. Из-за этого вечерний набор превращался в одну игру и дыхание',
      'Вечерняя зарядка — четыре упражнения',
      'Зарядка — одна кнопка: утренняя, дневная, вечерняя и ночная выбираются на одном экране',
      'Подпись на главной больше не застревает: утром показывает утреннюю, а не ту, что была при запуске',
      'Игры внутри зарядки запускаются сами — больше не нужно жать «Начать» на каждом шаге',
    ],
    en: [
      'A workout no longer swallows games: tapping Next yourself no longer skips the following game. That is what turned the evening set into one game and breathing',
      'Evening workout now has four exercises',
      'Workout is one button now: morning, daytime, evening and night are picked on a single screen',
      'The label on the home screen no longer gets stuck — in the morning it shows the morning workout',
      'Games inside a workout start on their own — no more tapping Start at every step',
    ],
  },
  {
    version: '1.183.0',
    date: '2026-08-03',
    ru: ['Аксессуары питомца садятся на место на всех трёх обликах — колпак на макушку, бант на шею, очки на глаза'],
    en: ['Pet accessories now sit correctly on all three looks — hat on the head, bow on the neck, glasses on the eyes'],
  },
  {
    version: '1.182.0',
    date: '2026-08-03',
    ru: [
      'Зарядка есть каждый день — по средам она больше не пустует',
      'Среда закрывает рабочую память: n-back, Корси, ряды цифр и анаграммы',
    ],
    en: [
      'A workout every day — Wednesday is no longer empty',
      'Wednesday covers working memory: n-back, Corsi, digit span and anagrams',
    ],
  },
  {
    version: '1.181.0',
    date: '2026-08-03',
    ru: [
      'Экран больше не гаснет посреди дыхательной сессии',
      'Вдох, задержка и выдох звучат по-разному — упражнение можно делать с закрытыми глазами',
      'Перед первым вдохом три секунды на «устройся поудобнее»',
      'Ночью экран дыхания приглушён — яркий свет в три часа не помогает уснуть',
    ],
    en: [
      'The screen no longer sleeps in the middle of a breathing session',
      'Inhale, hold and exhale sound different — you can do the exercise with your eyes closed',
      'Three seconds to get comfortable before the first inhale',
      'At night the breathing screen is dimmed — bright light at 3am does not help you sleep',
    ],
  },
  {
    version: '1.180.0',
    date: '2026-08-03',
    ru: [
      'У каждой техники дыхания своя фигура: квадрат, треугольник или круг — по ней точка и бежит',
      'Вдох теперь идёт вверх, задержка видна как движение по стороне, выдох — вниз',
      'В выборе техники видно её фигуру, настоящее название и ритм отдельной строкой',
    ],
    en: [
      'Each breathing technique has its own shape — square, triangle or circle — and the dot travels along it',
      'The inhale now goes upward, the hold reads as movement along a side, the exhale goes down',
      'The technique list shows the shape, the real name and the rhythm on its own line',
    ],
  },
  {
    version: '1.179.0',
    date: '2026-08-03',
    ru: [
      'Зарядка — одна кнопка вместо двух: подпись меняется по времени суток, а набор выбирается на своём экране',
      'Появились дневной перерыв и ночное «Не спится» — только дыхание, без очков и без стрика',
      'Дыхание вынесено на главную отдельной кнопкой и осталось шагом вечернего набора',
      'В «Числовых парах» справка объясняет, как играть, а не только зачем',
      'На экране питомца подписано, что ряд картинок — это его внешность, а не другие персонажи',
    ],
    en: [
      'One workout button instead of two: the label follows the time of day, the set is chosen on its own screen',
      'Added a daytime break and a night “Can’t sleep” — breathing only, no points, no streak',
      'Breathing is now its own button on the home screen and still a step of the evening set',
      'Number Bonds help explains how to play, not just why',
      'The pet screen now says the row of pictures is how he looks, not other characters',
    ],
  },
  {
    version: '1.178.0',
    date: '2026-08-02',
    ru: [
      'Вечерний комплекс проходится целиком: средний шаг застревал и его приходилось бросать',
      'В дыхании видно, какой это шаг комплекса — раньше экран выглядел как отдельная игра',
      'Поиск предметов: сказано, что фигуру надо искать в любом повороте',
    ],
    en: [
      'The before-sleep set can be completed: the middle step used to get stuck',
      'Breathing shows which step of the set it is — it used to look like a standalone game',
      'Visual Search now says the shape can appear in any rotation',
    ],
  },
  {
    version: '1.177.0',
    date: '2026-08-02',
    ru: ['Написанный отзыв больше не пропадает, если закрыть окно и вернуться'],
    en: ['A feedback draft is no longer lost if you close the window and come back'],
  },
  {
    version: '1.175.0',
    date: '2026-08-02',
    ru: [
      'Вибрация заработала на телефоне — раньше тумблер сохранялся, но ничего не включал',
      'Кнопки отзываются на нажатие короткой вибрацией',
      'Питомец больше не мигает и не пропадает на мгновение',
      'Отправка отзыва не зависает навсегда: если связь не тянет, отзыв уходит без вложения',
      'Сообщить о проблеме можно прямо из окна с правилами',
      'Режим для дальтоников теперь работает и в Струпе, и в SET',
      'Судоку: цифра в кружке или квадрате видна нормально, а не полупрозрачной',
      'Карточки «Вызов дня» и «Гимнастика для глаз» одной высоты',
      'Вечерний комплекс: средний шаг стал 10 раундов вместо 20 — шаги сопоставимы',
      'Очень крупный системный шрифт больше не ломает подписи на кнопках',
    ],
    en: [
      'Vibration works on the phone — the toggle used to save but switch nothing on',
      'Buttons answer a press with a short vibration',
      'The pet no longer blinks or vanishes for a moment',
      'Sending feedback no longer hangs forever: on a weak connection it goes without the attachment',
      'You can report a problem straight from the rules window',
      'Colorblind mode now works in Stroop and SET too',
      'Sudoku: a digit inside a circle or square is properly visible, not half-transparent',
      'The “Daily challenge” and “Eye gym” cards are the same height',
      'Evening set: the middle step is 10 rounds instead of 20 — steps are comparable',
      'A very large system font no longer breaks button labels',
    ],
  },
  {
    version: '1.174.0',
    date: '2026-08-02',
    ru: [
      'Совет Синапса «во что поиграть» открывает игру, а не пустой экран с ошибкой',
      'Подсказка ходячего питомца ломалась так же — тоже починена',
    ],
    en: [
      'Synapse’s “what to play” tip now opens the game instead of an error page',
      'The walking pet’s tip was broken the same way — fixed too',
    ],
  },
  {
    version: '1.173.0',
    date: '2026-08-02',
    ru: [
      'Блок «Починили по твоим отзывам» теперь начинается с благодарности, а не заканчивается ею — раньше её было не видно',
      'Профиль FREE называется «Стандарт»: девять тренажёров — это подобранный набор для старта, а не урезанная проба',
    ],
    en: [
      'The “Fixed from your reports” block now opens with a thank-you instead of ending with one — it used to be off-screen',
      'The FREE profile is now “Standard”: nine trainers are a curated starting set, not a cut-down trial',
    ],
  },
  {
    version: '1.172.0',
    date: '2026-08-02',
    ru: [
      'После отправки отзыва видно, дошла ли голосовая запись — раньше «спасибо» выглядело одинаково в обоих случаях',
      'Если связи нет, отзыв сохраняется и уходит сам — вместе с записью, а не без неё',
    ],
    en: [
      'After sending a report you can see whether the voice recording arrived — “thanks” used to look the same either way',
      'With no connection the report is saved and sends itself later — with the recording, not without it',
    ],
  },
  {
    version: '1.171.0',
    date: '2026-08-02',
    ru: [
      'Отзыв можно отправить одним голосом, без текста — раньше кнопка нажималась, а ничего не уходило',
      'Выбор персонажа теперь листается пальцем — четвёртая карточка не влезала на узкие экраны',
    ],
    en: [
      'A voice-only report now sends — the button used to press with nothing happening',
      'The character picker scrolls sideways — the fourth card did not fit narrow screens',
    ],
  },
  {
    version: '1.170.0',
    date: '2026-08-02',
    ru: [
      'Микрофон в отзывах заработал — не хватало разрешения на запись',
      'Отзывы уходят и без VPN, а при обрыве связи не пропадают, а досылаются потом',
      'На экране между играми видно, какая игра уже сыграна, а какая следующая',
      'Синапс подсказывает, во что поиграть, чтобы подтянуть отстающую шкалу',
    ],
    en: [
      'The microphone in feedback works — the recording permission was missing',
      'Feedback now sends without a VPN, and is queued instead of lost when offline',
      'The between-games screen now shows which game is already played',
      'Synapse suggests what to play to pull up your weakest skill',
    ],
  },
  {
    version: '1.169.0',
    date: '2026-08-01',
    ru: [
      'SET: когда время вышло, игра показывает сет, который был на столе — а не меняет доску молча',
      'WCST: видно, сколько верных подряд осталось до смены правила',
    ],
    en: [
      'SET: when time runs out the game shows the SET that was on the table instead of silently redealing',
      'WCST: you can see how many correct answers are left before the rule changes',
    ],
  },
  {
    version: '1.168.0',
    date: '2026-08-01',
    ru: ['Обновлён движок приложения — под капотом, на игры не влияет'],
    en: ['App engine updated — under the hood, games are unaffected'],
  },
  {
    version: '1.167.0',
    date: '2026-08-01',
    ru: [
      'Результаты комплексов снова синхронизируются — раньше они молча не доезжали и тормозили остальную синхронизацию',
    ],
    en: [
      'Warm-up results sync again — they used to fail silently and stall everything else',
    ],
  },
  {
    version: '1.166.0',
    date: '2026-08-01',
    ru: [
      'В отзыв можно записать голос — не нужно надиктовывать текст и бороться с распознаванием',
      'В комплексе видно, какую именно игру пропускает кнопка «Пропустить»',
      'Кнопка «На главную» больше не прячется под «Ещё раз»',
    ],
    en: [
      'You can attach a voice note to feedback — no more fighting with speech-to-text',
      'The skip button now names the game it will skip',
      'The Home button no longer hides under Play again',
    ],
  },
  {
    version: '1.165.0',
    date: '2026-08-01',
    ru: [
      'Теперь видно, что починили именно по твоим сообщениям — прямо в этом окне',
      'Судоку: нижний ряд больше не обрезается на невысоком экране',
    ],
    en: [
      'You can now see what was fixed from your own reports — right in this window',
      'Sudoku: the bottom row is no longer cut off on short screens',
    ],
  },
  {
    version: '1.164.0',
    date: '2026-07-31',
    ru: [
      'Видно, сколько тренировок осталось до следующей стадии питомца',
      'В дыхании 4-7-8 объяснено, зачем выдох длиннее вдоха — и можно перейти на ровный «квадрат»',
      'В WCST понятно, что ошибка сразу после смены правила неизбежна',
      'В SET пример «что такое SET» открыт сразу',
    ],
    en: [
      'You can see how many trainings are left until your pet grows',
      '4-7-8 breathing now explains why the exhale is longer — and you can switch to an even box pattern',
      'WCST makes clear that an error right after a rule change is unavoidable',
      'SET shows the “what is a SET” example right away',
    ],
  },
  {
    version: '1.163.0',
    date: '2026-07-31',
    ru: [
      'В статистике видно, сколько попыток пройдено, а не только сколько начато',
      'Появились самая быстрая и самая долгая игра',
      'Диаграмма подписана: столбик = очки за одну попытку',
      'На карточке каждой программы виден её собственный счёт — очки не теряются при смене',
    ],
    en: [
      'Statistics now show how many attempts you passed, not just how many you started',
      'Fastest and slowest game added',
      'The chart is labelled: each bar = score for one attempt',
      'Each program card shows its own score — switching does not lose your points',
    ],
  },
  {
    version: '1.162.0',
    date: '2026-07-31',
    ru: [
      'На телефонах без «чёлки» шапка больше не уезжает под системные иконки',
      'В альбомной ориентации контент не попадает под вырез экрана',
    ],
    en: [
      'On phones without a notch the header no longer slides under the system icons',
      'In landscape the content no longer falls under the display cutout',
    ],
  },
  {
    version: '1.161.0',
    date: '2026-07-31',
    ru: [
      'Приложение научилось работать с VoiceOver и TalkBack — незрячий человек теперь слышит, что на экране',
      'Игровое поле описывается словами: «Стержень 1: красный, зелёный», «2 зелёных круга»',
      'Итог игры, новый уровень и разблокировки проговариваются вслух',
    ],
    en: [
      'The app now works with VoiceOver and TalkBack — blind users can hear what is on screen',
      'The board is described in words: "Peg 1: red, green", "2 green circles"',
      'Results, new levels and unlocks are spoken out loud',
    ],
  },
  {
    version: '1.160.0',
    date: '2026-07-30',
    ru: [
      'Комплекс перед сном стал спокойным: отличия, поиск предметов и дыхание 4-7-8 прямо в нём',
      'Утренние и вечерние игры больше не повторяют друг друга',
      'Игра встаёт на паузу, пока пишете отзыв',
      'Приложение стало легче — картинки пережаты без потери качества',
    ],
    en: [
      'The evening set is calm now: spot-the-difference, visual search and 4-7-8 breathing built in',
      'Morning and evening games no longer repeat each other',
      'The game pauses while you write feedback',
      'Smaller app — images recompressed with no visible quality loss',
    ],
  },
  {
    version: '1.159.0',
    date: '2026-07-30',
    ru: [
      'Зарядка и комплекс перед сном больше не застревают: видно «Игра N из M» и кнопку «Следующая игра» вместо «Играть снова»',
    ],
    en: [
      'Warm-up and evening sets no longer get stuck: you see "Game N of M" and a "Next game" button instead of "Play again"',
    ],
  },
  {
    version: '1.158.0',
    date: '2026-07-30',
    ru: [
      'Питомец снова разговаривает — и на экранах со списками тоже, никого не перекрывая',
    ],
    en: [
      'The pet talks again — including on list screens, without covering anything',
    ],
  },
  {
    version: '1.157.0',
    date: '2026-07-30',
    ru: [
      'Вечерний комплекс «перед сном» снова из 3 игр — раньше запускалась только одна',
      'Дыхание: на экране видно выбранную технику и её ритм',
    ],
    en: [
      'The evening "before sleep" set is 3 games again — only one used to launch',
      'Breathing: the chosen technique and its rhythm are now shown on screen',
    ],
  },
  {
    version: '1.156.0',
    date: '2026-07-29',
    ru: [
      'Судоку: на уровнях 30+ пазл иногда имел два решения — верный ход мог засчитаться ошибкой. Теперь решение всегда единственное',
      'Питомец: у переименования появилась кнопка сохранения',
    ],
    en: [
      'Sudoku: on levels 30+ a puzzle could have two solutions — a correct move could count as an error. Now the solution is always unique',
      'Pet: renaming now has a save button',
    ],
  },
  {
    version: '1.155.0',
    date: '2026-07-29',
    ru: [
      'Магазин: фильтр по категориям — акценты, звуки, рамки, титулы, аватары, питомец',
      'Питомец больше не перекрывает нижние карточки на экранах со списками',
    ],
    en: [
      'Shop: category filter — accents, sounds, frames, titles, avatars, pet',
      'The pet no longer overlaps bottom cards on list screens',
    ],
  },
  {
    version: '1.154.0',
    date: '2026-07-29',
    ru: [
      'Провал уровня больше не перезапускается сам — сначала спокойно смотришь результат, потом жмёшь «Ещё раз»',
      'Токены за игру больше не уходят в минус',
    ],
    en: [
      'A failed level no longer auto-restarts — review your result first, then tap Retry',
      'Game tokens never go negative anymore',
    ],
  },
  {
    version: '1.153.0',
    date: '2026-07-29',
    ru: [
      'Полная локализация: испанский, португальский, немецкий, китайский и хинди больше не выпадают в английский посреди игры',
    ],
    en: [
      'Full localization: Spanish, Portuguese, German, Chinese and Hindi no longer drop to English mid-game',
    ],
  },
  {
    version: '1.152.0',
    date: '2026-07-29',
    ru: [
      'Судоку: введённая цифра в выделенной ячейке теперь хорошо видна',
      'WCST: справка исправлена — правило меняется после серии верных подряд, а первая ошибка после смены это норма',
    ],
    en: [
      'Sudoku: the digit you enter in the selected cell is now clearly visible',
      'WCST: help fixed — the rule changes after a run of correct answers, and the first error after a change is normal',
    ],
  },
  {
    version: '1.148.0',
    date: '2026-07-24',
    ru: [
      'SET: подсказка 💡, разбор ошибки не исчезает сам, полосатая заливка стала читаемой, советы по логике в справке',
      'Кнопки внизу больше не прячутся под системную навигацию (Samsung и др.)',
      'Тумблеры питомца и чата применяются мгновенно',
      'Питомец: кормление, имя, поглаживание, реакция на рекорды, советы-тренировки, аксессуары в магазине',
      'Ползунок размера питомца в настройках',
      'Проверка обновлений и этот список «Что нового»',
      'Импорт прогресса чинится сам, если код повредился при пересылке',
    ],
    en: [
      'SET: hint button 💡, mistake breakdown stays until you close it, striped fill is readable now, logic tips in help',
      'Bottom buttons no longer hide behind system navigation (Samsung etc.)',
      'Pet and chat toggles apply instantly',
      'Pet: feeding, custom name, petting, record celebrations, training suggestions, shop accessories',
      'Pet size slider in settings',
      'Update check and this "What’s new" list',
      'Progress import now survives codes mangled by messengers',
    ],
  },
  {
    version: '1.145.0',
    date: '2026-07-23',
    ru: [
      'Питомец: три облика на выбор — Нейро-кот, Робот и Нейрон',
      'Все 60 игр переведены на единый каркас: поле по центру, кнопки снизу',
      '12 языков, включая арабский с зеркальным интерфейсом',
    ],
    en: [
      'Pet: three looks to choose from — Neuro Cat, Robot and Neuron',
      'All 60 games moved to a unified layout: field centered, actions at the bottom',
      '12 languages including Arabic with RTL interface',
    ],
  },
  {
    version: '1.131.0',
    date: '2026-07-22',
    ru: [
      'Появился питомец Синапс — гуляет по экрану и растёт от ваших тренировок',
      'Веб-демо на сайте psy-games.pro',
    ],
    en: [
      'Meet Synapse the pet — walks the screen and grows with your training',
      'Web demo on psy-games.pro',
    ],
  },
];
