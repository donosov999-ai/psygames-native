import { existsSync, readFileSync, renameSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const assets = new URL('../assets/', import.meta.url);
const trail = new URL('levels/spatial-trail.json', assets);

export function buildSpatialTrail(modes, rotationTasks, previous = [], fixedIds = []) {
  const sources = new Map();
  const byId = new Map();
  function add(source, task) {
    if (byId.has(task.id)) throw new Error(`Duplicate spatial task: ${task.id}`);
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
      if (step.seed == null) continue;
      if (!Number.isInteger(step.seed) || step.seed < 1 || typeof step.params !== 'string' || !step.params) {
        throw new Error(`Invalid fixed board: ${mode}/${index + 1}`);
      }
      add(mode, {
        id: `tatham/${encodeURIComponent(mode)}/${encodeURIComponent(step.params)}#${step.seed}`,
        route: `/games/puzzles?mode=${encodeURIComponent(mode)}`,
        level: index + 1, params: step.params, seed: step.seed,
      });
    }
  }
  for (const old of previous) {
    const current = byId.get(old.id);
    if (!current) throw new Error(`Missing spatial task: ${old.id}`);
    for (const key of ['route', 'kind', 'params', 'seed', 'rules']) {
      if (current[key] !== old[key]) throw new Error(`Changed board under stable ID: ${old.id}`);
    }
    if (current.kind && current.level !== old.level) {
      throw new Error(`Changed rotation level under stable ID: ${old.id}`);
    }
  }
  const fixed = new Set(fixedIds);
  if (fixed.size !== fixedIds.length) throw new Error('Duplicate fixed spatial task');
  const result = fixedIds.map(id => {
    const task = byId.get(id);
    if (!task) throw new Error(`Missing fixed spatial task: ${id}`);
    return task;
  });
  const queues = [...sources.values()].map(tasks => tasks.filter(t => !fixed.has(t.id)));
  for (let round = 0; queues.some(queue => round < queue.length); round++) {
    for (const queue of queues) {
      if (round < queue.length) result.push(queue[round]);
    }
  }
  return result;
}

const load = url => JSON.parse(readFileSync(url, 'utf8'));

export function syncSpatialTrail(modes, flag) {
  const previous = existsSync(trail) ? load(trail) : [];
  const result = buildSpatialTrail(
    modes,
    load(new URL('levels/spatial-rotation-tasks.json', assets)),
    previous,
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
