import { stepToParams, type PlaylistMeta, type PlaylistStep } from '@/src/services/warmup';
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
