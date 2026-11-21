import assert from 'node:assert/strict';
import test from 'node:test';
import {validateDraft} from './check-word-bank-draft.mjs';

const card = {
  en: 'actor', ru: 'актёр', es: 'actor', pt: 'ator', de: 'Schauspieler',
  zh: '演员', hi: 'अभिनेता', fr: 'acteur', it: 'attore', ja: '俳優',
  ko: '배우', ar: 'ممثل',
};
const input = {
  backlog: [{en: 'actor', source_row: '108'}, {en: 'abide', source_row: '1000'}],
  existing: [{en: 'to eat'}],
  draft: [card],
  review: [{en: 'abide', source_row: '1000', reason: 'polysemy', suggestion: 'abide by the rules'}],
};

test('accepts complete coverage and flags same-spelling loanwords for review', () => {
  const result = validateDraft(input);
  assert.deepEqual(result.errors, []);
  assert.deepEqual(result.missing, []);
  assert.deepEqual(result.sameSpelling, [{en: 'actor', lang: 'es'}]);
});

test('rejects duplicate, incomplete, unaccounted-for and copied entries', () => {
  const draft = [
    {...card, ru: 'actor', hi: ''},
    {...card, en: 'ACTOR'},
    {...card, en: 'eat'},
  ];
  const result = validateDraft({...input, draft, review: []});
  for (const message of ['lacks ru script', 'invalid hi', 'more than once', 'already exists', 'unaccounted for']) {
    assert.ok(result.errors.some((error) => error.includes(message)), message);
  }
});

test('partial batches report uncovered words without falsely marking them invalid', () => {
  const result = validateDraft({...input, review: [], partial: true});
  assert.deepEqual(result.errors, []);
  assert.deepEqual(result.missing, ['abide']);
});
