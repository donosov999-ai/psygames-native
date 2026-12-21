/**
 * ПРИВАТНЫЙ КЛЮЧ АВТОРА (контракт bugfix README §PsyGames, 21.12.2026).
 *
 * Ответы команды читаются только по ключу, который живёт в приватном хранилище
 * установки и известен одному профилю. Ключ — ровно 32 байта платформенного
 * secure random в lowercase hex; Math.random и выдуманные значения запрещены:
 * без secure random ключа НЕТ, и репорт уходит без него.
 */
import AsyncStorage from '@react-native-async-storage/async-storage';
import { feedbackAuthorKey } from '@/src/services/feedbackProfile';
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

describe('ключ автора профиля', () => {
  it('генерит ровно 32 байта secure random, lowercase hex, стабилен и лежит в приватном хранилище', async () => {
    const spy = jest.spyOn(Math, 'random');
    const first = await feedbackAuthorKey();
    expect(first).toMatch(HEX64);
    expect(spy).not.toHaveBeenCalled();
    spy.mockRestore();
    expect(await AsyncStorage.getItem('psygames_bugfix_author_key_nzt48')).toBe(first);
    expect(await feedbackAuthorKey()).toBe(first);
  });

  it('различается между профилями одной установки', async () => {
    const a = await feedbackAuthorKey();
    profile('free');
    const b = await feedbackAuthorKey();
    expect(a).toMatch(HEX64);
    expect(b).toMatch(HEX64);
    expect(b).not.toBe(a);
    expect(await AsyncStorage.getItem('psygames_bugfix_author_key_free')).toBe(b);
    profile('nzt48');
    expect(await feedbackAuthorKey()).toBe(a);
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

  it('без активного профиля — null', async () => {
    delete (globalThis as any).__psygames_active_profile_id;
    expect(await feedbackAuthorKey()).toBeNull();
    expect(await AsyncStorage.getAllKeys()).toEqual([]);
  });

  it('повреждённое значение в хранилище заменяется новым secure ключом', async () => {
    await AsyncStorage.setItem('psygames_bugfix_author_key_nzt48', 'not-a-key');
    const key = await feedbackAuthorKey();
    expect(key).toMatch(HEX64);
    expect(await AsyncStorage.getItem('psygames_bugfix_author_key_nzt48')).toBe(key);
  });

  it('параллельные первые вызовы одного профиля генерируют ключ ровно один раз', async () => {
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
    expect(generations).toBe(1);
    expect(a).toMatch(HEX64);
    expect(b).toBe(a);
    expect(c).toBe(a);
    expect(await feedbackAuthorKey()).toBe(a);
    expect(generations).toBe(1);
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

  it('параллельные вызовы разных профилей дают разные ключи', async () => {
    profile('nzt48');
    const aPromise = feedbackAuthorKey();
    profile('free');
    const bPromise = feedbackAuthorKey();
    const [a, b] = await Promise.all([aPromise, bPromise]);
    expect(a).toMatch(HEX64);
    expect(b).toMatch(HEX64);
    expect(b).not.toBe(a);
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

  it('очередь сохраняет тот же report_id и тот же ключ в приватном хранилище', async () => {
    const key = await feedbackAuthorKey();
    mockInsert.mockResolvedValueOnce({ error: { message: 'offline' } });
    const result = await send();
    expect(result.queued).toBe(true);
    const queued = JSON.parse((await AsyncStorage.getItem('psygames_feedback_queue'))!);
    expect(queued[0].id).toBe(result.reportId);
    expect(queued[0].context.bugfix_author_key).toBe(key);
  });
});
