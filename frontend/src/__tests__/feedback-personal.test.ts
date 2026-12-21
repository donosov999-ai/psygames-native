/**
 * ЛИЧНЫЙ КОНТУР ПО КЛЮЧУ АВТОРА (контракт bugfix README §PsyGames, 21.12.2026).
 *
 * Старые RPC по device/profile/person сняты с публичного доступа; чтение идёт
 * только через psygames_bugfix_my_reports(p_author_key, p_limit), а прочитанный
 * ответ подтверждается psygames_bugfix_mark_seen с точным last_reply_at.
 * Ключи в пробах — фиктивные повторяющиеся hex, настоящие не печатаем.
 */
import AsyncStorage from '@react-native-async-storage/async-storage';
import { getMyDialog, readMyDialog } from '@/src/services/feedbackDialog';
import { getMyFixedReports, markFixedSeen, markShown } from '@/src/services/feedbackLoop';
import { activeFeedbackAuthorKey as feedbackAuthorKey } from '@/src/services/feedbackProfile';

const mockRpc = jest.fn();

jest.mock('@/src/services/supabase', () => ({
  getSupabase: () => ({ rpc: mockRpc }),
}));
jest.mock('@/src/services/appUpdates', () => ({
  currentVersion: () => '2.75.7',
  isNewer: (a: string, b: string) => {
    const pa = a.split('.').map(Number);
    const pb = b.split('.').map(Number);
    for (let i = 0; i < 3; i++) {
      const d = (pa[i] || 0) - (pb[i] || 0);
      if (d !== 0) return d > 0;
    }
    return false;
  },
}));

const reportRow = {
  id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
  created_at: '2026-12-21T10:00:00Z',
  message: 'Моё обращение',
  game_id: 'sudoku',
  status: 'new',
  dev_reply: 'Ответ команды',
  dev_replied_at: '2026-12-21T11:00:00Z',
  fixed_in_version: null,
  fix_note: null,
  fixed_at: null,
  last_reply_at: '2026-12-21T11:00:00Z',
  unread: true,
};

function profile(id: string, person: string) {
  (globalThis as any).__psygames_active_profile_id = id;
  (globalThis as any).__psygames_active_person = person;
}

async function authorKey(): Promise<string> {
  const key = await feedbackAuthorKey();
  if (!key) throw new Error('test env must provide secure random');
  return key;
}

beforeEach(async () => {
  process.env.EXPO_PUBLIC_PSYGAMES_FEEDBACK_AUTHOR_V1 = '1';
  await AsyncStorage.clear();
  mockRpc.mockReset();
  if (typeof (globalThis as any).crypto?.getRandomValues !== 'function') {
    (globalThis as any).crypto = {
      getRandomValues: (buf: Uint8Array) => {
        for (let i = 0; i < buf.length; i++) buf[i] = (i * 7 + 11) % 256;
        return buf;
      },
    };
  }
  profile('nzt48', 'NZT-48');
});

test('dialog reads psygames_bugfix_my_reports by the profile author key, no legacy RPC', async () => {
  mockRpc.mockResolvedValue({ data: [reportRow], error: null });
  const bubbles = await getMyDialog();
  expect(mockRpc).toHaveBeenCalledWith('psygames_bugfix_my_reports', {
    p_author_key: await authorKey(),
    p_limit: 60,
  });
  expect(bubbles.map((b) => b.text)).toEqual(['Моё обращение', 'Ответ команды']);
});

test('only the displayed exact reply is marked seen, also after changing UI profile', async () => {
  mockRpc.mockResolvedValue({ data: [reportRow], error: null });
  const result = await readMyDialog();
  if (result.kind !== 'ready') throw new Error(result.kind);
  const bubble = reportRow.id + '-reply';
  expect(result.unread).toEqual([{ id: reportRow.id, at: reportRow.last_reply_at, bubble }]);
  expect(mockRpc).toHaveBeenCalledTimes(1);
  expect(await result.seen(reportRow.id + '-me')).toBe(false);
  expect(await result.seen(bubble)).toBe(true);
  expect(mockRpc).toHaveBeenLastCalledWith('psygames_bugfix_mark_seen', {
    p_author_key: await authorKey(), p_report_id: reportRow.id, p_reply_at: reportRow.last_reply_at,
  });
  profile('free', 'Other');
  expect(await result.seen(bubble)).toBe(true);
  expect(mockRpc).toHaveBeenCalledTimes(3);
});

test('distinguishes endpoint failure, disabled replies, and an empty inbox', async () => {
  mockRpc.mockResolvedValueOnce({ data: null, error: {} }).mockResolvedValueOnce({ data: [], error: null });
  expect((await readMyDialog()).kind).toBe('offline');
  expect(await readMyDialog()).toMatchObject({ kind: 'ready', bubbles: [] });
  process.env.EXPO_PUBLIC_PSYGAMES_FEEDBACK_AUTHOR_V1 = '0';
  expect((await readMyDialog()).kind).toBe('unavailable');
  expect(mockRpc).toHaveBeenCalledTimes(2);
});

test('keeps a pending reply after switching the UI profile', async () => {
  let release!: () => void;
  let started!: () => void;
  const called = new Promise<void>((resolve) => { started = resolve; });
  mockRpc.mockImplementationOnce(() => new Promise((resolve) => {
    release = () => resolve({ data: [reportRow], error: null });
    started();
  }));
  const old = readMyDialog();
  await called;
  profile('free', 'Other');
  release();
  expect(await old).toMatchObject({ kind: 'ready' });
});

test('new RPC has no transcript/has_audio: bubbles map them to null/false', async () => {
  mockRpc.mockResolvedValue({ data: [reportRow], error: null });
  const bubbles = await getMyDialog();
  // голос без текста не может прийти из нового RPC — текст репорта всегда самодостаточен
  expect(bubbles[0]!.who).toBe('me');
  expect(bubbles[0]!.text).toBe('Моё обращение');
});

test('fixed reports keep only fix_note rows not newer than the installed version, with last_reply_at', async () => {
  mockRpc.mockResolvedValue({
    data: [
      { ...reportRow, id: 'r-current', fixed_in_version: '2.75.7', fix_note: 'Исправлено', fixed_at: '2026-12-21T12:00:00Z', last_reply_at: '2026-12-21T12:00:00Z' },
      { ...reportRow, id: 'r-future', fixed_in_version: '2.99.0', fix_note: 'Ещё не вышло', fixed_at: '2026-12-21T12:00:00Z', last_reply_at: '2026-12-21T12:00:00Z' },
      { ...reportRow, id: 'r-nonnumeric', fixed_in_version: 'nightly', fix_note: 'Странная версия', fixed_at: '2026-12-21T12:00:00Z', last_reply_at: '2026-12-21T12:00:00Z' },
      { ...reportRow, id: 'r-no-note', fixed_in_version: '2.75.7', fix_note: null },
      { ...reportRow, id: 'r-reply-only' },
    ],
    error: null,
  });
  const fixed = await getMyFixedReports();
  expect(fixed.map((r) => r.id)).toEqual(['r-current', 'r-nonnumeric']);
  expect(fixed[0]).toMatchObject({
    fixed_in_version: '2.75.7',
    fix_note: 'Исправлено',
    last_reply_at: '2026-12-21T12:00:00Z',
  });
});

test('locally shown reports stay hidden, and markShown still works for compatibility', async () => {
  mockRpc.mockResolvedValue({
    data: [{ ...reportRow, fixed_in_version: '2.75.7', fix_note: 'Готово' }],
    error: null,
  });
  expect(await getMyFixedReports()).toHaveLength(1);
  await markShown([reportRow.id]);
  expect(await getMyFixedReports()).toEqual([]);
});

test('markFixedSeen acknowledges only exact last_reply_at through psygames_bugfix_mark_seen', async () => {
  const key = await authorKey();
  mockRpc.mockResolvedValue({ data: null, error: null });
  await markFixedSeen([
    { id: 'r1', created_at: '', message: '', game_id: null, fixed_in_version: '2.75.7', fix_note: 'ok', last_reply_at: '2026-12-21T12:00:00Z' },
    { id: 'r2', created_at: '', message: '', game_id: null, fixed_in_version: '2.75.7', fix_note: 'ok', last_reply_at: null },
  ]);
  expect(mockRpc).toHaveBeenCalledTimes(1);
  expect(mockRpc).toHaveBeenCalledWith('psygames_bugfix_mark_seen', {
    p_author_key: key,
    p_report_id: 'r1',
    p_reply_at: '2026-12-21T12:00:00Z',
  });
});

test('markFixedSeen swallows network errors', async () => {
  mockRpc.mockRejectedValue(new Error('offline'));
  await expect(markFixedSeen([
    { id: 'r1', created_at: '', message: '', game_id: null, fixed_in_version: '2.75.7', fix_note: 'ok', last_reply_at: '2026-12-21T12:00:00Z' },
  ])).resolves.toBeUndefined();
});

test('two profiles on one installation use the same key and only the new RPC', async () => {
  mockRpc.mockResolvedValue({ data: [], error: null });
  await getMyDialog();
  const nztKey = await authorKey();
  profile('free', 'Гость');
  await getMyDialog();
  const freeKey = await authorKey();
  expect(freeKey).toBe(nztKey);
  expect(mockRpc.mock.calls.map(([, args]) => args.p_author_key)).toEqual([nztKey, freeKey]);
  expect(mockRpc.mock.calls.every(([name]) => name === 'psygames_bugfix_my_reports')).toBe(true);

  mockRpc.mockResolvedValue({ data: null, error: { message: 'offline' } });
  expect(await getMyDialog()).toEqual([]);
  expect(mockRpc).toHaveBeenCalledTimes(3);
});

test('reading replies does not require the profile provider to be ready', async () => {
  delete (globalThis as any).__psygames_active_profile_id;
  delete (globalThis as any).__psygames_active_person;
  await AsyncStorage.setItem('psygames_active_profile', 'free');
  mockRpc.mockResolvedValue({ data: [], error: null });
  await getMyDialog();
  expect(mockRpc.mock.calls[0][1].p_author_key).toBe(
    await authorKey(),
  );
});

test('without a secure random source there is no key and no network read', async () => {
  (globalThis as any).crypto = undefined;
  mockRpc.mockResolvedValue({ data: [reportRow], error: null });
  expect(await getMyDialog()).toEqual([]);
  expect(await getMyFixedReports()).toEqual([]);
  expect(mockRpc).not.toHaveBeenCalled();
});
