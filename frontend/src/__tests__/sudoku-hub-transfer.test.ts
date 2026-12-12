import { HUB_CONTENTS, visibleHubCards, установитьХабыИзФайла } from '@/src/constants/hubContents';
import playlists from '@/src/constants/defaultPlaylists.json';
import movedOwners from '@/src/constants/movedPuzzleHubs.json';

const sudoku = '/games/sudoku-hub';
const counting = '/games/counting-hub';
const moved = Object.entries(movedOwners).filter(([, owner]) => owner === sudoku).map(([route]) => route);
const routes = (hub: string) => visibleHubCards(hub, new Set(['/games/puzzles']), (key) => key).map((card) => card.route);
const address = (card: string | { маршрут: string }) => typeof card === 'string' ? card : card.маршрут;

afterEach(() => установитьХабыИзФайла(null));

test('all eight puzzles have one factory and profile home; Mines and Guess stay in Counting', () => {
  expect(moved).toHaveLength(8);
  for (const route of moved) {
    expect(Object.keys(HUB_CONTENTS).filter((hub) => HUB_CONTENTS[hub].some((c) => c.route === route))).toEqual([sudoku]);
    for (const profile of Object.values(playlists.профили)) {
      const hubs = Object.entries(profile.хабы).flatMap(([hub, cards]) =>
        cards.filter((card) => address(card) === route).map(() => hub),
      );
      expect(hubs).toEqual([sudoku]);
    }
  }
  expect(routes(counting)).toEqual(expect.arrayContaining(['/games/puzzles?mode=Mines', '/games/puzzles?mode=Guess']));
});

test('a playlist exported before the move cannot put the puzzles back into the old hub', () => {
  const oldRoute = '/games/puzzles?mode=Tents';
  установитьХабыИзФайла({
    [counting]: [{ маршрут: oldRoute, имя: 'puzzlesTents', описание: 'puzzlesTentsDesc' }, ...moved.slice(1)],
    [sudoku]: [],
  });
  expect(routes(counting).filter((route) => moved.includes(route))).toEqual([]);
  expect(routes(sudoku).filter((route) => moved.includes(route))).toEqual(moved);
});
