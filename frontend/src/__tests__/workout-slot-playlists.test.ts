import { ключИмениШага } from '@/src/services/stepName';
import { resolveSlotPlaylist, slotWorkoutWithTrails, stepToParams, type PlaylistMeta, type PlaylistStep } from '@/src/services/warmup';
import {
  changeWorkoutOverride, collectWorkoutInventory, manualWorkoutPlaylist, readWorkoutOverrides, workoutStepId,
} from '@/src/services/workoutSlotPlaylists';

const puzzle = (mode: string): PlaylistStep => ({
  game_id: 'puzzles', game_route: '/games/puzzles', mode, est_duration_sec: 75,
});
const net = puzzle('Net');
const towers = puzzle('Towers');
const pinned = { ...puzzle('Loopy'), settings: { level: 8 } };
const baseline = { ...puzzle('Solo'), is_fixed_baseline: true };
const unavailable = { ...net, game_id: 'closed' };
const automatic: PlaylistMeta = {
  slot: 'morning', weekday: 0, weekday_name: 'Sunday', slotLength: 5,
  steps: [net, pinned, baseline], track: 'measure-baseline', track_label: 'baseline',
  duration_min: 5, est_total_sec: 300,
};

test('collects separately, retaining exact modes but excluding pinned levels and unavailable games', () => {
  const inventory = collectWorkoutInventory(automatic, day => ({
    ...automatic, steps: day === 2 ? [towers, unavailable] : [net],
  }), step => step.game_id !== 'closed');
  expect([...inventory.values()]).toEqual([net, towers]);
  const ids = [towers, net].map(workoutStepId);
  const override = changeWorkoutOverride({ day: [ids[1]] }, 'morning', ids, inventory);
  expect(override).toEqual({ day: [ids[1]], morning: ids });
  const meta = manualWorkoutPlaylist(automatic, override?.morning, inventory)!;
  expect(meta.steps).toEqual([towers, net]);
  expect(meta).toMatchObject({ slot: 'morning', track: 'training', вид: 'слот' });
  expect(meta.slotLength).toBeUndefined();
  expect(stepToParams(meta.steps[0], meta.slot, meta.track)).toMatchObject({ mode: 'Towers', auto: '1', progress: '1' });
  expect(changeWorkoutOverride(override!, 'morning', null, inventory)).toEqual({ day: [ids[1]] });
  expect(automatic.steps).toEqual([net, pinned, baseline]);
});

test('invalid or stale saved selections do not generate invalid or empty routes', () => {
  const inventory = collectWorkoutInventory(automatic, () => automatic, () => true);
  expect(readWorkoutOverrides('invalid')).toEqual({});
  expect(readWorkoutOverrides(JSON.stringify({ day: [workoutStepId(net), workoutStepId(net)], morning: [] })))
    .toEqual({ day: [workoutStepId(net)] });
  expect(changeWorkoutOverride({}, 'morning', [], inventory)).toBeNull();
  expect(changeWorkoutOverride({}, 'morning', ['not-a-game'], inventory)).toBeNull();
  expect(manualWorkoutPlaylist(automatic, ['deleted'], inventory)).toBeNull();
});

test('automatic workouts respect slot, calm rules, fixed baselines and prescribed levels', () => {
  const mahjong: PlaylistStep = { game_id: 'mahjong', game_route: '/games/mahjong', est_duration_sec: 90 };
  const breath: PlaylistStep = { game_id: 'breathing', game_route: '/games/breathing', est_duration_sec: 90 };
  const training: PlaylistMeta = {
    ...automatic, track: 'training', вид: 'слот', steps: [net, mahjong, breath, baseline, pinned],
  };
  for (const slot of ['morning', 'day'] as const) {
    const meta = slotWorkoutWithTrails({ ...training, slot });
    expect(meta.steps.map(step => step.workoutTrail)).toEqual(['level', 'level', undefined, undefined, undefined]);
    expect(stepToParams(meta.steps[0], slot, meta.track)).toMatchObject({ workoutTrail: '1', auto: '1' });
  }
  const evening = slotWorkoutWithTrails({ ...training, slot: 'evening' });
  expect(evening.steps.map(step => step.workoutTrail)).toEqual(['level', 'selection', undefined, undefined, undefined]);
  expect(stepToParams(evening.steps[1], evening.slot, evening.track)).toMatchObject({ workoutTrail: 'selection', calm: '1' });

  const night = slotWorkoutWithTrails({ ...training, slot: 'night', track: 'rest' });
  expect(night.steps.map(step => step.workoutTrail)).toEqual(['selection', 'selection', undefined, undefined, undefined]);
  const params = stepToParams(night.steps[0], night.slot, night.track);
  expect(params).toMatchObject({ workoutTrail: 'selection', calm: '1', wu: '1' });
  expect(params.progress).toBeUndefined();

  const measure: PlaylistMeta = { ...training, track: 'measure-peak' };
  const manual: PlaylistMeta = { ...training, вид: 'набор' };
  expect(slotWorkoutWithTrails(measure)).toBe(measure);
  expect(slotWorkoutWithTrails(manual)).toBe(manual);
});

test('preschool has a gentle day-by-day set for every slot, with junior Sudoku', () => {
  const adult = { ...net, game_id: 'cpt', game_route: '/games/cpt' };
  const child = { id: 'preschool' } as const;
  const routes = new Set(['/games/kids-find', '/games/kids-sort', '/games/picture-pairs', '/games/sudoku']);
  for (const weekday of [0, 1, 2, 3, 4, 5, 6] as const) {
    for (const slot of ['morning', 'day', 'evening', 'night'] as const) {
      const meta = resolveSlotPlaylist(child, slot, weekday, 15, undefined, {
        grid: { [weekday]: { [slot]: { 15: [adult] } } },
      });
      expect(meta.steps).toHaveLength(slot === 'morning' || slot === 'day' ? 2 : 1);
      expect(meta.slotLength).toBe(5);
      expect(meta.track).toBe(slot === 'night' ? 'rest' : 'training');
      for (const step of meta.steps) {
        expect(routes.has(step.game_route)).toBe(true);
        const params = stepToParams(step, slot, meta.track);
        expect(params).toMatchObject({ wu: '1', preschoolWarmup: '1', level: '1' });
        expect(params.progress).toBeUndefined();
        if (step.game_id === 'sudoku') expect(params.mode).toBe('junior');
        if (step.game_id === 'picture_pairs') expect(params.pairsMode).toBe('kids');
      }
      expect(slotWorkoutWithTrails({ ...meta, вид: 'слот' }).steps).toEqual(meta.steps);
    }
  }
  const agenda = resolveSlotPlaylist(child, 'day', 1, 5);
  expect(agenda.steps.map(step => step.game_id)).toEqual(['kids_sort', 'sudoku']);
  expect(agenda.steps.map(ключИмениШага)).toEqual(['kidsSort', 'sudokuJuniorTitle']);
  const inventory = collectWorkoutInventory(agenda, (day, duration) =>
    resolveSlotPlaylist(child, 'day', day, duration), () => true);
  expect([...inventory.values()].map(step => step.game_id)).toEqual(['kids_sort', 'sudoku', 'kids_find']);
});
