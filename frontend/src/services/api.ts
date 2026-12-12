/**
 * Local-storage replacement for the original axios-based API client.
 * Replicates `/sessions` and `/sessions/stats/{type}` entirely on the client
 * via AsyncStorage (which on web is `localStorage`). All public function
 * signatures match the original `api.ts`, so callers don't need changes.
 */

import AsyncStorage from '@react-native-async-storage/async-storage';
import { cloudConsentGranted } from './cloudConsent';
import { GAMES, sessionGameType } from '@/src/constants/games';
import { sessionStatsType } from './sessionStatsType';
import { getSupabase, SUPABASE_TABLE } from '@/src/services/supabase';
import { IS_WEB_DEMO } from '@/src/services/buildTarget';
import { isHostSession, phantomSession } from '@/src/services/hostSessions';
import { progressiveWarmupLocation, webOwnsLevelProgress } from '@/src/services/warmupProgression';
import { parseWarmupOwner, sameWarmupOwner, webLaunchOwner } from '@/src/services/warmupOwner';
/**
 * ⚠️ НАЧИСЛЕНИЕ ИМПОРТИРУЕТСЯ ОБЫЧНО, А НЕ `await import(...)`, как соседи ниже.
 * Ленивый импорт здесь брали от круговой зависимости, но её у этой пары нет: earn
 * тянет только tokens, cleanRun — только хранилище, и обратно на api не смотрит ни
 * один. Зато ленивый импорт МОЛЧА НЕ РАБОТАЕТ В ПРОГОНАХ (`A dynamic import callback
 * was invoked without --experimental-vm-modules`) — и любой гейт на «доиграл партию,
 * получил очки» был бы зелёным при полностью отключённом начислении. Обычный импорт
 * делает этот путь проверяемым исполнением.
 */
import { recordRound } from '@/src/services/earn';
import { rememberRoundCredit } from '@/src/services/roundReceipt';
import { tickCleanRun } from '@/src/services/cleanRun';

const STORAGE_KEY = 'psygames_sessions';
// v2 (v1.107.0): форс-ребэкфилл. Синк был мёртв ~2 месяца: клиентский upsert
// (ON CONFLICT) под anon-ролью всегда бился об RLS — у anon нет SELECT-политики,
// а ON CONFLICT обязан читать конфликтующую строку. Теперь plain insert
// (23505 = дубликат = успех), и все локальные сессии заливаются заново.
const MIGRATION_FLAG_KEY = 'psygames_supabase_migrated_v2';

export interface GameSession {
  id?: string;
  game_type: string;
  score: number;
  time_seconds: number;
  difficulty?: string;
  mode?: string;
  errors?: number;
  details?: Record<string, any>;
  timestamp?: string;

  // Supabase sync metadata (added in F2 integration).
  // session_tag: 'warmup' | 'peak' | 'baseline' | 'pre_roll' | 'episodic' | 'training' | 'manual'
  session_tag?: string;
  weekday?: number;             // 0-6 (Sun-Sat)
  duration_preset?: number;     // 5 / 10 / 15 (for warmup sessions)
  warmup_id?: string;           // shared UUID across all games in one warmup series
  stack_active?: boolean;       // NZT stack active at time of session (Денис will toggle in settings later)
  person?: string;              // 'Денис' / 'Алекс' / 'Валя' / 'Юлия' / 'Гость' (for E1)
  /**
   * ЧЕЙ ЭТО РАУНД — id профиля, только для локальной истории (в облако не уходит:
   * там своя колонка person, и buildCloudRow берёт поля поимённо).
   *
   * ⚠️ ЗАЧЕМ. Локальная история — ОДИН общий массив без пометки владельца, а
   * getMaxLevelFromSessions восстанавливал из неё уровень по максимуму. На семейном
   * устройстве это значит, что профиль Алекса (7 лет) при первом заходе в игру
   * подхватывал уровень взрослого. Ключи прогресса per-profile, история — нет.
   */
  profile_id?: string;

  /**
   * v1.163: прошла ли попытка. Репорт Вали: «считаются те игры, которые я вышла…
   * должны считаться только те, где я выиграла». undefined — у игры нет понятия
   * победы (дыхание, гимнастика для глаз), такие в счётчик побед не идут вообще.
   */
  passed?: boolean;
}

export interface GameStats {
  game_type: string;
  total_sessions: number;
  total_time: number;
  average_time: number;
  best_results: GameSession[];
  total_score: number;
  average_score: number;
  /** v1.163: сколько попыток пройдено (passed === true). */
  passed_sessions: number;
  /** v1.163: у скольких попыток исход вообще известен — иначе «выиграно» не показываем. */
  outcome_known: number;
  /** v1.163: самая долгая валидная попытка — Валя просила максимум, не только лучшее. */
  worst_time: number;
}

// Build the canonical list of game IDs from the GAMES catalog so any new game
// auto-appears in stats. Also union with whatever's actually been stored, so
// legacy/renamed sessions still show up.
async function listGameTypes(): Promise<string[]> {
  const fromCatalog = GAMES.map((g) => g.id);
  const stored = await readAll();
  const fromStored = Array.from(new Set(stored.map(sessionStatsType)));
  // Union, catalog order first, then any extras from storage
  const seen = new Set(fromCatalog);
  const extras = fromStored.filter((id) => !seen.has(id));
  return [...fromCatalog, ...extras];
}

export function makeId(): string {
  return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, (c) => {
    const r = (Math.random() * 16) | 0;
    const v = c === 'x' ? r : (r & 0x3) | 0x8;
    return v.toString(16);
  });
}

// Legacy game_type aliases — old sessions are auto-mapped on read.
// (mnemonics used to write 'word_mnemonics' / 'number_mnemonics' as separate game_types.)
const LEGACY_GAME_TYPE_MAP: Record<string, string> = {
  word_mnemonics: 'mnemonics',
  number_mnemonics: 'mnemonics',
};

function migrateSession(s: GameSession): GameSession {
  if (s.game_type && LEGACY_GAME_TYPE_MAP[s.game_type]) {
    return {
      ...s,
      game_type: LEGACY_GAME_TYPE_MAP[s.game_type],
      mode: s.mode || (s.game_type === 'word_mnemonics' ? 'words' : 'numbers'),
    };
  }
  /**
   * РАЗВЕДЕНИЕ САМУРАЯ ЗАДНИМ ЧИСЛОМ — ТОЙ ЖЕ МЕХАНИКОЙ, ЧТО И ПЕРЕИМЕНОВАНИЕ ВЫШЕ.
   *
   * До 20.08.2026 самурай писал в корзину `sudoku` со своим номером уровня, и такие
   * партии лежат на устройствах людей. Правило разбора — в каталоге
   * (`sessionGameType`), здесь только одна точка его применения: ВСЕ читатели
   * истории — сводка, лучшее время уровня, нагрузка ветки, достижения, восстановление
   * уровня — ходят сюда через `readAll`, и разбирать записи в каждом из них по
   * отдельности значило бы завести шесть копий одного правила.
   *
   * ⚠️ Разбор не разовый и не «миграцией при обновлении»: он считается при каждом
   * чтении. Разовая переписка хранилища не пережила бы ни отката версии, ни
   * восстановления из бэкапа, ни синка со второго устройства.
   */
  const bucket = sessionGameType(s);
  if (bucket !== s.game_type) return { ...s, game_type: bucket };
  return s;
}

async function readAll(strict = false): Promise<GameSession[]> {
  try {
    const raw = await AsyncStorage.getItem(STORAGE_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    if (!Array.isArray(parsed)) {
      if (strict) throw new Error('Owned session journal is not an array');
      return [];
    }
    return (parsed as GameSession[]).map(migrateSession);
  } catch (err) {
    if (strict) throw err;
    console.warn('Failed to read sessions from storage:', err);
    return [];
  }
}

/**
 * ОЧЕРЕДЬ ЗАПИСИ ПАРТИЙ.
 *
 * 🔴 ПАРТИИ ТЕРЯЛИСЬ ПАЧКАМИ. Сохранение устроено как «прочитал весь журнал →
 * дописал в конец → записал весь журнал обратно». Два сохранения, начатые
 * одновременно, читают ОДИН И ТОТ ЖЕ журнал, и второе затирает первое. Замер:
 * двенадцать одновременных сохранений → в журнале осталась ОДНА партия,
 * одиннадцать исчезли бесследно.
 *
 * Это не редкость: шаг зарядки досохраняется, пока следующая игра уже
 * записывает свою партию; вызов дня коммитит стрик рядом; экран сохраняет
 * партию и на завершении, и при уходе. А журнал — не просто история: из него
 * ВОССТАНАВЛИВАЕТСЯ УРОВЕНЬ при потере локального ключа (getMaxLevelFromSessions).
 * Потерянная партия — это ещё и потерянный прогресс.
 *
 * Чиним очередью: чтение-правка-запись идут строго друг за другом. Поток один,
 * поэтому достаточно цепочки промисов — блокировки не нужны.
 */
let writeQueue: Promise<unknown> = Promise.resolve();

/** Выполнить правку журнала, не пересекаясь с другими правками. */
function inWriteQueue<T>(job: () => Promise<T>): Promise<T> {
  const run = writeQueue.then(job, job);
  // Хвост очереди не должен рваться из-за неудачи одной правки.
  writeQueue = run.then(() => undefined, () => undefined);
  return run;
}

async function writeAll(sessions: GameSession[], strict = false): Promise<void> {
  try {
    await AsyncStorage.setItem(STORAGE_KEY, JSON.stringify(sessions));
  } catch (err) {
    if (strict) throw err;
    console.warn('Failed to persist sessions to storage:', err);
  }
}

// External hook for Warmup flow — set by WarmupContext at mount time.
// When set, every saveSession() also fires this callback so the warmup
// context can record the result and advance to the next game without
// any per-game patching.
type SessionListener = (s: GameSession) => Promise<void> | void;
let _sessionListener: SessionListener | null = null;
export function setSessionListener(fn: SessionListener | null) {
  _sessionListener = fn;
}
type SessionAcceptance = (s: GameSession) => boolean;
let _sessionAcceptance: SessionAcceptance | null = null;
/** Synchronous preflight: reject/reserve owned outcomes before storage/rewards. */
export function setSessionAcceptance(gate: SessionAcceptance | null): void { _sessionAcceptance = gate; }
let _sessionSaveFailed: ((s: GameSession) => void) | null = null;
export function setSessionSaveFailed(fn: ((s: GameSession) => void) | null): void { _sessionSaveFailed = fn; }

// Web bridge for the marketing site. Every trainer already saves its real
// completed round through saveSession(), so this is the single trustworthy
// place to notify the parent SEO page without patching dozens of games.
function notifyWebHost(s: GameSession): void {
  if (typeof window === 'undefined') return;
  try {
    const game = GAMES.find((item) => item.id === s.game_type);
    const detail = {
      source: 'psygames-web',
      version: 1,
      session: {
        gameType: s.game_type,
        category: game?.category,
        score: Number(s.score) || 0,
        timeSeconds: Number(s.time_seconds) || 0,
        errors: Number(s.errors) || 0,
        difficulty: s.difficulty,
        mode: s.mode,
        timestamp: s.timestamp,
        // Web-demo: помечаем сессию для сайта-хоста (demo=true + эфемерный sessionId).
        // ТОЛЬКО в демо-сборке — полный web-контракт события не меняется.
        ...(IS_WEB_DEMO
          ? { demo: true, sessionId: (globalThis as any).crypto?.randomUUID?.() ?? s.id }
          : {}),
      },
    };
    window.dispatchEvent(new CustomEvent('psygames:training-complete', { detail }));
    if (window.parent && window.parent !== window) {
      window.parent.postMessage({ type: 'psygames:training-complete', ...detail }, window.location.origin);
    }
  } catch { /* связь с хостом не должна мешать сохранению результата */ }
}

// ───────────────────────────────────────────────────────────────────────
// Session schema runtime validation — non-blocking, console.warn only.
// Catches contract drift if a game starts writing wrong types into details.

type FieldType = 'number' | 'string' | 'array' | 'optional_number' | 'optional_string';

const DETAILS_SCHEMAS: Record<string, Record<string, FieldType>> = {
  // Round 6 — biomarker games
  flanker:           { mean_rt: 'number', flanker_effect_ms: 'number' },
  switching_task:    { mean_rt: 'number', switch_cost_ms: 'number' },
  posner:            { mean_rt: 'number', validity_effect_ms: 'number' },
  ant:               { mean_rt: 'number', alerting_ms: 'number', orienting_ms: 'number', executive_ms: 'number' },
  iowa:              { adv_minus_disadv: 'number', last_block_adv: 'number', final_bank: 'number' },
  bart:              { adj_avg_pumps: 'number', total_balloons: 'number', popped_count: 'number' },
  wcst:              { perseverative: 'number' },
  corsi:             { span: 'number' },
  spatial_span:      { span: 'number' },
  digit_span:        { maxSpan: 'optional_number' },
  ospan:             { math_hits: 'number', math_errors: 'number' },
  reading_span:      { recalled: 'number' },
  tower_london:      { extra_moves: 'number', optimal_moves: 'number' },
  sdmt:              { rate_per_min: 'number' },
  stop_signal:       { hits: 'number', correct_stops: 'number', mean_rt: 'number' },
  stroop_emotional:  { mean_rt: 'number', interference_threat_ms: 'number', interference_positive_ms: 'number' },
  visual_search:     { mean_rt: 'number', n_distractors: 'number' },
  go_no_go:          { hits: 'number', misses: 'number', falseAlarms: 'number', correctRej: 'number' },
  picture_pairs:     { moves: 'number', optimal: 'number' },
  hanoi:             { moves: 'number', optimal: 'number' },
  memory_matrix:     { finalRound: 'number' },
  math_sprint:       { correct: 'number', bestStreak: 'number' },
  choice_rt:         { hits: 'number', mean_rt: 'number' },
  /**
   * Заявка чата внимания от 07.09.2026, висела трое суток. Поля взяты из того,
   * что игра РЕАЛЬНО пишет (`app/games/simon.tsx:277`), а не из головы:
   * `mean_rt` и `simon_effect_ms` = RT(несовпадающие) − RT(совпадающие),
   * доля несовпадений заморожена INCONGRUENT_PROB = 0.5.
   */
  simon:             { mean_rt: 'number', simon_effect_ms: 'number' },

  // Round 7 (pakeg A) — newly biomarker'd games
  stroop:            { hits: 'number', errors: 'number', mean_rt_congruent: 'number', mean_rt_incongruent: 'number', interference_ms: 'number' },
  schulte_table:     { hits: 'number', errors: 'number', total_cells: 'number', mean_rt_per_cell: 'number' },
  n_back:            { hits: 'number', misses: 'number', falseAlarms: 'number', correctRejections: 'number', d_prime: 'number', hit_rate: 'number', false_alarm_rate: 'number' },
  targets:           { hits: 'number', mean_rt: 'number', std_rt: 'number' },
  mental_rotation:   { hits: 'number', errors: 'number', mean_rt: 'number', angle_response_slope: 'number' },

  // Round 7 / C1 — CPT (Conners Not-X)
  cpt: {
    hits: 'number', omission_errors: 'number', commission_errors: 'number',
    n_targets: 'number', n_nontargets: 'number',
    mean_rt: 'number', rt_std: 'number', rt_variability: 'number',
    vigilance_decrement: 'number',
  },

  // Round 7 / C3 — PRL (Probabilistic Reversal Learning)
  prl: {
    hits: 'number', errors: 'number', n_trials: 'number', n_reversals: 'number',
    reversal_errors: 'number', perseverative_errors: 'number',
    win_stay_rate: 'number', lose_shift_rate: 'number',
    mean_post_reversal_acc: 'number', accuracy: 'number', final_bank: 'number',
  },

  // Round 7 / C2 — Phonemic Fluency (COWAT)
  phonemic_fluency: {
    word_count: 'number', repetitions: 'number',
    wrong_letter: 'number', too_short: 'number',
    mean_inter_word_sec: 'number',
    first_half_count: 'number', second_half_count: 'number',
    letter: 'string',
  },

  // Round 7 / C4 — Story Recall (Wechsler Logical Memory)
  story_recall: {
    n_keywords: 'number',
    immediate_recall_count: 'number', delayed_recall_count: 'number',
    immediate_recall_pct: 'number', delayed_recall_pct: 'number',
    retention_rate: 'number',
    distractor_score: 'number',
  },

  // Round 7 / C5 — RMET (Reading the Mind in the Eyes)
  rmet: {
    hits: 'number', errors: 'number', n_trials: 'number',
    accuracy: 'number', mean_rt: 'number',
  },

  // Pakeg A — score-only games now have hits/errors breakdown
  mnemonics:         { hits: 'optional_number', errors: 'optional_number' },
  anagrams:          { hits: 'number', errors: 'number' },
  counter:           { hits: 'number', errors: 'number' },
  find_differences:  { hits: 'number', errors: 'number' },
  number_bonds:      { hits: 'number', errors: 'number' },
  pattern:           { hits: 'number', errors: 'number' },
  proofreading:      { hits: 'number', errors: 'number' },
  set_game:          { hits: 'number', errors: 'number' },
  sudoku:            { errors: 'number' },
  // Своя строка, а не «покрыт судоку»: до разведения корзин самурай проверялся схемой
  // соседа случайно, и после переезда молча остался бы без проверки вообще.
  sudoku_samurai:    { errors: 'number' },
  trail_making:      { hits: 'number', errors: 'number' },
  word_pairs:        { hits: 'number', errors: 'number' },
  mahjong:           { level: 'number', pairs: 'optional_number', layers: 'optional_number' },
};

function validateSession(s: GameSession): void {
  if (!s.game_type) {
    console.warn('saveSession: missing game_type');
    return;
  }
  const schema = DETAILS_SCHEMAS[s.game_type];
  if (!schema) return;       // no schema = no validation, fine
  if (!s.details) {
    console.warn(`saveSession[${s.game_type}]: schema requires details but none provided`);
    return;
  }
  for (const [key, expected] of Object.entries(schema)) {
    const v = (s.details as any)[key];
    const isOptional = expected.startsWith('optional_');
    const expectedType = expected.replace('optional_', '');
    if (v === undefined) {
      if (!isOptional) console.warn(`saveSession[${s.game_type}]: missing details.${key} (expected ${expectedType})`);
      continue;
    }
    if (expectedType === 'array') {
      if (!Array.isArray(v)) console.warn(`saveSession[${s.game_type}]: details.${key} expected array, got ${typeof v}`);
    } else {
      if (typeof v !== expectedType) console.warn(`saveSession[${s.game_type}]: details.${key} expected ${expectedType}, got ${typeof v}`);
    }
  }
}

// ───────────────────────────────────────────────────────────────────────
// F2 — Cloud sync to Supabase cognitive_sessions
// Fire-and-forget: localStorage is source of truth for offline UX,
// Supabase is long-term storage. Failed inserts log warning but don't block UI.

/** 0-6 (вс-сб, как отдаёт Date.getDay) → 'sun'…'sat'. Не число — вернём как есть. */
const WEEKDAY_NAMES = ['sun', 'mon', 'tue', 'wed', 'thu', 'fri', 'sat'] as const;
export function weekdayName(v: unknown): string | null {
  if (Number.isInteger(v) && (v as number) >= 0 && (v as number) <= 6) return WEEKDAY_NAMES[v as number];
  if (typeof v === 'string' && (WEEKDAY_NAMES as readonly string[]).includes(v)) return v;
  return null;
}

function buildCloudRow(s: GameSession): Record<string, any> {
  // Pull active person from global (set by ProfileContext on every profile change).
  // Falls back to session field, then to 'Денис' as ultimate default.
  const activePerson = (globalThis as any).__psygames_active_person as string | undefined;
  return {
    id: s.id,                                           // PK; ON CONFLICT DO NOTHING avoids duplicates
    person: s.person || activePerson || 'Денис',        // E1: from active profile
    game_type: s.game_type,
    score: s.score,
    time_seconds: s.time_seconds,
    difficulty: s.difficulty || null,
    mode: s.mode || null,
    errors: s.errors ?? 0,
    details: s.details ?? {},
    session_tag: s.session_tag || 'manual',
    // v1.167: колонка weekday — ТЕКСТ с CHECK IN ('mon'…'sun'), а в сессии лежит
    // число 0-6 (вс-сб). Слали число → каждая сессия ЗАРЯДКИ отлетала с 23514 в
    // outbox. Проверено вставкой публикуемым ключом: manual проходит, warmup нет.
    // Итог: за всё время в облаке ноль сессий зарядки — вся аналитика по
    // комплексам была слепой, и разбирать репорты вроде «где третья игра»
    // приходилось по скриншотам.
    weekday: weekdayName(s.weekday),
    duration_preset: s.duration_preset ?? null,
    warmup_id: s.warmup_id ?? null,
    stack_active: s.stack_active ?? null,
    client_timestamp: s.timestamp,
  };
}

// ВАЖНО: НЕ upsert/ON CONFLICT — под anon-ролью RLS требует SELECT-политику для
// чтения конфликтующей строки, которой нет (и не должно быть — чужие сессии приватны).
// Дубликат первичного ключа (23505) означает «строка уже в облаке» = успех.
/**
 * Ошибка, которую ретраить бессмысленно: строка нарушает CHECK/NOT NULL/RLS и
 * валидной не станет. Сетевые сбои и 5xx сюда НЕ попадают — их ждём.
 */
function isPermanent(error: any): boolean {
  const code = String(error?.code || '');
  // 23xxx — нарушение целостности (CHECK, NOT NULL, FK), 42501 — отказ RLS,
  // 22xxx — данные не лезут в тип. Всё это про саму строку, а не про связь.
  return /^(22|23)/.test(code) || code === '42501';
}

function isDuplicate(error: any): boolean {
  return error?.code === '23505' || /duplicate key/i.test(error?.message || '');
}

// ─── Outbox: упавшие пуши не теряются, ретраятся при старте и следующем успехе ───
const OUTBOX_KEY = 'psygames_sessions_outbox';
const OUTBOX_CAP = 500;
let outboxNonEmpty = false;   // module-флаг: не читать storage на каждый пуш
let outboxFlushing = false;

async function readOutbox(): Promise<Record<string, any>[]> {
  try {
    const raw = await AsyncStorage.getItem(OUTBOX_KEY);
    return raw ? JSON.parse(raw) : [];
  } catch { return []; }
}

async function enqueueOutbox(row: Record<string, any>): Promise<void> {
  try {
    const list = await readOutbox();
    if (!list.some((r) => r.id === row.id)) {
      list.push(row);
      while (list.length > OUTBOX_CAP) list.shift();   // старейшие жертвуем последними
      await AsyncStorage.setItem(OUTBOX_KEY, JSON.stringify(list));
    }
    outboxNonEmpty = true;
  } catch {}
}

/** Дослать накопившееся. Настоящая ошибка (не дубликат) → стоп, остаток ждёт следующего раза. */
export async function flushOutbox(): Promise<void> {
  if (outboxFlushing || !(await cloudConsentGranted())) return;
  outboxFlushing = true;
  try {
    const list = await readOutbox();
    if (list.length === 0) { outboxNonEmpty = false; return; }
    const supabase = getSupabase();
    const remaining = [...list];
    let dropped = 0;
    for (const row of list) {
      if (!(await cloudConsentGranted())) break;
      const { error } = await supabase.from(SUPABASE_TABLE).insert(row);
      if (error && !isDuplicate(error)) {
        // v1.167: раньше тут был безусловный break — ЛЮБАЯ ошибка вешала очередь,
        // и одна невозможная строка в голове блокировала синк НАВСЕГДА, вместе со
        // всеми исправными сессиями за ней. Именно так у тестировщицы перестали
        // доезжать даже обычные игры. Различаем: временную ошибку (сеть, 5xx)
        // ждём и ретраим, постоянную (нарушение CHECK/RLS — строка не станет
        // валидной сама) выбрасываем с записью в лог.
        if (isPermanent(error)) {
          console.warn('[F2] Outbox: строка не пройдёт никогда, выбрасываю:', error.message);
          remaining.shift();
          dropped++;
          continue;
        }
        break;   // сеть/сервер лёг — не молотим дальше
      }
      remaining.shift();
    }
    if (dropped) console.warn(`[F2] Outbox: выброшено невалидных строк: ${dropped}`);
    await AsyncStorage.setItem(OUTBOX_KEY, JSON.stringify(remaining));
    outboxNonEmpty = remaining.length > 0;
    if (list.length !== remaining.length) console.log(`[F2] Outbox: дослано ${list.length - remaining.length}, осталось ${remaining.length}`);
  } catch {}
  finally { outboxFlushing = false; }
}

async function pushToCloud(s: GameSession): Promise<void> {
  if (!(await cloudConsentGranted())) return;
  const row = buildCloudRow(s);
  try {
    const supabase = getSupabase();
    const { error } = await supabase.from(SUPABASE_TABLE).insert(row);
    if (error && !isDuplicate(error)) {
      console.warn('[F2] Supabase insert failed, → outbox:', error.message);
      await enqueueOutbox(row);
      return;
    }
    if (outboxNonEmpty) flushOutbox();   // связь есть — дошлём хвост
  } catch (e: any) {
    console.warn('[F2] Supabase sync error, → outbox:', e?.message || e);
    await enqueueOutbox(row);
  }
}

// One-shot migration: on first load after F2 deploy, backfill existing
// localStorage sessions to cloud. Sets a flag so it only runs once.
async function maybeMigrateLegacy(): Promise<void> {
  if (!(await cloudConsentGranted())) return;
  try {
    const flag = await AsyncStorage.getItem(MIGRATION_FLAG_KEY);
    if (flag === 'done') return;
    const all = await readAll();
    if (all.length === 0) {
      await AsyncStorage.setItem(MIGRATION_FLAG_KEY, 'done');
      return;
    }
    const supabase = getSupabase();
    const rows = all.map(buildCloudRow);
    // Insert in batches of 100 (не upsert — см. isDuplicate). Батч с дубликатом
    // падает целиком (23505) → доотправляем его по одной строке, глотая дубли.
    for (let i = 0; i < rows.length; i += 100) {
      if (!(await cloudConsentGranted())) return;
      const batch = rows.slice(i, i + 100);
      const { error } = await supabase.from(SUPABASE_TABLE).insert(batch);
      if (error && isDuplicate(error)) {
        for (const row of batch) {
          if (!(await cloudConsentGranted())) return;
          const { error: rowErr } = await supabase.from(SUPABASE_TABLE).insert(row);
          if (rowErr && !isDuplicate(rowErr)) {
            console.warn('[F2] Migration row failed:', rowErr.message);
            return;  // stop on real error, retry next time
          }
        }
      } else if (error) {
        console.warn(`[F2] Migration batch ${i / 100} failed:`, error.message);
        return;  // stop on error, retry next time
      }
    }
    await AsyncStorage.setItem(MIGRATION_FLAG_KEY, 'done');
    console.log(`[F2] Migrated ${rows.length} legacy sessions to Supabase`);
  } catch (e: any) {
    console.warn('[F2] Migration error:', e?.message || e);
  }
}

// ВАЖНО: никаких сетевых side effects на module import. Раньше SSR/export уже
// здесь запускал migration/outbox (до первого экрана и до выбора relay), что
// давало `[F2] Migration error: window is not defined` и било direct-адрес даже
// в сети, где он заведомо заблокирован. RootLayout вызывает этот старт после
// первого рендера и после pickSupabaseBase().
let cloudStartupStarted = false;
export function startSessionCloudSync(): void {
  if (IS_WEB_DEMO || cloudStartupStarted) return;
  cloudStartupStarted = true;
  void maybeMigrateLegacy();
  void flushOutbox();
}

export const saveSession = async (session: GameSession): Promise<GameSession> => {
  // Immutable origin captured before storage/rewards/listener awaits. Explicit
  // malformed owners do not fall back to a new launch; host reports never bind here.
  const origin = session.details?.warmup_owner;
  const owner = origin === undefined && !isHostSession(session) ? webLaunchOwner() : parseWarmupOwner(origin);
  const stored: GameSession = {
    ...session,
    id: session.id || makeId(),
    timestamp: session.timestamp || new Date().toISOString(),
    // Метка владельца для локальной истории — по ней восстанавливается уровень.
    // Глобаль ставит ProfileContext при каждой смене профиля.
    profile_id: session.profile_id
      || ((globalThis as any).__psygames_active_profile_id as string | undefined),
    // Tag at invocation, before awaits/navigation. Do not infer a win from this
    // marker: fail/lesson/skip reports belong to training history too.
    ...(!isHostSession(session) && progressiveWarmupLocation()
      ? { details: { ...session.details, warmup_progress: true } } : {}),
    ...(owner ? {
      warmup_id: owner.run_id,
      details: { ...session.details,
        ...(!isHostSession(session) && progressiveWarmupLocation() ? { warmup_progress: true } : {}),
        warmup_owner: owner,
      },
    } : {}),
  };
  // Web-demo: НЕ пишем в storage/облако (ни сессий, ни токенов, ни ачивок) —
  // только уведомляем сайт-хост о завершённом демо-раунде (событие-канон
  // psygames:training-complete, в detail.session добавлены demo/sessionId).
  if (IS_WEB_DEMO) {
    notifyWebHost(stored);
    return stored;
  }
  /**
   * 🔴 ФАНТОМ ВЕБ-КОПИИ ПОД НАТИВНЫМ ЭКРАНОМ НЕ ЗАСЧИТЫВАЕТСЯ (задача 5f9d4ea0, `hostSessions.ts`).
   * Пока поверх страницы открыт нативный экран, человек играет в нём, а не в странице; партию
   * оттуда приносит оболочка (`__psySaveSession`). Всё прочее, что страница сохранит в это время, —
   * веб-копия игры, стартовавшая сама: без этой строки — вторая запись, токены и серия за неигранное.
   */
  if (phantomSession(stored)
    || (!isHostSession(stored) && progressiveWarmupLocation() && !webOwnsLevelProgress(true))) {
    console.warn(`[мост] партия веб-копии ${stored.game_type} под нативным экраном не засчитана`);
    return stored;
  }
  // Owned attempts require a live Provider gate, including during teardown/bootstrap gaps.
  if (owner && !_sessionAcceptance) return stored;
  if (_sessionAcceptance && !_sessionAcceptance(stored)) return stored;
  validateSession(stored);   // non-blocking schema check (warnings only)
  /**
   * ⚠️ ЧТЕНИЕ И ЗАПИСЬ — ОДНОЙ ОЧЕРЕДЬЮ, И ПОВТОР НЕ НАЧИСЛЯЕТСЯ ДВАЖДЫ.
   * Возвращаем `null`, если партия с таким `id` уже в журнале: экран, сохранивший
   * одну и ту же партию дважды (на завершении и при уходе), иначе получал две
   * записи и ДВА начисления очков за один раунд.
   */
  let all: GameSession[] | null;
  let duplicate: GameSession | undefined;
  try {
    all = await inWriteQueue(async () => {
      const log = await readAll(owner !== null);
      duplicate = log.find(s => s.id && s.id === stored.id);
      if (duplicate) return null;
      log.push(stored);
      await writeAll(log, owner !== null);
      return log;
    });
  } catch (err) {
    _sessionSaveFailed?.(stored);
    throw err;
  }
  if (all === null) {
    // Owned replay can finish a reserved step from its durable record without
    // awarding twice. A conflicting old id must release only this reservation.
    if (owner && duplicate && sameWarmupOwner(parseWarmupOwner(duplicate.details?.warmup_owner), owner) && _sessionListener) {
      try { await _sessionListener(duplicate); } catch (err) { _sessionSaveFailed?.(stored); console.warn('Session listener failed:', err); }
    } else if (owner) _sessionSaveFailed?.(stored);
    return stored;
  }
  // Рекорд игры (до записи новой сессии): питомец празднует немедленно.
  // Минимум 3 прошлые сессии этой игры — иначе «рекорд» на первой же партии.
  try {
    /**
     * ⚠️ БЕЗ ТОЛЬКО ЧТО ЗАПИСАННОЙ ПАРТИИ. С появлением очереди журнал возвращается
     * УЖЕ С НЕЙ, и сравнение «мой счёт выше максимума» стало сравнением счёта с
     * самим собой — рекорд не срабатывал бы никогда. Поймано сразу же: замер
     * рекорда после правки очереди.
     */
    const bucket = sessionStatsType(stored);
    const prev = all.filter((s) => sessionStatsType(s) === bucket &&
      s.id !== stored.id && (stored.game_type !== 'corsi' || s.profile_id === stored.profile_id));
    if (prev.length >= 3 && (stored.score ?? 0) > Math.max(...prev.map((s) => s.score ?? 0))) {
      const { markRecord } = await import('@/src/services/pet');
      markRecord().catch(() => {});
    }
  } catch { /* праздник некритичен */ }
  // Геймификация: начислить очки в ЦЕНТР и записать партию в журнал заработка.
  // Правило начисления — целиком в earn.ts (база × множитель, суточная квота
  // множителя, шаг зарядки без множителя): здесь только вызов, чтобы экономика
  // не расползлась по экранам. Счётчик чистой серии тикается рядом — он рисует 🔥
  // на баннере уровня, деньги идут через множитель.
  //
  // ⚠️ ЖДЁМ ЗАПИСЬ, а не «выстрелил и забыл». Экран итога показывает НАЧИСЛЕННОЕ
  // из журнала; пока запись висела в воздухе, ему нечего было бы показать, кроме
  // собственной копии формулы — то есть второго источника правды.
  try {
    const pid = stored.profile_id;
    if (pid) {
      const clean = (stored.errors ?? 0) === 0 && (stored.score ?? 0) > 0;
      /*
       * 🔴 ПАРТИЯ С РАЗБОРОМ — БЕЗ ×2 И БЕЗ ТИКА СЕРИИ «ЧИСТО» (задача 9660186d, 30.09.2026).
       * Признак пишут экраны: `lesson: true` (нативная лестница — сама, `LevelLadder`) или
       * `solver_used: true` (головоломки, «Показать решение»). Серию «чисто» разбор НЕ
       * обнуляет — `tickCleanRun(false)` сбросил бы её в ноль, а наказывать за учёбу нельзя;
       * он её просто не двигает.
       */
      const d = (stored.details ?? {}) as Record<string, unknown>;
      const lesson = d.lesson === true || d.solver_used === true;
      if (!lesson) await tickCleanRun(pid, clean);
      const earned = await recordRound({
        profileId: pid,
        game: stored.game_type,
        score: stored.score,
        errors: stored.errors,
        warmupStep: (globalThis as any).__psygames_warmup_active === true,
        lesson,
      });
      rememberRoundCredit(stored, earned.total);
    }
  } catch { /* начисление некритично — партия уже записана */ }
  // Вызов дня: стрик коммитится за завершённый раунд игры вызова (pending пишет
  // startDailyChallenge). Await — чтобы чек ачивок ниже видел свежий стрик.
  try {
    const pid = stored.profile_id;
    if (pid) {
      const { commitChallengeIfPending } = await import('@/src/services/daily-challenge');
      await commitChallengeIfPending(pid, stored.game_type);
    }
  } catch { /* стрик некритичен */ }
  // Ачивки: единая точка проверки — любой завершённый раунд (не только зарядка).
  try {
    const { runAchievementsCheck } = await import('@/src/services/achievements');
    runAchievementsCheck(all).catch(() => {});
  } catch { /* ачивки некритичны */ }
  // Notify warmup context FIRST so it enriches the session with metadata,
  // then push to cloud with the enriched version.
  if (_sessionListener) {
    try { await _sessionListener(stored); }
    catch (e) { _sessionSaveFailed?.(stored); console.warn('Session listener failed:', e); }
  }
  // Fire-and-forget cloud sync (intentionally not awaited)
  pushToCloud(stored);

  // Level progression check (themed profiles only).
  // Globals are set by ProfileContext on every profile switch.
  try {
    const person = (globalThis as any).__psygames_active_person as string | undefined;
    const isThemed = (globalThis as any).__psygames_active_themed as boolean | undefined;
    if (person && isThemed) {
      // Lazy import to avoid circular dep
      const { checkAndMaybeUnlock } = await import('@/src/services/level-unlocks');
      checkAndMaybeUnlock(person, true, stored).catch((e) =>
        console.warn('level-unlock check failed:', e)
      );
    }
  } catch (e) {
    console.warn('level-unlock dispatch failed:', e);
  }

  notifyWebHost(stored);

  return stored;
};

export const getSessions = async (): Promise<GameSession[]> => readAll();

/**
 * Восстановить достигнутый уровень из локальной истории сессий (details.level).
 * Нужно, когда ключ уровня (usePersistentLevel, AsyncStorage) пропал — сброс или
 * смена профиля, — а история раундов уцелела. max(details.level) по игре, default 1.
 * gameType здесь = gameId хука (совпадает с game_type сессий; при расхождении → 1).
 *
 * ⚠️ ЧТО ЭТО НЕ ЛЕЧИТ — ЧЕСТНАЯ ГРАНИЦА. Историю читаем ЛОКАЛЬНУЮ: в облако сессии
 * только пишутся, обратного чтения в приложении нет ни одного (`.select(` не
 * встречается во всём коде). Значит после НАСТОЯЩЕЙ переустановки восстанавливать
 * не из чего — вместе с ключом уровня уходит и история. Работает это для сброса
 * профиля, смены профиля и обновления приложения, где данные приложения остаются.
 *
 * ⚠️ ТОЛЬКО СВОИ РАУНДЫ. Локальная история — один общий массив на устройство. Пока
 * фильтра не было, новый профиль подхватывал МАКСИМУМ ПО ВСЕМ: на семейном
 * устройстве профиль Алекса (7 лет) стартовал бы с уровня взрослого. Раунды без
 * метки владельца (записанные до этой правки) не используем совсем: приписать их
 * некому, а угадывать — тот же самый leak, только тише.
 */
export const getMaxLevelFromSessions = async (gameType: string): Promise<number> => {
  const all = await readAll();
  const pid = (globalThis as any).__psygames_active_profile_id as string | undefined;
  if (!pid) return 1;   // профиль неизвестен — чужой уровень не подставляем
  let max = 0;
  for (const s of all) {
    if (sessionStatsType(s) !== gameType) continue;
    if (s.profile_id !== pid) continue;
    // Separate training ladder must never restore/promote the personal ladder.
    if (s.details?.warmup_progress === true) continue;
    const lv = Number(s.details?.[gameType === 'corsi_grid' ? 'grid_level' : 'level']);
    if (Number.isFinite(lv) && lv > max) max = lv;
  }
  return max >= 1 ? max : 1;
};

export const getBestResults = async (gameType: string): Promise<GameSession | null> => {
  const all = await readAll();
  const filtered = all.filter((s) => sessionStatsType(s) === gameType);
  if (!filtered.length) return null;
  filtered.sort((a, b) => a.time_seconds - b.time_seconds);
  return filtered[0];
};

export const getStats = async (gameType: string): Promise<GameStats> => statsOfSessions(gameType, await readAll());

/**
 * Итоги одной игры по ЗАДАННЫМ партиям — без чтения хранилища. «Прогресс» считает ими карточки
 * по партиям выбранного охвата (профиль / все игры), как баланс над ними (задача a6b99ecc).
 */
export function statsOfSessions(gameType: string, all: GameSession[]): GameStats {
  const sessions = all.filter((s) => sessionStatsType(s) === gameType);

  if (!sessions.length) {
    return {
      game_type: gameType,
      total_sessions: 0,
      total_time: 0,
      average_time: 0,
      best_results: [],
      total_score: 0,
      average_score: 0,
      passed_sessions: 0,
      outcome_known: 0,
      worst_time: 0,
    };
  }

  const total_sessions = sessions.length;
  // время считаем ТОЛЬКО по валидным сессиям: исключаем мусор (таймстамп-баг time_seconds≈1.78e9, NaN, <0, >24ч),
  // чтобы одна битая сессия не ломала best/average навсегда. Счётчик игр и очки — по всем.
  const validTime = sessions.filter((s) => isFinite(s.time_seconds) && s.time_seconds > 0 && s.time_seconds <= 86400);
  const total_time = validTime.reduce((sum, s) => sum + s.time_seconds, 0);
  const total_score = sessions.reduce((sum, s) => sum + (s.score || 0), 0);
  const sorted = [...validTime].sort((a, b) => a.time_seconds - b.time_seconds);

  return {
    game_type: gameType,
    total_sessions,
    total_time,
    average_time: validTime.length > 0 ? total_time / validTime.length : 0,
    best_results: sorted.slice(0, 5),
    total_score,
    average_score: total_sessions > 0 ? total_score / total_sessions : 0,
    passed_sessions: sessions.filter((s) => s.passed === true).length,
    outcome_known: sessions.filter((s) => typeof s.passed === 'boolean').length,
    worst_time: sorted.length ? sorted[sorted.length - 1].time_seconds : 0,
  };
}

export const getAllStats = async (): Promise<GameStats[]> => {
  const types = await listGameTypes();
  return Promise.all(types.map((type) => getStats(type)));
};

export default {
  saveSession,
  getSessions,
  getBestResults,
  getStats,
  getAllStats,
};
