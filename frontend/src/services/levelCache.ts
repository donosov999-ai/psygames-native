/**
 * ТЁПЛЫЙ КЭШ УРОВНЕЙ — чтобы «на чём играть» было известно уже на первом кадре.
 *
 * 🔴 ЗАЧЕМ. `usePersistentLevel` читает уровень из хранилища асинхронно. Промис не
 * может разрешиться раньше, чем React прогонит эффекты монтирования, — значит любой
 * автостарт («Вызов дня», онбординг) видел `level = 1` и играл первый уровень
 * человеку с двенадцатым. Тот безупречно проходил чужую лёгкую задачу, а уровень
 * не двигался: `reach(2)` при достигнутом 12 не делает ничего. Дословный репорт:
 * «уровней 15, но дальше первого я не ухожу».
 *
 * Гонку можно закрывать в каждом экране («не стартуй, пока не загрузилось») — и это
 * тоже сделано, потому что доказуемость важнее. Но лечить причину лучше здесь: один
 * пакетный чтение всех уровней на старте приложения, и дальше хук отвечает СРАЗУ,
 * без промиса. Заодно исчезает вторая беда того же корня — обработчики, захватившие
 * первый рендер (в «Гимнастике для глаз» длительность упражнения бралась из него, и
 * упражнение обрывалось победой на четверти полосы).
 *
 * ⚠️ Кэш — не источник истины, а опережение. Запись всегда идёт в хранилище, кэш
 * обновляется вместе с ней; расхождение невозможно по построению.
 */
import AsyncStorage from '@react-native-async-storage/async-storage';

/** Единый прогресс пользователя: все тренировочные профили пишут в один ключ. */
export const SHARED_PROGRESS_PROFILE = '__shared__';

/** Ключи вида `psygames_<gameId>_level_<pid>` и `psygames_<gameId>_failstreak_<pid>`. */
const KEY_RE = /^psygames_.+_(level|failstreak)_.+$/;
const MIGRATION_FLAG = 'psygames_unified_progress_v1';

const cache = new Map<string, string | null>();
let warming: Promise<void> | null = null;
let warm = false;

/** Прогрет ли кэш: если да, значение по ключу известно синхронно. */
export const levelsWarm = (): boolean => warm;

/** Значение из кэша. `undefined` = не знаем (кэш холодный или ключа не читали). */
export const cachedLevelValue = (key: string): string | null | undefined =>
  (warm || cache.has(key) ? cache.get(key) ?? null : undefined);

/** Держим кэш в согласии с хранилищем при каждой записи. */
export function rememberLevelValue(key: string, value: string): void {
  cache.set(key, value);
}

/**
 * Прочитать все уровни одним заходом. Зовётся на старте приложения; повторный вызов
 * возвращает тот же промис, поэтому дёргать безопасно откуда угодно.
 */
export function warmLevelCache(): Promise<void> {
  if (warming) return warming;
  warming = (async () => {
    try {
      await migrateUnifiedProgress();
      const keys = (await AsyncStorage.getAllKeys()).filter((k) => KEY_RE.test(k));
      if (keys.length) {
        for (const [k, v] of await AsyncStorage.multiGet(keys)) cache.set(k, v);
      }
      warm = true;
    } catch {
      // Не прогрелся — не беда: хук честно уйдёт в асинхронное чтение, как раньше.
      warm = false;
    }
  })();
  return warming;
}

/** Одноразовое объединение прогресса всех профилей в общий. Максимум по уровням
 *  и звёздам, самая свежая незаконченная партия. Решение Дениса 16.12.2026. */
async function migrateUnifiedProgress(): Promise<void> {
  if ((await AsyncStorage.getItem(MIGRATION_FLAG)) === '1') return;
  const allKeys = await AsyncStorage.getAllKeys();
  const values = new Map(await AsyncStorage.multiGet(allKeys));
  const levelRe = /^psygames_(.+)_level_(.+)$/;
  const starsRe = /^psygames_(.+)_stars_(.+)$/;
  const resumeRe = /^psygames_resume_(.+)_(.+)$/;
  const levels = new Map<string, number>();
  const stars = new Map<string, Map<string, number>>();
  const resumes = new Map<string, { savedAt: number; raw: string }>();
  for (const key of allKeys) {
    const level = levelRe.exec(key);
    if (level) {
      const [, game, profile] = level;
      if (profile === SHARED_PROGRESS_PROFILE) continue;
      const value = parseInt(values.get(key) || '', 10);
      if (value >= 1) levels.set(game, Math.max(levels.get(game) ?? 0, value));
      continue;
    }
    const star = starsRe.exec(key);
    if (star) {
      const [, game, profile] = star;
      if (profile === SHARED_PROGRESS_PROFILE) continue;
      let decoded: Record<string, number> = {};
      try { decoded = JSON.parse(values.get(key) || '{}'); } catch { /* битая запись не мигрирует */ }
      const target = stars.get(game) ?? new Map<string, number>();
      stars.set(game, target);
      for (const [lvl, value] of Object.entries(decoded)) {
        if (typeof value === 'number' && value > (target.get(lvl) ?? 0)) target.set(lvl, value);
      }
      continue;
    }
    const resume = resumeRe.exec(key);
    if (resume) {
      const [, game, profile] = resume;
      if (profile === SHARED_PROGRESS_PROFILE) continue;
      const raw = values.get(key);
      if (!raw) continue;
      try {
        const savedAt = JSON.parse(raw)?.savedAt;
        if (typeof savedAt !== 'number') continue;
        const old = resumes.get(game);
        if (!old || savedAt > old.savedAt) resumes.set(game, { savedAt, raw });
      } catch { /* битая запись не мигрирует */ }
    }
  }
  const writes: [string, string][] = [];
  for (const [game, value] of levels) {
    const sharedKey = `psygames_${game}_level_${SHARED_PROGRESS_PROFILE}`;
    const current = parseInt(values.get(sharedKey) || '', 10) || 0;
    if (value > current) writes.push([sharedKey, String(value)]);
  }
  for (const [game, value] of stars) {
    const sharedKey = `psygames_${game}_stars_${SHARED_PROGRESS_PROFILE}`;
    let current: Record<string, number> = {};
    try { current = JSON.parse(values.get(sharedKey) || '{}'); } catch { /* игнорируем */ }
    const merged = { ...current };
    let changed = false;
    for (const [lvl, count] of value) {
      if ((merged[lvl] ?? 0) < count) { merged[lvl] = count; changed = true; }
    }
    if (changed) writes.push([sharedKey, JSON.stringify(merged)]);
  }
  for (const [game, value] of resumes) {
    const sharedKey = `psygames_resume_${game}_${SHARED_PROGRESS_PROFILE}`;
    let currentSavedAt = -1;
    try { currentSavedAt = JSON.parse(values.get(sharedKey) || '{}')?.savedAt ?? -1; } catch { /* игнорируем */ }
    if (value.savedAt > currentSavedAt) writes.push([sharedKey, value.raw]);
  }
  writes.push([MIGRATION_FLAG, '1']);
  await AsyncStorage.multiSet(writes);
}

/** Только для проверок: вернуть кэш в исходное состояние. */
export function resetLevelCacheForTests(): void {
  cache.clear();
  warming = null;
  warm = false;
}
