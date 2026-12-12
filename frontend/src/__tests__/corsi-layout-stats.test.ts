import { statsOfSessions, type GameSession } from '@/src/services/api';
import { areaBreakdown } from '@/src/services/analytics';
import { sessionStatsType, statsCatalogType } from '@/src/services/sessionStatsType';
import { buildTrainingHistory, entryLevel, taskKey } from '@/src/services/trainingHistory';

const classic: GameSession = {
  id: 'legacy', game_type: 'corsi', mode: 'L2', difficulty: 'forward',
  score: 300, time_seconds: 45, errors: 2, timestamp: '2026-12-10T12:00:00Z',
  details: { level: 2, span: 4 },
};
const grid: GameSession = {
  ...classic, id: 'grid', score: 800, time_seconds: 12, timestamp: '2026-12-11T12:00:00Z',
  details: { layout: 'grid', grid_level: 2, span: 7 },
};

test('classic keeps legacy results, grid is a distinct comparison without changing the saved game', () => {
  expect(sessionStatsType(classic)).toBe('corsi');
  expect(sessionStatsType(grid)).toBe('corsi_grid');
  expect(statsCatalogType(sessionStatsType(grid))).toBe('corsi');
  expect(grid.game_type).toBe('corsi');
  const all = [classic, grid];
  const a = statsOfSessions('corsi', all);
  const b = statsOfSessions('corsi_grid', all);
  expect([a.total_sessions, a.total_score, a.best_results[0]?.id]).toEqual([1, 300, 'legacy']);
  expect([b.total_sessions, b.total_score, b.best_results[0]?.id]).toEqual([1, 800, 'grid']);
  expect(areaBreakdown(all, (id) => id === 'corsi' ? 'memory' : undefined,
    Date.parse('2026-12-12T12:00:00Z'))[0]?.sessions).toBe(2);
});

test('history labels the grid level and never compares layouts even with matching launch labels', () => {
  expect(entryLevel(grid)).toBe(2);
  expect(taskKey(grid)).not.toBe(taskKey(classic));
  const history = buildTrainingHistory([classic, grid]).flatMap((day) => day.entries);
  expect(history.find((e) => e.gameType === 'corsi_grid')).toMatchObject({ level: 2, prev: null, verdict: null });
});
