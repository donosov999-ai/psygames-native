/** Pick the local time slot, or the next playable clock slot if it is empty. */
export function firstAvailableWorkout<T>(
  order: readonly T[],
  now: T,
  isEmpty: (slot: T) => boolean,
): T | null {
  const start = Math.max(0, order.indexOf(now));
  for (let i = 0; i < order.length; i++) {
    const slot = order[(start + i) % order.length];
    if (!isEmpty(slot)) return slot;
  }
  return null;
}
