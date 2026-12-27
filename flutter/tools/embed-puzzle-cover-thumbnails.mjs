// Bundle catalogue thumbnails from pre-existing square cover assets.
// Run from the project root: node flutter/tools/embed-puzzle-cover-thumbnails.mjs
// Requires ImageMagick. No original cover or unrelated icon is changed.
import { execFileSync } from 'node:child_process';
import { copyFileSync, existsSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { buildIndex, readGames, readModes, readRegistry } from './embed-game-icons.mjs';

const flutter = dirname(dirname(fileURLToPath(import.meta.url)));
const front = join(flutter, '../frontend');
const readJson = (file) => JSON.parse(readFileSync(file, 'utf8'));
const coverSources = readFileSync(join(flutter, 'lib/shell/puzzle_cover_art.dart'), 'utf8');
const covers = new Map(
  Array.from(coverSources.matchAll(/^\s*'(\/[^']+)':\s*'([a-z0-9-]+)',/gm), ([, route, id]) => [route, id]),
);
const coverPath = (id) => join(flutter, 'assets/hub_art/puzzle_covers', `${id}.webp`);
const generatedName = (id) => `logic-${id}.webp`;
const resize = (source, output, size) =>
  execFileSync('magick', [source, '-resize', `${size}x${size}`, '-strip', '-quality', '84', output]);

const { hubs, extra, nestedGameOwners } = readJson(join(flutter, 'assets/hubs.json'));
const catalogue = new Set([
  ...Object.values(hubs).flat().map((card) => card.route),
  ...Object.keys(extra),
  ...Object.keys(nestedGameOwners ?? {}),
]);
const artIndexPath = join(flutter, 'assets/hub_art/index.json');
const art = readJson(artIndexPath);
for (const [route, id] of covers) {
  if (!catalogue.has(route)) continue;
  const existing = art.byRoute[route];
  if (existing && !existing.light.endsWith(generatedName(id))) continue;
  const raster = coverPath(id);
  const name = generatedName(id);
  const light = `assets/hub_art/light/${name}`;
  const dark = `assets/hub_art/dark/${name}`;
  resize(raster, join(flutter, light), 256);
  // Dark covers are separately authored masters; never regenerate them from
  // a light source or silently erase them when refreshing the atlas.
  if (!existsSync(join(flutter, dark))) {
    throw Error(`Missing separately authored dark cover: ${dark}`);
  }
  art.byRoute[route] = { light, dark };
}
writeFileSync(artIndexPath, JSON.stringify(art, null, 2) + '\n');

const reg = readFileSync(join(front, 'src/constants/gameIcons.ts'), 'utf8');
const registry = readRegistry(reg);
const modes = readModes(reg);
const games = readGames(readFileSync(join(front, 'src/constants/games.ts'), 'utf8'));
const index = buildIndex(registry, games, modes);
const declared = new Set([...Object.values(registry), ...Object.values(modes)]);
for (const [route, name] of Object.entries(modes)) {
  const id = covers.get(route);
  if (!id || generatedName(id) !== name) continue;
  resize(coverPath(id), join(front, 'assets/images/game_icons', name), 128);
}
for (const name of declared) {
  const source = join(front, 'assets/images/game_icons', name);
  if (!existsSync(source)) throw Error(`Missing icon: ${source}`);
  copyFileSync(source, join(flutter, 'assets/game_icons', name));
}
writeFileSync(join(flutter, 'assets/game_icons/index.json'), JSON.stringify({
  source: 'frontend/src/constants/gameIcons.ts + games.ts (flutter/tools/embed-game-icons.mjs)',
  ...index,
}, null, 1) + '\n');
