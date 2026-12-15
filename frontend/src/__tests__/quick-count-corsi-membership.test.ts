import { HUB_CONTENTS, NESTED_GAME_OWNERS, visibleHubCards, установитьХабыИзФайла } from '@/src/constants/hubContents';
import { GAMES, visibleInCatalog } from '@/src/constants/games';
import { getTodayChallenge } from '@/src/services/daily-challenge';

const counting = '/games/counting-hub';
const quickCount = '/games/quick-count';
const memory = '/games/span';

afterEach(() => установитьХабыИзФайла(null));

test('Quick Count belongs only to Memory and an old card cannot bring it back into Counting', () => {
  expect(NESTED_GAME_OWNERS[quickCount]).toBeUndefined();
  expect(HUB_CONTENTS[counting].some((card) => card.route === quickCount)).toBe(false);
  expect(HUB_CONTENTS[memory].filter((card) => card.route === quickCount)).toHaveLength(1);
  установитьХабыИзФайла({
    [counting]: [
      { маршрут: quickCount, имя: 'quickCount' },
      '/games/pattern',
    ],
  });
  const cards = visibleHubCards(counting, new Set([quickCount, '/games/pattern']), (key) => key);
  expect(cards.map((card) => card.route)).toContain('/games/pattern');
  expect(cards.map((card) => card.route)).not.toContain(quickCount);
});

test('Quick Count is absent from the top catalog without changing the existing daily rotation', () => {
  expect(visibleInCatalog(GAMES, 'free').some((card) => card.route === quickCount)).toBe(false);
  expect(getTodayChallenge(new Date(2026, 9, 8)).game.id).toBe('tower_london');
});
