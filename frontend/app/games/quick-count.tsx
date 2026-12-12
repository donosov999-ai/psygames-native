/* psygames-game-quick-count · VER 2 · 17.09.2026 */
import React, { useState, useEffect, useRef } from 'react';
import {
  View,
  Text,
  StyleSheet,
  TouchableOpacity,
  ScrollView,
  useWindowDimensions,
} from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { useRouter } from 'expo-router';
import { goBackOrHome } from '@/src/utils/nav';
import { Ionicons } from '@expo/vector-icons';
import { LinearGradient } from 'expo-linear-gradient';
import { onGradientText, onGradientTextMuted } from '@/src/services/onGradientText';
import { useTheme } from '@/src/contexts/ThemeContext';
import { useLanguage } from '@/src/contexts/LanguageContext';
import { saveSession } from '@/src/services/api';
import GameResult from '@/src/components/GameResult';
import GameAbout from '@/src/components/GameAbout';
import GameShell from '@/src/components/GameShell';
import GameSetupBar, { SETUP_BAR_SPACE } from '@/src/components/GameSetupBar';
import LevelCleared from '@/src/components/LevelCleared';
import LevelProgressMap from '@/src/components/LevelProgressMap';
import BossRound from '@/src/components/BossRound';
import { useGamePreset, useAutostartWhenReady } from '@/src/hooks/useGamePreset';
import { useCalmHush } from '@/src/hooks/useCalmHush';
import { usePersistentLevel } from '@/src/hooks/usePersistentLevel';
import { hapticSuccess, hapticError } from '@/src/components/juice';
import { gameNow } from '@/src/services/gamePause';
import { ANSWER_MAX, SEARCH_BAR_H, answerGrid } from '@/src/games/search/layout';
import { HELP_CORNER_SPACE } from '@/src/components/GameHelpOverlay';

// Быстрый подсчёт (subitizing) — новая игра v1.117.0. Отдельный когнитивный навык:
// оценить КОЛИЧЕСТВО объектов за долю секунды БЕЗ пересчёта по одному — не пересекается
// ни с одной из существующих игр (counter.tsx — это арифметика на сумму, не восприятие
// количества). Идея из разбора данных конкурента (freefocusgames/counting-boxes),
// реализация с нуля (репо AGPL — код не копировался, только сама задача из когнитивной психологии).
const GRADIENT = ['#f7971e', '#ffd200'];
// Цвет текста поверх плашки считает onGradientText по ОБОИМ концам градиента.
// Было зашито '#FFF' — контраст 1.45 (норма AA 4.5), стало 7.07.
const ON_GRAD = onGradientText(GRADIENT[0], GRADIENT[1]);
const ON_GRAD_SOFT = onGradientTextMuted(ON_GRAD);

const QUICKCOUNT_BENEFITS = [
  { icon: 'flash-outline', textKey: 'benefitQuickCount1' },
  { icon: 'eye-outline', textKey: 'benefitQuickCount2' },
  { icon: 'calculator-outline', textKey: 'benefitQuickCount3' },
];

type GamePhase = 'intro' | 'config' | 'flash' | 'hold' | 'answer' | 'boss' | 'cleared' | 'result';
const BOSS_EVERY = 3;
const TRIALS_PER_ROUND = 12;


// Уровень: диапазон количества точек растёт, время показа падает. Дно 300мс —
// ниже человек физически не успевает даже мельком зафиксировать взглядом.
/** Больше двадцати точек на экране телефона не различить — это потолок задачи. */
const MAX_DOTS = 20;

/**
 * 🔴 ДИАПАЗОН ПЕРЕВОРАЧИВАЛСЯ С СОРОКОВОГО УРОВНЯ. Нижняя граница росла без
 * потолка, верхняя упиралась в двадцать — и с L40 нижняя обгоняла верхнюю.
 * Последствия росли: на 43-м верного ответа на экране почти никогда не было
 * (кнопка одна, ответ из четырёх возможных), на 45-м кнопок не оставалось
 * НИ ОДНОЙ — партия вставала намертво.
 *
 * Теперь потолок держит ОБЕ границы, и между ними всегда остаётся хотя бы три
 * возможных ответа: иначе это уже не счёт, а угадывание одной кнопки.
 */
/**
 * 🔴 ОСЬ «ЗАДЕРЖКА»: ПАУЗА МЕЖДУ ИСЧЕЗНОВЕНИЕМ ТОЧЕК И ПОЯВЛЕНИЕМ ОТВЕТОВ.
 *
 * ЗАЧЕМ. Замер 06.09.2026 по десяти осям роста: у этой игры были заняты ровно
 * ДВЕ — объём (точек больше) и скорость (показ короче). Обе кончаются на 31-м
 * уровне: показ упирается в пол 300 мс уже на 15-м, а `minN`/`maxN` перестают
 * меняться на 31-м, потому что упираются в `MAX_DOTS`. Дальше 369 уровней
 * подряд выдавали одно и то же. Это не потолок игры, а конец ДВУХ осей из
 * десяти (правило Дениса «потолков нет нигде», `PROJECT_REF` §R).
 *
 * ЧТО ДЕЛАЕТ ЗАДЕРЖКА. Пока пауза равна нулю, задача — оценить количество
 * (субитизация плюс счёт). С паузой добавляется УДЕРЖАНИЕ: число надо не только
 * увидеть, но и продержать в уме, пока нечего делать. Это отдельная работа, а не
 * «то же самое, но труднее».
 *
 * ⚠️ ЗАДЕРЖКА ВКЛЮЧАЕТСЯ ТОЛЬКО ПОСЛЕ 31-го, И ЭТО НАРОЧНО. Начни она раньше —
 * поменялась бы трудность уровней, которые люди УЖЕ прошли, и их прогресс
 * обесценился бы задним числом. Здесь ось не переписывает лестницу, а
 * продолжает её: 1..31 остаются побайтно прежними, дальше идут новые ступени.
 *
 * ⚠️ ПОТОЛОК ОСИ 2000 мс — ЭТО ГРАНИЦА ОСИ, А НЕ ЛЕСТНИЦЫ. Держать число в уме
 * дольше двух секунд — уже не «быстрый счёт», а проба на объём памяти, она в
 * соседнем разделе. Кончится эта ось — лестницу продолжит следующая (свободны
 * 4, 5, 6, 7, 8, 9, 10), а не «дальше расти некуда».
 */
const ОБЪЁМ_И_СКОРОСТЬ_КОНЧАЮТСЯ = 31;

// First level for each board size. Keep this table in sync with Flutter.
const GRID_STAGES = [[1, 3], [6, 4], [11, 5], [16, 6], [21, 7], [26, 8], [31, 9]] as const;

export function quickCountGridSide(level: number): number {
  for (let i = GRID_STAGES.length - 1; i >= 0; i--) {
    const [firstLevel, side] = GRID_STAGES[i];
    if (level >= firstLevel) return side;
  }
  return GRID_STAGES[0][1];
}

export function levelParams(level: number): { minN: number; maxN: number; exposureMs: number; holdMs: number } {
  const spread = 2 + Math.floor(level / 5);
  const wanted = 3 + Math.floor((level - 1) / 2);
  const maxN = Math.min(MAX_DOTS, wanted + spread);
  const minN = Math.max(2, Math.min(wanted, maxN - 2));
  return {
    minN,
    maxN,
    exposureMs: Math.max(300, 900 - level * 40),
    holdMs: Math.min(2000, Math.max(0, (level - ОБЪЁМ_И_СКОРОСТЬ_КОНЧАЮТСЯ) * 200)),
  };
}

/**
 * 🔴 ДОКУДА ЛЕСТНИЦА РЕАЛЬНО РАСТЁТ — СЧИТАЕТСЯ ИЗ `levelParams`, А НЕ ВПИСАНО ЧИСЛОМ.
 *
 * ЧТО ЛОМАЛОСЬ. Экран НЕ передавал карте уровней `maxLevel` вовсе, а её
 * умолчание — `LADDER_MIN = 15`. Карта писала игроку «Уровень 1/15», хотя
 * настройки меняются до 31-го: `wanted` растёт до потолка `MAX_DOTS`, а показ
 * укорачивается 900 → 300 мс. То есть половина лестницы была не объявлена.
 *
 * ⚠️ Число не вписано намеренно — иначе следующая правка `levelParams`
 * разошлась бы с подписью молча, а это и есть чинимый дефект.
 */
export const QUICK_COUNT_LEVELS: number = (() => {
  let последний = 1;
  let прежняя = JSON.stringify(levelParams(1));
  for (let L = 2; L <= 200; L += 1) {
    const текущая = JSON.stringify(levelParams(L));
    if (текущая !== прежняя) { последний = L; прежняя = текущая; }
  }
  return последний;
})();

/**
 * Кнопки ответа. Обязаны накрывать ВЕСЬ возможный диапазон плюс запас с обеих
 * сторон — иначе верного ответа на экране может не оказаться.
 */
export function answerChoices(p: { minN: number; maxN: number }): number[] {
  const lo = Math.max(1, p.minN - 2);
  const hi = p.maxN + 2;
  return Array.from({ length: hi - lo + 1 }, (_, i) => lo + i);
}

/**
 * 🔴 ЧТО ИЗ ЭТОГО ДИАПАЗОНА ПОКАЗЫВАЕТСЯ — ОКНО ИЗ `ANSWER_MAX` ЧИСЕЛ ПОДРЯД.
 *
 * ЗАЧЕМ. Полный диапазон — это 7…11 кнопок в зависимости от уровня (замер по
 * всей лестнице 09.09.2026: 7 на L1, одиннадцать на L20–L24, снова 7 к L31).
 * Каркас держит по краям слота ответа 66 точек с обеих сторон, поэтому на
 * экране 320 под кнопки остаётся 188, и в ряд при норме пальца влезает ТРИ.
 * Итог: полоса ответа меняла высоту и от уровня, и от экрана — 133 точки на
 * 390 против 193 на 360 при семи вариантах, и до 236 при одиннадцати.
 * Разбор чисел целиком — в шапке `src/games/search/layout.ts`.
 *
 * ⚠️ ВЕРНЫЙ ОТВЕТ ВСЕГДА ВНУТРИ ОКНА — это его главное свойство, и его держит
 * гейт. Окно упирается в края полного диапазона, поэтому у нижних и верхних `n`
 * оно съезжает, но никогда не выпускает `n`.
 *
 * ⚠️ ПОЛОЖЕНИЕ ВЕРНОГО ОТВЕТА В ОКНЕ ЗАДАЁТСЯ СДВИГОМ, А НЕ ЦЕНТРОМ. Окно
 * «n−3…n+3» выглядело бы аккуратно и раздавало бы ответ даром: верная кнопка
 * всегда стояла бы посередине. Сдвиг тянется один раз на пробу — иначе кнопки
 * перескакивали бы при каждой перерисовке, пока человек целится.
 *
 * 🔴 VER 2 (17.09.2026): СДВИГА ОТ ОТВЕТА МАЛО — ОКНО САМО ВЫДАВАЛО ОТВЕТ. Окно строилось вокруг `n` и
 * прижималось к краям, поэтому крайние числа окна почти не бывали ответом. Замер точным перебором всех `n`
 * и сдвигов: игрок, запомнивший для каждого окна самый частый ответ, угадывал на L1–3 и L31+ 45 % при
 * потолке 33 % (возможных ответов три), на L5–8 — 38 % при 25, на L16 и L25 — 31 % при 17.
 * Теперь, если все возможные ответы уровня (`minN…maxN`) помещаются в окно, окно их накрывает, а сдвиг
 * выбирает лишь, с какого числа оно начнётся. Окно от ответа не зависит, и угадать можно ровно потолок.
 * На L20–24 возможных ответов семь, а окно из шести не накрывает их никаким сдвигом: там 29 % при потолке 14,
 * и лучше без седьмой кнопки не выйти (замер равномерного выбора среди всех окон с ответом — те же 29 %).
 *
 * ⚠️ Полный `answerChoices` НЕ тронут: на нём стоит чужой гейт
 * `winnable-levels`, проверяющий, что любое возможное `n` вообще достижимо.
 */
export function answerWindow(p: { minN: number; maxN: number }, n: number, сдвиг: number): number[] {
  const все = answerChoices(p);
  if (все.length <= ANSWER_MAX) return все;
  const первый = все[0];
  const последний = все[все.length - 1];
  const место = ((сдвиг % ANSWER_MAX) + ANSWER_MAX) % ANSWER_MAX;
  const от = Math.max(первый, p.maxN - ANSWER_MAX + 1);
  const до = Math.min(p.minN, последний - ANSWER_MAX + 1);
  if (от <= до) {
    const начало = от + (место % (до - от + 1));
    return Array.from({ length: ANSWER_MAX }, (_, i) => начало + i);
  }
  let lo = n - место;
  if (lo < первый) lo = первый;
  if (lo + ANSWER_MAX - 1 > последний) lo = последний - ANSWER_MAX + 1;
  return Array.from({ length: ANSWER_MAX }, (_, i) => lo + i);
}

/**
 * Бросок для положения верного ответа в окне.
 *
 * ⚠️ ФУНКЦИЯ НА УРОВНЕ МОДУЛЯ, А НЕ `Math.random()` В ТЕЛЕ КОМПОНЕНТА.
 * Компилятор React считает вызов случайного прямо в функции, объявленной при
 * отрисовке, нечистым: «Cannot call impure function during render». Замер
 * 09.09.2026: моя строка со сдвигом добавляла ровно одну такую ошибку линта.
 * Тот же приём уже применён в Шульте (жребий сюрприза).
 */
export function бросокОкна(): number {
  return Math.floor(Math.random() * ANSWER_MAX);
}

export default function QuickCountGame() {
  const router = useRouter();
  const { colors } = useTheme();
  const { t, language } = useLanguage();
  const [windowShift, setWindowShift] = useState(0);
  const { width, height } = useWindowDimensions();

  const { isPreset, autostart, isCalm } = useGamePreset();
  useCalmHush(isCalm);   // вечерний и ночной шаг зарядки — без писка
  const lvl = usePersistentLevel('quick_count');
  const levelRef = useRef(1);
    // ⚠️ Ждём загрузки уровня. Без этого автостарт («Вызов дня», онбординг) играл
  // ПЕРВЫЙ уровень человеку с двенадцатым: уровень приезжает асинхронно, а
  // эффект монтирования всегда раньше промиса. См. useAutostartWhenReady.
  useAutostartWhenReady(() => autostart && lvl.loaded, () => startGame());  

  const [phase, setPhase] = useState<GamePhase>('config')   // описание переехало в сворачиваемый блок «Об игре» (GameAbout);
  const [bossWon, setBossWon] = useState<boolean | null>(null);
  const [clearedPassed, setClearedPassed] = useState(true);
  const [trial, setTrial] = useState(0);
  const [actualN, setActualN] = useState(0);
  const [litCells, setLitCells] = useState<number[]>([]);
  const [correct, setCorrect] = useState(0);
  const [wrong, setWrong] = useState(0);
  const [startTime, setStartTime] = useState(0);
  const [elapsedTime, setElapsedTime] = useState(0);
  const flashTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const trialRef = useRef(0);
  const correctRef = useRef(0);
  const wrongRef = useRef(0);

  useEffect(() => {
    return () => { if (flashTimerRef.current) clearTimeout(flashTimerRef.current); };
  }, []);

  const startGame = () => {
    levelRef.current = lvl.level;
    correctRef.current = 0; wrongRef.current = 0; trialRef.current = 0;
    setCorrect(0); setWrong(0); setTrial(0); setBossWon(null);
    setStartTime(gameNow());
    runTrial(0);
  };

  const runTrial = (idx: number) => {
    if (idx >= TRIALS_PER_ROUND) { finishRound(); return; }
    const p = levelParams(levelRef.current);
    const n = p.minN + Math.floor(Math.random() * (p.maxN - p.minN + 1));
    setActualN(n);
    // Где верный ответ встанет в окне — решается ОДИН раз на пробу, вместе с n.
    setWindowShift(бросокОкна());
    const columns = quickCountGridSide(levelRef.current);
    const positions = Array.from({ length: columns * columns }, (_, i) => i);
    for (let i = 0; i < n; i++) {
      const selected = i + Math.floor(Math.random() * (positions.length - i));
      [positions[i], positions[selected]] = [positions[selected], positions[i]];
    }
    setLitCells(positions.slice(0, n));
    setPhase('flash');
    // Точки гаснут, ответы ещё не пришли: с нулевой паузой шаг проскакивается и
    // партия идёт ровно как раньше — уровни 1..31 остаются нетронутыми.
    flashTimerRef.current = setTimeout(() => {
      if (p.holdMs <= 0) { setPhase('answer'); return; }
      setPhase('hold');
      flashTimerRef.current = setTimeout(() => setPhase('answer'), p.holdMs);
    }, p.exposureMs);
  };

  const handleAnswer = (guess: number) => {
    if (guess === actualN) { hapticSuccess(); correctRef.current++; setCorrect((c) => c + 1); }
    else { hapticError(); wrongRef.current++; setWrong((w) => w + 1); }
    const next = trialRef.current + 1;
    trialRef.current = next;
    setTrial(next);
    setTimeout(() => runTrial(next), 250);
  };

  const finishRound = async () => {
    const finalTime = (gameNow() - startTime) / 1000;
    setElapsedTime(finalTime);
    const total = correctRef.current + wrongRef.current;
    const accuracy = total > 0 ? Math.round((correctRef.current / total) * 100) : 0;
    const passed = !isPreset && accuracy >= 80;
    if (passed) lvl.reach(levelRef.current + 1);
    else if (!isPreset) lvl.fail();
    try {
      await saveSession({
        passed,
        game_type: 'quick_count',
        score: correctRef.current * 10 - wrongRef.current * 5,
        time_seconds: finalTime,
        difficulty: `Level ${levelRef.current}`,
        mode: `${TRIALS_PER_ROUND}t`,
        errors: wrongRef.current,
        details: { level: levelRef.current, correct: correctRef.current, wrong: wrongRef.current, accuracy },
      });
    } catch (e) { console.error(e); }
    if (isPreset) {
      setPhase('result');
    } else if (passed && levelRef.current % BOSS_EVERY === 0) {
      setClearedPassed(true);
      setBossWon(null);
      setPhase('boss');   // веха: настоящий босс-раунд (резкая смена правила — go/no-go на подавление)
    } else {
      // непрерывный поток: и прохождение, и недобор порога → общий баннер LevelCleared
      // (passed=false рисует «почти, ещё раз» + авто-рестарт того же уровня, без тупика)
      setClearedPassed(passed);
      setPhase('cleared');
    }
  };

  const renderGrid = (columns: number, activeCells: readonly number[]) => {
    const side = Math.max(0, Math.min(width - 48, height * 0.4, 320));
    const gap = Math.min(3, side / columns / 8);
    const cell = (side - gap * (columns - 1)) / columns;
    const dotSize = cell * 0.62;
    return (
      <View style={{ width: side, height: side, gap, alignSelf: 'center' }}>
        {Array.from({ length: columns }, (_, row) => (
          <View key={row} style={{ flexDirection: 'row', gap }}>
            {Array.from({ length: columns }, (_, col) => (
              <View key={col} style={{
                width: cell, height: cell, backgroundColor: colors.surface, borderColor: colors.border,
                borderWidth: 1, borderRadius: 5, alignItems: 'center', justifyContent: 'center',
              }}>
                {activeCells.includes(row * columns + col) && (
                  <View style={{ width: dotSize, height: dotSize, borderRadius: dotSize / 2, backgroundColor: GRADIENT[0] }} />
                )}
              </View>
            ))}
          </View>
        ))}
      </View>
    );
  };

  const previewColumns = quickCountGridSide(lvl.level);

  const renderConfig = () => (
    <>
    <ScrollView style={styles.configScroll} contentContainerStyle={styles.configContainer} showsVerticalScrollIndicator={false}>
      <LinearGradient colors={GRADIENT as [string, string]} start={{ x: 0, y: 0 }} end={{ x: 1, y: 1 }} style={styles.configCard}>
        <Ionicons name="flash" size={48} color={ON_GRAD.color} />
        <Text style={styles.configTitle}>{t('quickCount')}</Text>
        <Text style={styles.configDesc}>{t('quickCountDesc')}</Text>
      </LinearGradient>
      <Text style={{ color: colors.text, textAlign: 'center' }}>{previewColumns}×{previewColumns}</Text>
      {renderGrid(previewColumns, [])}
      <GameAbout descriptionKey="quickCountIntroDesc" benefits={QUICKCOUNT_BENEFITS} accent={GRADIENT[0]} />
      {autostart ? null : (
        <TouchableOpacity
          accessibilityRole="button"
          style={{ minWidth: 44, minHeight: 44, padding: 12, alignSelf: 'center', justifyContent: 'center' }}
          onPress={() => router.replace('/games/corsi')}
        >
          <Text style={{ color: colors.text }}>{t('corsi')}</Text>
        </TouchableOpacity>
      )}
      <LevelProgressMap bestLevel={lvl.best} gameId="quick_count" currentLevel={lvl.level} maxLevel={QUICK_COUNT_LEVELS} onPickLevel={lvl.pick} colors={colors} language={language} />
    </ScrollView>
    {/* Полоса прибита книзу: «Начать» видно без прокрутки до конца (отчёт 02.09.2026: «не мотать экран вниз, чтобы запустить»). */}
    <GameSetupBar label={t('start')} onStart={startGame} colors={GRADIENT as [string, string]} />
    </>
  );

  // игровые фазы (вспышка и ответ) — на едином каркасе GameShell (кнопки-варианты прибиты к низу)
  if (phase === 'flash' || phase === 'hold' || phase === 'answer') {
    const p = levelParams(levelRef.current);
    const choices = answerWindow(p, actualN, windowShift);
    // Раскладка — из модуля раздела: столбцы считаются от САМОГО УЗКОГО экрана,
    // поэтому число рядов одинаково на 320, 360, 390 и 430.
    const сетка = answerGrid(choices.length, width);
    return (
      <GameShell
        title={t('quickCount')}
        onBack={() => goBackOrHome()}
        /**
         * Меню паузы (каркас 2.52.2). Стрелка «назад» больше не выбрасывает из
         * живой партии одним касанием: она ДЕРЖИТ партию и открывает меню, часы
         * при этом стоят.
         *
         * ⚠️ ПУНКТА «ПРАВИЛА» ЗДЕСЬ НЕТ, И ЭТО ЗАМЕР, А НЕ ЛЕНЬ. Мид-партийной
         * справки у экрана не существует: `GameAbout` — раскрывающийся блок на
         * экране НАСТРОЙКИ, из меню паузы его не показать, а `LevelRuleModal`
         * этот экран не подключает. Пункт, который ничего не открывает, хуже
         * отсутствующего: человек решит, что подвисло. Появится справка —
         * добавится и пункт.
         */
        pauseActions={[
          { id: 'resume', label: t('exitConfirmStay'), icon: 'play' as const, primary: true },
          { id: 'restart', label: t('restart'), icon: 'refresh' as const, onPress: () => startGame() },
          { id: 'home', label: t('goHome'), icon: 'home' as const, leave: true },
        ]}
        /**
         * Счётчики ДАННЫМИ (см. `HudItem`): каркас рисует их одинаково во всех
         * играх, и правка вида приходит сразу везде.
         *
         * ⚠️ Счётчика ошибок здесь нет намеренно: при подстройке сложности ошибки —
         * норма по построению, и красный счётчик наказывает ровно за то, чего
         * требует обучение (§12.4 карты геймификации).
         */
        hud={[
          { key: 'round', icon: 'repeat', label: t('round'), value: `${trial + 1}/${TRIALS_PER_ROUND}` },
          { key: 'hud_correct', icon: 'checkmark-circle', label: t('hud_correct'), value: correct, tone: 'good' as const },
        ]}
        toolbar={
          phase === 'answer' ? (
            <View style={[styles.choiceGrid, { maxWidth: сетка.cols * сетка.size + (сетка.cols - 1) * 8 }]}>
              {choices.map((n) => (
                <TouchableOpacity
                  accessibilityRole="button" key={n}
                  style={[styles.choiceBtn, { width: сетка.size, height: сетка.size, backgroundColor: colors.card, borderColor: colors.border }]}
                  onPress={() => handleAnswer(n)}>
                  <Text style={[styles.choiceText, { color: colors.text }]}>{n}</Text>
                </TouchableOpacity>
              ))}
            </View>
          ) : undefined
        }
      >
        <View style={styles.fieldCol}>
          <Text style={[styles.hintText, { color: colors.textSecondary }]}>
            {t(phase === 'flash' ? 'quickCountLookHint' : phase === 'hold' ? 'memorize' : 'quickCountAnswerHint')}
          </Text>
          {renderGrid(quickCountGridSide(levelRef.current), phase === 'flash' ? litCells : [])}
        </View>
      </GameShell>
    );
  }

  return (
    <SafeAreaView style={[styles.container, { backgroundColor: colors.background }]}>
      <View style={styles.header}>
        <TouchableOpacity
          accessibilityRole="button" accessibilityLabel={t('a11yBack')} style={[styles.backBtn, { backgroundColor: colors.surface }]} onPress={() => goBackOrHome()}>
          <Ionicons name="arrow-back" size={24} color={colors.text} />
        </TouchableOpacity>
        <Text style={[styles.title, { color: colors.text }]}>{t('quickCount')}</Text>
        <View style={{ width: HELP_CORNER_SPACE }} />
      </View>
      {phase === 'config' && renderConfig()}
      {phase === 'boss' && (
        <BossRound
          config={{ type: 'gonogo', gradient: GRADIENT as [string, string] }}
          language={language}
          colors={colors}
          onComplete={(win) => { setBossWon(win); setPhase('cleared'); }}
        />
      )}
      {phase === 'cleared' && (
        <LevelCleared gameId="quick_count" level={levelRef.current} passed={clearedPassed} stars={bossWon ? 3 : (wrong === 0 ? 3 : wrong <= 2 ? 2 : 1)}
          gradient={GRADIENT} language={language} colors={colors}
          onContinue={() => startGame()} onStop={() => setPhase('config')} />
      )}
      {phase === 'result' && (
        <GameResult
          score={correct * 10 - wrong * 5} time={elapsedTime} errors={wrong}
          onPlayAgain={() => setPhase('config')} onGoHome={() => goBackOrHome()}
          gradient={GRADIENT as [string, string]}
        />
      )}
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1 },
  header: { flexDirection: 'row', alignItems: 'center', padding: 16, justifyContent: 'space-between' },
  backBtn: { width: 48, height: 48, borderRadius: 24, justifyContent: 'center', alignItems: 'center' },
  title: { fontSize: 20, fontWeight: '700' },
  configScroll: { flex: 1 },
  configContainer: { padding: 16, gap: 14 , paddingBottom: SETUP_BAR_SPACE },
  configCard: { padding: 24, borderRadius: 16, alignItems: 'center', gap: 8 },
  configTitle: { fontSize: 22, fontWeight: '700', color: ON_GRAD.color },
  configDesc: { fontSize: 13, color: ON_GRAD_SOFT, textAlign: 'center' },
  startBtn: { minHeight: 48, justifyContent: 'center', borderRadius: 16, overflow: 'hidden', marginTop: 8 },
  startBtnGrad: { paddingVertical: 16, alignItems: 'center' },
  startBtnText: { color: ON_GRAD.color, fontSize: 16, fontWeight: '700' },
  fieldCol: { alignItems: 'center', gap: 16 },
  statText: { fontSize: 16, fontWeight: '700' },
  hintText: { fontSize: 13, textAlign: 'center' },
  /**
   * 🔴 ВЫСОТА ЗАДАНА, А НЕ «СКОЛЬКО ПОЛУЧИТСЯ». Раньше её определял перенос
   * кнопок: на 390 их вставало по четыре в ряд и полоса была 133, на 360 — по
   * три, и полоса становилась 193. Тот же экран, тот же уровень, разные
   * телефоны — низ прыгал на 60 точек. Теперь высота из `SEARCH_BAR_H`, а
   * размер кнопки подбирается под неё (`answerGrid`).
   */
  choiceGrid: {
    flexDirection: 'row', flexWrap: 'wrap', gap: 8,
    justifyContent: 'center', alignItems: 'center', alignSelf: 'center',
    height: SEARCH_BAR_H, width: '100%',
  },
  choiceBtn: { borderRadius: 16, borderWidth: 1, justifyContent: 'center', alignItems: 'center' },
  choiceText: { fontSize: 18, fontWeight: '700' },
});
