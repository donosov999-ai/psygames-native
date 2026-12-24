/**
 * 🔴 ЧИСЛО В ПРАВИЛЕ = ПОРОГ В КОДЕ. ВСЕ ИГРЫ, ИСПОЛНЕНИЕМ.
 *
 * ЗАЧЕМ. `fromLevel` в списке правил — это ОБЕЩАНИЕ: «с этого уровня механика
 * есть, и вот её объяснение». Само по себе это число ничем не связано с кодом,
 * который механику включает. Пока оба места пишет один человек в один заход,
 * они совпадают; когда график потом двигают — расходятся молча, и игрок
 * получает механику без объяснения либо объяснение без механики.
 *
 * 06.09.2026 так и нашлось в сортировке товаров: пороги правил подняли 02.09,
 * а таблицу целей не тронули — «освободить ниши» приходило на L7 при правиле с
 * L12, лимит ходов на L9 и L13 при правиле с L18. Препятствия там прикрыты
 * фильтром, цели были открыты. Тот случай закрыт точечным гейтом
 * `goods-sort-silent-goal`; этот — обобщает проверку на все игры.
 *
 * ЧЕМ ОТЛИЧАЕТСЯ ОТ СОСЕДНИХ ГЕЙТОВ. `level-rules-reachable`,
 * `level-rule-badge-alive`, `level-rules-i18n` и `rules-not-during-recall`
 * стерегут ДОСТАВКУ правила: доедет ли окно до экрана, не потерялся ли бейдж,
 * есть ли перевод, не лезет ли окно во время воспроизведения. Ни один из них не
 * смотрит, ПРАВДУ ли правило говорит. Это — единственный про содержание.
 *
 * ⚠️ КАК ПРОВЕРЯЕТСЯ. Обе стороны ИСПОЛНЯЮТСЯ, ни одна не разбирается из
 * исходника: слева настоящий массив правил игры (`*_RULES`), справа настоящая
 * функция плана уровня (`levelParams` и родня). Гейт прогоняет L1…L60 и
 * спрашивает у кода, с какого уровня механика реально включается.
 */
import { CS_RULES } from '@/app/games/cake-sort';
import { CHESSBLIND_RULES } from '@/app/games/chess-blind';
import { COUNTER_RULES, levelParams as counterLp } from '@/app/games/counter';
import { CORSI_RULES, levelParams as corsi } from '@/app/games/corsi';
import { STROOP_RULES, levelParams as stroop } from '@/app/games/stroop';
import { CPT_RULES, levelParams as cpt } from '@/app/games/cpt';
import { DS_RULES, levelParams as digitSpan } from '@/app/games/digit-span';
// Лист без React: 14 мс против 3298 мс у экрана (замер 06.09.2026).
import { GS_RULES, goalPlan, levelCfg as gsCfg, strictPlacement, hiddenInfo, jokerNiches, movingNiches, monochromeLevel, gridFor, gsLayout, ITEM_FLOOR, collapseLevel, backRowLevel, capsFor, stickyCount } from '@/src/games/goods-sort/core/level';
import { HN_RULES, levelParams as hanoi } from '@/app/games/hanoi';
import { WATER_SORT_RULES } from '@/app/games/water-sort';
import { скрытоНаУровне } from '@/src/games/water-sort/core/hidden';
import { levelParams, moveLimitFor, строгийНалив, СТРОГИЙ_НАЛИВ_ВКЛЮЧЁН } from '@/src/games/water-sort/core/generate';
import { LISTENINGSPAN_RULES, levelParams as listening } from '@/app/games/listening-span';
import { MAHJONG_RULES } from '@/app/games/mahjong';
import { MS_RULES } from '@/app/games/math-sprint';
import { sprintBandFor } from '@/src/games/counting/mathSprintCore';
import { MEMORYMATRIX_RULES, levelParams as matrix } from '@/app/games/memory-matrix';
import { MR_RULES } from '@/app/games/mental-rotation';
import { MNEMONICS_RULES } from '@/app/games/mnemonics';
import { NB_RULES, levelParams as nback } from '@/app/games/n-back';
import { OSPAN_RULES, levelParams as ospan } from '@/app/games/ospan';
import { PAIRS_RULES, levelCfg as pairs } from '@/app/games/picture-pairs';
import { PRL_RULES } from '@/app/games/prl';
import { PSEUDOWORDECHO_RULES, levelParams as echo } from '@/app/games/pseudoword-echo';
import { READINGSPAN_RULES } from '@/app/games/reading-span';
import { SEMANTICSORT_RULES, levelParams as semantic } from '@/app/games/semantic-sort';
import { SG_RULES, levelParams as setGame } from '@/app/games/set-game';
import { SS_RULES, levelParams as spatial } from '@/app/games/spatial-span';
import { VS_RULES, levelParams as visual } from '@/app/games/visual-search';
import { WORDPAIRS_RULES, levelParams as wordPairs } from '@/app/games/word-pairs';
import { LevelRule } from '@/src/components/LevelRules';
import { puzzleLevelParams } from '@/src/games/chess-blind/core/puzzle';
import { levelParams as rotation } from '@/src/games/mental-rotation/core/rotation';
import { mahjongLevel, mahjongHidden } from '@/src/services/mahjongLevels';
import { levelCfg as cakeLevel } from '@/src/games/cake-sort/core/level';

const LEVELS = Array.from({ length: 60 }, (_, i) => i + 1);

/** Все игры с правилами уровня. Ключ — имя игры, значение — её настоящий массив правил. */
const RULES: Record<string, LevelRule[]> = {
  'cake-sort': CS_RULES, counter: COUNTER_RULES,
  'chess-blind': CHESSBLIND_RULES, corsi: CORSI_RULES, cpt: CPT_RULES, 'digit-span': DS_RULES,
  'goods-sort': GS_RULES, hanoi: HN_RULES, 'listening-span': LISTENINGSPAN_RULES,
  'water-sort': WATER_SORT_RULES,
  stroop: STROOP_RULES,
  mahjong: MAHJONG_RULES, 'math-sprint': MS_RULES, 'memory-matrix': MEMORYMATRIX_RULES,
  'mental-rotation': MR_RULES, mnemonics: MNEMONICS_RULES, 'n-back': NB_RULES, ospan: OSPAN_RULES,
  'picture-pairs': PAIRS_RULES, prl: PRL_RULES, 'pseudoword-echo': PSEUDOWORDECHO_RULES,
  'reading-span': READINGSPAN_RULES, 'semantic-sort': SEMANTICSORT_RULES, 'set-game': SG_RULES,
  'spatial-span': SS_RULES, 'visual-search': VS_RULES, 'word-pairs': WORDPAIRS_RULES,
};

/**
 * Механика правила, выраженная ИСПОЛНИМЫМ вопросом к плану уровня.
 *
 * `вид` решает, что именно сверяется:
 *   'порог'    — механика включается и дальше остаётся; сверяется только `fromLevel`.
 *                `toLevel` у такой записи значит «карточку сменила следующая», а не
 *                «механика кончилась»: у `math-sprint` умножение живёт и после L4,
 *                просто с L5 показывается правило про деление.
 *   'состояние'— механика занимает ОТРЕЗОК уровней (четыре колышка, три слоя, две
 *                оси); сверяются оба конца, и `toLevel` тоже обязан совпасть.
 */
type Вид = 'порог' | 'состояние';
interface Механика { игра: string; ключ: string; вид: Вид; есть: (L: number) => boolean }

const МЕХАНИКИ: Механика[] = [
  // ── дискретные переключатели ────────────────────────────────────────────────
  { игра: 'cake-sort', ключ: 'queue', вид: 'порог', есть: (L) => cakeLevel(L).queue > 0 },
  { игра: 'chess-blind', ключ: 'locate', вид: 'порог', есть: (L) => puzzleLevelParams(L).quizType === 'locate' },
  { игра: 'corsi', ключ: 'reverse', вид: 'порог', есть: (L) => corsi(L).reverse },
  // Струп: знаки вокруг стимула и смена правила внутри партии (добавлено 16.09.2026 —
  // до этого правила Струпа в карте не было, и порог «шума» не сверялся ни с чем).
  { игра: 'stroop', ключ: 'noise', вид: 'порог', есть: (L) => stroop(L).decoys > 0 },
  { игра: 'stroop', ключ: 'switch', вид: 'порог', есть: (L) => stroop(L).switchRate > 0 },
  /**
   * Ось 3 — задержка между концом показа и открытием ввода (12.09.2026, c3dc9350).
   * Вопрос к плану, а не к экрану: правило обещает порог, `holdMs` обязан стать
   * положительным ровно на нём. У обеих игр верх прежних осей = 14, правило с 15.
   */
  { игра: 'corsi', ключ: 'hold', вид: 'порог', есть: (L) => corsi(L).holdMs > 0 },
  { игра: 'cpt', ключ: 'lookalike', вид: 'порог', есть: (L) => cpt(L).confusableRatio > 0 },
  // ⚠️ `lookalike` помечен порогом, а не отрезком, хотя у правила стоит toLevel 8:
  // механика (двойники) с L3 и до конца, а КАРТОЧКА обрывается на L8 по текстовой
  // причине — её текст на двенадцати языках называет X поимённо, а с L9 мишень уже
  // не X. Отрезком её пометить нельзя: гейт справедливо потребовал бы, чтобы и
  // механика кончалась на L8.
  { игра: 'cpt', ключ: 'newtarget', вид: 'порог', есть: (L) => cpt(L).target !== 'X' },
  { игра: 'cpt', ключ: 'colorrule', вид: 'порог', есть: (L) => cpt(L).colorRule },
  { игра: 'digit-span', ключ: 'reverse', вид: 'порог', есть: (L) => digitSpan(L).reverse },
  { игра: 'hanoi', ключ: 'pegs4', вид: 'состояние', есть: (L) => hanoi(L).pegs === 4 },
  { игра: 'hanoi', ключ: 'pegs5', вид: 'порог', есть: (L) => hanoi(L).pegs === 5 },
  { игра: 'listening-span', ключ: 'span8', вид: 'порог', есть: (L) => listening(L).span >= 8 },
  { игра: 'listening-span', ключ: 'similar', вид: 'порог', есть: (L) => listening(L).similarShare > 0 },
  { игра: 'mahjong', ключ: 'layers2', вид: 'состояние', есть: (L) => mahjongLevel(L).layers === 2 },
  { игра: 'mahjong', ключ: 'layers3', вид: 'состояние', есть: (L) => mahjongLevel(L).layers === 3 },
  { игра: 'mahjong', ключ: 'layers4', вид: 'состояние', есть: (L) => mahjongLevel(L).layers === 4 },
  { игра: 'mahjong', ключ: 'layers5', вид: 'порог', есть: (L) => mahjongLevel(L).layers === 5 },
  { игра: 'mahjong', ключ: 'hidden', вид: 'порог', есть: (L) => mahjongHidden(L) },
  /* Спринт v2 (школьные полосы, 07.09.2026): тема уровня детерминирована sprintBandFor.
     Полосные темы возвращаются в миксе L29+, поэтому вид «порог» — первое появление. */
  { игра: 'math-sprint', ключ: 'mult', вид: 'порог', есть: (L) => sprintBandFor(L) === 'mult' },
  { игра: 'math-sprint', ключ: 'div', вид: 'порог', есть: (L) => sprintBandFor(L) === 'div' },
  { игра: 'math-sprint', ключ: 'chain', вид: 'порог', есть: (L) => sprintBandFor(L) === 'chain' },
  { игра: 'math-sprint', ключ: 'square', вид: 'порог', есть: (L) => sprintBandFor(L) === 'square' },
  { игра: 'math-sprint', ключ: 'root', вид: 'порог', есть: (L) => sprintBandFor(L) === 'root' },
  { игра: 'math-sprint', ключ: 'equation', вид: 'порог', есть: (L) => sprintBandFor(L) === 'equation' },
  { игра: 'memory-matrix', ключ: 'grid6', вид: 'порог', есть: (L) => matrix(L).gridSize >= 6 },
  // Правило обещает буквально «вспышка длится меньше секунды» — это и проверяем.
  { игра: 'memory-matrix', ключ: 'fast', вид: 'порог', есть: (L) => matrix(L).flashMs < 1000 },
  /* Раздел «Объём памяти», 07.09.2026: правила заведены по долгу level-step-explained.
     Порог берётся ИСПОЛНЕНИЕМ levelParams, а не числом из правила — иначе гейт
     проверял бы сам себя. */
  { игра: 'memory-matrix', ключ: 'two_series', вид: 'порог', есть: (L) => matrix(L).seriesCount === 2 },
  { игра: 'memory-matrix', ключ: 'decoys', вид: 'порог', есть: (L) => matrix(L).decoys > 0 },
  /* Ротация, 09.09.2026: лестница пространственного пакета (`ROTATION_LEVELS`) — узор
     поворота ходит по кругу каждые пять уровней, поэтому отрезков «две оси»/«три оси»
     больше нет (замер: три оси не встречаются ни на одном уровне, две — на L3–5, 8–10, …).
     Единственная монотонная ось — число кубиков: 4 → 5 на L6 → … → 13 на L46. */
  { игра: 'mental-rotation', ключ: 'cubes', вид: 'порог', есть: (L) => rotation(L).maxC >= 5 },
  { игра: 'digit-span', ключ: 'surprise_dir', вид: 'порог', есть: (L) => digitSpan(L).surpriseDir },
  { игра: 'n-back', ключ: 'dual', вид: 'порог', есть: (L) => nback(L).modality === 'dual' },
  { игра: 'n-back', ключ: 'switch', вид: 'порог', есть: (L) => (nback(L).switchEvery ?? 0) > 0 },
  { игра: 'counter', ключ: 'triples', вид: 'порог', есть: (L) => counterLp(L).tripleShare > 0 },
  { игра: 'ospan', ключ: 'hardmath', вид: 'порог', есть: (L) => ospan(L).hardMath },
  { игра: 'picture-pairs', ключ: 'triple', вид: 'состояние', есть: (L) => pairs(L).groupSize === 3 },
  { игра: 'picture-pairs', ключ: 'quad', вид: 'порог', есть: (L) => pairs(L).groupSize === 4 },
  { игра: 'picture-pairs', ключ: 'swap', вид: 'порог', есть: (L) => pairs(L).swapsPerMiss > 0 },
  { игра: 'pseudoword-echo', ключ: 'longer6', вид: 'порог', есть: (L) => echo(L).lenMin >= 6 },
  { игра: 'pseudoword-echo', ключ: 'longer8', вид: 'порог', есть: (L) => echo(L).lenMin >= 8 },
  { игра: 'semantic-sort', ключ: 'three', вид: 'порог', есть: (L) => semantic(L).catsPerRound >= 3 },
  { игра: 'semantic-sort', ключ: 'four', вид: 'порог', есть: (L) => semantic(L).catsPerRound >= 4 },
  { игра: 'set-game', ключ: 'timelimit', вид: 'порог', есть: (L) => setGame(L).timeLimit > 0 },
  { игра: 'spatial-span', ключ: 'grid5', вид: 'порог', есть: (L) => spatial(L).gridSize >= 5 },
  { игра: 'spatial-span', ключ: 'hold', вид: 'порог', есть: (L) => spatial(L).holdMs > 0 },
  // `targetCount` зажат ещё и номером раунда; берём двадцатый, где потолок уровня уже раскрыт.
  { игра: 'visual-search', ключ: 'multi', вид: 'состояние', есть: (L) => visual(L, 20).targetCount === 2 },
  { игра: 'visual-search', ключ: 'conj', вид: 'порог', есть: (L) => visual(L, 1).conjunction },
  // Правило обещает «список дорос до предела — пятнадцать пар».
  { игра: 'word-pairs', ключ: 'fifteen', вид: 'порог', есть: (L) => wordPairs(L).pairCount >= 15 },

  // ── сортировка товаров: цели и препятствия ──────────────────────────────────
  { игра: 'goods-sort', ключ: 'goalpick', вид: 'порог', есть: (L) => goalPlan(L).kind === 'pick' },
  { игра: 'goods-sort', ключ: 'goalfree', вид: 'порог', есть: (L) => goalPlan(L).kind === 'free' },
  { игра: 'goods-sort', ключ: 'movelimit', вид: 'порог', есть: (L) => goalPlan(L).kind === 'moves' },
  { игра: 'goods-sort', ключ: 'blocked', вид: 'порог', есть: (L) => gsCfg(L, 8, false).obst.blocked > 0 },
  { игра: 'goods-sort', ключ: 'covered', вид: 'порог', есть: (L) => gsCfg(L, 8, false).obst.covered > 0 },
  { игра: 'goods-sort', ключ: 'locked', вид: 'порог', есть: (L) => gsCfg(L, 8, false).obst.locked > 0 },
  { игра: 'goods-sort', ключ: 'frozen', вид: 'порог', есть: (L) => gsCfg(L, 8, false).obst.frozenRow },
  { игра: 'goods-sort', ключ: 'strict', вид: 'порог', есть: (L) => strictPlacement(L) },
  { игра: 'goods-sort', ключ: 'hidden', вид: 'порог', есть: (L) => hiddenInfo(L) },
  { игра: 'goods-sort', ключ: 'joker', вид: 'порог', есть: (L) => jokerNiches(L, 14).length > 0 },
  { игра: 'goods-sort', ключ: 'moving', вид: 'порог', есть: (L) => movingNiches(L) },
  { игра: 'goods-sort', ключ: 'sticky', вид: 'порог', есть: (L) => stickyCount(L) > 0 },
  /*
   * ⚠️ ДОСКА ЗАДАНА ЧИСЛОМ, А НЕ ВЗЯТА У УРОВНЯ, и это не упрощение. Смешанная
   * ёмкость включается при `slots >= 6`; спроси мы у самого уровня, ответ полз
   * бы вместе с ростом доски, и «первое появление» отвечало бы на два вопроса
   * сразу — про порог механики и про размер шкафа. Девять ниш — телефонная
   * доска, на которой замер и снимался.
   */
  { игра: 'goods-sort', ключ: 'mixedcap', вид: 'порог', есть: (L) => new Set(capsFor(L, 9)).size > 1 },
  // Ниша ровно на один товар: та же доска из девяти ниш, что и у соседней механики.
  { игра: 'goods-sort', ключ: 'singlecap', вид: 'порог', есть: (L) => capsFor(L, 9).includes(1) },
  /*
   * Витрина: «шкаф выше экрана». Спрашиваем ровно тем вызовом, что делает игра —
   * с полом читаемости, потому что без него `gsLayout` считает по-старому и
   * витрина не поедет. Экран телефона 390×844, поле 484: те же числа, что в
   * `goods-sort-scroll`.
   */
  /*
   * Схлопывание полок. ⚠️ Не «отрезок»: строгие уровни не схлопываются по
   * построению (у них короткая доска), поэтому механика идёт с пропусками.
   */
  { игра: 'goods-sort', ключ: 'collapse', вид: 'порог', есть: (L) => collapseLevel(L) },
  /* Задние ряды. Строгие пропускаются так же, как у схлопывания. */
  { игра: 'goods-sort', ключ: 'backrow', вид: 'порог', есть: (L) => backRowLevel(L) },
  { игра: 'goods-sort', ключ: 'showcase', вид: 'порог',
    есть: (L) => { const g = gridFor(L, true); return gsLayout(390, 484, g.cols, g.rows, 4, undefined, ITEM_FLOOR).scrolls; } },
  { игра: 'goods-sort', ключ: 'mono', вид: 'порог', есть: (L) => monochromeLevel(L) },
  /**
   * ⚠️ ПЕРЕЛИВАЛКА ЗАРЕГИСТРИРОВАНА ЗДЕСЬ 06.09.2026, В ТОТ ЖЕ ЗАХОД, ЧТО И
   * МЕХАНИКА. Первым делом её правило было НЕ ВИДНО этому гейту: массив не был
   * экспортирован, и новое правило стояло вне той самой проверки, ради которой
   * гейт написан. Ровно так дыра и заводится — не злым умыслом, а тем, что
   * регистрацию откладывают «на потом».
   */
  { игра: 'water-sort', ключ: 'hidden', вид: 'порог', есть: (L) => скрытоНаУровне(L) },
  /**
   * Три оси верхней полосы, заведённые 06.09.2026. Проверяются НЕ по числам из
   * таблицы правил, а по тому, что реально выдаёт `levelParams`: разъедутся —
   * человек прочтёт про камни за четыре уровня до первого камня.
   */
  { игра: 'water-sort', ключ: 'short', вид: 'порог', есть: (L) => levelParams(L).shortBy > 0 },
  /*
   * ⚠️ Строгий налив выключен решением Дениса 16.09.2026 («одинаковые подряд
   * переносятся только вместе»). Карточки правила при выключенной оси нет, и
   * вопроса к механике тоже нет: предикат ответил бы «нет» на всех шестидесяти
   * уровнях, и проба «вопрос различает уровни» справедливо назвала бы его
   * мёртвым. Включат ось — вернутся оба, от одного выключателя.
   */
  ...(СТРОГИЙ_НАЛИВ_ВКЛЮЧЁН
    ? [{ игра: 'water-sort', ключ: 'strict', вид: 'порог' as const, есть: (L: number) => строгийНалив(L) }]
    : []),
  { игра: 'water-sort', ключ: 'stones', вид: 'порог', есть: (L) => levelParams(L).stones > 0 },
  { игра: 'water-sort', ключ: 'sealed', вид: 'порог', есть: (L) => levelParams(L).deferred > 0 },
  /*
   * Лимит ходов (L14+). ⚠️ Не «отрезок»: на уровнях со скрытым слоем лимита нет
   * по построению, поэтому механика идёт с пропусками, а не сплошь. Проверяется
   * ПЕРВОЕ появление, как и у прочих порогов.
   */
  { игра: 'water-sort', ключ: 'movelimit', вид: 'порог', есть: (L) => moveLimitFor(L) > 0 },
];

/**
 * 🔴 ЧТО СОЗНАТЕЛЬНО НЕ ПРОВЕРЯЕТСЯ — И ПОЧЕМУ ИМЕННО ЭТИ.
 *
 * Гейт умеет спросить «с какого уровня механика включается» только там, где
 * включение ДИСКРЕТНО. У пяти правил механики нет вовсе: величина растёт
 * гладко, шага нет ни на одном уровне, и `fromLevel` там — редакторское
 * решение «вот теперь про это уместно сказать», а не отражение кода.
 *
 * ⚠️ Разница видна по тексту самого правила. «Вспышка длится меньше секунды» и
 * «список дорос до предела — пятнадцать пар» — утверждения про ЭТОТ уровень, их
 * можно проверить, и они проверяются выше. «С семи-восьми элементов простое
 * проговаривание уже не держит» — утверждение про человеческую память вообще, а
 * не про то, что на этом уровне ровно семь элементов; проверять нечего.
 *
 * Список закрытый: тест ниже требует, чтобы КАЖДОЕ правило каждой игры было
 * либо в `МЕХАНИКИ`, либо здесь. Новое правило молча мимо гейта не пройдёт.
 */
const РЕДАКЦИОННЫЕ: Record<string, string> = {
  'mnemonics:method': 'itemCount растёт на 1 за уровень без шага; текст говорит о пределе памяти вообще, а не о числе на этом уровне',
  'chess-blind:moves': 'ход вслепую стоит на ПЕРВОЙ ступени с 12.09.2026 — порога не существует, правило вводное. До этого механика начиналась с шестой, но дальше 4-го уровня не заходил никто, и её не видел ни один игравший',
  'prl:reversal': 'реверс есть с первого уровня всегда — порога не существует, правило вводное',
  'prl:noisy': 'rewardProb ползёт 0,90 → 0,68 линейно, revMin 8 → 3; ступени нет ни на одном уровне',
  'reading-span:load': 'setSize = 2 + уровень, плюс один за уровень без ступени; «длиннее, чем удержишь» — про человека, не про число',
  'word-pairs:faster': 'perPairMs ползёт 7000 → 2500 линейно; ступени нет',
};

const адрес = (и: string, к: string) => `${и}:${к}`;
const первый = (m: Механика) => LEVELS.find((L) => m.есть(L));
const последний = (m: Механика) => [...LEVELS].reverse().find((L) => m.есть(L));

describe('правило уровня не врёт про свой номер', () => {
  it('есть что проверять — иначе тест зелен вслепую', () => {
    expect(Object.keys(RULES).length).toBeGreaterThanOrEqual(24);
    const всего = Object.values(RULES).reduce((n, r) => n + r.length, 0);
    expect(всего).toBeGreaterThanOrEqual(49);
    expect(МЕХАНИКИ.length).toBeGreaterThanOrEqual(45);
    expect(Object.keys(РЕДАКЦИОННЫЕ).length).toBeGreaterThan(0);
  });

  /**
   * 🔴 БЕЗ ЭТОГО ГЕЙТ ДЫРЯВ: новая игра или новое правило прошли бы мимо, просто
   * не попав в карту, и гейт остался бы зелёным на неполном множестве.
   */
  it('🔴 каждое правило каждой игры либо проверяется, либо названо редакционным', () => {
    const мимо: string[] = [];
    for (const [игра, правила] of Object.entries(RULES)) {
      for (const r of правила) {
        const a = адрес(игра, r.key);
        const есть = МЕХАНИКИ.some((m) => адрес(m.игра, m.ключ) === a);
        if (!есть && !(a in РЕДАКЦИОННЫЕ)) мимо.push(a);
      }
    }
    expect(мимо).toEqual([]);
  });

  it('карта не ссылается на правила, которых нет', () => {
    const лишние = МЕХАНИКИ
      .filter((m) => !(RULES[m.игра] ?? []).some((r) => r.key === m.ключ))
      .map((m) => адрес(m.игра, m.ключ));
    expect(лишние).toEqual([]);
  });

  /**
   * Вопрос, отвечающий одинаково на всех шестидесяти уровнях, ничего не меряет.
   * Такой предикат зеленил бы проверку ниже вслепую — например, если поле
   * переименовали и `p.reverse` стало `undefined` на каждом уровне.
   */
  it('🔴 каждый вопрос к плану различает уровни — иначе он вырожден', () => {
    const мёртвые: string[] = [];
    for (const m of МЕХАНИКИ) {
      const да = LEVELS.filter((L) => m.есть(L)).length;
      if (да === 0 || да === LEVELS.length) мёртвые.push(`${адрес(m.игра, m.ключ)}: ${да} из 60`);
    }
    expect(мёртвые).toEqual([]);
  });

  it('🔴 механика включается ровно на том уровне, что обещан правилом', () => {
    const врут: string[] = [];
    for (const m of МЕХАНИКИ) {
      const r = RULES[m.игра].find((x) => x.key === m.ключ)!;
      const факт = первый(m);
      if (факт !== r.fromLevel) {
        врут.push(`${адрес(m.игра, m.ключ)}: правило с L${r.fromLevel}, механика с L${факт ?? '∞'}`);
      }
    }
    expect(врут).toEqual([]);
  });

  it('🔴 механика-отрезок кончается там, где кончается её правило', () => {
    const врут: string[] = [];
    for (const m of МЕХАНИКИ.filter((x) => x.вид === 'состояние')) {
      const r = RULES[m.игра].find((x) => x.key === m.ключ)!;
      const факт = последний(m);
      if (r.toLevel === undefined) { врут.push(`${адрес(m.игра, m.ключ)}: помечена отрезком, а toLevel не задан`); continue; }
      if (факт !== r.toLevel) врут.push(`${адрес(m.игра, m.ключ)}: правило до L${r.toLevel}, механика до L${факт ?? '∞'}`);
    }
    expect(врут).toEqual([]);
  });

  /**
   * 🔴 ДВА ПРАВИЛА НА ОДНОМ ПОРОГЕ = ОДНО ИЗ НИХ НЕ ПОКАЖЕТСЯ НИКОГДА.
   *
   * `activeLevelRule` берёт ПОСЛЕДНЕЕ подошедшее. Совпали `fromLevel` — младшее
   * по порядку не выигрывает ни на одном уровне и молчит навсегда, а гейты про
   * доставку этого не видят: окно на месте, перевод есть, бейдж рисуется.
   * Ловушка близкая: 06.09.2026, подбирая порог для `covered`, я чуть не
   * поставил его на L16 — туда же, куда уехал `movelimit`.
   */
  it('🔴 в одной игре нет двух правил с одинаковым порогом', () => {
    const столкновения: string[] = [];
    for (const [игра, правила] of Object.entries(RULES)) {
      const по: Record<number, string[]> = {};
      for (const r of правила) (по[r.fromLevel] ??= []).push(r.key);
      for (const [L, ключи] of Object.entries(по)) {
        if (ключи.length > 1) столкновения.push(`${игра} L${L}: ${ключи.join(' и ')}`);
      }
    }
    expect(столкновения).toEqual([]);
  });

  /**
   * 🔴 ЦЕЛЬ, ЧЬЁ ПРАВИЛО НАЧИНАЕТСЯ ПОЗЖЕ КОНЦА ПЕРВОГО КРУГА, НЕДОСТИЖИМА.
   *
   * Цикл целей сортировки расписан от L5 и длиной `GOAL_PLANS`, значит первый
   * круг кончается на L(5 + длина − 1) = L16. Правило с порогом позже этого
   * означает, что цель вычёркивается фильтром на КАЖДОМ месте первого круга и
   * приходит только со второго — никакая перестановка таблицы не помогает.
   * Именно так `movelimit` с L18 давал первую цель «ходы» на L21.
   */
  it('🔴 порог цели укладывается в первый круг цикла', () => {
    const конецКруга = 5 + 12 - 1;   // якорь L5, длина GOAL_PLANS = 12
    const поздние = ['goalpick', 'goalfree', 'movelimit']
      .map((k) => GS_RULES.find((r) => r.key === k)!)
      .filter((r) => r.fromLevel > конецКруга)
      .map((r) => `${r.key}: порог L${r.fromLevel} позже конца круга L${конецКруга}`);
    expect(поздние).toEqual([]);
  });
});
