import assert from 'node:assert/strict';
import test from 'node:test';
import { readFileSync } from 'node:fs';

import { buildSpatialTrail, spatialHubSources } from './sync-spatial-trail.mjs';

const load = path => JSON.parse(readFileSync(new URL(path, import.meta.url), 'utf8'));

test('a new ordinary source board enters the map once without changing existing IDs', () => {
  const modes = load('../assets/puzzles/modes.json');
  const catalogue = load('../assets/levels/spatial-rotation-tasks.json');
  const hub = spatialHubSources();
  const current = load('../assets/levels/spatial-trail.json');
  assert.deepEqual(buildSpatialTrail(modes, catalogue, current, [], hub), current);

  // The added board is fixed and distinct from all retained ordinary boards.
  const sourceBoard = { title: '8x6, no move limit', params: '8x6u', seed: 99701 };
  const slide = modes.Slide.steps;
  const previous = current;
  const fixed = hub.opening;
  slide.push(sourceBoard);
  const next = buildSpatialTrail(modes, catalogue, previous, fixed, hub);
  const id = 'tatham/Slide/8x6u#99701';
  assert.equal(next.length, previous.length + 1);
  assert.deepEqual(next.slice(0, fixed.length).map(task => task.id), fixed);
  assert.equal(next.filter(task => task.id === id).length, 1);
  assert.deepEqual(buildSpatialTrail(modes, catalogue, next, fixed, hub), next);

  slide.splice(0, 0, slide.pop());
  const reordered = buildSpatialTrail(modes, catalogue, next, fixed, hub);
  assert.equal(reordered.find(task => task.id === id).level, 1);
  slide.shift();
  assert.throws(() => buildSpatialTrail(modes, catalogue, next, fixed, hub), /Missing spatial task/);
});

test('appending a fixed rotation task adds exactly one map entry', () => {
  const modes = {};
  const old = [{ id: 'net-01', kind: 'net', level: 5, seed: 'net-one' }];
  const task = { id: 'net-02', kind: 'net', level: 6, seed: 'net-two' };
  const first = buildSpatialTrail(modes, old);
  const next = buildSpatialTrail(modes, [...old, task], first);
  assert.deepEqual(next.map(item => item.id), ['mental-rotation/net-01', 'mental-rotation/net-02']);
  assert.deepEqual(buildSpatialTrail(modes, [...old, task], next), next);
  assert.throws(() => buildSpatialTrail(modes, old, next), /Missing spatial task/);
  assert.throws(() => buildSpatialTrail(modes, [...old, { ...task, rules: 'prism-5-1' }], next), /Changed board/);
  assert.throws(() => buildSpatialTrail(modes, [{ ...old[0], seed: 'replaced' }], first), /Changed board/);
});

test('the full map pins onboarding and cycles through the eight families', () => {
  const sources = spatialHubSources();
  const map = load('../assets/levels/spatial-trail.json');
  const modes = load('../assets/puzzles/modes.json');
  const rotation = load('../assets/levels/spatial-rotation-tasks.json');
  const tatham = Object.values(modes)
    .filter(card => card.hub === '/games/spatial-hub')
    .reduce((count, card) => count + card.steps.length, 0);
  assert.equal(map.length, sources.tasks.length + tatham + rotation.length);
  assert.equal(new Set(map.map(task => task.id)).size, map.length);
  assert.deepEqual(map.slice(0, 12).map(task => task.id), sources.opening);
  const routes = new Set(map.map(task => task.route.replace(/(navigator|trail-making)\?.*/, '$1')));
  assert.equal(routes.size, 27);
  const turns = Map.groupBy(map.slice(12), task => task.round);
  assert.equal(turns.get(1).length, 8);
  const family = (task) => sources.families.findIndex(group => group.includes(task.track.split('/')[0]));
  assert.equal(new Set(turns.get(1).map(family)).size, 8);
  for (let i = 13; i < map.length; i++) {
    assert.notEqual(family(map[i]), family(map[i - 1]), `adjacent levels at ${i + 1}`);
  }
  for (const tasks of turns.values()) {
    assert.ok(tasks.length <= 8);
    assert.ok(tasks.every(task => task.band === tasks[0].band));
  }
});
