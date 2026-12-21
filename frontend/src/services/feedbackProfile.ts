import AsyncStorage from '@react-native-async-storage/async-storage';

export interface FeedbackProfileScope {
  profile: string;
  person: string | null;
}

export async function feedbackProfileScope(): Promise<FeedbackProfileScope> {
  const g = globalThis as any;
  let profile = typeof g.__psygames_active_profile_id === 'string'
    ? g.__psygames_active_profile_id.trim()
    : '';
  if (!profile) {
    try {
      profile = (await AsyncStorage.getItem('psygames_active_profile'))?.trim() ?? '';
    } catch {}
  }
  const person = typeof g.__psygames_active_person === 'string' && g.__psygames_active_person.trim()
    ? g.__psygames_active_person.trim().slice(0, 128)
    : null;
  return { profile: profile.slice(0, 64), person };
}

/**
 * ПРИВАТНЫЙ КЛЮЧ АВТОРА РЕПОРТОВ (контракт bugfix README §PsyGames, 21.12.2026).
 *
 * Ответы команды читаются по ключу, а не по device/profile/person: ключ — 32 байта
 * платформенного secure random в lowercase hex, живёт в приватном хранилище
 * установки отдельно на каждый стабильный профиль. Сервер хранит только его хэш
 * (триггер удаляет ключ из context), поэтому прочитать чужие ответы нельзя.
 *
 * Ключ не логируем, не шлём в аналитику и не копируем в другие поля репорта.
 * Без secure random ключа НЕТ: null — и репорт уходит без ключа, выдумывать
 * значение (Math.random, время, хэш профиля) запрещено контрактом.
 */
const AUTHOR_KEY_PREFIX = 'psygames_bugfix_author_key_';

/**
 * In-flight промис на профиль: два параллельных первых вызова обязаны получить
 * ОДИН ключ, а не сгенерировать каждый свой. Запись удаляется по завершении —
 * неудачу secure random (null) не кэшируем, следующий вызов пробует снова.
 */
const inFlightAuthorKey = new Map<string, Promise<string | null>>();

/** Enable only on a backend which strips the author key from stored reports. */
export function feedbackAuthorBackendEnabled(): boolean {
  return process.env.EXPO_PUBLIC_PSYGAMES_FEEDBACK_AUTHOR_V1 === '1';
}

export async function activeFeedbackAuthorKey(): Promise<string | null> {
  return feedbackAuthorBackendEnabled() ? feedbackAuthorKey() : null;
}

export async function feedbackAuthorKey(): Promise<string | null> {
  const { profile } = await feedbackProfileScope();
  if (!profile) return null;
  const flight = inFlightAuthorKey.get(profile);
  if (flight) return flight;
  const pending = readOrCreateAuthorKey(profile).finally(() => {
    inFlightAuthorKey.delete(profile);
  });
  inFlightAuthorKey.set(profile, pending);
  return pending;
}

async function readOrCreateAuthorKey(profile: string): Promise<string | null> {
  try {
    const storageKey = AUTHOR_KEY_PREFIX + profile;
    const existing = await AsyncStorage.getItem(storageKey);
    if (existing && /^[0-9a-f]{64}$/.test(existing)) return existing;
    const generated = secureAuthorKeyHex();
    if (!generated) return null;
    await AsyncStorage.setItem(storageKey, generated);
    return generated;
  } catch {
    return null;
  }
}

/** 64 lowercase hex из secure random; без него — null, фиктивного ключа не бывает. */
function secureAuthorKeyHex(): string | null {
  const c = (globalThis as any).crypto;
  if (typeof c?.getRandomValues === 'function') {
    const bytes = new Uint8Array(32);
    c.getRandomValues(bytes);
    let out = '';
    for (const b of bytes) out += b.toString(16).padStart(2, '0');
    return out;
  }
  // Secure fallback: randomUUID криптографичен; две UUID без дефисов дают те же 32 байта hex.
  if (typeof c?.randomUUID === 'function') {
    return `${c.randomUUID()}${c.randomUUID()}`.replace(/-/g, '').toLowerCase();
  }
  return null;
}
