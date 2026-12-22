import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { archiveJson, archiveFromSource, validateRecentReleaseNotes } from './embed-whats-new.mjs';

test('standalone generator reproduces every byte of the bundled full archive', () => {
  const source = readFileSync(new URL('../../frontend/src/constants/whatsNew.ts', import.meta.url), 'utf8');
  const output = readFileSync(new URL('../assets/whats_new.json', import.meta.url), 'utf8');
  assert.equal(archiveJson(source), output);
  assert.ok(Buffer.byteLength(output) > 50 * 1024);
});

test('quotes, brackets, multiline notes and duplicate versions retain order/content', () => {
  const source = `export const WHATS_NEW: WhatsNewEntry[] = [
    {version: 'x', date: 'date', ru: ['[test] \\'quote\\''], en: ['line\\nline']},
    {version: 'x', date: 'next', ru: [], en: ['last']},
  ];`;
  const data = JSON.parse(JSON.stringify(archiveFromSource(source)));
  assert.deepEqual(data.entries, [
    {version: 'x', date: 'date', ru: ["[test] 'quote'"], en: ['line\nline']},
    {version: 'x', date: 'next', ru: [], en: ['last']},
  ]);
});

test('nonliteral/empty/malformed archives fail instead of silently truncating', () => {
  for (const literal of ['[]', '[{version: 1, date: "x", ru: [], en: []}]', '[{version: "1", date: "x", ru: [], en: [null]}]']) {
    assert.throws(() => archiveFromSource(`export const WHATS_NEW: WhatsNewEntry[] = ${literal};`));
  }
  assert.throws(() => archiveFromSource('export const WHATS_NEW = getArchive();'));
});

test('three recent notes accept readable copy and reject misordered/internal copy', () => {
  const entry = (version, date) => ({
    version, date, ru: ['Кошки открываются прямо из Судоку.'],
    en: ['Open Cats directly from Sudoku.'],
  });
  const a = entry('2.75.10', '2026-12-21');
  const b = entry('2.75.9', '2026-12-21');
  const c = entry('2.75.8', '2026-12-20');
  const historical = { version: 'legacy', date: '', ru: [], en: [] };
  assert.doesNotThrow(() => validateRecentReleaseNotes([a, b, c, historical]));
  assert.throws(() => validateRecentReleaseNotes([b, a, c]), /newest first/);
  assert.throws(() => validateRecentReleaseNotes([a, b, b]), /duplicate version/);
  assert.throws(() => validateRecentReleaseNotes([a, b]), /three recent/);
  assert.throws(() => validateRecentReleaseNotes([a, b, {...c, date: '2026-02-31'}]), /valid release version and date/);
  assert.throws(() => validateRecentReleaseNotes([a, b, {...c, en: []}]), /1–4/);
  assert.throws(() => validateRecentReleaseNotes([a, b, {...c, en: ['Bug fixes and improvements.']}]), /visible change/);
  assert.throws(() => validateRecentReleaseNotes([a, b, {...c, en: ['PR #518 brought it.']}]), /technical IDs/);
  assert.throws(() => validateRecentReleaseNotes([a, b, {...c, ru: ['я'.repeat(201)]}]), /200 characters/);
});
