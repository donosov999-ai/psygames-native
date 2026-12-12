import { readFileSync, writeFileSync, renameSync, existsSync, realpathSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

const source = new URL('../assets/vocab/language-trail-levels.json', import.meta.url);
const vocabulary = new URL('../assets/vocab/translation-vocab.json', import.meta.url);
const langNames = new URL('../assets/vocab/lang-names.json', import.meta.url);
const output = new URL('../assets/levels/language-trail.json', import.meta.url);
const modes = ['vocab-srs', 'semantic-sort', 'anagrams', 'lexical-decision', 'cloze'];
const slug = /^[a-z0-9]+(?:-[a-z0-9]+)*$/;

function requireValid(value, message) {
  if (!value) throw new Error(message);
}

export function buildLanguageTrail(input, vocab, previous) {
  const { targets } = input;
  requireValid(Array.isArray(targets) && targets.length >= 2 &&
    new Set(targets).size === targets.length && targets.every(lang => /^[a-z]{2}$/.test(lang)),
  'Invalid target languages');

  const interfaceLanguages = Object.keys(JSON.parse(readFileSync(langNames, 'utf8')).languages);
  const words = new Map(vocab.map(row => [row.en, row]));
  const stages = [];
  const seen = new Set();
  for (const [mode, levels] of Object.entries(input.modes)) {
    requireValid(modes.includes(mode) && Array.isArray(levels), `Unknown trail mode: ${mode}`);
    for (const level of levels) {
      const key = `${mode}/regular/${level.id}`;
      requireValid(typeof level.id === 'string' && slug.test(level.id) && !seen.has(key), `Duplicate or invalid level: ${key}`);
      seen.add(key);
      requireValid(Number.isSafeInteger(level.block) && level.block > 0 &&
        Number.isSafeInteger(level.order) && level.order > 0, `Invalid position: ${key}`);
      requireValid(Array.isArray(level.words) && level.words.length >= 3 &&
        new Set(level.words).size === level.words.length &&
        level.words.every(word => interfaceLanguages.every(lang => words.get(word)?.[lang]?.trim())), `Missing or duplicate vocabulary: ${key}`);
      for (const lang of interfaceLanguages) {
        const translated = level.words.map(word => words.get(word)[lang].trim().toLocaleLowerCase(lang));
        if (targets.includes(lang) || mode === 'vocab-srs') {
          requireValid(new Set(translated).size === translated.length, `Ambiguous vocabulary in ${lang}: ${key}`);
        }
        if (!targets.includes(lang)) continue;
        if (mode === 'anagrams') {
          requireValid(translated.every(word =>
            /^\p{L}[\p{L}\p{M}]*$/u.test(word) && new Set(word).size >= 2 && [...word].length <= 9),
          `Unplayable anagram in ${lang}: ${key}`);
        }
        if (mode === 'lexical-decision') {
          const known = new Set(vocab.map(word => word[lang]?.toLocaleLowerCase(lang)));
          const fakes = level.pseudowords?.[lang];
          requireValid(Array.isArray(fakes) && fakes.length > 0 && new Set(fakes).size === fakes.length &&
            fakes.every(word => typeof word === 'string' && word.trim() && !known.has(word.toLocaleLowerCase(lang))),
          `Invalid pseudowords in ${lang}: ${key}`);
        }
        if (mode === 'cloze') {
          for (const word of level.words) {
            const alternatives = level.options?.[word];
            requireValid(level.sentences?.[word]?.[lang]?.split('___').length === 2 &&
              Array.isArray(alternatives) && alternatives.length >= 1 && alternatives.length <= 3 &&
              new Set(alternatives).size === alternatives.length &&
              alternatives.every(other => other !== word && level.words.includes(other)),
            `Invalid Cloze prompt ${word} in ${lang}: ${key}`);
          }
        }
      }
      if (mode === 'semantic-sort') {
        requireValid(Array.isArray(level.drinks) && level.drinks.length > 0 &&
          level.drinks.length < level.words.length && new Set(level.drinks).size === level.drinks.length &&
          level.drinks.every(word => level.words.includes(word)), `Expected both categories: ${key}`);
      }
      stages.push({ key, block: level.block, order: level.order });
    }
  }
  requireValid(modes.every(mode => stages.some(stage => stage.key.startsWith(`${mode}/`))), 'Every trail mode needs a regular stage');
  for (const stage of previous?.stages ?? []) {
    requireValid(seen.has(stage.key), `Missing previously mapped level: ${stage.key}`);
  }
  stages.sort((a, b) => a.block - b.block || a.order - b.order ||
    (a.key < b.key ? -1 : a.key > b.key ? 1 : 0));
  return { version: 1, stages };
}

function main() {
  const [flag] = process.argv.slice(2);
  requireValid(process.argv.length === 3 && ['--check', '--write'].includes(flag), 'Usage: node flutter/tool/sync_language_trail.mjs --check|--write');
  const current = existsSync(output) ? readFileSync(output, 'utf8') : null;
  const next = buildLanguageTrail(JSON.parse(readFileSync(source, 'utf8')),
    JSON.parse(readFileSync(vocabulary, 'utf8')), current && JSON.parse(current));
  const rendered = JSON.stringify(next, null, 2) + '\n';
  if (rendered !== current) {
    requireValid(flag === '--write', 'Language trail changed. Run node flutter/tool/sync_language_trail.mjs --write');
    const tempfile = new URL(output.href + '.tmp');
    writeFileSync(tempfile, rendered);
    renameSync(tempfile, output);
  }
  console.log(`Language trail: ${next.stages.length} stages`);
}

if (process.argv[1] && existsSync(process.argv[1]) &&
    import.meta.url === pathToFileURL(realpathSync(process.argv[1])).href) {
  try {
    main();
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
