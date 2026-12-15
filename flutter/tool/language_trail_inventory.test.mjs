import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { languageTrailInventory } from './language_trail_inventory.mjs';

const read = path => JSON.parse(readFileSync(new URL(path, import.meta.url), 'utf8'));
const source = () => read('../assets/vocab/language-trail-levels.json');
const vocabulary = read('../assets/vocab/translation-vocab.json');
const map = read('../assets/levels/language-trail.json');

test('checked-in exercises match every validated candidate', () => {
  assert.deepEqual(new Set(languageTrailInventory(source(), vocabulary).map(row => JSON.stringify(row))),
    new Set(map.stages.map(row => JSON.stringify(row))));
});

test('new playable word wheel is exposed to the shared generator once', () => {
  const bank = source();
  bank.modes.anagrams.push({
    id: 'market-extra-labels', block: 1, order: 25,
    words: ['apple', 'juice', 'cheese'],
  });
  const result = languageTrailInventory(bank, vocabulary);
  const added = 'anagrams/regular/market-extra-labels';
  assert.equal(result.length, map.stages.length + 1);
  assert.equal(result.filter(stage => stage.key === added).length, 1);
});

test('duplicating a key or providing unknown vocabulary fails', () => {
  const duplicate = source();
  duplicate.modes.cloze.push(duplicate.modes.cloze[0]);
  assert.throws(() => languageTrailInventory(duplicate, vocabulary), /Duplicate or invalid level/);
  const invalid = source();
  invalid.modes.anagrams[0].words.push('not_in_the_bundled_dictionary');
  assert.throws(() => languageTrailInventory(invalid, vocabulary), /Missing or duplicate vocabulary/);
});
