/**
 * Экран выбора зарядки — одна кнопка на главной вместо двух карточек.
 *
 * ЗАЧЕМ (замысел Дениса 02.08). Раньше на главной жили «Утренняя зарядка» и
 * «Вечерний комплекс» рядом, и одна из них всегда была не к месту: утром никто
 * не идёт в вечерний набор. Теперь кнопка одна, подпись меняется по часам, а по
 * тапу открывается этот экран. И нативный каталог, и веб сразу показывают
 * выбранный по местному времени набор; запуск только по кнопке.
 *
 * Почему именно так, а не переключение молча по часам: если показывать только
 * набор «по времени», человек может никогда не узнать, что существуют другие —
 * а вечерний комплекс появился по прямой просьбе тестировщицы. Предвыбор плюс
 * видимые альтернативы решают обе задачи разом.
 *
 * ЧТО ЗДЕСЬ ОСОБЕННОГО. «Не спится» — не тренировка: у неё нет очков, стрика и
 * итогового экрана. Обещать тренировку тому,
 * кто открыл приложение в три ночи, потому что не может заснуть, — обман.
 */
import React from 'react';
import { View, Text, StyleSheet, TouchableOpacity, ScrollView, useWindowDimensions, Modal } from 'react-native';
import { useRouter } from 'expo-router';
import { Ionicons } from '@expo/vector-icons';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { useTheme } from '@/src/contexts/ThemeContext';
// 🔴 Свой тулбар с главной кнопкой обязан стоять НАД полосой вкладок: полоса —
// наложение поверх всего, и без этого отступа она легла бы на «Начать».
import { TAB_BAR_H } from '@/src/services/tabBar';
import { useLanguage } from '@/src/contexts/LanguageContext';
import { useProfile } from '@/src/contexts/ProfileContext';
import { isGameAllowed } from '@/src/constants/profiles';
import { useWarmup } from '@/src/contexts/WarmupContext';
import {
  WarmupSlot, currentSlot,
  resolveSlotPlaylist, prepareWarmup, изСетки, getCurrentWeekday,
  getFinancialCooldown, длинаВлияет, buildСвояСерия, потокиНаборов, type Длительность,
} from '@/src/services/warmup';
import { getAssessmentStatus } from '@/src/services/assessment';
import { SERIES_KEYS, SeriesKey, seriesPlaylist, seriesProfileFlag, seriesKind, seriesBlockCount, seriesGameId, launchPlanFor } from '@/src/services/warmupEntries';
import { a11yBtn, a11yModal } from '@/src/services/a11y';
import { goBackOrHome } from '@/src/utils/nav';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { имяШага, ключИмениШага } from '@/src/services/stepName';
import { estimateStepSec } from '@/src/services/gameDuration';
import { postUiModel, registerUiActions } from '@/src/services/warmupUi';
import { firstAvailableWorkout } from '@/src/services/warmupPickerSelection';
import {
  changeWorkoutOverride, collectWorkoutInventory, manualWorkoutPlaylist, readWorkoutOverrides,
  workoutStepId, type WorkoutOverrides,
} from '@/src/services/workoutSlotPlaylists';

const ORDER: WarmupSlot[] = ['morning', 'day', 'evening', 'night'];

/**
 * СЕРИИ — второй раздел этого же экрана (v1.232, решение Дениса 23.08.2026:
 * «перенести в зарядку всё, что идёт сериями»).
 *
 * Почему они здесь, а не отдельными карточками на главной, где жили раньше:
 * «Оценка» и FIN BRAIN — не игры, а ПОСЛЕДОВАТЕЛЬНОСТИ игр с общим прогоном и
 * одним итогом. Это ровно то, чем является зарядка, и крутятся они на том же
 * движке (`WarmupContext`). Два входа в один движок — это не выбор, а лишний
 * вопрос человеку; вход стал один.
 *
 * ⚠️ ЧЕМ СЕРИЯ ОТЛИЧАЕТСЯ ОТ СЛОТА, и это написано на карточке. Слот — разминка
 * по времени суток, состав в нём плавает. Серия — ЗАМЕР: состав фиксирован, и
 * менять его нельзя, иначе замеры разных дней несравнимы.
 */
/**
 * 🔴 СВОИ СЕРИИ ИЗ ФАЙЛА — ЗДЕСЬ ЖЕ, А НЕ В НИКУДА.
 *
 * Денис 13.09.2026: «не вижу, как новую серию создать можно?» и следом «режим
 * поток — это же серия вроде». Своя серия («поток» — одно узкое умение подряд)
 * заводится в редакторе и назначается профилю. До этой правки она никуда не
 * приезжала: файл её разбирал, а экранов, читающих поле `наборы`, было НОЛЬ.
 */
type СвояКлюч = `своя:${string}`;
type PickKey = WarmupSlot | SeriesKey | СвояКлюч;

const isСвоя = (k: string): k is СвояКлюч => k.startsWith('своя:');
/** Палитра и значок своих серий — общие: их может быть сколько угодно. */
const СВОЯ_TINT: [string, string] = ['#0ea5e9', '#7c3aed'];

const ICON: Record<WarmupSlot | SeriesKey, keyof typeof Ionicons.glyphMap> = {
  morning: 'sunny-outline',
  day: 'partly-sunny-outline',
  evening: 'moon-outline',
  night: 'bed-outline',
  assessment: 'analytics-outline',
  financial: 'trending-up-outline',
  'schulte-blocks': 'grid-outline',
  'proofreading-blocks': 'text-outline',
  'chess-blocks': 'apps-outline',
};

/** Своя палитра у каждого слота — время суток должно читаться до текста. */
const TINT_БАЗА: Record<WarmupSlot | SeriesKey, [string, string]> = {
  morning: ['#f7b733', '#fc4a1a'],
  day:     ['#43cea2', '#185a9d'],
  evening: ['#7b4397', '#dc2430'],
  night:   ['#2c3e50', '#4ca1af'],
  assessment: ['#7c3aed', '#ec4899'],
  financial:  ['#22c55e', '#0d9488'],
  'schulte-blocks':      ['#0ea5e9', '#4338ca'],
  'proofreading-blocks': ['#f59e0b', '#b45309'],
  'chess-blocks':        ['#64748b', '#1e293b'],
};

const isSeries = (k: PickKey): k is SeriesKey => (SERIES_KEYS as readonly string[]).includes(k);
const TINT = new Proxy(TINT_БАЗА as Record<string, [string, string]>, {
  get: (о, к: string) => о[к] ?? СВОЯ_TINT,
}) as Record<string, [string, string]>;
const значок = (k: PickKey): keyof typeof Ionicons.glyphMap =>
  isСвоя(k) ? 'flash-outline' : ICON[k as WarmupSlot | SeriesKey];

/** Где помнится выбранная длина каждого слота. Утро — прежним ключом. */
/** Где помнится выбранная длина своих потоков: { <ключ потока>: 5 | 10 | 15 }. */
const КЛЮЧ_ДЛИНЫ_ПОТОКОВ = 'psygames_own_series_length';

const КЛЮЧ_ДЛИНЫ: Record<WarmupSlot, string> = {
  morning: 'psygames_warmup_duration',
  day: 'psygames_warmup_duration_day',
  evening: 'psygames_warmup_duration_evening',
  night: 'psygames_warmup_duration_night',
};

export default function WarmupPicker() {
  const { colors } = useTheme();
  const { t } = useLanguage();
  const { profile, составИзФайла, warmupSource } = useProfile();
  const router = useRouter();
  const insets = useSafeAreaInsets();
  const { width } = useWindowDimensions();
  const warmup = useWarmup();

  const [manualPick, setManualPick] = React.useState<PickKey | null>(null);
  /**
   * З1 (29.08.2026): выбор длительности утра вернулся. Селектор 5/10/15 пропал
   * при схлопывании карточек в одну кнопку (setDuration остался без вызовов), и
   * кнопка всегда запускала 5 минут — а при 5 утро выдаёт только ядро-снимок,
   * то есть недельная сетка тренировок была недостижима из приложения.
   * Выбор запоминается: завтра зарядка стартует той же длины без лишнего тапа.
   */
  /**
   * 🔴 ДЛИНА — У ВСЕХ ЧЕТЫРЁХ СЛОТОВ, А НЕ ТОЛЬКО У УТРА.
   *
   * Денис 13.09.2026: «выбор длины зарядки нужно добавить во все 4 зарядки — это
   * ошибка, что доступно в приложении только для утра, ещё 3 шт пропущены».
   *
   * Длина запоминается ОТДЕЛЬНО НА КАЖДЫЙ СЛОТ, а не одной цифрой на всё: утром
   * человек берёт пятнадцать, ночью пять, и общая память тут же подсунула бы
   * пятнадцатиминутную ночь. Ключ утра остался прежним — иначе у всех, кто уже
   * выбрал длину, она бы молча сбросилась.
   */
  const [dur, setDur] = React.useState<Record<WarmupSlot, Длительность>>({ morning: 5, day: 5, evening: 5, night: 5 });
  React.useEffect(() => {
    let alive = true;
    (async () => {
      const пары = await Promise.all(
        (Object.keys(КЛЮЧ_ДЛИНЫ) as WarmupSlot[]).map(async (sl) => {
          const v = await AsyncStorage.getItem(КЛЮЧ_ДЛИНЫ[sl]).catch(() => null);
          const n = Number(v);
          return [sl, (n === 10 || n === 15 ? n : 5) as Длительность] as const;
        }),
      );
      if (!alive) return;
      setDur((было) => ({ ...было, ...Object.fromEntries(пары) }));
    })();
    return () => { alive = false; };
  }, []);
  const pickDur = (sl: WarmupSlot, d: Длительность) => {
    setDur((было) => ({ ...было, [sl]: d }));
    AsyncStorage.setItem(КЛЮЧ_ДЛИНЫ[sl], String(d)).catch(() => {});
  };
  const [helpOpen, setHelpOpen] = React.useState(false);
  // Состояние серий приехало сюда вместе с карточками с главной.
  const [finCooldown, setFinCooldown] = React.useState<{ ready: boolean; daysLeft: number }>({ ready: true, daysLeft: 0 });
  const [assessDays, setAssessDays] = React.useState<number | null>(null);
  React.useEffect(() => {
    let alive = true;
    (async () => {
      const fc = await getFinancialCooldown().catch(() => null);
      const as = await getAssessmentStatus().catch(() => null);
      if (!alive) return;
      if (fc) setFinCooldown({ ready: fc.ready, daysLeft: fc.daysLeft });
      if (as) setAssessDays(as.hasAssessment ? as.daysSince : null);
    })();
    return () => { alive = false; };
  }, []);

  /** Какие серии доступны профилю. Гейт тот же, что был на главной. */
  const seriesShown = React.useMemo(
    () => SERIES_KEYS.filter((k) => {
      const flag = seriesProfileFlag(k);
      // Серия блоков — обычная игра, своего флага у неё нет; спрашиваем каталог профиля.
      if (!flag) { const id = seriesGameId(k); return id ? isGameAllowed(profile, id) : false; }
      return Boolean((profile as any)[flag]);
    }),
    [profile.assessment_enabled, profile.financial_brain_day_enabled],
  );

  const wd = getCurrentWeekday();

  /** Свои серии, назначенные этому профилю файлом настроек. */
  const мои = React.useMemo(() => {
    const ид = составИзФайла?.профили?.[profile.id]?.наборы ?? [];
    return (составИзФайла?.наборы ?? []).filter((н) => ид.includes(н.id));
  }, [составИзФайла, profile.id]);
  /**
   * 🔴 ПОТОК — ОДНОЙ КАРТОЧКОЙ С ПЕРЕКЛЮЧАТЕЛЕМ ДЛИНЫ (отчёт 5ff162e1, см. `потокиНаборов`).
   * Выбранная длина помнится по потоку: утром человек берёт «Рабочую память» на пятнадцать,
   * и завтра она откроется той же длины.
   */
  const потоки = React.useMemo(() => потокиНаборов(мои), [мои]);
  const [длинаПотока, setДлинаПотока] = React.useState<Record<string, Длительность>>({});
  React.useEffect(() => {
    let alive = true;
    AsyncStorage.getItem(КЛЮЧ_ДЛИНЫ_ПОТОКОВ).then((v) => {
      if (!alive || !v) return;
      try { setДлинаПотока((было) => ({ ...JSON.parse(v), ...было })); } catch {}
    }).catch(() => {});
    return () => { alive = false; };
  }, []);
  const выбратьДлинуПотока = (ключ: string, d: Длительность) => {
    setДлинаПотока((было) => {
      const стало = { ...было, [ключ]: d };
      AsyncStorage.setItem(КЛЮЧ_ДЛИНЫ_ПОТОКОВ, JSON.stringify(стало)).catch(() => {});
      return стало;
    });
  };
  const потокКарточки = React.useCallback((k: PickKey) => (
    isСвоя(k) ? потоки.find((п) => `своя:${п.ключ}` === k) ?? null : null
  ), [потоки]);
  const своя = React.useCallback((k: PickKey) => {
    const п = потокКарточки(k);
    if (!п) return null;
    return (п.варианты.find((в) => в.длина === длинаПотока[п.ключ]) ?? п.варианты[0]).набор;
  }, [потокКарточки, длинаПотока]);

  const overrideKey = `psygames_workout_trails_v1_${profile.id}`;
  const [storedTrails, setStoredTrails] = React.useState<{key: string; slots: WorkoutOverrides} | null>(null);
  const [trailError, setTrailError] = React.useState(false);
  const [savingTrail, setSavingTrail] = React.useState(false);
  const trailWrite = React.useRef(false);
  const activeTrailKey = React.useRef<string | null>(null);
  React.useEffect(() => {
    activeTrailKey.current = overrideKey;
    let active = true;
    AsyncStorage.getItem(overrideKey).catch(() => null).then(raw => {
      if (active) setStoredTrails({ key: overrideKey, slots: readWorkoutOverrides(raw) });
    });
    return () => { active = false; activeTrailKey.current = null; };
  }, [overrideKey]);
  const trails = storedTrails?.key === overrideKey ? storedTrails.slots : null;
  const slotData = React.useMemo(() => {
    const allow = (id: string) => isGameAllowed(profile, id);
    return Object.fromEntries(ORDER.map(slot => {
      const source = (day: typeof wd, duration: Длительность) => prepareWarmup(
        resolveSlotPlaylist(profile, slot, day, duration, allow, warmupSource), profile.id,
      );
      const automatic = source(wd, dur[slot]);
      const inventory = collectWorkoutInventory(automatic, source, step => slot === 'night' || allow(step.game_id));
      const manual = manualWorkoutPlaylist(automatic, trails?.[slot], inventory);
      return [slot, { automatic, inventory, manual }];
    })) as Record<WarmupSlot, {
      automatic: ReturnType<typeof resolveSlotPlaylist>;
      inventory: ReturnType<typeof collectWorkoutInventory>;
      manual: ReturnType<typeof manualWorkoutPlaylist>;
    }>;
  }, [profile, wd, dur, warmupSource, trails]);
  const saveTrail = async (slot: WarmupSlot, ids: unknown) => {
    if (trailWrite.current || !trails || !ORDER.includes(slot)) return;
    const next = changeWorkoutOverride(trails, slot, ids, slotData[slot].inventory);
    if (!next) { setTrailError(true); return; }
    trailWrite.current = true;
    setSavingTrail(true);
    setTrailError(false);
    try {
      await AsyncStorage.setItem(overrideKey, JSON.stringify(next));
      if (activeTrailKey.current === overrideKey) {
        setStoredTrails({ key: overrideKey, slots: next });
        setManualPick(ids === null && slotData[slot].automatic.steps.length === 0 ? null : slot);
      }
    } catch { if (activeTrailKey.current === overrideKey) setTrailError(true); }
    finally { trailWrite.current = false; setSavingTrail(false); }
  };

  /** Сколько шагов и минут в наборе — показываем на карточке, чтобы выбор был осознанным. */
  const metaFor = React.useCallback((slot: PickKey) => {
    const н = своя(slot);
    if (н) return buildСвояСерия(н.название, н.шаги, wd);
    if (slot === 'assessment' || slot === 'financial') return prepareWarmup(seriesPlaylist(slot)!, profile.id);
    const when = isСвоя(slot) || isSeries(slot) ? 'morning' : slot;
    return slotData[when].manual ?? slotData[when].automatic;
  }, [wd, profile, своя, slotData]);

  /** Назван ли состав слота профилем целиком — тогда длина ничего не меняет. */
  const слотЗафиксирован = React.useCallback((slot: WarmupSlot) => (
    изСетки(wd, slot, dur[slot], warmupSource?.grid) ? false
    : slot === 'morning' ? profile.morning_playlist !== undefined
      : slot === 'evening' ? profile.evening_playlist !== undefined
        : false
  ), [profile, wd, dur, warmupSource]);

  // Пустой набор — не выбор. Среда у нас день отдыха, и утренний плейлист в этот
  // день пуст; предвыбранное по часам «Утро» показывало бы «0 игр», а «Начать»
  // уводило бы сразу на экран завершения. Пустые слоты гасим и не даём выбрать,
  // а предвыбор при необходимости сдвигаем на следующий непустой слот.
  //
  // ⚠️ У СЕРИИ «ПУСТО» ЗНАЧИТ ДРУГОЕ. Набор оценки и финансовой батареи задан
  // жёстко и пустым не бывает — недоступной серию делает ОСТЫВАНИЕ: FIN BRAIN
  // повторяют не раньше чем через положенный срок, иначе замер меряет память о
  // прошлом прогоне, а не решения. Внешне это то же самое: карточка гаснет и не
  // берётся, а на ней написано, сколько ждать.
  const isEmpty = React.useCallback((slot: PickKey) => {
    if (isСвоя(slot)) return metaFor(slot).steps.length === 0;
    if (slot === 'financial') return !finCooldown.ready;
    if (slot === 'assessment') return false;
    if (isSeries(slot)) return false;   // серия блоков всегда доступна: остывания у неё нет
    return metaFor(slot).steps.length === 0;
  }, [metaFor, finCooldown.ready]);
  const setPicked = (slot: PickKey) => { if (!isEmpty(slot)) setManualPick(slot); };
  // A resting slot cannot start a session with zero exercises. A manual pick,
  // however, never silently becomes a different routine if it turns unavailable.
  const picked = manualPick ?? firstAvailableWorkout(ORDER, currentSlot(), isEmpty);

  const canLaunch = trails !== null && !savingTrail && picked !== null && !isEmpty(picked);
  const launch = () => {
    if (picked === null || !canLaunch) return;
    /**
     * 🔴 СЕРИИ РАЗБИРАЮТСЯ ПО РЕЕСТРУ, А НЕ СПИСКОМ `case`. Здесь стояли ровно два
     * ключа серий блоков — `schulte-blocks` и `proofreading-blocks`, — а в реестре
     * их три. Третья, `chess-blocks`, проваливалась в `default` и запускала обычную
     * зарядку из пяти игр вместо серии. Репорт Дениса 23.08.2026: «серия не
     * запускается по кнопке, слепые шахматы запускает [не то]».
     * ⚠️ Список `case` — ручная копия реестра, и расходится она молча. Теперь
     * ветка выбирается по `seriesKind`, и новая серия работает без правки экрана.
     */
    const мояСерия = своя(picked);
    if (мояСерия) { warmup.startPlaylist(buildСвояСерия(мояСерия.название, мояСерия.шаги, wd)); return; }
    if ((SERIES_KEYS as readonly string[]).includes(picked)) {
      const plan = launchPlanFor(picked as SeriesKey);
      // Серия блоков — одна игра, её ведёт сам экран игры. `auto=1`, а не `wu=1`:
      // разбор в шапке `services/warmupEntries`.
      if (plan.kind === 'playlist') (warmup[plan.starter] as () => void)();
      else router.push({ pathname: plan.pathname as any, params: plan.params });
      return;
    }
    const sl = picked as WarmupSlot;
    const manual = slotData[sl]?.manual;
    if (manual) { warmup.startPlaylist(manual); return; }
    switch (picked) {
      case 'day':     warmup.startDay(dur.day); break;
      case 'night':   warmup.startNight(dur.night); break;
      case 'evening': warmup.startEvening(dur.evening); break;
      default:        warmup.startWarmup(dur.morning); break;
    }
  };

  /** Заголовок и подпись карточки: у слотов они из словаря слотов, у серий — свои. */
  const cap = (k: WarmupSlot) => 'slot' + k.charAt(0).toUpperCase() + k.slice(1);
  const titleOf = (k: PickKey) => {
    const п = потокКарточки(k);
    if (п) return п.название;
    if (k === 'assessment') return t('complexAssessment');
    if (k === 'financial') return 'FIN BRAIN';
    if (k === 'schulte-blocks') return t('schulteTable');
    if (k === 'proofreading-blocks') return t('proofreading');
    if (k === 'chess-blocks') return t('chessBlind');
    return t(cap(k as WarmupSlot));
  };
  const descOf = (k: PickKey) => {
    if (isСвоя(k)) return t('ownSeriesMeta');
    if (k === 'assessment') return t('assessmentMeta');
    if (k === 'financial') return t('finBrainMeta');
    if (isSeries(k) && seriesKind(k) === 'blocks') return t('seriesBlocksMeta');
    return t(cap(k as WarmupSlot) + 'Desc');
  };

  const narrow = width < 380;

  /**
   * Всё, что показывает карточка, — одной функцией: её читают и веб-отрисовка ниже,
   * и модель для оболочки (`services/warmupUi.ts`). Две копии разошлись бы молча.
   */
  const cardModel = (slot: PickKey) => {
    const on = picked === slot;
    const series = isSeries(slot);
    const blocks = series && seriesKind(slot as SeriesKey) === 'blocks';
    const meta = blocks ? { steps: [], est_total_sec: 0 } : metaFor(slot);
    const off = isEmpty(slot);
    const mins = Math.max(1, Math.round(meta.est_total_sec / 60));
    const metaLine = slot === 'financial' && !finCooldown.ready
      ? `${t('ctaWait')}: ${finCooldown.daysLeft}${t('unitDayShort')}`
      : blocks
        ? `${t('seriesBlocksCount')}: ${seriesBlockCount(slot as SeriesKey)}`
        : off
          ? t('restDay')
          : `${t('unitGames')}: ${meta.steps.length} · ≈${mins} ${t('unitMin')}`;
    const note = series
      ? (slot === 'assessment' && assessDays !== null ? `${t('seriesFixedNote')} · ${assessDays}${t('unitDayShort')}` : t('seriesFixedNote'))
      : null;
    // Длительность — чипы прямо на карточке, у ВСЕХ четырёх слотов. Там, где состав
    // назван целиком, три длины дали бы один и тот же список — чипов нет (`длинаВлияет`).
    const custom = slotData[slot as WarmupSlot]?.manual != null;
    const durs = profile.id !== 'preschool' && !custom && !series && !isСвоя(slot) && on && длинаВлияет(wd, slot as WarmupSlot, слотЗафиксирован(slot as WarmupSlot), warmupSource)
      ? ([5, 10, 15] as const).map((d) => ({ value: d, label: `${d} ${t('unitMin')}`, selected: dur[slot as WarmupSlot] === d }))
      : null;
    // Длина ПОТОКА — те же чипы, но выбирают вариант набора, а не длину слота.
    const п = потокКарточки(slot);
    const выбранный = п ? (п.варианты.find((в) => в.длина === длинаПотока[п.ключ]) ?? п.варианты[0]).длина : null;
    const ownLens = п && on && п.варианты.length >= 2
      ? п.варианты.map(({ длина }) => ({ value: длина ?? 0, label: `${длина} ${t('unitMin')}`, selected: выбранный === длина }))
      : null;
    // З6: состав набора виден ДО старта — только на выбранной карточке.
    const preview = on && !off && !blocks ? meta.steps : [];
    const steps = preview.map((st, i) =>
      `${i + 1}. ${имяШага(st, t)} · ≈${Math.max(1, Math.round(estimateStepSec(st) / 60))} ${t('unitMin')}`);
    const stepTiles = !series && !isСвоя(slot) ? preview.map(st => ({
      title: имяШага(st, t),
      nameKey: ключИмениШага(st),
      route: st.game_route,
      mode: st.mode,
    })) : [];
    return {
      key: slot as string, title: titleOf(slot), desc: descOf(slot),
      meta: custom ? `${t('workoutTrailManual')} · ${metaLine}` : metaLine, note,
      icon: значок(slot), tint: TINT[slot], on, off, durs, ownLens, steps, stepTiles,
    };
  };

  const renderCard = (slot: PickKey) => {
    const m = cardModel(slot);
    const п = потокКарточки(slot);
    return (
      <TouchableOpacity
        key={slot}
        accessibilityRole="radio"
        accessibilityState={{ selected: m.on }}
        accessibilityLabel={`${m.title}. ${m.desc}`}
        onPress={() => setPicked(slot)}
        disabled={m.off}
        activeOpacity={0.85}
        style={[styles.card, {
          opacity: m.off ? 0.45 : 1,
          backgroundColor: colors.surface,
          borderColor: m.on ? TINT[slot][0] : colors.border,
          borderWidth: m.on ? 2 : 1,
        }]}
      >
        <View style={[styles.icon, { backgroundColor: TINT[slot][0] + '22' }]}>
          <Ionicons name={значок(slot)} size={narrow ? 20 : 24} color={TINT[slot][0]} />
        </View>
        <View style={styles.cardBody}>
          <Text style={[styles.cardTitle, { color: colors.text }]}>{m.title}</Text>
          <Text style={[styles.cardDesc, { color: colors.textSecondary }]}>{m.desc}</Text>
          <Text style={[styles.cardMeta, { color: colors.textSecondary }]}>{m.meta}</Text>
          {m.note !== null && (
            <Text style={[styles.cardNote, { color: TINT[slot][1] }]}>{m.note}</Text>
          )}
          {m.durs && (
            <View style={styles.durRow}>
              {m.durs.map((d) => (
                <TouchableOpacity
                  key={d.value}
                  accessibilityRole="radio"
                  accessibilityState={{ selected: d.selected }}
                  accessibilityLabel={d.label}
                  onPress={() => pickDur(slot as WarmupSlot, d.value as Длительность)}
                  style={[styles.durChip, {
                    backgroundColor: d.selected ? TINT[slot][0] : 'transparent',
                    borderColor: d.selected ? TINT[slot][0] : colors.border,
                  }]}
                >
                  <Text style={{ fontSize: 12.5, fontWeight: '800', color: d.selected ? '#fff' : colors.text }}>
                    {d.label}
                  </Text>
                </TouchableOpacity>
              ))}
            </View>
          )}
          {m.ownLens && п && (
            <View style={styles.durRow} testID="own-series-length">
              {m.ownLens.map((d) => (
                <TouchableOpacity
                  key={d.value}
                  accessibilityRole="radio"
                  accessibilityState={{ selected: d.selected }}
                  accessibilityLabel={d.label}
                  onPress={() => { if (d.value) выбратьДлинуПотока(п.ключ, d.value as Длительность); }}
                  style={[styles.durChip, {
                    backgroundColor: d.selected ? TINT[slot][0] : 'transparent',
                    borderColor: d.selected ? TINT[slot][0] : colors.border,
                  }]}
                >
                  <Text style={{ fontSize: 12.5, fontWeight: '800', color: d.selected ? '#fff' : colors.text }}>
                    {d.label}
                  </Text>
                </TouchableOpacity>
              ))}
            </View>
          )}
          {m.steps.length > 0 && (
            <View style={styles.stepsList}>
              {m.steps.map((line, i) => (
                <Text key={i} style={[styles.stepLine, { color: colors.textSecondary }]} numberOfLines={1}>
                  {line}
                </Text>
              ))}
            </View>
          )}
        </View>
        {m.on && <Ionicons name="checkmark-circle" size={22} color={TINT[slot][0]} />}
      </TouchableOpacity>
    );
  };

  /**
   * 🔴 ПОД ОБОЛОЧКОЙ ЭТОТ ЭКРАН РИСУЕТ FLUTTER (`services/warmupUi.ts`, задача 748c3f5f):
   * отдаём ему ровно то, что показали бы сами, и принимаем его нажатия.
   */
  const hint = t(manualPick === null && picked !== null ? 'warmupPickerHint' : 'warmupChooseHint');
  const helpKeys = canLaunch && picked !== null ? [picked] : ORDER;
  const help = {
    label: t('btn_help'),
    title: t('btn_help'),
    gotIt: t('setGotIt'),
    hint,
    rows: helpKeys.map((k) => {
      const card = cardModel(k);
      return {
        icon: card.icon,
        tint: card.tint[0],
        name: card.title,
        desc: [card.desc, card.note, card.meta].filter(Boolean).join('\n'),
      };
    }),
  };
  const playTint = picked === null ? TINT[currentSlot()][0] : TINT[picked][0];
  const uiModel = {
    title: t('warmupPickerTitle'),
    hint,
    back: t('a11yBack'),
    slots: ORDER.map(cardModel),
    editor: trails && {
      label: t('workoutTrailSettings'), ordered: t('workoutTrailOrdered'), available: t('workoutTrailAvailable'),
      save: t('apply'), cancel: t('btn_cancel'), defaults: t('trailSettingsDefaults'),
      earlier: t('workoutTrailEarlier'), later: t('workoutTrailLater'), remove: t('workoutTrailRemove'),
      empty: t('workoutTrailKeepOne'), easyStart: t('workoutTrailEasyStart'),
      error: trailError ? t('gemPaletteSaveError') : null, busy: savingTrail,
      picked: ORDER.includes(picked as WarmupSlot) ? picked : currentSlot(),
      slots: ORDER.map(slot => {
        const { automatic, inventory, manual } = slotData[slot];
        const ids = [...new Set((manual ?? automatic).steps.map(workoutStepId))].filter(id => inventory.has(id));
        return {
          key: slot, title: titleOf(slot), ids, custom: trails[slot] !== undefined,
          entries: [...inventory].map(([id, step]) => ({ id, title: имяШага(step, t) })),
        };
      }),
    },
    seriesHead: seriesShown.length > 0 ? { title: t('seriesGroup'), note: t('seriesGroupNote') } : null,
    series: seriesShown.map(cardModel),
    ownHead: потоки.length > 0 ? { title: t('ownSeriesGroup'), note: t('ownSeriesGroupNote') } : null,
    own: потоки.map((п) => cardModel(`своя:${п.ключ}` as PickKey)),
    start: { label: t('warmupPlayAction'), disabled: !canLaunch },
    help,
  };
  // Модель уходит, когда меняется её текст; действия заводятся заново на каждой
  // отрисовке — так оболочка всегда зовёт свежее замыкание, без ссылок в отрисовке.
  const uiJson = JSON.stringify(uiModel);
  React.useEffect(() => { postUiModel('picker', JSON.parse(uiJson)); }, [uiJson]);
  React.useEffect(() => registerUiActions('picker', {
    pick: (k: string) => setPicked(k as PickKey),
    dur: (slot: string, d: number) => pickDur(slot as WarmupSlot, d as Длительность),
    ownLen: (k: string, d: number) => {
      if (isСвоя(k) && d) выбратьДлинуПотока(k.slice('своя:'.length), d as Длительность);
    },
    launch: () => launch(),
    saveTrail,
    back: () => goBackOrHome(),
    post: () => postUiModel('picker', JSON.parse(uiJson)),
  }));

  return (
    <View style={[styles.wrap, { backgroundColor: colors.background, paddingTop: insets.top + 8 }]}>
      <View style={styles.head}>
        <TouchableOpacity {...a11yBtn(t('a11yBack'))} onPress={goBackOrHome} style={styles.backBtn}>
          <Ionicons name="arrow-back" size={22} color={colors.text} />
        </TouchableOpacity>
        <Text style={[styles.title, { color: colors.text }]}>{t('warmupPickerTitle')}</Text>
        <View style={styles.backBtn} />
      </View>
      <Text style={[styles.hint, { color: colors.textSecondary }]}>{hint}</Text>

      <ScrollView contentContainerStyle={styles.list} showsVerticalScrollIndicator={false}>
        {ORDER.map(renderCard)}

        {seriesShown.length > 0 && (
          <View style={styles.groupHead}>
            <Text style={[styles.groupTitle, { color: colors.text }]}>{t('seriesGroup')}</Text>
            <Text style={[styles.groupNote, { color: colors.textSecondary }]}>{t('seriesGroupNote')}</Text>
          </View>
        )}
        {seriesShown.map(renderCard)}

        {потоки.length > 0 && (
          <View style={styles.groupHead}>
            <Text style={[styles.groupTitle, { color: colors.text }]}>{t('ownSeriesGroup')}</Text>
            <Text style={[styles.groupNote, { color: colors.textSecondary }]}>{t('ownSeriesGroupNote')}</Text>
          </View>
        )}
        {потоки.map((п) => renderCard(`своя:${п.ключ}` as PickKey))}
      </ScrollView>

      {/* Нижний тулбар — как на экране «Об игре»: слева справка, справа запуск. */}
      <View style={[styles.bar, { borderTopColor: colors.border, paddingBottom: insets.bottom + 10 + TAB_BAR_H }]}>
        {/* Справка — модалкой, а НЕ отдельным маршрутом. Новый экран пришлось бы
            заводить в роутере, и промах в адресе даёт «Unmatched Route» вместо
            справки — этим уже обожглись на совете Синапса (v1.174). */}
        <TouchableOpacity
          {...a11yBtn(t('btn_help'))}
          onPress={() => setHelpOpen(true)}
          style={[styles.helpBtn, { backgroundColor: colors.surface, borderColor: colors.border }]}
        >
          <Ionicons name="help-circle-outline" size={18} color={colors.text} />
          <Text style={[styles.helpText, { color: colors.text }]}>{t('btn_help')}</Text>
        </TouchableOpacity>
        <TouchableOpacity
          {...a11yBtn(t('warmupPlayAction'))}
          onPress={launch}
          disabled={!canLaunch}
          style={[styles.startBtn, {
            backgroundColor: playTint,
            opacity: canLaunch ? 1 : 0.5,
          }]}
        >
          <Ionicons name="play" size={18} color="#fff" />
          <Text style={styles.startText}>{t('warmupPlayAction')}</Text>
        </TouchableOpacity>
      </View>

      <Modal visible={helpOpen} transparent animationType="fade" onRequestClose={() => setHelpOpen(false)}>
        <View {...a11yModal} style={styles.backdrop}>
          <View style={[styles.sheet, { backgroundColor: colors.background, borderColor: colors.border }]}>
            <Text style={[styles.sheetTitle, { color: colors.text }]}>{help.title}</Text>
            <ScrollView style={{ maxHeight: 340 }} showsVerticalScrollIndicator={false}>
              {help.rows.map((row) => (
                <View key={row.name} style={styles.sheetRow}>
                  <Ionicons name={row.icon} size={18} color={row.tint} />
                  <View style={{ flex: 1, minWidth: 0 }}>
                    <Text style={[styles.sheetName, { color: colors.text }]}>
                      {row.name}
                    </Text>
                    <Text style={[styles.sheetDesc, { color: colors.textSecondary }]}>
                      {row.desc}
                    </Text>
                  </View>
                </View>
              ))}
              <Text style={[styles.sheetHint, { color: colors.textSecondary }]}>{hint}</Text>
            </ScrollView>
            <TouchableOpacity {...a11yBtn(t('setGotIt'))} onPress={() => setHelpOpen(false)}
              style={[styles.sheetBtn, { backgroundColor: playTint }]}>
              <Text style={styles.startText}>{t('setGotIt')}</Text>
            </TouchableOpacity>
          </View>
        </View>
      </Modal>
    </View>
  );
}

const styles = StyleSheet.create({
  wrap: { flex: 1 },
  head: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', paddingHorizontal: 12 },
  backBtn: { width: 48, height: 48, alignItems: 'center', justifyContent: 'center' },
  title: { fontSize: 19, fontWeight: '800' },
  hint: { fontSize: 12.5, textAlign: 'center', paddingHorizontal: 24, marginTop: 2, marginBottom: 10, lineHeight: 17 },
  list: { paddingHorizontal: 14, paddingBottom: 16, gap: 10 },
  card: { flexDirection: 'row', alignItems: 'center', gap: 12, borderRadius: 16, padding: 13 },
  icon: { width: 44, height: 44, borderRadius: 13, alignItems: 'center', justifyContent: 'center' },
  cardBody: { flex: 1, minWidth: 0, gap: 2 },
  cardTitle: { fontSize: 15.5, fontWeight: '800' },
  cardDesc: { fontSize: 12.5, lineHeight: 17 },
  cardMeta: { fontSize: 11.5, fontWeight: '600', marginTop: 1 },
  groupHead: { paddingTop: 18, paddingBottom: 6, gap: 2 },
  groupTitle: { fontSize: 15, fontWeight: '700' },
  groupNote: { fontSize: 12, lineHeight: 17 },
  cardNote: { fontSize: 11.5, fontWeight: '700', marginTop: 3, lineHeight: 15 },
  durRow: { flexDirection: 'row', gap: 6, marginTop: 7 },
  // 44 — минимум попадания пальцем (тап-таргет гейт поймал 34 на v2.7.0 и был прав)
  durChip: { minHeight: 44, paddingHorizontal: 14, borderRadius: 22, borderWidth: 1.5, alignItems: 'center', justifyContent: 'center' },
  stepsList: { marginTop: 7, gap: 2 },
  stepLine: { fontSize: 11.5, lineHeight: 15.5 },
  bar: { flexDirection: 'row', gap: 10, paddingHorizontal: 14, paddingTop: 10, borderTopWidth: 1 },
  helpBtn: { minHeight: 48, flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 6, paddingVertical: 13, paddingHorizontal: 18, borderRadius: 16, borderWidth: 1 },
  helpText: { fontSize: 14, fontWeight: '700' },
  startBtn: { minHeight: 48, flex: 1, flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 7, paddingVertical: 13, borderRadius: 16 },
  startText: { color: '#fff', fontSize: 15, fontWeight: '800' },
  backdrop: { flex: 1, backgroundColor: 'rgba(0,0,0,0.45)', alignItems: 'center', justifyContent: 'center', padding: 20 },
  sheet: { width: '100%', maxWidth: 460, borderRadius: 18, borderWidth: 1, padding: 16, gap: 10 },
  sheetTitle: { fontSize: 17, fontWeight: '800', textAlign: 'center' },
  sheetRow: { flexDirection: 'row', gap: 10, alignItems: 'flex-start', paddingVertical: 7 },
  sheetName: { fontSize: 14, fontWeight: '800' },
  sheetDesc: { fontSize: 12.5, lineHeight: 17, marginTop: 1 },
  sheetHint: { fontSize: 12, lineHeight: 16, marginTop: 8, fontStyle: 'italic' },
  sheetBtn: { alignItems: 'center', paddingVertical: 12, borderRadius: 14 },
});
