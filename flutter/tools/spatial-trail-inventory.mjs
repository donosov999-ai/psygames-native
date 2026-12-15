import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { createHash } from 'node:crypto';

const assets = new URL('../assets/', import.meta.url);
// Model inventory only. Dart owns ordering, published identity checks and IO.
export function spatialTrailInventory(modes, rotationTasks, hub) {
  const sources = new Map();
  const byId = new Map();
  function add(source, task) {
    if (byId.has(task.id)) throw new Error(`Duplicate spatial task: ${task.id}`);
    task = {...task, track: source};
    byId.set(task.id, task);
    if (!sources.has(source)) sources.set(source, []);
    sources.get(source).push(task);
  }
  const rotationKinds = [
    'rotation', 'projection', 'net', 'viewpoint', 'same', 'assembly',
    'memory', 'formation', 'section', 'missing', 'oblique',
  ];
  for (const { id, kind, level, seed, rules } of rotationTasks) {
    if (typeof id !== 'string' || !id || !rotationKinds.includes(kind) ||
        !Number.isInteger(level) || level < 1 || level > 50 || typeof seed !== 'string' || !seed) {
      throw new Error('Invalid mental rotation task');
    }
    if (rules !== undefined && !(
      (kind === 'rotation' && rules === 'three-cube-start') ||
      (kind === 'net' && (rules === 'cube-swap' || /^prism-[5-8]-[1-4]$/.test(rules)))
    )) throw new Error(`Invalid rotation rules: ${id}`);
    add(`mental-rotation/${kind}`, {
      id: `mental-rotation/${id}`, route: '/games/mental-rotation',
      kind, level, seed, ...(rules === undefined ? {} : { rules }),
    });
  }
  for (const [mode, card] of Object.entries(modes).sort(([a], [b]) => a < b ? -1 : a > b ? 1 : 0)) {
    if (card.hub !== '/games/spatial-hub') continue;
    for (const [index, step] of card.steps.entries()) {
      const seed = step.seed ?? hub.tathamSeeds?.[mode]?.[step.params] ?? spatialSeed(`${mode}/${step.params}`);
      if (!Number.isInteger(seed) || seed < 1 || typeof step.params !== 'string' || !step.params) {
        throw new Error(`Invalid fixed board: ${mode}/${index + 1}`);
      }
      add(mode, {
        id: `tatham/${encodeURIComponent(mode)}/${encodeURIComponent(step.params)}#${seed}`,
        route: `/games/puzzles?mode=${encodeURIComponent(mode)}`,
        level: index + 1, params: step.params, seed, titleKey: card.titleKey,
      });
    }
  }
  for (const task of hub.tasks) add(task.track, task);
  return { queues: [...sources.values()], opening: hub.opening, families: hub.families };
}

function spatialSeed(key) {
  return 1 + (createHash('sha256').update('spatial-trail/v1/' + key).digest().readUInt32BE() % 2147483646);
}

function gameConstant(path, name) {
  const source = readFileSync(new URL('../lib/games/' + path, import.meta.url), 'utf8');
  const match = new RegExp(`^const (?:int )?${name} = ([0-9]+);$`, 'm').exec(source);
  if (!match) throw new Error(`Missing game constant ${name} in ${path}`);
  return Number(match[1]);
}

export function spatialHubSources() {
  const navigatorLevels = gameConstant('navigator/types.dart', 'navigatorLevels');
  const trailLevels = gameConstant('trail_making/model.dart', 'trailLevels');
  const trailNumbersLevels = gameConstant('trail_making/model.dart', 'trailNumbersLevels');
  const files = [
    ['dots-connect', 'dots_connect', 'dotsConnect'],
    ['one-line', 'one_line', 'oneLine'],
    ['traffic-jam', 'traffic_jam', 'trafficJam'],
  ];
  const tasks = files.flatMap(([route, file, titleKey]) =>
    load(new URL(`levels/${file}.json`, assets)).levels.map((board, index) => {
      if (!board.id) throw new Error(`Missing board ID: ${file}/${index + 1}`);
      const { level, ...content } = board;
      return {
        id: `${route}/${board.id}`, track: route, route: `/games/${route}`,
        level: level ?? index + 1, titleKey,
        fingerprint: createHash('sha256').update(JSON.stringify(content)).digest('hex'),
      };
    }),
  );
  for (const [mode, titleKey] of [
    ['net', 'spatialNet'], ['twiddle', 'spatialTwiddle'],
    ['sixteen', 'spatialSixteen'], ['netslide', 'spatialNetslide'],
  ]) {
    for (let level = 1; level <= 10; level++) {
      const id = `spatial-lab/${mode}/${level}`;
      tasks.push({id, track: `spatial-lab/${mode}`, route: `/games/spatial-lab?mode=${mode}`,
        level, seed: spatialSeed(id), titleKey});
    }
  }
  for (let level = 1; level <= navigatorLevels; level++) {
    const mode = ['route-recall', 'turn-sequence', 'home-direction'][(level - 1) % 3];
    tasks.push({id: `navigator/${mode}/${level}`, track: 'navigator',
      route: `/games/navigator?mode=${mode}`, level, seed: `navigator-${level}`, titleKey: 'navigator'});
  }
  for (let level = 1; level <= trailLevels; level++) {
    const mode = level <= trailNumbersLevels ? 'A' : 'B';
    const id = `trail-making/${mode}/${level}`;
    tasks.push({id, track: 'trail-making', route: `/games/trail-making?mode=${mode}`,
      level, seed: spatialSeed(id), titleKey: 'trailMaking'});
  }
  for (const [mode, params, seed, titleKey] of [
    ['Slide', '7x6m5', 1, 'puzzlesSlide'],
    ['Sokoban', '5x4', 5, 'puzzlesSokoban'],
    ['Bridges', '3x3i30e10m1d0', 1, 'puzzlesBridges'],
  ]) {
    tasks.push({id: `tatham/${mode}/${params}#${seed}`, track: mode,
      route: `/games/puzzles?mode=${mode}`, level: 1, seed, params, titleKey, intro: true});
  }
  const opening = [
    'mental-rotation/rotation-00',
    'dots-connect/flutter-pilot:1',
    'tatham/Slide/7x6m5#1',
    'trail-making/A/1',
    'mental-rotation/rotation-01',
    'mental-rotation/projection-01',
    'one-line/one-line:authored:kite',
    'tatham/Sokoban/5x4#5',
    'traffic-jam/tj-001',
    'spatial-lab/net/1',
    'navigator/route-recall/1',
    'tatham/Bridges/3x3i30e10m1d0#1',
  ];
  return {
    tasks, opening, tathamSeeds: load(new URL('levels/spatial-tatham-seeds.json', assets)),
    families: [
      ['mental-rotation', 'Cube', 'Flip'],
      ['Slide', 'Sokoban', 'traffic-jam'],
      ['dots-connect', 'one-line', 'trail-making', 'navigator'],
      ['Net', 'Netslide', 'spatial-lab'],
      ['Twiddle', 'Sixteen', 'Fifteen'],
      ['Loopy', 'Pearl'],
      ['Bridges', 'Train Tracks'],
      ['Galaxies', 'Slant', 'Untangle', 'Black Box'],
    ],
  };
}

const load = url => JSON.parse(readFileSync(url, 'utf8'));

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  if (process.argv.length !== 2) {
    throw new Error('Use dart tool/sync_spatial_trail.dart to build the map');
  }
  process.stdout.write(JSON.stringify(spatialTrailInventory(
    load(new URL('puzzles/modes.json', assets)),
    load(new URL('levels/spatial-rotation-tasks.json', assets)),
    spatialHubSources(),
  )));
}
