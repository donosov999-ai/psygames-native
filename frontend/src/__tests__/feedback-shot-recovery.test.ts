import AsyncStorage from '@react-native-async-storage/async-storage';
import { flushFeedbackQueue, sendFeedback } from '@/src/services/appFeedback';
import { uploadNativeFeedbackShot } from '@/src/services/nativeFeedbackShot';

const mockInsert = jest.fn().mockResolvedValue({ error: null });
const mockUpload = jest.fn();
const mockAltUpload = jest.fn();
const mockClient = {
  storage: { from: () => ({ upload: mockUpload }) },
  from: () => ({ insert: mockInsert }),
};
const mockAltClient = { storage: { from: () => ({ upload: mockAltUpload }) } };

jest.mock('@/src/services/supabase', () => ({
  getSupabase: () => mockClient,
  altSupabase: () => mockAltClient,
  altBaseName: () => 'relay',
  supabaseNetInfo: () => ({ base: 'direct', how: 'direct' }),
}));
jest.mock('@/src/services/nativeFeedbackShot', () => ({
  uploadNativeFeedbackShot: jest.fn(),
  feedbackUploadId: () => 'a'.repeat(32),
}));
jest.mock('@/src/services/crumbs', () => ({ readCrumbs: async () => [], readConsoleErrors: async () => [] }));

const native = jest.mocked(uploadNativeFeedbackShot);
const shot = new Blob(['shot'], { type: 'image/jpeg' });
const send = () => sendFeedback({ kind: 'bug', message: 'Скриншот при отправке', shot });

beforeEach(async () => {
  await AsyncStorage.clear();
  jest.clearAllMocks();
  native.mockReset();
  mockUpload.mockReset();
  mockAltUpload.mockReset();
});

it('iOS: native acknowledgement attaches the screenshot without WebView upload or duplicate insert', async () => {
  native.mockResolvedValueOnce('ok');
  expect((await send()).ok).toBe(true);
  const [, path] = native.mock.calls[0];
  expect(mockUpload).not.toHaveBeenCalled();
  expect(mockAltUpload).not.toHaveBeenCalled();
  expect(native).toHaveBeenCalledTimes(1);
  expect(mockInsert).toHaveBeenCalledTimes(1);
  expect(mockInsert.mock.calls[0][0]).toMatchObject({ shot_path: path, context: { shot_up: 'ok', shot_transport: 'native' } });
});

it('a lost acknowledgement and exact storage conflict yield one report with the original screenshot', async () => {
  native.mockResolvedValueOnce('timeout').mockResolvedValueOnce('err:KeyAlreadyExists');
  expect((await send()).ok).toBe(true);
  const [, path] = native.mock.calls[0];
  expect(native.mock.calls.map(([route, name]) => [route, name])).toEqual([['direct', path], ['relay', path]]);
  expect(mockUpload).not.toHaveBeenCalled();
  expect(mockAltUpload).not.toHaveBeenCalled();
  expect(mockInsert).toHaveBeenCalledTimes(1);
  expect(mockInsert.mock.calls[0][0]).toMatchObject({
    shot_path: path, context: { shot_up: 'ok-relay-exists', shot_transport: 'native' },
  });
});

it('without the iOS bridge the SDK accepts the structured duplicate code, not the message text', async () => {
  native.mockResolvedValue(null);
  mockUpload.mockResolvedValueOnce({ error: { message: 'Load failed' } });
  mockAltUpload.mockResolvedValueOnce({ error: { statusCode: 'KeyAlreadyExists', message: 'storage conflict' } });
  expect((await send()).ok).toBe(true);
  const [path] = mockUpload.mock.calls[0];
  expect(mockAltUpload.mock.calls[0][0]).toBe(path);
  expect(mockInsert).toHaveBeenCalledTimes(1);
  expect(mockInsert.mock.calls[0][0]).toMatchObject({
    shot_path: path, context: { shot_up: 'ok-relay-exists', shot_transport: 'web' },
  });
});

it.each(['err:http-409', 'timeout'])('does not attach an unconfirmed file (%s)', async (outcome) => {
  native.mockResolvedValueOnce('timeout').mockResolvedValueOnce(outcome);
  expect((await send()).ok).toBe(true);
  expect(mockInsert).toHaveBeenCalledTimes(1);
  expect(mockInsert.mock.calls[0][0]).toMatchObject({
    shot_path: null, context: { shot_up: `timeout → relay:${outcome}` },
  });
});

it('returns the report id and a truthful screenshot outcome', async () => {
  native.mockResolvedValueOnce('ok');
  const result = await send();
  expect(result).toMatchObject({
    ok: true,
    shotSent: true,
    shotLost: false,
    reportId: expect.any(String),
  });
  expect(mockInsert.mock.calls[0][0].id).toBe(result.reportId);
});

it('reports a lost screenshot without turning the whole report into a failure', async () => {
  native.mockResolvedValueOnce('timeout').mockResolvedValueOnce('err:http-409');
  const result = await send();
  expect(result).toMatchObject({ ok: true, shotSent: false, shotLost: true });
});

it('keeps the same report id when an offline report is flushed later', async () => {
  await AsyncStorage.clear();
  mockInsert
    .mockResolvedValueOnce({ error: { message: 'offline' } })
    .mockResolvedValue({ error: null });
  const result = await sendFeedback({ kind: 'bug', message: 'Очередь сохраняет ID', shot: null });
  expect(result.queued).toBe(true);
  expect(await AsyncStorage.getItem('psygames_feedback_queue')).toContain(result.reportId);
  expect(await flushFeedbackQueue()).toBe(1);
  expect(mockInsert.mock.calls[1][0].id).toBe(result.reportId);
  expect(mockInsert.mock.calls[1][0].id).toBe(mockInsert.mock.calls[0][0].id);
});

const duplicatePk = {
  code: '23505',
  message: 'duplicate key value violates unique constraint "app_feedback_pkey"',
};

it('a lost acknowledgement confirmed by app_feedback_pkey duplicate is a delivered report, not a queued one', async () => {
  mockInsert.mockResolvedValueOnce({ error: duplicatePk });
  const result = await sendFeedback({ kind: 'bug', message: 'Таймаут, но дошло', shot: null });
  expect(result).toMatchObject({ ok: true, queued: false });
  expect(await AsyncStorage.getItem('psygames_feedback_queue')).toBeNull();
});

it.each([
  ['without a constraint name', { code: '23505', message: 'duplicate key value' }],
  ['of another constraint', { code: '23505', message: 'duplicate key value violates unique constraint "app_feedback_person_idx"' }],
])('an unconfirmed duplicate (%s) stays queued', async (_label, error) => {
  mockInsert.mockResolvedValueOnce({ error });
  const result = await sendFeedback({ kind: 'bug', message: 'Не подтверждено', shot: null });
  expect(result).toMatchObject({ ok: false, queued: true });
  const raw = await AsyncStorage.getItem('psygames_feedback_queue');
  expect(raw).toContain(result.reportId);
});

it('a queued row confirmed by app_feedback_pkey duplicate counts as sent and leaves an empty queue', async () => {
  mockInsert.mockResolvedValueOnce({ error: { message: 'offline' } });
  const queued = await sendFeedback({ kind: 'bug', message: 'В очередь по таймауту', shot: null });
  expect(queued.queued).toBe(true);
  mockInsert.mockResolvedValue({ error: duplicatePk });
  expect(await flushFeedbackQueue()).toBe(1);
  expect(JSON.parse((await AsyncStorage.getItem('psygames_feedback_queue'))!)).toEqual([]);
});

it('uses verified host platform and build metadata instead of mislabelling Flutter as web', async () => {
  await sendFeedback({
    kind: 'bug', message: 'Нативный контекст', shot: null,
    context: {
      platform: 'flutter-ios', app_version: '2.75.7', build_number: '178',
      install_source: 'testflight', release_channel: 'testflight',
      device_model: 'iPhone 16 Pro', os: 'iOS 26.5',
    },
  });
  expect(mockInsert.mock.calls[0][0]).toMatchObject({
    platform: 'flutter-ios', app_version: '2.75.7',
    context: {
      build_number: '178', install_source: 'testflight',
      release_channel: 'testflight', device_model: 'iPhone 16 Pro', os: 'iOS 26.5',
    },
  });
});
