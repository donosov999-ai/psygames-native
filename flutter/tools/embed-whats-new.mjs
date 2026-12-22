#!/usr/bin/env node
// One canonical archive. Standalone Node: Flutter freshness runs before npm ci.
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { Script } from 'node:vm';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
export function archiveFromSource(source) {
  // The export is a literal array through the final ];. Brackets/quotes inside
  // release notes must not be mistaken for its end by a bracket-counting regexp.
  const literal = source.match(/export const WHATS_NEW\s*:\s*WhatsNewEntry\[\]\s*=\s*(\[[\s\S]*\]);\s*$/)?.[1];
  if (!literal) throw new Error('WHATS_NEW must remain a standalone literal array');
  const entries = new Script(`(${literal})`).runInNewContext({}, { timeout: 1000 });
  if (!Array.isArray(entries) || !entries.length) throw new Error('Empty WHATS_NEW archive');
  for (const [idx, e] of entries.entries()) {
    if (!e || typeof e.version !== 'string' || typeof e.date !== 'string'
      || !['ru', 'en'].every(lang => Array.isArray(e[lang]) && e[lang].every(it => typeof it === 'string'))
      || (Object.hasOwn(e, 'archiveOnly') && e.archiveOnly !== true)
      || Object.keys(e).filter(key => key !== 'archiveOnly').sort().join(',') !== 'date,en,ru,version') {
      throw new Error(`Invalid WHATS_NEW entry ${idx}`);
    }
  }
  return { entries }; // no filtering, sorting, translating or deduplicating
}

export function archiveJson(source) {
  return `${JSON.stringify(archiveFromSource(source), null, 1)}\n`;
}

// Editorial contract for the visible brief only. Older history remains intact.
export function validateRecentReleaseNotes(entries) {
  const recent = entries.filter(entry => !entry.archiveOnly).slice(0, 3);
  if (recent.length !== 3) throw new Error('What’s New needs three recent release entries');
  const datedVersions = new Set();
  let prev;
  for (const entry of recent) {
    const { version, date } = entry;
    const parsedDate = new Date(`${date}T00:00:00Z`);
    if (!/^\d{4}-\d{2}-\d{2}$/.test(date) || !Number.isFinite(parsedDate.getTime())
      || parsedDate.toISOString().slice(0, 10) !== date || !/^\d+\.\d+\.\d+$/.test(version)) {
      throw new Error(`What’s New ${version}: use a valid release version and date`);
    }
    if (datedVersions.has(version)) throw new Error(`What’s New: duplicate version ${version}`);
    datedVersions.add(version);
    if (prev && (date > prev.date || (date === prev.date
      && version.localeCompare(prev.version, 'en', { numeric: true }) >= 0))) {
      throw new Error(`What’s New: newest first (${prev.version} before ${version})`);
    }
    prev = entry;
    for (const lang of ['ru', 'en']) {
      const bullets = entry[lang];
      if (bullets.length < 1 || bullets.length > 4) {
        throw new Error(`What’s New ${version} ${lang}: use 1–4 player-facing points`);
      }
      for (const item of bullets) {
        if (!item.trim() || [...item].length > 200 || /[\r\n]/.test(item)) {
          throw new Error(`What’s New ${version} ${lang}: each point is one readable line, at most 200 characters`);
        }
        if (/^(?:bug fixes(?: and improvements)?|(?:исправления и )?улучшения|исправили ошибки)[.!\s]*$/iu.test(item.trim())
          || /https?:\/\/|(?:^|[\s(])(?:PR|commit|коммит)\s*#?\d+\b|\b(?=[\da-f]*\d)(?=[\da-f]*[a-f])[\da-f]{7,40}\b/i.test(item)) {
          throw new Error(`What’s New ${version} ${lang}: describe the visible change without links or technical IDs`);
        }
      }
    }
  }
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const source = readFileSync(resolve(root, 'frontend/src/constants/whatsNew.ts'), 'utf8');
  const output = resolve(root, 'flutter/assets/whats_new.json');
  const archive = archiveFromSource(source);
  validateRecentReleaseNotes(archive.entries);
  const json = `${JSON.stringify(archive, null, 1)}\n`;
  if (process.argv.includes('--check')) {
    if (readFileSync(output, 'utf8') !== json) throw new Error('assets/whats_new.json is stale; run node flutter/tools/embed-whats-new.mjs');
  } else writeFileSync(output, json);
  console.log(`What's New: ${archive.entries.length} complete releases → assets/whats_new.json`);
}
