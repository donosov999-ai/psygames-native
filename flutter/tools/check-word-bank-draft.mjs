// Read-only gate: node flutter/tools/check-word-bank-draft.mjs OUTPUT_DIR [--partial]
import {readFileSync} from 'node:fs';
import {join, resolve} from 'node:path';
import {pathToFileURL} from 'node:url';

const languages = ['en', 'ru', 'es', 'pt', 'de', 'zh', 'hi', 'fr', 'it', 'ja', 'ko', 'ar'];
const scripts = {
  ru: /\p{Script=Cyrillic}/u,
  zh: /\p{Script=Han}/u,
  hi: /\p{Script=Devanagari}/u,
  ja: /[\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}]/u,
  ko: /\p{Script=Hangul}/u,
  ar: /\p{Script=Arabic}/u,
};
const wordId = (value) => String(value ?? '').trim().toLowerCase().replace(/^to\s+/u, '');

function tsv(raw, headers) {
  const [header, ...rows] = raw.replace(/^\uFEFF/u, '').trimEnd().split(/\r?\n/u);
  if (header !== headers.join('\t')) throw new Error('Invalid TSV header: ' + header);
  return rows.map((row, i) => {
    const cells = row.split('\t');
    if (cells.length !== headers.length) throw new Error('Invalid TSV at line ' + (i + 2));
    return Object.fromEntries(headers.map((header, j) => [header, cells[j]]));
  });
}

export function validateDraft({backlog, existing, draft, review, partial = false}) {
  if (!Array.isArray(draft)) throw new Error('draft.json must contain an array');
  const expected = new Map(backlog.map((row) => [wordId(row.en), row.source_row]));
  if (expected.has('') || expected.size !== backlog.length) throw new Error('Backlog IDs must be nonempty and unique');
  const occupied = new Set(existing.map((row) => wordId(row.en)));
  const seen = new Set();
  const errors = [];
  const sameSpelling = [];
  const account = (word, file) => {
    const id = wordId(word);
    const label = file + ': ' + (word || '(missing en)');
    if (!expected.has(id)) errors.push(label + ' is outside the backlog');
    if (occupied.has(id)) errors.push(label + ' already exists in the bank');
    if (seen.has(id)) errors.push(label + ' appears more than once across the outputs');
    seen.add(id);
    return {id, label};
  };
  for (const row of draft) {
    const {id, label} = account(row?.en, 'draft');
    if (!row || typeof row !== 'object' || Object.keys(row).length !== languages.length) {
      errors.push(label + ' must have exactly 12 language fields');
    }
    if (typeof row?.en !== 'string' || row.en.toLowerCase() !== id) {
      errors.push(label + ' must preserve the source spelling (case may change)');
    }
    for (const lang of languages) {
      const value = row?.[lang];
      if (typeof value !== 'string' || !value.trim() || value !== value.trim() ||
          value !== value.normalize('NFC') || /[\p{Cc}\uFFFD]/u.test(value)) {
        errors.push(label + ' has an invalid ' + lang + ' translation');
        continue;
      }
      if (scripts[lang] && !scripts[lang].test(value)) errors.push(label + ' lacks ' + lang + ' script');
      if (lang !== 'en' && value.toLowerCase() === id) sameSpelling.push({en: row.en, lang});
    }
  }
  for (const row of review) {
    const {id, label} = account(row.en, 'review');
    if (expected.has(id) && String(row.source_row) !== String(expected.get(id))) {
      errors.push(label + ' source_row does not match the backlog');
    }
    if (!row.reason?.trim() || !row.suggestion?.trim()) errors.push(label + ' needs a reason and suggestion');
  }
  const missing = [...expected.keys()].filter((word) => !seen.has(word));
  if (!partial && missing.length) errors.push(String(missing.length) + ' backlog words unaccounted for');
  return {expected: expected.size, drafted: draft.length, deferred: review.length, missing, sameSpelling, errors};
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  try {
    const directory = process.argv[2];
    if (!directory || directory.startsWith('--')) throw new Error('Specify the helper output directory');
    const read = (path) => readFileSync(path, 'utf8');
    const asset = (file) => JSON.parse(read(new URL('../assets/vocab/' + file, import.meta.url)));
    if (!read(join(directory, 'REPORT.md')).trim()) throw new Error('REPORT.md is empty');
    const result = validateDraft({
      backlog: tsv(read(new URL('../content/shestov/translation-backlog.tsv', import.meta.url)), ['en', 'ru_draft', 'source_row']),
      existing: [...asset('translation-vocab.json'), ...asset('word-bank-expansion.json')],
      draft: JSON.parse(read(join(directory, 'draft.json'))),
      review: tsv(read(join(directory, 'review.tsv')), ['en', 'source_row', 'reason', 'suggestion']),
      partial: process.argv.includes('--partial'),
    });
    console.log(JSON.stringify(result, null, 2));
    if (result.errors.length) process.exitCode = 1;
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
