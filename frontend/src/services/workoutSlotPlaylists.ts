import { estimateStepSec } from './gameDuration';
import type { Длительность, PlaylistMeta, PlaylistStep, WarmupSlot, Weekday } from './warmup';

export const workoutSlots = ['morning', 'day', 'evening', 'night'] as const;
export type WorkoutOverrides = Partial<Record<WarmupSlot, string[]>>;
type Inventory = ReadonlyMap<string, PlaylistStep>;

export function workoutStepId(step: PlaylistStep): string {
  return JSON.stringify([step.game_id, step.game_route, step.mode ?? '']);
}

/** Collect launchable entries from the actual slot sources, not from the game
 * card catalogue. Fixed measurements are not player-authored training. */
export function collectWorkoutInventory(
  today: PlaylistMeta,
  source: (day: Weekday, duration: Длительность) => PlaylistMeta,
  allowed: (step: PlaylistStep) => boolean,
): Inventory {
  const inventory = new Map<string, PlaylistStep>();
  const collect = (meta: PlaylistMeta) => {
    for (const step of meta.steps) {
      if (!allowed(step) || step.is_fixed_baseline ||
          (today.slot !== 'night' && step.settings?.level !== undefined)) continue;
      const id = workoutStepId(step);
      if (!inventory.has(id)) inventory.set(id, step);
    }
  };
  collect(today);
  for (const day of [0, 1, 2, 3, 4, 5, 6] as const) {
    for (const duration of [5, 10, 15] as const) collect(source(day, duration));
  }
  return inventory;
}

export function readWorkoutOverrides(raw: string | null): WorkoutOverrides {
  const result: WorkoutOverrides = {};
  try {
    const stored = JSON.parse(raw ?? '{}');
    for (const slot of workoutSlots) {
      const ids: unknown = stored?.[slot];
      if (Array.isArray(ids) && ids.length && ids.every(id => typeof id === 'string')) {
        result[slot] = [...new Set<string>(ids)];
      }
    }
  } catch { /* Corrupt/old storage falls back to the automatic schedules. */ }
  return result;
}

/** UI may reorder existing entries, never inject a route or preset. */
export function changeWorkoutOverride(
  current: WorkoutOverrides, slot: WarmupSlot, ids: unknown, inventory: Inventory,
): WorkoutOverrides | null {
  const next = { ...current };
  if (ids === null) {
    delete next[slot];
  } else {
    if (!Array.isArray(ids) || !ids.length ||
        !ids.every(id => typeof id === 'string' && inventory.has(id)) ||
        new Set(ids).size !== ids.length) return null;
    next[slot] = [...ids];
  }
  return next;
}

/** Build the same ordered playlist for both preview and launch. The runner
 * still owns start/skip/completion and the per-game training ladders. */
export function manualWorkoutPlaylist(
  automatic: PlaylistMeta, ids: string[] | undefined, inventory: Inventory,
): PlaylistMeta | null {
  if (!ids?.length) return null;
  const steps = ids.flatMap(id => {
    const step = inventory.get(id);
    return step ? [step] : [];
  });
  if (!steps.length) return null;
  const est_total_sec = steps.reduce((total, step) => total + estimateStepSec(step), 0);
  return {
    ...automatic, steps, est_total_sec, duration_min: Math.max(1, Math.round(est_total_sec / 60)),
    slotLength: undefined, вид: 'слот', track: automatic.slot === 'night' ? 'rest' : 'training',
    track_label: automatic.slot === 'night' ? automatic.track_label : 'тренировка',
  };
}
