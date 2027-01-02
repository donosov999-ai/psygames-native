import { HUB_CONTENTS, NESTED_GAME_OWNERS } from '../constants/hubContents';

/**
 * Решение Дениса 02.01.2027: «Быстрый счёт» и «Трекер объектов» стоят в «Объёме памяти», каждая
 * своей карточкой. Раньше первый был режимом внутри «Корси», второй жил в «Поиске».
 */
const span = '/games/span';

test.each(['/games/quick-count', '/games/object-tracker'])('%s — своя карточка только в «Объёме памяти»', (route) => {
  expect(NESTED_GAME_OWNERS[route]).toBeUndefined();
  const hubs = Object.entries(HUB_CONTENTS).filter(([, cards]) => cards.some((card) => card.route === route));
  expect(hubs.map(([hub]) => hub)).toEqual([span]);
});
