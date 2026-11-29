import data from './profileOrder.json';

export const retiredProfiles = new Set<string>(data.retired);
export const retiredProfileFallback = data.fallback as 'free';

type Rules = { hubs?: string[]; games?: Record<string, string[]> };
const rules: Record<string, Rules> = data.profiles;
export const preferredHubs = (profile: string) => rules[profile]?.hubs ?? [];
export const preferredGames = (profile: string, hub: string) =>
  rules[profile]?.games?.[hub] ?? [];

/** Stable priority: ranks existing items, never adds or hides them. */
export function putFirst<T>(
  items: readonly T[], pins: readonly string[], id: (item: T) => string,
): T[] {
  const ranked = new Map(pins.map((key) => [key, [] as T[]]));
  const rest: T[] = [];
  for (const item of items) (ranked.get(id(item)) ?? rest).push(item);
  return [...Array.from(ranked.values()).flat(), ...rest];
}
