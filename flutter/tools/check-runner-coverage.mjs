import { readFileSync } from 'node:fs';

// Check roster coverage; optionally require an actual full native smoke log.
// Neither proves visual quality, physical device behaviour or store acceptance.
const file = new URL('../lib/games/runner/rollout_inventory.json', import.meta.url);
const { groups, counts, playablePilots } = JSON.parse(readFileSync(file, 'utf8'));
const primary = groups.flatMap(({ levels }) => levels.filter(row => row.kind === 'level'));
const optional = groups.flatMap(({ levels }) => levels.filter(row => row.kind === 'optional'));
const unique = new Set(primary.map(row => row.levelId));
const mapped = new Map();
const entries = new Set();

if (groups.length !== 13 || primary.length !== counts.level ||
    optional.length !== counts.optional || unique.size !== primary.length || unique.has(null)) {
  throw new Error('Runner inventory is inconsistent');
}
for (const pilot of playablePilots) {
  if (!pilot.entry || entries.has(pilot.entry)) throw new Error(`Duplicate or missing route: ${pilot.entry}`);
  entries.add(pilot.entry);
  if (pilot.levelId === null) continue;
  if (!unique.has(pilot.levelId) || mapped.has(pilot.levelId)) {
    throw new Error(`Unknown or duplicate primary level: ${pilot.levelId}`);
  }
  mapped.set(pilot.levelId, pilot);
}

for (const { name, levels } of groups) {
  const core = levels.filter(row => row.kind === 'level');
  const missing = core.filter(row => !mapped.has(row.levelId));
  console.log(`${name}: ${core.length - missing.length}/${core.length}${core.length ? '' : ' (агрегатор)'}`);
  if (process.argv.includes('--missing')) {
    for (const row of missing) console.log(`  - ${row.title}: ${row.route}`);
  }
}
console.log(`Маршруты пилотов: ${mapped.size}/${primary.length} основных; ${entries.size - mapped.size} отдельных демо; ${optional.length} доп. режимов вне первой волны.`);
console.log('Покрытие маршрутов не означает приёмку на устройстве.');
if (process.argv.includes('--require-full') && mapped.size !== primary.length) {
  console.error(`До полного покрытия нет маршрутов для ${primary.length - mapped.size} основных игр.`);
  process.exitCode = 2;
}

const smokeArg = process.argv.indexOf('--native-smoke');
if (smokeArg !== -1) {
  const path = process.argv[smokeArg + 1];
  if (!path || path.startsWith('--')) throw Error('--native-smoke requires the log path');
  const log = readFileSync(path, 'utf8');
  const records = [...log.matchAll(/^RUNNER_SMOKE (opening|passed) (\d+)\/(\d+) (\S+)\s*$/gm)];
  const passed = new Set();
  let current = null;
  for (const [, stage, sequence, total, route] of records) {
    if (Number(total) !== entries.size || Number(sequence) !== passed.size + 1 ||
        !entries.has(route) || passed.has(route)) {
      throw Error(`Unexpected route/sequence in native smoke: ${stage} ${sequence}/${total} ${route}`);
    }
    if (stage === 'opening') {
      if (current != null) throw Error(`Native smoke did not finish ${current}`);
      current = route;
    } else {
      if (current !== route) throw Error(`Native smoke passed ${route} without opening it`);
      passed.add(route);
      current = null;
    }
  }
  if (current != null || passed.size !== entries.size ||
      !/All tests passed!/.test(log) || /Some tests failed\.|\[E\]/.test(log)) {
    const missing = [...entries].filter((route) => !passed.has(route));
    throw Error(`Native smoke incomplete: ${passed.size}/${entries.size}; missing: ${missing.join(', ') || 'no clean suite verdict'}`);
  }
  console.log(`Нативный запуск, пауза и продолжение: ${passed.size}/${entries.size} входов, включая демо.`);
}
