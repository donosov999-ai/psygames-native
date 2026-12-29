import workoutTrailOwners from '@/src/constants/workoutTrailOwners.json';
import { GAMES, isSandboxGame } from '@/src/constants/games';
import { GAME_SUITES } from '@/src/constants/gameSuites';
import { estimateStepSec } from '@/src/services/gameDuration';
import type { PlaylistStep } from '@/src/services/warmup';

/**
 * ПОВТОРЫ В ЗАРЯДКЕ (решение Дениса 29.12.2026, отчёт f9943214).
 *
 * Семья — это режимы, которые у игры есть сейчас. Повторилась игра с семьёй — второй раз
 * идёт другой её режим; семьи нет или режимы кончились — другая игра из зарядок этого же
 * профиля. Выключенное игроком в тропе не подставляется. Свои семьи здесь не заводить:
 * состав семей решает Денис.
 */
export interface FamilyMode {
  game_id: string;
  game_route: string;
  mode?: string;
  /** Под каким именем экран режима пишет партию (у части — с хвостом языка `_ru`). */
  session?: string;
  /** Имя режима, если его нет в справочнике: в зарядке человек должен видеть, что откроется. */
  nameKey?: string;
}

const suiteModes = (id: string): FamilyMode[] =>
  (GAME_SUITES.find(s => s.id === id)?.modes ?? []).flatMap(({ route }) => {
    const game = GAMES.find(g => g.route === route);
    return game ? [{ game_id: game.id, game_route: route }] : [];
  });
const anagram = (mode: string, nameKey?: string, session = `anagrams_${mode}`): FamilyMode =>
  ({ game_id: 'anagrams', game_route: '/games/anagrams', mode, session, nameKey });

export const WORKOUT_FAMILIES: readonly (readonly FamilyMode[])[] = [
  suiteModes('suite_positions'),
  suiteModes('suite_arrows'),
  suiteModes('suite_inhibition'),
  suiteModes('suite_stroop'),
  suiteModes('suite_stream'),
  [
    { game_id: 'goods_sort', game_route: '/games/goods-sort' },
    { game_id: 'goods_sort', game_route: '/games/goods-sort-daily', session: 'goods_sort_daily', nameKey: 'goodsDailyOrder' },
    { game_id: 'goods_sort', game_route: '/games/goods-sort-workshop', session: 'goods_sort_workshop', nameKey: 'goodsWorkshop' },
  ],
  [
    { game_id: 'anagrams', game_route: '/games/anagrams' },
    anagram('square'), anagram('all'), anagram('cross'), anagram('links', 'anagramLinksTitle'),
    anagram('linked-grid', 'linkedWordGridTitle', 'anagrams_linked_grid'), anagram('honeycomb', 'honeycombWordTitle'),
  ],
];

const pathOf = (route: string) => route.split('?')[0]!;
const address = (route: string, mode?: string) => mode ? `${pathOf(route)}?mode=${mode}` : pathOf(route);
/** Режимы с собственной карточкой; «4 letters», «5x5» и подобное — настройка, а не режим. */
const familyByAddress = new Map(WORKOUT_FAMILIES.flatMap(family =>
  family.map(mode => [address(mode.game_route, mode.mode), family] as const)));

/** Что именно играют: один и тот же адрес с другой настройкой — та же игра. */
export function workoutAddress(step: Pick<PlaylistStep, 'game_id' | 'game_route' | 'mode'>): string {
  const exact = address(step.game_route, step.mode);
  return step.game_id === 'puzzles' || familyByAddress.has(exact) || exact in workoutTrailOwners
    ? exact : pathOf(step.game_route);
}

export function familyNameKey(step: Pick<PlaylistStep, 'game_route' | 'mode'>): string | undefined {
  const exact = address(step.game_route, step.mode);
  return familyByAddress.get(exact)?.find(m => address(m.game_route, m.mode) === exact)?.nameKey;
}

/** Режим семьи пишет партию под своим именем — зарядка обязана её засчитать. */
export function familySessionMatches(step: PlaylistStep, gameType?: string): boolean {
  if (!gameType) return false;
  const exact = address(step.game_route, step.mode);
  const session = familyByAddress.get(exact)?.find(m => address(m.game_route, m.mode) === exact)?.session;
  return !!session && (gameType === session || new RegExp(`^${session}_[a-z]{2}$`).test(gameType));
}

/** Выключено ли это в тропе. Свой выбор игрока; пока не выбирал — ничего не выключено. */
export function trailSwitchedOff(profileId?: string): (step: PlaylistStep) => boolean {
  const owners = workoutTrailOwners as Record<string, string[]>;
  const chosen = new Map<string, Set<string> | null>();
  const read = (host: string): Set<string> | null => {
    if (chosen.has(host)) return chosen.get(host)!;
    let games: Set<string> | null = null;
    try {
      const scope = btoa(JSON.stringify([host, profileId])).replace(/\+/g, '-').replace(/\//g, '_');
      const raw = window.localStorage.getItem(`psygames_trail_schedule_v1_${scope}`);
      const saved = raw ? JSON.parse(raw)?.games : null;
      if (Array.isArray(saved)) games = new Set(saved);
    } catch { /* Нет общей памяти или запись чужого вида — выбор игрока неизвестен. */ }
    chosen.set(host, games);
    return games;
  };
  return step => {
    const owner = owners[workoutAddress(step)] ?? owners[pathOf(step.game_route)];
    const games = owner && profileId ? read(owner[0]!) : null;
    return !!games && !games.has(owner![1]!);
  };
}

/** Дыхание, глаза и пауза — разные практики под одним адресом, их порядок задан намеренно. */
const practices = new Set(['breathing', 'eye_gym', 'pause']);
const prescribed = (step: PlaylistStep) => practices.has(step.game_id) || step.is_fixed_baseline === true
  || step.preschoolLevel !== undefined || step.settings?.level !== undefined;

/**
 * Тот же набор без повторов. `pools` — шаги зарядок этого профиля, от самых подходящих
 * (это же время суток) к запасным. Один и тот же вход даёт один и тот же выход: список
 * в выборе зарядки обязан совпасть с тем, что запустится.
 */
export function withoutRepeats(
  steps: readonly PlaylistStep[],
  pools: readonly (readonly PlaylistStep[])[],
  off: (step: PlaylistStep) => boolean = () => false,
  turn = 0,
): PlaylistStep[] {
  const used = new Set(steps.map(workoutAddress));
  const seen = new Set<string>();
  const games = new Set(steps.map(step => step.game_id));
  const known = pools.flat();
  // По одному шагу на игру: частота в составе не должна решать, что выпадет.
  const sources = pools.map(pool => [...new Map([...pool].reverse().map(s => [workoutAddress(s), s])).values()].reverse());
  const take = (options: readonly PlaylistStep[], index: number): PlaylistStep | undefined => {
    const free = options.filter(step => !used.has(workoutAddress(step)) && !prescribed(step)
      && !isSandboxGame(step.game_id) && !off(step));
    return free.length ? free[(turn + index) % free.length] : undefined;
  };
  const asSteps = (modes: readonly FamilyMode[], step: PlaylistStep) => modes.map((mode): PlaylistStep => {
    const { session: _, nameKey: __, ...launch } = mode;
    const ready = known.find(s => workoutAddress(s) === address(mode.game_route, mode.mode));
    return ready ? { ...ready } : { ...launch, est_duration_sec: step.est_duration_sec };
  });
  const replaced = new Set<number>();
  const round = steps.map((step, index) => {
    const key = workoutAddress(step);
    if (prescribed(step) || !seen.has(key)) {
      seen.add(key);
      return step;
    }
    let next = take(asSteps(familyByAddress.get(key) ?? [], step), index);
    // Сначала игра, которой в круге нет совсем, и лишь потом ещё одна головоломка из тех же «Головоломок».
    const near = (pool: readonly PlaylistStep[]) => pool.filter(candidate =>
      Math.abs(estimateStepSec(candidate) - estimateStepSec(step)) <= Math.max(20, estimateStepSec(step) * 0.5));
    const fresh = (pool: readonly PlaylistStep[]) => pool.filter(candidate => !games.has(candidate.game_id));
    for (const pool of sources) next ??= take(near(fresh(pool)), index) ?? take(fresh(pool), index);
    for (const pool of sources) next ??= take(near(pool), index) ?? take(pool, index);
    // Игры профиля кончились (у «Полиглота» их восемь) — режимы семей, которые в его зарядках есть.
    next ??= take(asSteps(WORKOUT_FAMILIES.filter(family => known.some(s =>
      familyByAddress.get(workoutAddress(s)) === family)).flat(), step), index);
    if (!next) return step;
    used.add(workoutAddress(next));
    games.add(next.game_id);
    seen.add(workoutAddress(next));
    replaced.add(index);
    return { ...next };
  });
  // Замена бывает длиннее повтора. Человек выбирал минуты: лишнее снимаем с конца, но
  // только из подставленного — назначенные в составе игры остаются все.
  const seconds = (list: readonly PlaylistStep[]) => list.reduce((sum, step) => sum + estimateStepSec(step), 0);
  const limit = Math.max(seconds(steps) * 1.25, seconds(steps) + 60);
  for (const index of [...replaced].reverse()) {
    if (seconds(round.filter(Boolean)) <= limit) break;
    delete round[index];
  }
  return round.filter(Boolean);
}
