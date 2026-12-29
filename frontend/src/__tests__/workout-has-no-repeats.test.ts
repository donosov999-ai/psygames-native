/**
 * ПОВТОРЫ В ЗАРЯДКЕ (решение Дениса 29.12.2026, отчёт f9943214): одна и та же игра
 * дважды за круг не идёт. Семья — режимы, которые у игры есть; нет семьи — другая игра
 * из зарядок этого же профиля; выключенное в тропе не подставляется.
 */
import defaults from '@/src/constants/defaultPlaylists.json';
import { GAMES } from '@/src/constants/games';
import { разобрать as parsePlaylists, вСеткуЗарядки } from '@/src/services/playlistOverride';
import { estimateStepSec } from '@/src/services/gameDuration';
import {
  prepareWarmup, resolveSlotPlaylist, stepToParams, партияЗаШаг,
  type PlaylistStep, type WarmupSlot, type Weekday,
} from '@/src/services/warmup';
import { translateFor } from '@/src/contexts/LanguageContext';
import { ключИмениШага } from '@/src/services/stepName';
import { WORKOUT_FAMILIES, trailSwitchedOff, withoutRepeats, workoutAddress } from '@/src/services/workoutRepeats';

const practices = new Set(['breathing', 'eye_gym', 'pause']);
const parsed = parsePlaylists(JSON.stringify(defaults)).состав as any;
const repeats = (steps: readonly PlaylistStep[]) => {
  const played = steps.filter(s => !practices.has(s.game_id)).map(workoutAddress);
  return played.filter((a, i) => played.indexOf(a) !== i);
};
const step = (game_id: string, extra: Partial<PlaylistStep> = {}): PlaylistStep =>
  ({ game_id, game_route: GAMES.find(g => g.id === game_id)!.route, est_duration_sec: 40, ...extra });

const all: { where: string; slot: WarmupSlot; raw: PlaylistStep[]; steps: PlaylistStep[]; own: Set<string> }[] = [];
for (const [id, cfg] of Object.entries<any>(parsed)) {
  const grid = вСеткуЗарядки(cfg.сетка)!;
  const own = new Set(Object.values(grid).flatMap(d => Object.values(d!)).flatMap(s => Object.values(s!)).flat()
    .map(s => s!.game_id));
  for (const day of [0, 1, 2, 3, 4, 5, 6] as Weekday[]) {
    for (const slot of ['morning', 'day', 'evening', 'night'] as WarmupSlot[]) {
      for (const min of [5, 10, 15] as const) {
        const meta = prepareWarmup(resolveSlotPlaylist({ id } as any, slot, day, min, undefined, { grid }), id);
        all.push({ where: `${id} ${day} ${slot} ${min}`, slot, raw: grid[day]?.[slot]?.[min] ?? [], steps: meta.steps, own });
      }
    }
  }
}

test('🔴 ни в одной заводской зарядке игра не повторяется', () => {
  // Проба не пуста: в самом составе повторы лежат.
  expect(all.filter(x => repeats(x.raw).length).length).toBeGreaterThan(100);
  expect(all.flatMap(x => repeats(x.steps).map(a => `${x.where}: ${a}`))).toEqual([]);
});

test('замена держит выбранные минуты, не теряет назначенных игр и не приносит чужих', () => {
  const sec = (steps: readonly PlaylistStep[]) => steps.reduce((n, s) => n + estimateStepSec(s), 0);
  const lengths: string[] = [];
  for (const { where, raw, steps, own } of all) {
    if (!repeats(raw).length) continue;
    const kept = new Set(steps.map(workoutAddress));
    expect([where, raw.map(workoutAddress).filter(a => !kept.has(a))]).toEqual([where, []]);
    expect([where, steps.filter(s => !own.has(s.game_id)).map(s => s.game_id)
      .filter(id => !WORKOUT_FAMILIES.some(f => f.some(m => m.game_id === id)))]).toEqual([where, []]);
    const ratio = sec(steps) / sec(raw);
    const over = sec(steps) - sec(raw) > Math.max(60, sec(raw) * 0.25) + 1;
    if (ratio < 0.65 || over) lengths.push(`${where}: ${ratio.toFixed(2)}`);
  }
  expect(lengths).toEqual([]);
});

test('повтор игры с семьёй — другой её режим, пока режимы не кончились', () => {
  const corsi = step('corsi', { mode: 'forward' });
  const got = withoutRepeats([corsi, corsi, corsi, corsi], [[step('mahjong')]]);
  expect(got.map(s => s.game_id).sort()).toEqual(['corsi', 'mahjong', 'memory_matrix', 'spatial_span']);
  expect(got[0]).toBe(corsi);
  const words = withoutRepeats([step('anagrams'), step('anagrams')], []);
  expect(words[1]!.game_id).toBe('anagrams');
  expect(stepToParams(words[1]!, 'morning', 'training').mode).toBeTruthy();
});

test('настройка партии — не режим: та же игра с другой настройкой считается повтором', () => {
  expect(repeats([step('picture_pairs', { mode: '6 pairs' }), step('picture_pairs', { mode: '8 pairs' })])).toHaveLength(1);
  expect(repeats([step('puzzles', { mode: 'Net' }), step('puzzles', { mode: 'Loopy' })])).toHaveLength(0);
});

test('🔴 выключенное в тропе не подставляется — ни режимом, ни другой игрой', () => {
  const scope = btoa(JSON.stringify(['span_grid_trail', 'nzt48'])).replace(/\+/g, '-').replace(/\//g, '_');
  const store = new Map([[`psygames_trail_schedule_v1_${scope}`,
    JSON.stringify({ games: ['/games/digit-span'], levelsPerGame: null, reached: [] })]]);
  const had = (globalThis as any).window;
  (globalThis as any).window = { localStorage: { getItem: (k: string) => store.get(k) ?? null } };
  try {
    const off = trailSwitchedOff('nzt48');
    expect(off(step('corsi'))).toBe(true);
    expect(off(step('digit_span'))).toBe(false);
    // Другой профиль и другая тропа выбор не разделяют.
    expect(trailSwitchedOff('free')(step('corsi'))).toBe(false);
    expect(off(step('mahjong'))).toBe(false);
    const got = withoutRepeats([step('corsi'), step('corsi')], [[step('n_back'), step('digit_span')]], off);
    expect(got.map(s => s.game_id)).toEqual(['corsi', 'digit_span']);
  } finally {
    (globalThis as any).window = had;
  }
});

test('практики, замеры и заданный уровень не трогаем', () => {
  const box = step('breathing', { settings: { tech: 'box' } });
  const fixed = step('corsi', { is_fixed_baseline: true });
  const pinned = step('corsi', { settings: { level: 3 } });
  const steps = [box, { ...box }, fixed, { ...fixed }, pinned];
  expect(withoutRepeats(steps, [[step('mahjong')]])).toEqual(steps);
});

test('🔴 партия режима засчитывается шагу, чужая — нет', () => {
  const cross = step('anagrams', { mode: 'cross' });
  expect(партияЗаШаг(cross, { game_type: 'anagrams_cross' })).toBe(true);
  expect(партияЗаШаг(step('anagrams', { mode: 'honeycomb' }), { game_type: 'anagrams_honeycomb_ru' })).toBe(true);
  expect(партияЗаШаг(cross, { game_type: 'anagrams_honeycomb_ru' })).toBe(false);
  const daily = step('goods_sort', { game_route: '/games/goods-sort-daily' });
  expect(партияЗаШаг(daily, { game_type: 'goods_sort_daily' })).toBe(true);
  expect(партияЗаШаг(step('goods_sort'), { game_type: 'goods_sort_daily' })).toBe(false);
});

test('каждый режим семьи назван своим именем, а не общим именем игры', () => {
  const names = WORKOUT_FAMILIES.map(f => f.map(m => ключИмениШага({ ...m, est_duration_sec: 40 } as PlaylistStep)));
  for (const family of names) {
    expect(family.every(Boolean)).toBe(true);
    expect(new Set(family).size).toBe(family.length);
    for (const key of family) expect(translateFor('ru', key!)).not.toBe(key);
  }
});
