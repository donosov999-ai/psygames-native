import { copyFileSync, mkdirSync, readFileSync } from 'node:fs';

const command = process.argv.slice(2);
if (command.length !== 1 || !['--check', '--write'].includes(command[0])) {
  throw new Error('Use --check or --write');
}

const source = new URL('../../frontend/assets/images/pet/cat/', import.meta.url);
const target = new URL('../assets/trail_cat/', import.meta.url);
const frames = ['idle0', ...Array.from({length: 6}, (_, i) => `walk${i}`)];
if (command[0] === '--write') mkdirSync(target, {recursive: true});
for (const frame of frames) {
  const name = `${frame}.webp`;
  const before = new URL(name, source);
  const after = new URL(name, target);
  if (command[0] === '--write') copyFileSync(before, after);
  if (!readFileSync(before).equals(readFileSync(after))) {
    throw new Error(`Native trail cat frame ${name} drifted; run tool/sync_trail_cat.mjs --write`);
  }
}
