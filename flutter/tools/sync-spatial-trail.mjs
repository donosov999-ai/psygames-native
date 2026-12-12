import { existsSync, readFileSync, renameSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { createHash } from 'node:crypto';

const assets = new URL('../assets/', import.meta.url);
const trail = new URL('levels/spatial-trail.json', assets);

export function buildSpatialTrail(modes, rotationTasks, previous = [], fixedIds = [], hub) {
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
      if (step.seed == null && !hub) continue;
      const seed = step.seed ?? hub.tathamSeeds?.[mode]?.[step.params] ?? spatialSeed(`${mode}/${step.params}`);
      if (!Number.isInteger(seed) || seed < 1 || typeof step.params !== 'string' || !step.params) {
        throw new Error(`Invalid fixed board: ${mode}/${index + 1}`);
      }
      add(mode, {
        id: `tatham/${encodeURIComponent(mode)}/${encodeURIComponent(step.params)}#${seed}`,
        route: `/games/puzzles?mode=${encodeURIComponent(mode)}`,
        level: index + 1, params: step.params, seed, ...(hub ? { titleKey: card.titleKey } : {}),
      });
    }
  }
  if (hub) {
    for (const task of hub.tasks) add(task.track, task);
  }
  for (const old of previous) {
    const current = byId.get(old.id);
    if (!current) throw new Error(`Missing spatial task: ${old.id}`);
    for (const key of ['route', 'kind', 'params', 'seed', 'rules', 'fingerprint']) {
      if (current[key] !== old[key]) throw new Error(`Changed board under stable ID: ${old.id}`);
    }
    if (current.kind && current.level !== old.level) {
      throw new Error(`Changed rotation level under stable ID: ${old.id}`);
    }
  }
  if (hub) fixedIds = hub.opening;
  const fixed = new Set(fixedIds);
  if (fixed.size !== fixedIds.length) throw new Error('Duplicate fixed spatial task');
  const result = fixedIds.map(id => {
    const task = byId.get(id);
    if (!task) throw new Error(`Missing fixed spatial task: ${id}`);
    return task;
  });
  if (hub) return [...result, ...orderHubRounds(sources, fixed, hub.families, result.at(-1))];
  const queues = [...sources.values()].map(tasks => tasks.filter(t => !fixed.has(t.id)));
  for (let round = 0; queues.some(queue => round < queue.length); round++) {
    for (const queue of queues) {
      if (round < queue.length) result.push(queue[round]);
    }
  }
  return result;
}

function spatialSeed(key) {
  return 1 + (createHash('sha256').update('spatial-trail/v1/' + key).digest().readUInt32BE() % 2147483646);
}

// Each track keeps its own level order. Rotate among mechanic families
// while drawing down the larger catalogues before the small ones run out.
function orderHubRounds(sources, fixed, families, previous) {
  const trackFamily = (track) => {
    const family = families.findIndex(group => group.includes(track.split('/')[0]));
    if (family < 0) throw new Error(`Missing spatial family: ${track}`);
    return family;
  };
  const tracks = [...sources.entries()].map(([key, tasks]) => ({
    family: trackFamily(key),
    tasks: tasks.map((task, i) => ({
      task, band: Math.min(3, Math.floor(i * 4 / tasks.length)),
    })).filter(({task}) => !fixed.has(task.id)),
    lastPlayed: -1,
  }));
  const result = [];
  let previousFamily = previous == null ? -1 : trackFamily(previous.track);
  let nextRound = 1;
  for (let band = 0; band < 4; band++) {
    const counts = families.map((_, family) => tracks
      .filter(track => track.family === family)
      .reduce((n, track) => n + track.tasks.filter(entry => entry.band === band).length, 0));
    const remaining = counts.reduce((sum, count) => sum + count, 0);
    const openingFamilies = new Set(counts.flatMap((count, i) => count ? [i] : []));
    for (let turn = 0; turn < remaining; turn++) {
      const available = counts.flatMap((count, i) => count ? [i] : []);
      const alternatives = available.filter(i => i !== previousFamily);
      const candidates = alternatives.length ? alternatives : available;
      const showcase = nextRound === 1 && openingFamilies.size > 0;
      const eligible = showcase
        ? candidates.filter(i => openingFamilies.has(i))
        : candidates;
      const order = eligible.length ? eligible : candidates;
      order.sort((a, b) => counts[b] - counts[a] || a - b);
      const family = order[0];
      const track = tracks
        .filter(t => t.family === family && t.tasks[0]?.band === band)
        .sort((a, b) => a.lastPlayed - b.lastPlayed)[0];
      result.push({
        ...track.tasks.shift().task, round: nextRound + Math.floor(turn / 8), band: band + 1,
      });
      track.lastPlayed = result.length;
      counts[family]--;
      previousFamily = family;
      openingFamilies.delete(family);
    }
    nextRound += Math.ceil(remaining / 8);
  }
  return result;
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

export function syncSpatialTrail(modes, flag) {
  const previous = existsSync(trail) ? load(trail) : [];
  const result = buildSpatialTrail(
    modes,
    load(new URL('levels/spatial-rotation-tasks.json', assets)),
    previous,
    [],
    spatialHubSources(),
  );
  const data = JSON.stringify(result, null, 2) + '\n';
  if (flag === '--check') {
    if (!existsSync(trail) || readFileSync(trail, 'utf8') !== data) {
      throw new Error('Spatial trail is stale. Run --write.');
    }
  } else {
    const temp = new URL(`levels/spatial-trail.json.${process.pid}.tmp`, assets);
    writeFileSync(temp, data, { flag: 'wx' });
    renameSync(temp, trail);
  }
  console.log(`Spatial trail: ${result.length} tasks.`);
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const flag = process.argv[2];
  if (!['--write', '--check'].includes(flag) || process.argv.length !== 3) {
    throw new Error('Usage: node tools/sync-spatial-trail.mjs --write|--check');
  }
  syncSpatialTrail(load(new URL('puzzles/modes.json', assets)), flag);
}
