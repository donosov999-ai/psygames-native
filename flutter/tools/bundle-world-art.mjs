// Node plus ImageMagick. See test/design/world_cover_capture_test.dart.
// node tools/bundle-world-art.mjs /absolute/path/to/world-312-artwork
import { spawn } from 'node:child_process';
import { createHash } from 'node:crypto';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const target = fileURLToPath(new URL('../assets/world_art/', import.meta.url));
const source = process.argv[2] && resolve(process.argv[2]);
if (!source) throw new Error('Supply the artwork sources directory');

const families = [
  ['worldSudokuFamily', 'sudoku-conditions', 'Судоку с условиями'],
  ['worldFieldFamily', 'linked-fields', 'Необычные и связанные поля'],
  ['worldLogicShadeFamily', 'shading-signs', 'Закраска и знаки'],
  ['worldLogicDigitFamily', 'digits-in-regions', 'Числа в областях'],
  ['worldRegionLogicFamily', 'areas-and-rooms', 'Области и комнаты'],
  ['worldLineLogicFamily', 'loops-and-paths', 'Петли и пути'],
];
const manifest = { byFamily: {}, byRoute: {} };
const sheetMap = [];
const themes = ['light', 'dark'];
const modes = JSON.parse(await readFile(join(source, 'raw/modes.json'), 'utf8'));
const tasks = [];
const nameKeys = new Set();
const duplicateFrames = {};

function run(program, args) {
  return new Promise((ok, failed) => {
    const child = spawn(program, args, { stdio: ['ignore', 'pipe', 'inherit'] });
    let output = '';
    child.stdout.on('data', (chunk) => output += chunk);
    child.on('error', failed);
    child.on('close', (code) => code === 0 ? ok(output.trim()) : failed(new Error(`${program} ${args.join(' ')}: ${code}`)));
  });
}

for (const theme of themes) {
  await mkdir(join(target, theme), { recursive: true });
  const sheet = join(source, `sheet-${theme}.png`);
  if (await run('magick', ['identify', '-format', '%wx%h', sheet]) !== '1536x1024') {
    throw new Error(`Unexpected layout of ${sheet}`);
  }
  for (const [i, [key, slug, title]] of families.entries()) {
    const x = (i % 3) * 512, y = Math.floor(i / 3) * 512;
    const name = `family-${slug}.webp`;
    const asset = `assets/world_art/${theme}/${name}`;
    (manifest.byFamily[key] ??= {})[theme] = asset;
    sheetMap.push({ key, title, theme, asset, crop: [x, y, 512, 512], pixels: [256, 256] });
    tasks.push([sheet, '-crop', `512x512+${x}+${y}`, '+repage', '-resize', '256x256', '-quality', '91', join(target, theme, name)]);
  }
  const frameHashes = new Map();
  for (const mode of modes) {
    const { slug, route, nameKey } = mode;
    if (!/^[a-z0-9-]+$/.test(slug) || !route.startsWith('/games/')) throw new Error(`Invalid entry ${slug} ${route}`);
    if (manifest.byRoute[route]?.[theme]) throw new Error(`Duplicate route ${route}`);
    if (theme === 'light' && nameKeys.has(slug)) throw new Error(`Duplicate file ${slug} ${nameKey}`);
    nameKeys.add(slug);
    const raw = join(source, 'raw', `${theme}-${slug}.png`);
    const data = await readFile(raw);
    if (data.readUInt32BE(16) !== 384 || data.readUInt32BE(20) !== 384) throw new Error(`Wrong source size: ${raw}`);
    const hash = createHash('sha256').update(data).digest('hex');
    if (!frameHashes.has(hash)) frameHashes.set(hash, []);
    frameHashes.get(hash).push(slug);
    const name = `mode-${slug}.webp`;
    (manifest.byRoute[route] ??= {})[theme] = `assets/world_art/${theme}/${name}`;
    tasks.push([raw, '-resize', '128x128', '-define', 'webp:lossless=true', join(target, theme, name)]);
  }
  duplicateFrames[theme] = [...frameHashes.values()].filter((group) => group.length > 1);
}

let cursor = 0;
await Promise.all(Array.from({ length: 4 }, async () => {
  while (cursor < tasks.length) {
    await run('magick', ['-limit', 'thread', '1', ...tasks[cursor++]]);
  }
}));
await writeFile(join(target, 'index.json'), JSON.stringify(manifest, null, 2) + '\n');
await writeFile(join(source, 'ART-MANIFEST.json'), JSON.stringify({ sheetMap, modes, duplicateFrames, ...manifest }, null, 2) + '\n');
const ru = JSON.parse(await readFile(new URL('../assets/l10n/ru.json', import.meta.url), 'utf8'));
const gallery = {
  families: families.map(([key, , title]) => ({ title, art: manifest.byFamily[key] })),
  modes: modes.map(({ id, nameKey, route, slug }) => ({ id, title: ru[nameKey] ?? slug, art: manifest.byRoute[route] }))
    .sort((a, b) => a.id.localeCompare(b.id, 'en', { numeric: true })),
};
await writeFile(join(source, 'gallery-data.js'), `const WORLD_GALLERY = ${JSON.stringify(gallery)};\n`);
console.log(`${modes.length} modes, ${families.length} families, ${tasks.length} validated source images; identical raw board groups: ${duplicateFrames.light.length} light, ${duplicateFrames.dark.length} dark`);
