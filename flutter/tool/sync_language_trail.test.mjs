import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { buildLanguageTrail } from './sync_language_trail.mjs';

const read = path => JSON.parse(readFileSync(new URL(path, import.meta.url), 'utf8'));
const source = () => read('../assets/vocab/language-trail-levels.json');
const vocabulary = read('../assets/vocab/translation-vocab.json');
const map = read('../assets/levels/language-trail.json');

test('checked-in map exactly matches the exercises', () => {
  assert.deepEqual(buildLanguageTrail(source(), vocabulary, map), map);
});

test('one new playable word wheel appears once, between existing levels', () => {
  const bank = source();
  bank.modes.anagrams.push({
    id: 'market-extra-labels', block: 1, order: 25,
    words: ['apple', 'juice', 'cheese'],
  });
  const result = buildLanguageTrail(bank, vocabulary, map);
  const added = 'anagrams/regular/market-extra-labels';
  assert.equal(result.stages.length, map.stages.length + 1);
  assert.equal(result.stages.filter(stage => stage.key === added).length, 1);
  assert.equal(result.stages[2].key, added);
  assert.deepEqual(result.stages.filter(stage => stage.key !== added), map.stages);
  assert.deepEqual(buildLanguageTrail(bank, vocabulary, result), result);
});

test('removing a mapped level or duplicating a key fails', () => {
  const removed = source();
  removed.modes.anagrams.pop();
  assert.throws(() => buildLanguageTrail(removed, vocabulary, map), /Missing previously mapped level/);
  const duplicate = source();
  duplicate.modes.cloze.push(duplicate.modes.cloze[0]);
  assert.throws(() => buildLanguageTrail(duplicate, vocabulary, map), /Duplicate or invalid level/);
});
