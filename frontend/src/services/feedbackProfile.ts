import AsyncStorage from '@react-native-async-storage/async-storage';

export type FeedbackCredential = { key: string; scope: string };
const browserStorageKey = 'bugfix_feedback_web_installation_v1';
let inFlight: Promise<FeedbackCredential | null> | null = null;

/** Enable only after the backend strips the capability from stored reports. */
export function feedbackAuthorBackendEnabled(): boolean {
  return process.env.EXPO_PUBLIC_PSYGAMES_FEEDBACK_AUTHOR_V1 === '1';
}

export async function activeFeedbackCredential(): Promise<FeedbackCredential | null> {
  if (!feedbackAuthorBackendEnabled()) return null;
  return inFlight ??= readOrCreate().finally(() => { inFlight = null; });
}

export async function activeFeedbackAuthorKey(): Promise<string | null> {
  return (await activeFeedbackCredential())?.key ?? null;
}

function isCredential(value: unknown): value is FeedbackCredential {
  if (!value || typeof value !== 'object') return false;
  const { key, scope } = value as Partial<FeedbackCredential>;
  return typeof key === 'string' && /^[0-9a-f]{64}$/.test(key) &&
    typeof scope === 'string' && /^[0-9a-f]{32}$/.test(scope);
}

type FeedbackHost = {
  PsyBridge?: { postMessage: (message: string) => void };
  __psyHostScreens?: unknown;
  __psyFeedbackCredentialResult?: (id: string, value: unknown) => void;
};

async function readOrCreate(): Promise<FeedbackCredential | null> {
  const host = globalThis as FeedbackHost;
  if (!host.PsyBridge && host.__psyHostScreens) return null;
  if (host.PsyBridge) {
    const bridge = host.PsyBridge;
    const id = secureHex(16);
    if (!id) return null;
    // Inside the app, the protected vault belongs to Flutter. Retrieve only
    // for the active operation; never cache the raw key in localStorage.
    return new Promise((resolve) => {
      const finish = (value: FeedbackCredential | null) => {
        clearTimeout(timeout);
        delete host.__psyFeedbackCredentialResult;
        resolve(value);
      };
      const timeout = setTimeout(() => finish(null), 3000);
      host.__psyFeedbackCredentialResult = (replyId, value) => {
        if (replyId === id) finish(isCredential(value) ? value : null);
      };
      try {
        bridge.postMessage(JSON.stringify({ op: 'feedbackInstallationCredential', id }));
      } catch { finish(null); }
    });
  }

  // Standalone web, if explicitly enabled, has its own origin-local identity.
  // Never reuse a former profile's key or identify an app install by device ID.
  try {
    const raw = await AsyncStorage.getItem(browserStorageKey);
    let saved: unknown;
    try { saved = raw ? JSON.parse(raw) : null; } catch { /* recover */ }
    if (isCredential(saved)) return saved;
    const key = secureHex(32);
    const scope = secureHex(16);
    if (!key || !scope) return null;
    const value = { key, scope };
    await AsyncStorage.setItem(browserStorageKey, JSON.stringify(value));
    return value;
  } catch {
    return null;
  }
}

function secureHex(length: number): string | null {
  try {
    const crypto = globalThis.crypto;
    if (typeof crypto?.getRandomValues === 'function') {
      const bytes = crypto.getRandomValues(new Uint8Array(length));
      return Array.from(bytes, (b) => b.toString(16).padStart(2, '0')).join('');
    }
    if (typeof crypto?.randomUUID === 'function') {
      const uuid = () => crypto.randomUUID().replace(/-/g, '').toLowerCase();
      const value = length === 32 ? uuid() + uuid() : uuid();
      return new RegExp(`^[0-9a-f]{${length * 2}}$`).test(value) ? value : null;
    }
  } catch { /* fail closed */ }
  return null;
}
