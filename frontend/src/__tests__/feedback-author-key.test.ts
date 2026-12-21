/**
 * ПРИВАТНЫЙ КЛЮЧ АВТОРА (контракт bugfix README §PsyGames, 21.12.2026).
 *
 * Ответы команды читаются только по ключу, который живёт в приватном хранилище
 * установки и не зависит от профиля. Ключ — ровно 32 байта платформенного
 * secure random в lowercase hex; Math.random и выдуманные значения запрещены:
 * без secure random ключа НЕТ, и репорт уходит без него.
 */
import AsyncStorage from '@react-native-async-storage/async-storage';
import { activeFeedbackAuthorKey as feedbackAuthorKey, activeFeedbackCredential } from '@/src/services/feedbackProfile';
import { flushFeedbackQueue, sendFeedback } from '@/src/services/appFeedback';

const mockInsert = jest.fn().mockResolvedValue({ error: null });

jest.mock('@/src/services/supabase', () => ({
  getSupabase: () => ({ from: () => ({ insert: mockInsert }) }),
  altSupabase: () => ({}),
  altBaseName: () => 'relay',
  supabaseNetInfo: () => ({ base: 'direct', how: 'direct' }),
}));
jest.mock('@/src/services/nativeFeedbackShot', () => ({
  uploadNativeFeedbackShot: jest.fn(),
  feedbackUploadId: () => 'a'.repeat(32),
}));
jest.mock('@/src/services/crumbs', () => ({ readCrumbs: async () => [], readConsoleErrors: async () => [] }));

/** Предсказуемый secure random: счётчик → байты, без Math.random. */
function stubCrypto(mode: 'values' | 'uuid' | 'none') {
  const g = globalThis as any;
  if (mode === 'values') {
    let n = 0;
    g.crypto = {
      getRandomValues: (buf: Uint8Array) => {
        for (let i = 0; i < buf.length; i++) buf[i] = (n = (n + 1) % 256);
        return buf;
      },
    };
  } else if (mode === 'uuid') {
    let n = 0;
    g.crypto = {
      randomUUID: () =>
        `00000000-0000-4000-8000-${String(++n).padStart(12, '0')}`,
    };
  } else {
    g.crypto = undefined;
  }
}

function profile(id: string) {
  (globalThis as any).__psygames_active_profile_id = id;
}

const HEX64 = /^[0-9a-f]{64}$/;

beforeEach(async () => {
  process.env.EXPO_PUBLIC_PSYGAMES_FEEDBACK_AUTHOR_V1 = '1';
  await AsyncStorage.clear();
  jest.clearAllMocks();
  mockInsert.mockResolvedValue({ error: null });
  stubCrypto('values');
  profile('nzt48');
});

describe('ключ установки', () => {
  it('генерит ровно 32 байта secure random, lowercase hex, стабилен и лежит в приватном хранилище', async () => {
    const spy = jest.spyOn(Math, 'random');
    const first = await feedbackAuthorKey();
    expect(first).toMatch(HEX64);
    expect(spy).not.toHaveBeenCalled();
    spy.mockRestore();
    expect(await AsyncStorage.getItem('bugfix_feedback_web_installation_v1')).toContain(first);
    expect(await feedbackAuthorKey()).toBe(first);
  });

  it('общий для всех профилей одной установки, но другой после новой установки', async () => {
    const a = await feedbackAuthorKey();
    profile('free');
    const b = await feedbackAuthorKey();
    expect(a).toMatch(HEX64);
    expect(b).toMatch(HEX64);
    expect(await feedbackAuthorKey()).toBe(a);
    expect(b).toBe(a);
    await AsyncStorage.clear();
    expect(await feedbackAuthorKey()).not.toBe(a);
  });

  it('без getRandomValues допустим secure fallback на randomUUID (дефисы убраны)', async () => {
    stubCrypto('uuid');
    const key = await feedbackAuthorKey();
    expect(key).toMatch(HEX64);
    expect(key).toBe('0000000000004000800000000000000100000000000040008000000000000002');
  });

  it('без secure random — null, фиктивный ключ не создаётся и не хранится', async () => {
    stubCrypto('none');
    expect(await feedbackAuthorKey()).toBeNull();
    expect(await AsyncStorage.getAllKeys()).toEqual([]);
  });

  it('не ждёт сведения о профиле', async () => {
    delete (globalThis as any).__psygames_active_profile_id;
    expect(await feedbackAuthorKey()).toMatch(HEX64);
  });

  it('не копирует ключи прежних профилей и восстанавливает повреждённое хранилище', async () => {
    const old = 'e'.repeat(64);
    await AsyncStorage.setItem('psygames_bugfix_author_key_nzt48', old);
    await AsyncStorage.setItem('bugfix_feedback_web_installation_v1', 'not-json');
    const key = await feedbackAuthorKey();
    expect(key).toMatch(HEX64);
    expect(key).not.toBe(old);
    expect(await AsyncStorage.getItem('psygames_bugfix_author_key_nzt48')).toBe(old);
  });

  it('параллельные первые вызовы создают одну пару ключа и маркера', async () => {
    let generations = 0;
    (globalThis as any).crypto = {
      getRandomValues: (buf: Uint8Array) => {
        generations++;
        for (let i = 0; i < buf.length; i++) buf[i] = (i * 5 + 3) % 256;
        return buf;
      },
    };
    const [a, b, c] = await Promise.all([
      feedbackAuthorKey(), feedbackAuthorKey(), feedbackAuthorKey(),
    ]);
    expect(generations).toBe(2);
    expect(a).toMatch(HEX64);
    expect(b).toBe(a);
    expect(c).toBe(a);
    expect(await feedbackAuthorKey()).toBe(a);
    expect(generations).toBe(2);
  });

  it('ошибка secure random не кэшируется: следующий вызов пробует снова', async () => {
    stubCrypto('none');
    expect(await feedbackAuthorKey()).toBeNull();
    expect(await feedbackAuthorKey()).toBeNull();
    stubCrypto('values');
    const key = await feedbackAuthorKey();
    expect(key).toMatch(HEX64);
    expect(await feedbackAuthorKey()).toBe(key);
  });

  it('встроенная страница читает нативное хранилище и ничего не сохраняет в AsyncStorage', async () => {
    const host = globalThis as any;
    const credential = { key: 'a'.repeat(64), scope: 'b'.repeat(32) };
    host.PsyBridge = { postMessage: (raw: string) => {
      const { id, op } = JSON.parse(raw);
      expect(op).toBe('feedbackInstallationCredential');
      host.__psyFeedbackCredentialResult('unrelated', null);
      host.__psyFeedbackCredentialResult(id, credential);
    } };
    try {
      expect(await activeFeedbackCredential()).toEqual(credential);
      expect(await AsyncStorage.getAllKeys()).toEqual([]);
    } finally { delete host.PsyBridge; }
  });
});

describe('отправка репорта с ключом автора', () => {
  const send = (context?: Record<string, unknown>) =>
    sendFeedback({ kind: 'bug', message: 'Репорт с ключом', shot: null, context });

  it('до rollout обычный отчёт и повтор из очереди не передают ключ', async () => {
    const key = await feedbackAuthorKey();
    mockInsert.mockResolvedValueOnce({ error: { message: 'offline' } });
    const queued = await send();
    expect(queued.queued).toBe(true);
    expect(mockInsert.mock.calls[0][0].context.bugfix_author_key).toBe(key);
    delete process.env.EXPO_PUBLIC_PSYGAMES_FEEDBACK_AUTHOR_V1;

    expect(await flushFeedbackQueue()).toBe(1);
    const retriedRow = mockInsert.mock.calls[1][0];
    expect(retriedRow.id).toBe(queued.reportId);
    expect(retriedRow.context.bugfix_author_key).toBeUndefined();
    expect((await send({ bugfix_author_key: key, mood: 'ok' })).ok).toBe(true);
    expect(mockInsert.mock.calls[2][0].context).toMatchObject({ mood: 'ok' });
    expect(mockInsert.mock.calls[2][0].context.bugfix_author_key).toBeUndefined();
  });

  it('context несёт bugfix_author_key активного профиля и не даёт входящему context его перезаписать', async () => {
    const key = await feedbackAuthorKey();
    expect((await send({ bugfix_author_key: 'f'.repeat(64), mood: 'ok' })).ok).toBe(true);
    const ctx = mockInsert.mock.calls[0][0].context;
    expect(ctx.bugfix_author_key).toBe(key);
    expect(ctx.mood).toBe('ok');
  });

  it('attaches the same installation key to reports from different UI profiles', async () => {
    profile('free');
    const freeKey = await feedbackAuthorKey();
    expect(await send({ profile: 'nzt48' })).toMatchObject({ ok: true });
    expect(mockInsert.mock.calls[0][0].context).toMatchObject({ profile: 'nzt48' });
    expect(mockInsert.mock.calls[0][0].context.bugfix_author_key).toBe(freeKey);
    expect(await send({ profile: 'free' })).toMatchObject({ ok: true });
    expect(mockInsert.mock.calls[1][0].context.bugfix_author_key).toBe(freeKey);
  });

  it('ключ не попадает в game_state, ошибки и прочие поля — только context.bugfix_author_key', async () => {
    const key = await feedbackAuthorKey();
    expect((await send()).ok).toBe(true);
    const row = mockInsert.mock.calls[0][0];
    const { bugfix_author_key: sent, ...rest } = row.context;
    expect(sent).toBe(key);
    expect(JSON.stringify(rest)).not.toContain(key);
    expect(JSON.stringify({ ...row, context: undefined })).not.toContain(key);
  });

  it('без secure random репорт уходит без ключа — фиктивное значение не отправляется', async () => {
    stubCrypto('none');
    expect((await send()).ok).toBe(true);
    expect(mockInsert.mock.calls[0][0].context.bugfix_author_key).toBeUndefined();
  });

  it('очередь сохраняет report_id без ключа и при повторе берёт тот же ключ из хранилища', async () => {
    const key = await feedbackAuthorKey();
    mockInsert.mockResolvedValueOnce({ error: { message: `invalid row ${key}` } });
    const result = await send();
    expect(result.queued).toBe(true);
    const queued = JSON.parse((await AsyncStorage.getItem('psygames_feedback_queue'))!);
    expect(queued[0].id).toBe(result.reportId);
    expect(JSON.stringify(queued)).not.toContain(key);
    profile('free');
    expect(await flushFeedbackQueue()).toBe(1);
    expect(mockInsert.mock.calls[1][0].id).toBe(result.reportId);
    expect(mockInsert.mock.calls[1][0].context.bugfix_author_key).toBe(key);
    expect(mockInsert.mock.calls[1][0].__bugfix_reply_scope).toBeUndefined();
  });

  it('не привязывает старые строки очереди и не отправляет их прежний ключ', async () => {
    await AsyncStorage.setItem('psygames_feedback_queue', JSON.stringify([
      { id: 'legacy', context: { bugfix_author_key: 'f'.repeat(64) } },
      { id: 'other-install', __bugfix_reply_scope: '0'.repeat(32), context: {} },
    ]));
    expect(await flushFeedbackQueue()).toBe(2);
    expect(mockInsert.mock.calls.map(([r]) => r.context.bugfix_author_key)).toEqual([undefined, undefined]);
  });
});
