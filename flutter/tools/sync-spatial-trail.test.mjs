import assert from 'node:assert/strict';
import test from 'node:test';
import { readFileSync } from 'node:fs';

import { buildSpatialTrail } from './sync-spatial-trail.mjs';

const load = path => JSON.parse(readFileSync(new URL(path, import.meta.url), 'utf8'));

test('a new ordinary source board enters the map once without changing existing IDs', () => {
  const modes = load('../assets/puzzles/modes.json');
  const catalogue = load('../assets/levels/spatial-rotation-tasks.json');
  const current = load('../assets/levels/spatial-trail.json');
  assert.deepEqual(buildSpatialTrail(modes, catalogue, current), current);

  // The added board is fixed and distinct from all retained ordinary boards.
  const sourceBoard = { title: '8x6, no move limit', params: '8x6u', seed: 99701 };
  const slide = modes.Slide.steps;
  const previous = buildSpatialTrail(modes, catalogue);
  const fixed = previous.slice(0, 3).map(task => task.id);
  slide.push(sourceBoard);
  const next = buildSpatialTrail(modes, catalogue, previous, fixed);
  const id = 'tatham/Slide/8x6u#99701';
  assert.equal(next.length, previous.length + 1);
  assert.deepEqual(next.slice(0, 3).map(task => task.id), fixed);
  assert.equal(next.filter(task => task.id === id).length, 1);
  assert.deepEqual(buildSpatialTrail(modes, catalogue, next, fixed), next);

  slide.splice(0, 0, slide.pop());
  const reordered = buildSpatialTrail(modes, catalogue, next, fixed);
  assert.equal(reordered.find(task => task.id === id).level, 1);
  slide.shift();
  assert.throws(() => buildSpatialTrail(modes, catalogue, next), /Missing spatial task/);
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
