import { rankedGames, preferredHubs } from '@/src/constants/profileOrder';
import { buildDayPlaylist, resolveSlotPlaylist } from '@/src/services/warmup';
import { заводскиеЗарядки } from '@/src/services/warmupData';

const source = { grid: null };

it('ranks eligible automatic activities by the profile list and preserves recovery last', () => {
  const pool = заводскиеЗарядки.запас.день.filter((step) => step.game_id !== 'eye_gym');
  const promoted = pool[pool.length - 1]!;
  expect(pool[0]!.game_route).not.toBe(promoted.game_route);
  const ranked = buildDayPlaylist(1, undefined, 15, source, [promoted.game_route]);
  expect(ranked.steps[0]!.game_route).toBe(promoted.game_route);
  expect(ranked.steps[ranked.steps.length - 1]!.game_id).toBe('eye_gym');
});

it('takes the active profile order from the same source as the catalogue', () => {
  const profile = 'vasilyeva';
  expect(rankedGames(profile).slice(0, 3)).toEqual([
    '/games/schulte', '/games/proofreading', '/games/cpt',
  ]);
  expect(preferredHubs(profile)[0]).toBe('/games/search-hub');
  const resolved = resolveSlotPlaylist({ id: profile }, 'day', 1, 15, undefined, source);
  expect(resolved).toEqual({
    ...buildDayPlaylist(1, undefined, 15, source, rankedGames(profile)),
    slotLength: 15,
  });
});

it('does not reorder an explicitly authored grid or the night set', () => {
  const authored = заводскиеЗарядки.запас.день.slice(0, 2).reverse();
  const saved = { grid: { 1: { day: { 5: authored } } } };
  const profile = { id: 'kids' } as const;
  expect(resolveSlotPlaylist(profile, 'day', 1, 5, undefined, saved).steps)
    .toEqual(authored);
  expect(resolveSlotPlaylist(profile, 'night', 1, 10, undefined, source).steps)
    .toEqual(resolveSlotPlaylist({}, 'night', 1, 10, undefined, source).steps);
});
