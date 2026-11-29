import React, { createContext, useContext, useState, useEffect, useCallback } from 'react';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { ProfileId, ProfileDef, PROFILE_BY_ID, SELECTABLE_PROFILES, profileWithAllGames } from '@/src/constants/profiles';
import { retiredProfiles, retiredProfileFallback } from '@/src/constants/profileOrder';
import { загрузить as загрузитьСостав, наложить, поПорядку, вСеткуЗарядки, КЛЮЧ_СОСТАВА, type СохранённыйСостав } from '@/src/services/playlistOverride';
import { установитьХабыИзФайла } from '@/src/constants/hubContents';
import { hubVisibility, HUB_VISIBLE_KEY } from '@/src/services/hubVisibility';
import { установитьЗамкиИзФайла } from '@/src/services/featureLadder';
import { установитьПорогиФигурок } from '@/src/services/collection';
import { установитьПравилоУровня, установитьНаборыДняИНочи, установитьЯвноеНазначение, установитьСеткуИзФайла, type SlotPlaylistSource } from '@/src/services/warmup';

const ACTIVE_PROFILE_KEY = 'psygames_active_profile';

/**
 * Profile IDs that existed pre-v1.3.0 (personal: Денис/Алекс/Валя/Юля/Гость).
 * When an old install loads with one of these saved, we silently fall back
 * to FREE — they no longer exist in PROFILE_BY_ID.
 */
const LEGACY_REMOVED_IDS = new Set(['denis', 'alex', 'valya', 'yulya', 'guest']);

interface ProfileCtx {
  profile: ProfileDef;
  switchProfile: (id: ProfileId) => Promise<void>;
  ready: boolean;
  allProfiles: ProfileDef[];

  /** True on the very first app launch (no saved profile, no flag). */
  isFirstRun: boolean;
  /** Mark first run as completed (dismiss welcome). */
  completeFirstRun: () => Promise<void>;

  /** Наложенный файлом состав (null = заводской из сборки). Для экрана настроек. */
  составИзФайла: СохранённыйСостав | null;
  warmupSource: SlotPlaylistSource;
  /** Перечитать файл состава после загрузки или сброса — без перезапуска приложения. */
  перечитатьСостав: () => Promise<void>;
}

const Ctx = createContext<ProfileCtx | null>(null);

const FIRST_RUN_KEY = 'psygames_first_run_done';

export function ProfileProvider({ children }: { children: React.ReactNode }) {
  // Default = FREE for unknown devices (commercial-friendly).
  // Load effect below restores a saved profile (if it still exists post-v1.3.0).
  const [profile, setProfile] = useState<ProfileDef>(PROFILE_BY_ID.free);
  const [ready, setReady] = useState(false);
  const [isFirstRun, setIsFirstRun] = useState(false);
  /**
   * 🔴 ЕДИНСТВЕННАЯ ТОЧКА, ГДЕ НАКЛАДЫВАЕТСЯ ФАЙЛ СОСТАВА.
   *
   * Замер 13.09.2026: `allowed_games` читают 13 мест, плейлисты зарядки — 16, и
   * все берут их из объекта профиля, который раздаёт этот контекст. Поэтому
   * переопределение делается здесь один раз, а двадцать девять мест о нём даже
   * не знают. Править каждое было бы той же ошибкой, что чинить нехватку меню
   * паузы на 63 экранах поимённо вместо одной правки каркаса.
   */
  const [состав, setСостав] = useState<СохранённыйСостав | null>(null);
  const [manualLayout, setManualLayout] = useState<Partial<СохранённыйСостав> | null>(null);

  /** Перечитать файл состава — зовётся после загрузки файла и после сброса. */
  const перечитатьСостав = useCallback(async () => {
    const [combined, raw] = await Promise.all([
      загрузитьСостав(), AsyncStorage.getItem(КЛЮЧ_СОСТАВА).catch(() => null),
    ]);
    setСостав(combined);
    try { setManualLayout(raw ? JSON.parse(raw) : null); } catch { setManualLayout(null); }
  }, []);

  // Load on mount
  useEffect(() => {
    (async () => {
      try {
        const [savedProfile, firstRunDone] = await Promise.all([
          AsyncStorage.getItem(ACTIVE_PROFILE_KEY),
          AsyncStorage.getItem(FIRST_RUN_KEY),
        ]);

        // Первый запуск. Экрана выбора («Начать с FREE» / «У меня есть код»)
        // больше нет: приложение бесплатное, а код-вход на iOS запрещён
        // гайдлайном 3.1.1 — экран был чистым фрикшном на старте.
        // Стартуем молча на FREE (профиль по умолчанию) и закрываем first-run,
        // чтобы состояние в сторе было консистентным (раньше это делал WelcomeModal).
        if (!savedProfile && !firstRunDone) {
          try { await AsyncStorage.setItem(ACTIVE_PROFILE_KEY, 'free'); } catch {}
          try { await AsyncStorage.setItem(FIRST_RUN_KEY, '1'); } catch {}
        }

        if (savedProfile) {
          // Legacy install: saved profile was Денис/Алекс/Валя/Юля/Гость → silently
          // fall back to FREE (v1.3.0 removed personal profiles from the public app).
          if (LEGACY_REMOVED_IDS.has(savedProfile) || retiredProfiles.has(savedProfile)) {
            setProfile(PROFILE_BY_ID[retiredProfileFallback]);
            try { await AsyncStorage.setItem(ACTIVE_PROFILE_KEY, retiredProfileFallback); } catch {}
          } else if (savedProfile in PROFILE_BY_ID) {
            // 🔴 21.10.2026 (решение Дениса, d5e5814a): монетизации нет — все профили открыты всем.
            setProfile(PROFILE_BY_ID[savedProfile as ProfileId]);
          }
        }
        /**
         * Состав читается ПОСЛЕ профиля и НЕ мешает запуску: любая беда с файлом
         * оставляет заводской состав из сборки. Приложение обязано открываться
         * даже с испорченным хранилищем.
         */
        try { await перечитатьСостав(); } catch {}
      } catch (e) {
        console.warn('ProfileContext load failed:', e);
      } finally {
        setReady(true);
      }
    })();
  }, [перечитатьСостав]);

  // Mark first run completed (called when welcome modal is dismissed)
  const completeFirstRun = useCallback(async () => {
    setIsFirstRun(false);
    try { await AsyncStorage.setItem(FIRST_RUN_KEY, '1'); } catch {}
  }, []);

  const switchProfile = useCallback(async (id: ProfileId) => {
    const next = PROFILE_BY_ID[id];
    if (!next || retiredProfiles.has(id)) return;
    setProfile(next);
    try {
      await AsyncStorage.setItem(ACTIVE_PROFILE_KEY, id);
      (globalThis as any).__psygames_active_person = next.person;
      (globalThis as any).__psygames_active_profile_id = next.id;
    } catch (e) {
      console.warn('ProfileContext save failed:', e);
    }
  }, []);

  // Push current person + themed-flag to globals on every change (for api.ts level-unlocks)
  useEffect(() => {
    (globalThis as any).__psygames_active_person = profile.person;
    (globalThis as any).__psygames_active_themed = profile.group === 'themed';
    (globalThis as any).__psygames_active_profile_id = profile.id;
  }, [profile]);

  /* Наложенные профили считаются один раз на смену состава, а не каждый рендер:
     новый объект профиля на каждом кадре перерисовывал бы весь каталог. */
  const профильСоСоставом = React.useMemo(() => profileWithAllGames(наложить(profile, состав?.профили ?? null)), [profile, состав]);
  const warmupSource = React.useMemo((): SlotPlaylistSource => {
    const cfg = состав?.профили[profile.id];
    return { grid: вСеткуЗарядки(cfg?.сетка), day: cfg?.день, night: cfg?.ночь };
  }, [profile.id, состав]);

  /**
   * 🔴 СОСТАВ РАЗВИЛОК СТАВИТСЯ ПОД АКТИВНЫЙ ПРОФИЛЬ, А НЕ ОДИН НА ВСЕХ.
   *
   * За карточкой `/games/puzzles-hub` стоят 40 режимов Тэтхэма, и отбор по
   * `allowed_games` открывает их скопом: разрешён базовый маршрут — открыты все
   * сорок. Профильный список — единственный способ дать детям десять, а взрослым
   * сорок, не трогая сам отбор. Общий раздел `хабы` остаётся запасным слоем для
   * профилей, у которых своего списка нет.
   *
   * Эффект, а не useMemo: `установитьХабыИзФайла` меняет модульное состояние
   * реестра — это побочное действие, и оно обязано случаться после рендера, а не
   * во время него.
   */
  React.useEffect(() => {
    const custom = new Set([
      ...Object.keys(manualLayout?.хабы ?? {}),
      ...Object.keys(manualLayout?.профили?.[profile.id]?.хабы ?? {}),
    ]);
    установитьХабыИзФайла(состав?.профили?.[profile.id]?.хабы ?? состав?.хабы ?? null, profile.id, custom);
  }, [profile.id, состав, manualLayout]);

  /**
   * 🔴 СОСТАВ РАЗВИЛОК — В ОБЩУЮ ПАМЯТЬ ДЛЯ НАТИВНОЙ ПОЛОВИНЫ (задача c86ddae6).
   * Строго ПОСЛЕ эффекта выше: `visibleHubCards` читает раскладку, которую он ставит.
   * Нативный `HubScreen` показывает ровно этот список — правило профиля считается
   * один раз, здесь, той же функцией, что и число на значке.
   */
  React.useEffect(() => {
    AsyncStorage.setItem(HUB_VISIBLE_KEY, JSON.stringify(hubVisibility(профильСоСоставом))).catch(() => {});
  }, [профильСоСоставом, состав, manualLayout]);

  /**
   * Баланс — общий на всё приложение, а не на профиль: экономика одна. Поэтому
   * зависимость только от состава, без `profile.id`.
   */
  React.useEffect(() => {
    установитьЗамкиИзФайла(состав?.замки ?? null);
    установитьПорогиФигурок(состав?.коллекция ?? null);
  }, [состав]);

  /* Правило уровня — ПРОФИЛЬНОЕ: зарядка у детей и у взрослых разной строгости.
     Профиль нужен и как часть ключа уровня в хранилище. */
  React.useEffect(() => {
    установитьПравилоУровня(состав?.профили?.[profile.id]?.уровень_в_зарядке ?? null, profile.id);
    /* День и ночь — тоже профильные: у «Микро-релакса» перерыв не такой, как у «Детей». */
    const мой = состав?.профили?.[profile.id];
    установитьНаборыДняИНочи(мой?.день ?? null, мой?.ночь ?? null);
    /* Сетка «день × слот × длина» — самая точная форма назначения; она перекрывает
       и заводское, и наборы слотов выше, но только в названных клетках. */
    установитьСеткуИзФайла(warmupSource.grid);
    /* Есть свой набор хотя бы на один слот — значит наборы назначены осознанно,
       и профильный срез к ним не применяется. */
    установитьЯвноеНазначение(Boolean(мой?.утро || мой?.день || мой?.вечер || мой?.ночь || мой?.сетка));
  }, [profile.id, состав, warmupSource]);
  /* Порядок из файла применяется ЗДЕСЬ же: список профилей расходится по экранам
     отсюда, и сортировать его на каждом экране отдельно значило бы разойтись. */
  const всеСоСоставом = React.useMemo(
    () => поПорядку(SELECTABLE_PROFILES.map((p) => profileWithAllGames(наложить(p, состав?.профили ?? null))), состав?.порядок ?? null),
    [состав],
  );

  return (
    <Ctx.Provider value={{
      profile: профильСоСоставом, switchProfile, ready, allProfiles: всеСоСоставом,
      составИзФайла: состав, перечитатьСостав, warmupSource,
      isFirstRun, completeFirstRun,
    }}>
      {children}
    </Ctx.Provider>
  );
}

export function useProfile(): ProfileCtx {
  const ctx = useContext(Ctx);
  if (!ctx) throw new Error('useProfile must be inside ProfileProvider');
  return ctx;
}

/**
 * То же, но БЕЗ падения вне провайдера — `null`, если профиля нет.
 *
 * 🔴 ЗАЧЕМ ОТДЕЛЬНАЯ ФОРМА, А НЕ «ОБЕРНУТЬ ПРОВАЙДЕРОМ ГДЕ НАДО». Строгий
 * `useProfile` прав для экранов: экран без профиля не имеет смысла, и упасть
 * громко лучше, чем нарисовать не то. Но для УКРАШЕНИЯ это правило вредно.
 *
 * Случай 26.08.2026: в заставку перехода между уровнями добавили выбор города
 * по профилю — и `LevelInterlude` начал падать везде, где рендерится без
 * провайдера. Поймали три проверки, а могло поймать и живого игрока: заставка —
 * НАГРАДА за пройденный уровень, и уронить её из-за оформления значит отнять у
 * человека ровно то, ради чего он играл.
 *
 * Правило: то, что рисует, а не решает, обязано переживать отсутствие профиля.
 */
export function useProfileOptional(): ProfileCtx | null {
  return useContext(Ctx) ?? null;
}
