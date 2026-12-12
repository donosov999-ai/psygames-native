import { GAMES } from '@/src/constants/games';
import { HUB_CONTENTS, visibleHubCards, установитьХабыИзФайла } from '@/src/constants/hubContents';
import playlists from '@/src/constants/defaultPlaylists.json';

const targets = '/games/targets';
const memory = '/games/span';
const attention = '/games/attention-conflict';
const visible = (hub: string) => visibleHubCards(hub, new Set([targets]), (key) => key)
  .filter(({ route }) => route === targets);

afterEach(() => установитьХабыИзФайла(null));

test('Targets has one factory owner without changing its game or skill key', () => {
  expect(Object.keys(HUB_CONTENTS).filter((hub) => HUB_CONTENTS[hub].some(({ route }) => route === targets)))
    .toEqual([memory]);
  expect(GAMES.find(({ id }) => id === 'targets')).toMatchObject({
    route: targets, skillKey: 'skillReaction', category: 'action', hideFromMenu: true, mergedInto: 'span_group',
  });
  for (const profile of Object.values(playlists.профили)) {
    expect(Object.entries(profile.хабы).filter(([hub, cards]) => hub !== memory && cards.some(
      (entry) => (typeof entry === 'string' ? entry : entry.маршрут) === targets,
    ))).toEqual([]);
  }
});

test('an old imported playlist cannot bring back the former hub card', () => {
  установитьХабыИзФайла({
    [attention]: [{ маршрут: targets, имя: 'targets', описание: 'targetsDesc' }],
    [memory]: [targets, targets],
  });
  expect(visible(attention)).toHaveLength(0);
  expect(visible(memory)).toHaveLength(1);
});
