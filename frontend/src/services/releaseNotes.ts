/* psygames-release-notes · VER 1 · 04.10.2026 */
import { WHATS_NEW, type WhatsNewEntry } from '@/src/constants/whatsNew';
import { isNewer } from './appUpdates';

/** The archive is canonical and newest first; unpublished entries stay in it only. */
export function recentReleaseNotes(current: string,
  history: readonly WhatsNewEntry[] = WHATS_NEW): WhatsNewEntry[] {
  const seen = new Set<string>();
  return history.filter((entry) => {
    if (entry.archiveOnly || seen.has(entry.version)) return false;
    seen.add(entry.version);
    return entry.version === current || isNewer(current, entry.version);
  }).slice(0, 3);
}

/** Only installed releases, newest first. Never drop an intermediate update. */
export function unreadReleaseNotes(current: string, seen: string,
  history: readonly WhatsNewEntry[] = WHATS_NEW): WhatsNewEntry[] {
  if (!seen) return []; // First install is not an update; keep onboarding unobstructed.
  const knownSeen = /^\d+\.\d+\.\d+$/.test(seen);
  const versions = new Set<string>();
  return history.filter((entry) => {
    if (entry.archiveOnly || versions.has(entry.version)) return false;
    versions.add(entry.version);
    if (entry.version !== current && !isNewer(current, entry.version)) return false;
    // An unreadable legacy version cannot identify a range; show this release safely.
    return knownSeen ? isNewer(entry.version, seen) : entry.version === current;
  }).sort((a, b) => a.version === b.version ? 0 : isNewer(a.version, b.version) ? -1 : 1);
}
