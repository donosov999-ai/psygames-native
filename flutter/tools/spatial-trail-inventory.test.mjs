import assert from 'node:assert/strict';
import test from 'node:test';
import { readFileSync } from 'node:fs';

import { spatialTrailInventory, spatialHubSources } from './spatial-trail-inventory.mjs';

const load = path => JSON.parse(readFileSync(new URL(path, import.meta.url), 'utf8'));
const modes = () => load('../assets/puzzles/modes.json');
const rotation = () => load('../assets/levels/spatial-rotation-tasks.json');

test('inventory contains every published ID and the twelve stable opening tasks', () => {
  const source = spatialTrailInventory(modes(), rotation(), spatialHubSources());
  const map = load('../assets/levels/spatial-trail.json');
  const tasks = source.queues.flat();
  assert.deepEqual(new Set(tasks.map(task => task.id)), new Set(map.map(task => task.id)));
  assert.equal(tasks.length, map.length);
  assert.deepEqual(source.opening, map.slice(0, 12).map(task => task.id));
});

test('a new ordinary board has a stable, seed-specific ID', () => {
  const input = modes();
  input.Slide.steps.push({title: '8x6, no move limit', params: '8x6u', seed: 99701});
  const inventory = spatialTrailInventory(input, rotation(), spatialHubSources());
  const tasks = inventory.queues.flat();
  assert.equal(tasks.filter(task => task.id === 'tatham/Slide/8x6u#99701').length, 1);
});

test('duplicate IDs and invalid rotation rules fail before ordering', () => {
  const duplicated = rotation();
  duplicated.push(duplicated[0]);
  assert.throws(() => spatialTrailInventory(modes(), duplicated, spatialHubSources()), /Duplicate spatial task/);
  const invalid = rotation();
  invalid[0].rules = 'unknown';
  assert.throws(() => spatialTrailInventory(modes(), invalid, spatialHubSources()), /Invalid rotation rules/);
});
