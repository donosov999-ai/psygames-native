import { createHash } from 'node:crypto';
import { readFile, rename, writeFile, unlink } from 'node:fs/promises';
import { fileURLToPath, pathToFileURL } from 'node:url';

const tracks = [
  ['goods-sort', 'goods_sort.json', { set: 'mix', layout: 'narrow' }],
  ['water-sort', 'sort_tubes.json', { skin: 'water' }],
  ['ball-sort', 'sort_tubes.json', { skin: 'balls' }],
  ['cake-sort', 'cake_sort.json', { skin: 'cake' }],
  ['tower-london', 'tower_london.json', { rounds: 'stock' }],
];
const intro = ['goods-sort/1', 'water-sort/1', 'ball-sort/1', 'goods-sort/2',
  'water-sort/2', 'ball-sort/2', 'cake-sort/1', 'tower-london/1'];

function canonical(value) {
  if (Array.isArray(value)) return value.map(canonical);
  if (value && typeof value === 'object') {
    return Object.fromEntries(Object.keys(value).sort().map(key => [key, canonical(value[key])]));
  }
  return value;
}

const fingerprint = value => createHash('sha256')
  .update(JSON.stringify(canonical(value))).digest('hex');

function validateBoard(slug, row) {
  const nonEmpty = value => Array.isArray(value) && value.length > 0;
  const valid = slug === 'goods-sort'
    ? nonEmpty(row.cells) && nonEmpty(row.caps) && nonEmpty(row.mask)
    : slug === 'cake-sort' ? nonEmpty(row.plates)
    : slug === 'tower-london' ? nonEmpty(row.puzzles)
    : nonEmpty(row.field?.tubes) && Number.isSafeInteger(row.field.cap) && row.field.cap > 0;
  if (!valid) throw new Error(`Unsupported board parameters: ${slug}/${row.level}`);
}

export function planSortingTrail(hubs, catalogs, published) {
  const hub = hubs?.hubs?.['/games/sorting-hub'];
  if (!Array.isArray(hub)) throw new Error('Missing sorting hub');
  const assets = new Map();
  const routeSet = new Set();
  for (const { route } of hub) {
    if (routeSet.has(route)) throw new Error(`Duplicate route: ${route}`);
    routeSet.add(route);
  }
  for (const [slug, file, params] of tracks) {
    const route = `/games/${slug}`;
    if (!routeSet.has(route)) throw new Error(`Unsupported route: ${route}`);
    const catalog = catalogs[file];
    if (slug === 'goods-sort' && (catalog?.set !== 'mix' || !(catalog?.narrowWidth > 390))) {
      throw new Error('Unsupported goods palette or narrow layout');
    }
    if (slug === 'tower-london' && !(Number.isSafeInteger(catalog?.rounds) && catalog.rounds > 0)) {
      throw new Error('Unsupported Tower of London round count');
    }
    const rows = catalog?.levels;
    if (!Array.isArray(rows) || rows.length === 0) throw new Error(`Missing levels: ${file}`);
    const levels = new Map();
    for (const [index, row] of rows.entries()) {
      if (!Number.isSafeInteger(row?.level) || row.level < 1) throw new Error(`Invalid level: ${file}`);
      const taskId = `${slug}/${row.level}`;
      if (levels.has(row.level)) throw new Error(`Duplicate taskId: ${taskId}`);
      // All five guest loaders use the position in their stock list.
      if (row.level !== index + 1) throw new Error(`Unsupported level position: ${taskId}`);
      validateBoard(slug, row);
      const source = slug === 'tower-london' ? { row, rounds: catalog.rounds } : row;
      levels.set(row.level, { taskId, route, gameLevel: row.level, params, boardSha256: fingerprint(source) });
    }
    assets.set(slug, levels);
  }

  const available = new Map();
  const max = Math.max(...[...assets.values()].map(levels => levels.size));
  for (let level = 1; level <= max; level++) {
    for (const levels of assets.values()) {
      const entry = levels.get(level);
      if (entry) available.set(entry.taskId, entry);
    }
  }

  const order = [];
  const ids = new Set();
  function add(id, old) {
    if (ids.has(id)) throw new Error(`Duplicate taskId: ${id}`);
    const entry = available.get(id);
    if (!entry) throw new Error(`Published or introductory task missing: ${id}`);
    if (old && fingerprint(entry) !== fingerprint(old)) {
      throw new Error(`Published task now points elsewhere: ${id}`);
    }
    ids.add(id);
    order.push(entry);
  }

  if (published !== undefined) {
    if (published?.version !== 1 || !Array.isArray(published?.steps)) throw new Error('Invalid published manifest');
    if (intro.some((id, index) => published.steps[index]?.taskId !== id)) {
      throw new Error('The introductory block changed');
    }
    for (const old of published.steps) add(old?.taskId, old);
  } else {
    for (const id of intro) add(id);
  }
  for (const id of available.keys()) if (!ids.has(id)) add(id);
  return { version: 1, steps: order };
}

export async function syncSortingTrail(mode, root = new URL('../', import.meta.url)) {
  if (!['--write', '--check'].includes(mode)) throw new Error('Use --write or --check');
  const asset = path => new URL(`assets/${path}`, root);
  const manifest = asset('levels/sorting-trail-candidate.json');
  const current = await readFile(manifest, 'utf8').catch(error => {
    if (error.code !== 'ENOENT') throw error;
    return undefined;
  });
  const files = [...new Set(tracks.map(([, file]) => file))];
  const catalogs = Object.fromEntries(await Promise.all(files.map(async file => [
    file, JSON.parse(await readFile(asset(`levels/${file}`), 'utf8')),
  ])));
  const hubs = JSON.parse(await readFile(asset('hubs.json'), 'utf8'));
  const plan = planSortingTrail(hubs, catalogs, current === undefined ? undefined : JSON.parse(current));
  const next = JSON.stringify(plan, null, 2) + '\n';
  if (current === next) return plan.steps.length;
  if (mode === '--check') throw new Error('Sorting trail is stale. Run with --write.');
  const temporary = fileURLToPath(manifest) + `.${process.pid}.tmp`;
  await writeFile(temporary, next, { flag: 'wx' });
  try {
    await rename(temporary, manifest);
  } finally {
    await unlink(temporary).catch(error => { if (error.code !== 'ENOENT') throw error; });
  }
  return plan.steps.length;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  try {
    if (process.argv.length !== 3) throw new Error('Use --write or --check');
    console.log(`Sorting trail: ${await syncSortingTrail(process.argv[2])} tasks.`);
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
