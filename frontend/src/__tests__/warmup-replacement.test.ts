import { pickWarmupReplacement, type PlaylistMeta, type PlaylistStep, type Weekday } from '@/src/services/warmup';

const matrix: PlaylistStep = {
  game_id: 'memory_matrix', game_route: '/games/memory-matrix',
  settings: { level: 1 }, est_duration_sec: 50,
};
const corsi: PlaylistStep = {
  game_id: 'corsi', game_route: '/games/corsi', mode: 'forward', est_duration_sec: 47,
};
const words: PlaylistStep = {
  game_id: 'word_pairs', game_route: '/games/word-pairs', est_duration_sec: 50,
};
const plan: PlaylistMeta = {
  duration_min: 5, weekday: 6, weekday_name: 'Saturday', track: 'training',
  track_label: '', steps: [matrix, words], est_total_sec: 100, slot: 'morning',
};
const from = (days: Partial<Record<Weekday, PlaylistStep[]>>) => (day: Weekday) => days[day] ?? [];

test('uses the nearest days first and refuses a slot entry routed to a different game', () => {
  const choose = pickWarmupReplacement(plan, 0, new Set(), from({
    0: [{ ...corsi, game_route: '/games/listening-span' }, words],
    1: [corsi],
    2: [matrix],
  }), () => true);
  expect(choose).toEqual(corsi);
  expect(choose).not.toBe(corsi);
  expect(plan.steps[0]).toBe(matrix);
});

test('does not reuse an already visited game, another skill, or a disallowed candidate', () => {
  const entries = from({ 0: [corsi, words] });
  expect(pickWarmupReplacement(plan, 0, new Set(['corsi']), entries, () => true)).toBeNull();
  expect(pickWarmupReplacement(plan, 0, new Set(), entries, id => id !== 'corsi')).toBeNull();
});

test('never substitutes a fixed or measurement step', () => {
  const entries = from({ 0: [corsi] });
  expect(pickWarmupReplacement({ ...plan, track: 'assessment' }, 0, new Set(), entries, () => true)).toBeNull();
  expect(pickWarmupReplacement({ ...plan, steps: [{ ...matrix, is_fixed_baseline: true }] },
    0, new Set(), entries, () => true)).toBeNull();
});

test('the catalogue treats words and pictures as the same paired-associations format', () => {
  const picture: PlaylistStep = {
    game_id: 'picture_pairs', game_route: '/games/picture-pairs',
    settings: { level: 4 }, est_duration_sec: 50,
  };
  const current: PlaylistMeta = { ...plan, steps: [{ ...words, settings: { pairCount: 4 } }] };
  expect(pickWarmupReplacement(current, 0, new Set(), from({ 0: [matrix, picture] }), () => true))
    .toEqual(picture);
});
