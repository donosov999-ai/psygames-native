/* psygames-warmup-host-leads-native-steps · VER 2 · 07.10.2026 */
/**
 * МЕЖДУ ДВУМЯ НАТИВНЫМИ ШАГАМИ ПЕРЕХОД ВЕДЁТ ОБОЛОЧКА, А НЕ ВЕБ-МОСТ.
 *
 * Решение Дениса 01.10.2026: «зачем вебом скреплять переходы между двумя упражнениями?
 * это лишний глюк». До этого после нативной партии страница ждала 2 с, уходила на
 * `/warmup-bridge`, отсчитывала 5 с и только потом просила оболочку открыть следующую
 * нативную игру. См. `services/hostWarmup.ts`.
 *
 * Монтируется настоящий WarmupProvider, подменены навигация, профиль, звук, приёмник
 * сессий и сама оболочка (`window.PsyBridge`, `window.__psyHostNativeRoutes`):
 *   · оба шага нативные → веб шлёт `warmupStepDone` с адресом и именем следующего шага
 *     и НЕ уходит на свой мост;
 *   · оболочка ответила `goTo(1)` → учёт на шаге 1, адрес страницы — на нём же;
 *   · следующий шаг — веб-игра → оболочка сначала открывает видимый WebView;
 *   · оболочки нет → прежний путь;
 *   · время зарядки вышло → прежний путь: спросить человека умеет пока только веб-мост.
 *
 * VER 2 (07.10.2026, отчёт 02d98918, 2.56.12): «зарядка не дала перейти от третьего к
 * следующему». Под нативным SDMT веб-копия игры стартовала сама и через 60 с сохранила
 * свою партию — ушли ДВА «шаг готов», оболочка поставила два моста, первый снялся
 * пустым и остановил зарядку. Теперь на шаге оболочки засчитывается только её партия
 * (метит `nativeSessionBridge`), и «готов» за шаг — один.
 */
import React from 'react';
import TestRenderer, { act } from 'react-test-renderer';
import { WarmupProvider, useWarmup } from '@/src/contexts/WarmupContext';

const mockReplace = jest.fn();
const mockPush = jest.fn();
let mockListener: ((s: any) => Promise<void> | void) | null = null;
let mockGate: ((s: any) => boolean) | null = null;

jest.mock('expo-router', () => ({ useRouter: () => ({ replace: mockReplace, push: mockPush, back: jest.fn() }) }));
jest.mock('@/src/contexts/ProfileContext', () => ({ useProfile: () => ({ profile: { id: 'free' } }) }));
jest.mock('@/src/services/feedback', () => ({ fbCorrect: () => {}, fbComplete: () => {} }));
jest.mock('@/src/services/api', () => ({
  setSessionAcceptance: (fn: any) => { mockGate = fn; },
  setSessionListener: (fn: any) => { mockListener = fn ? async (s: any) => { if (mockGate?.(s) !== false) await fn(s); } : null; },
}));
const mockHostIds = new Set<string>();
jest.mock('@/src/services/nativeSessionBridge', () => ({
  isHostSession: (s: any) => !!s?.id && mockHostIds.has(s.id),
}));
jest.mock('@react-native-async-storage/async-storage', () => ({
  getItem: jest.fn(async () => null), setItem: jest.fn(async () => {}), removeItem: jest.fn(async () => {}),
}));

let ctx: any = null;
function Probe({ onCtx }: { onCtx: (c: any) => void }) {
  const c = useWarmup();
  React.useEffect(() => { onCtx(c); });
  return null;
}

const posted: any[] = [];
let нативных = 0;
/** Партия, сыгранная нативно: её `id` помнит приёмник оболочки. */
function нативная(game_type = 'digit_span') {
  const id = `host-${++нативных}`;
  mockHostIds.add(id);
  return { id, game_type, score: 5, time_seconds: 20, errors: 0, details: { warmup_owner: ctx.owner() } };
}
/** Фантом веб-копии игры под нативным экраном: та же игра, но не от оболочки. */
const фантом = (game_type = 'digit_span') => ({ id: `web-${++нативных}`, game_type, score: 0, time_seconds: 60, errors: 0, details: {} });
const w = window as any;

function оболочка(native: string[]) {
  w.PsyBridge = { postMessage: (s: string) => posted.push(JSON.parse(s)) };
  w.__psyHostNativeRoutes = native;
  w.__psyHostLang = 'ru';
}

beforeEach(() => {
  jest.useFakeTimers();
  mockReplace.mockClear();
  mockPush.mockClear();
  mockListener = null;
  ctx = null;
  posted.length = 0;
  delete w.PsyBridge;
  delete w.__psyHostNativeRoutes;
  delete w.__psyHostLang;
  delete w.__psyWorkoutTrailLevels;
});
afterEach(() => { jest.clearAllTimers(); jest.useRealTimers(); });

const ЦИФРЫ = { game_id: 'digit_span', game_route: '/games/digit-span', est_duration_sec: 60 };
const ШУЛЬТЕ = { game_id: 'schulte_table', game_route: '/games/schulte', est_duration_sec: 60 };
const ВЕБ = { game_id: 'tetris', game_route: '/games/tetris', est_duration_sec: 60 };

async function партия(steps: object[], durationMin = 5) {
  await act(async () => { TestRenderer.create(<WarmupProvider><Probe onCtx={(c) => { ctx = c; }} /></WarmupProvider>); });
  const набор = {
    duration_min: durationMin, weekday: 1, weekday_name: 'пн', track: 'training', track_label: '', slot: 'morning',
    steps, est_total_sec: 120,
  };
  await act(async () => { ctx.startPlaylist(набор); });
  mockReplace.mockClear();
  await act(async () => { await mockListener!(нативная()); });
  await act(async () => { jest.advanceTimersByTime(4000); });
  await act(async () => { jest.advanceTimersByTime(10); });
}

const наМост = () => mockReplace.mock.calls.some((c) => c[0] === '/warmup-bridge');

it('Flutter night shortcut starts the same night playlist without a launcher or replacing the parent route', async () => {
  let renderer!: TestRenderer.ReactTestRenderer;
  await act(async () => {
    renderer = TestRenderer.create(<WarmupProvider><Probe onCtx={(c) => { ctx = c; }} /></WarmupProvider>);
  });
  try {
    await act(async () => {
      expect(w.__psyWarmupHost.startNight(10)).toBe(true);
      expect(w.__psyWarmupHost.startNight(15)).toBe(false);
    });
    expect(ctx.meta.slot).toBe('night');
    expect(ctx.meta.track).toBe('rest');
    expect(ctx.sessionTag).toBe('manual');
    expect(ctx.attemptOwner.step_idx).toBe(0);
    expect(mockReplace).not.toHaveBeenCalled();
    expect(mockPush).toHaveBeenCalledTimes(1);
    expect(mockPush).toHaveBeenCalledWith({
      pathname: ctx.currentStep.game_route,
      params: expect.objectContaining({ wu: '1', calm: '1', wuRun: ctx.warmupId, wuStep: '0' }),
    });
    expect(mockPush.mock.calls[0][0].params.progress).toBeUndefined();
  } finally {
    await act(async () => renderer.unmount());
  }
});

it('🔴 оба шага нативные — веб шлёт оболочке warmupStepDone и НЕ уходит на свой мост', async () => {
  оболочка(['/games/digit-span', '/games/schulte']);
  await партия([ЦИФРЫ, ШУЛЬТЕ]);

  expect(наМост()).toBe(false);
  expect(posted).toHaveLength(1);
  expect(posted[0]).toMatchObject({ op: 'warmupStepDone', fromIdx: 0, total: 2, evening: false, afterNext: null });
  expect(posted[0].next.url).toMatch(/^\/games\/schulte\?.*wu=1/);
  expect(posted[0].next.title).toBeTruthy();
  expect(posted[0].next.title).not.toBe('schulte_table');   // имя, а не id
  expect(ctx.results).toHaveLength(1);                  // партия засчитана
  expect(ctx.currentIdx).toBe(0);                        // шаг двигает оболочка, не веб
});

it('оболочка ответила goTo(1) — учёт на шаге 1, страница на том же шаге', async () => {
  оболочка(['/games/digit-span', '/games/schulte']);
  await партия([ЦИФРЫ, ШУЛЬТЕ]);
  await act(async () => { w.__psyWarmupHost.goTo(1, ctx.owner()); });
  await act(async () => { jest.advanceTimersByTime(10); });

  expect(ctx.currentIdx).toBe(1);
  expect(mockReplace).toHaveBeenCalledWith(expect.objectContaining({ pathname: '/games/schulte' }));
  expect(наМост()).toBe(false);
});

it('оболочка не взялась — advance ведёт прежним веб-путём', async () => {
  оболочка(['/games/digit-span', '/games/schulte']);
  await партия([ЦИФРЫ, ШУЛЬТЕ]);
  await act(async () => { w.__psyWarmupHost.advance(0, ctx.owner()); });
  await act(async () => { jest.advanceTimersByTime(10); });
  expect(наМост()).toBe(true);
});

it('следующий шаг — веб-игра: оболочка передаёт переход видимому веб-мосту', async () => {
  оболочка(['/games/digit-span']);
  await партия([ЦИФРЫ, ВЕБ]);
  expect(posted).toEqual([expect.objectContaining({ op: 'warmupStepDone', viaWeb: true, fromIdx: 0 })]);
  expect(наМост()).toBe(false);
  await act(async () => { w.__psyWarmupHost.advance(0, ctx.owner()); jest.advanceTimersByTime(10); });
  expect(наМост()).toBe(true);
});

it('оболочки нет — прежний путь через мост', async () => {
  await партия([ЦИФРЫ, ШУЛЬТЕ]);
  expect(posted).toHaveLength(0);
  expect(наМост()).toBe(true);
});

it('время зарядки вышло — прежний путь: спросить человека умеет пока веб-мост', async () => {
  оболочка(['/games/digit-span', '/games/schulte']);
  const now = Date.now();
  const spy = jest.spyOn(Date, 'now');
  spy.mockReturnValue(now);
  await act(async () => { TestRenderer.create(<WarmupProvider><Probe onCtx={(c) => { ctx = c; }} /></WarmupProvider>); });
  await act(async () => {
    ctx.startPlaylist({ duration_min: 1, weekday: 1, weekday_name: 'пн', track: 'training', track_label: '', slot: 'morning', steps: [ЦИФРЫ, ШУЛЬТЕ], est_total_sec: 120 });
  });
  mockReplace.mockClear();
  spy.mockReturnValue(now + 2 * 60_000);   // прошло две минуты при обещанной одной
  await act(async () => { await mockListener!(нативная()); });
  await act(async () => { jest.advanceTimersByTime(4000); });
  await act(async () => { jest.advanceTimersByTime(10); });
  spy.mockRestore();
  expect(posted).toEqual([expect.objectContaining({ op: 'warmupStepDone', viaWeb: true, fromIdx: 0 })]);
  expect(наМост()).toBe(false);
  await act(async () => { w.__psyWarmupHost.advance(0, ctx.owner()); jest.advanceTimersByTime(10); });
  expect(наМост()).toBe(true);
});

it('🔴 полоска нативного шага: info() — номер, всего, имя; skip() — как веб-⏭', async () => {
  оболочка(['/games/digit-span', '/games/schulte']);
  await act(async () => { TestRenderer.create(<WarmupProvider><Probe onCtx={(c) => { ctx = c; }} /></WarmupProvider>); });
  await act(async () => {
    ctx.startPlaylist({ duration_min: 5, weekday: 1, weekday_name: 'пн', track: 'training', track_label: '', slot: 'morning', steps: [ЦИФРЫ, ШУЛЬТЕ], est_total_sec: 120 });
  });
  const i = w.__psyWarmupHost.info();
  expect(i).toMatchObject({ active: true, idx: 0, total: 2, evening: false });
  expect(i.title).toBeTruthy();
  expect(i.title).not.toBe('digit_span');
  mockReplace.mockClear();
  await act(async () => { w.__psyWarmupHost.skip(ctx.owner()); });
  await act(async () => { jest.advanceTimersByTime(10); });
  expect(ctx.currentIdx).toBe(1);
  expect(наМост()).toBe(true);   // веб-⏭ ведёт на мост с «Пропущено» — нативный ⏭ туда же
});

it('🔴 веб-копия игры под нативным экраном сохранилась сама — шаг не засчитан, «готов» не ушёл', async () => {
  оболочка(['/games/digit-span', '/games/schulte']);
  await act(async () => { TestRenderer.create(<WarmupProvider><Probe onCtx={(c) => { ctx = c; }} /></WarmupProvider>); });
  await act(async () => {
    ctx.startPlaylist({ duration_min: 5, weekday: 1, weekday_name: 'пн', track: 'training', track_label: '', slot: 'morning', steps: [ЦИФРЫ, ШУЛЬТЕ], est_total_sec: 120 });
  });
  await act(async () => { await mockListener!(фантом()); });
  await act(async () => { jest.advanceTimersByTime(4000); });
  expect(posted).toHaveLength(0);
  expect(ctx.results).toHaveLength(0);
  expect(наМост()).toBe(false);
  // А нативная партия того же шага — засчитана, переход ведёт оболочка.
  await act(async () => { await mockListener!(нативная()); });
  await act(async () => { jest.advanceTimersByTime(4000); });
  expect(posted).toHaveLength(1);
  expect(ctx.results).toHaveLength(1);
});

it('🔴 отчёт 02d98918: фантом и нативная партия одного шага (плюс повтор) — «готов» ровно один, на главную не уходим', async () => {
  оболочка(['/games/digit-span', '/games/schulte']);
  await act(async () => { TestRenderer.create(<WarmupProvider><Probe onCtx={(c) => { ctx = c; }} /></WarmupProvider>); });
  await act(async () => {
    ctx.startPlaylist({ duration_min: 5, weekday: 1, weekday_name: 'пн', track: 'training', track_label: '', slot: 'morning', steps: [ЦИФРЫ, ШУЛЬТЕ], est_total_sec: 120 });
  });
  mockReplace.mockClear();
  await act(async () => {
    await mockListener!(нативная());
    await mockListener!(фантом());
    await mockListener!(нативная());
  });
  await act(async () => { jest.advanceTimersByTime(4000); });
  expect(posted.filter((m) => m.op === 'warmupStepDone')).toHaveLength(1);
  expect(posted[0]).toMatchObject({ op: 'warmupStepDone', fromIdx: 0 });
  expect(mockReplace).not.toHaveBeenCalledWith('/');
  expect(наМост()).toBe(false);
  // Оболочка ответила goTo(1) — зарядка идёт дальше, а не стоит.
  await act(async () => { w.__psyWarmupHost.goTo(1, ctx.owner()); });
  await act(async () => { jest.advanceTimersByTime(10); });
  expect(ctx.currentIdx).toBe(1);
  expect(ctx.active).toBe(true);
});

it('🔴 08.10 Денис: ПОСЛЕДНИЙ шаг нативный — конец ведёт оболочка: «последний готов» ей, свой таймер не ставим', async () => {
  оболочка(['/games/digit-span', '/games/schulte']);
  await партия([ЦИФРЫ, ШУЛЬТЕ]);                         // шаг 0 сыгран, «готов» ушёл оболочке
  await act(async () => { w.__psyWarmupHost.goTo(1, ctx.owner()); });  // оболочка открыла последний шаг
  await act(async () => { jest.advanceTimersByTime(10); });
  mockReplace.mockClear();
  posted.length = 0;
  await act(async () => { await mockListener!(нативная('schulte_table')); });
  await act(async () => { jest.advanceTimersByTime(4000); });
  expect(ctx.results).toHaveLength(2);
  expect(posted).toEqual([{ op: 'warmupLastStepDone', fromIdx: 1, total: 2, evening: false, owner: ctx.owner() }]);
  // Сам на итог не уходит: под нативной игрой таймер страницы на iPhone не наступает.
  expect(mockReplace).not.toHaveBeenCalledWith('/warmup-complete');
  // Оболочка сняла игру и позвала advance — страница уходит на итог.
  await act(async () => { w.__psyWarmupHost.advance(1, ctx.owner()); });
  await act(async () => { jest.advanceTimersByTime(10); });
  expect(mockReplace).toHaveBeenCalledWith('/warmup-complete');
});

it('последний шаг, оболочки нет — прежний путь: страница сама уходит на итог', async () => {
  await партия([ЦИФРЫ]);                                 // один шаг: он же последний
  expect(posted).toHaveLength(0);
  expect(mockReplace).toHaveBeenCalledWith('/warmup-complete');
});

it('последний шаг — веб-игра: оболочке ничего, страница сама уходит на итог', async () => {
  оболочка(['/games/digit-span']);
  await партия([ЦИФРЫ, ВЕБ]);                            // шаг 0 нативный, дальше веб — мост веба
  await act(async () => { w.__psyWarmupHost.advance(0, ctx.owner()); jest.advanceTimersByTime(10); });
  mockReplace.mockClear();
  posted.length = 0;
  await act(async () => { await mockListener!({ id: 'web-last', game_type: 'tetris', score: 3, time_seconds: 30, errors: 0, details: { warmup_owner: ctx.owner() } }); });
  await act(async () => { jest.advanceTimersByTime(4000); });
  await act(async () => { jest.advanceTimersByTime(10); });
  expect(posted).toHaveLength(0);
  expect(mockReplace).toHaveBeenCalledWith('/warmup-complete');
});

it('native daytime trail results use one owned transition after the game result', async () => {
  оболочка(['/games/schulte', '/games/flanker', '/games/eye-gym']);
  w.__psyWorkoutTrailLevels = true;
  let renderer!: TestRenderer.ReactTestRenderer;
  await act(async () => {
    renderer = TestRenderer.create(<WarmupProvider><Probe onCtx={c => { ctx = c; }} /></WarmupProvider>);
  });
  await act(async () => { ctx.startDay(5); });
  const step = ctx.currentStep;
  expect(w.__psyWarmupHost.info().url).toContain('workoutTrail=1');
  const report = нативная(step.game_id);
  const earned = { ...report, details: { ...report.details, workout_trail_played: true } };
  await act(async () => { await mockListener!(earned); await mockListener!(earned); });
  expect(ctx.results).toHaveLength(1);
  expect(posted.filter(event => event.op === 'warmupStepDone'))
    .toEqual([expect.objectContaining({ trailResultShown: true, owner: ctx.owner() })]);
  await act(async () => { renderer.unmount(); });
});
