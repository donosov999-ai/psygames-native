import { HUB_CONTENTS, NESTED_GAME_OWNERS, visibleHubCards, установитьХабыИзФайла } from '@/src/constants/hubContents';

const counting = '/games/counting-hub';
const quickCount = '/games/quick-count';

afterEach(() => установитьХабыИзФайла(null));

test('Quick Count belongs to Corsi and an old custom card cannot bring it back into Counting', () => {
  expect(NESTED_GAME_OWNERS[quickCount]).toBe('/games/corsi');
  expect(HUB_CONTENTS[counting].some((card) => card.route === quickCount)).toBe(false);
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
