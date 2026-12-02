// Source census, not a claim that every route has been played on a device.
// From flutter/: node tools/audit-result-frames.mjs [--check]
// For the current catalog use --inventory <unfiltered first-frame audit.json>.
// Optionally pair it with --tatham <verified solution audit.json>.
// --json [--output path] emits a machine-readable review matrix; the first
// frame and solution review don't prove a played-through win.
import { readdirSync, readFileSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../', import.meta.url));
const read = file => readFileSync(path.join(root, file), 'utf8');
const canon = JSON.parse(read('test/fixtures/outcome-canonical-145.json'));
const args = process.argv.slice(2);
function option(flag) {
  const at = args.indexOf(flag);
  if (at === -1) return null;
  const value = args[at + 1];
  if (!value || value.startsWith('--')) throw new Error(`${flag} requires a file`);
  return value;
}
const inventoryFile = option('--inventory');
const runtime = inventoryFile
  ? JSON.parse(readFileSync(path.resolve(inventoryFile), 'utf8'))
  : null;
const issues = [];

function* dartFiles(dir) {
  for (const e of readdirSync(path.join(root, dir), { withFileTypes: true })) {
    const file = path.posix.join(dir, e.name);
    if (e.isDirectory()) yield* dartFiles(file);
    else if (e.name.endsWith('.dart')) yield file;
  }
}

const sources = new Map();
const classes = new Map();
for (const file of dartFiles('lib/games')) {
  const body = read(file);
  sources.set(file, body);
  for (const [, name] of body.matchAll(/^class ([A-Z]\w+) extends\b/gm)) classes.set(name, file);
}

const calls = source => [...source.matchAll(/^\s*'(\/[^']+)':\s*\([^\n]*?\)\s*=>\s*(?:const\s+)?(\w+)\(/gm)]
  .map(([, route, type]) => [route, type]);
const hybrid = read('lib/shell/hybrid_app.dart').split(' get native =>')[1];
const registrations = new Map([...calls(hybrid), ...calls(read('lib/shell/puzzle_routes.g.dart'))]);
const standardCall = /\bLevelResult\.(?:adapt|rankedRound|recordedWin|presentSavedBoardWin)\s*\(/;
const delegates = new Map([
  ['PauseResult', 'lib/games/pause/pause_extras.dart'],
  ['attentionRoundResult', 'lib/shell/attention_game_flow.dart'],
  ['sudokuFamilyResult', 'lib/games/sudoku/family_flow.dart'],
]);

function delegatesToStandard(file, body) {
  if (!file) return [];
  const found = [];
  for (const [, imported] of body.matchAll(/^import ['"]([^'"]+)['"]/gm)) {
    const target = path.posix.normalize(path.posix.join(path.posix.dirname(file), imported));
    for (const [call, delegate] of delegates) {
      if (target === delegate && new RegExp(`\\b${call}\\s*\\(`).test(body) &&
          standardCall.test(read(delegate))) found.push(delegate);
    }
  }
  return found;
}

function currentAssetRoutes() {
  const catalog = JSON.parse(read('assets/catalog.json')).games;
  const {hubs, layouts} = JSON.parse(read('assets/hubs.json'));
  const suites = JSON.parse(read('assets/game_suites.json')).suites;
  const hubRoutes = Object.keys(hubs);
  const routes = new Set([
    ...catalog.map(card => card.route),
    ...Object.values(hubs).flatMap(cards => cards.map(card => card.route)),
    ...Object.values(layouts).flatMap(layout => Object.values(layout).flat()),
    ...suites.flatMap(suite => suite.modes.map(mode => mode.route)),
  ].filter(route => !hubRoutes.includes(route)));
  return {routes, hubRoutes};
}

function assertUnfilteredInventory() {
  if (!Array.isArray(runtime.routes) || !Array.isArray(runtime.catalogHubs) ||
      !Array.isArray(runtime.catalogRoutes) ||
      runtime.routes.some(item => typeof item.route !== 'string' ||
        typeof item.surface !== 'string' || !Array.isArray(item.origins))) {
    throw new Error('Expected the first-frame audit, not a wrapper or placement report');
  }
  const {routes: currentRoutes, hubRoutes} = currentAssetRoutes();
  const actualHubs = new Set(runtime.catalogHubs);
  for (const hub of hubRoutes) {
    if (!actualHubs.has(hub)) issues.push(`Missing hub in runtime inventory: ${hub}`);
  }
  const seen = new Set();
  for (const {route} of runtime.routes) {
    if (seen.has(route)) issues.push(`Duplicate runtime route: ${route}`);
    seen.add(route);
  }
  for (const route of currentRoutes) {
    if (!seen.has(route)) issues.push(`Current catalog route missing from runtime inventory: ${route}`);
  }
  const declared = new Set(runtime.catalogRoutes);
  for (const route of declared) {
    if (!seen.has(route)) issues.push(`Mode omitted from the first-frame audit: ${route}`);
  }
  for (const route of seen) {
    if (!declared.has(route)) issues.push(`Undeclared route in runtime inventory: ${route}`);
  }
}

const formerNames = new Map(canon.map(card => [card.route, card.name_ru]));
if (runtime) assertUnfilteredInventory();
const tatham = new Map();
const tathamFile = option('--tatham');
if (tathamFile) {
  const modes = new Set(Object.keys(JSON.parse(read('assets/puzzles/modes.json'))));
  const rows = JSON.parse(readFileSync(path.resolve(tathamFile), 'utf8'));
  if (!Array.isArray(rows)) throw new Error('--tatham expects a Tatham solution audit JSON array');
  for (const row of rows) {
    if (!modes.has(row.mode) || tatham.has(row.mode)) {
      issues.push(`Unknown or duplicate Tatham evidence: ${row.mode}`);
      continue;
    }
    if (!Number.isInteger(row.seed) || typeof row.actionVisible !== 'boolean' ||
        row.solutionPreview !== row.actionVisible ||
        row.engineMoved !== row.actionVisible ||
        row.independentRetry !== row.actionVisible) {
      issues.push(`Unverified solution or non-working action: ${row.mode}`);
      continue;
    }
    tatham.set(row.mode, row);
  }
  for (const mode of modes) {
    if (!tatham.has(mode)) issues.push(`Missing verified Tatham evidence: ${mode}`);
  }
}
const entries = runtime
  ? runtime.routes.map(r => ({route: r.route, name: formerNames.get(r.route), frame: r}))
  : canon.map(r => ({route: r.route, name: r.name_ru, number: r.number}));

const counts = new Map();
const rows = [];
for (const { number, route, name, frame } of entries) {
  const dispatch = frame ? frame.dispatch : route;
  const type = registrations.get(dispatch) ??
    (frame ? null : registrations.get(route.split('?')[0]));
  const owner = classes.get(type);
  const source = sources.get(owner) ?? '';
  const delegated = delegatesToStandard(owner, source);
  const isProgram = route === '/warmup-night';
  if (frame && !isProgram &&
      (frame.surface !== 'rendered-native' || !type || type !== frame.screen)) {
    issues.push(`Runtime destination mismatch: ${route} (${frame.screen ?? frame.surface} vs. ${type ?? 'unregistered'})`);
  }
  const surface = isProgram ? 'program-not-game'
    : standardCall.test(source) ? 'adapter-call'
      : /\bLevelResult\(/.test(source) ? 'shared-call'
        : delegated.length !== 0 ? 'adapter-delegate'
          : 'needs-review';
  if (surface === 'needs-review') issues.push(`No shared outcome path found: ${route}`);
  const adapterSource = [source, ...delegated.map(read)].join('\n');
  const mechanisms = [
    [/\bLevelResult\.rankedRound\s*\(/, 'ranked-round'],
    [/\bLevelResult\.recordedWin\s*\(/, 'recorded-win'],
    [/\bLevelResult\.presentSavedBoardWin\s*\(/, 'saved-board-win'],
    [/\bLevelOutcomeAdapter\s*\(/, 'level-adapter'],
    [/\bReportOutcomeAdapter\s*\(/, 'neutral-report-adapter'],
    [/\bPuzzleSolutionRetry\s*\(/, 'solution-review-retry'],
    [/\bLevelResult\(/, 'legacy-shared-component'],
  ].filter(([rx]) => rx.test(adapterSource)).map(([, mechanism]) => mechanism);
  const tathamMode = frame && type === 'PuzzlesScreen'
    ? new URL(dispatch, 'http://localhost').searchParams.get('mode') ?? 'Unruly'
    : null;
  const solution = tatham.get(tathamMode);
  counts.set(surface, (counts.get(surface) ?? 0) + 1);
  rows.push({
    number, route, name, dispatch, screen: type, source: owner,
    surface, delegates: delegated, mechanisms,
    entryEvidence: frame?.surface ?? 'not-checked',
    origins: frame?.origins,
    outcomeEvidence: 'source-only',
    ...(solution ? {
      solutionEvidence: {
        mode: tathamMode,
        firstBoardSeed: solution.seed,
        scenario: solution.actionVisible ? 'solution-preview-and-independent-retry' : 'no-empty-action',
      },
    } : {}),
    ...(isProgram ? {
      exception: 'Workout program entry; the constituent games own their results.',
    } : {}),
  });
}

const scope = runtime ? 'Current catalog' : 'Historical canonical fixture';
const output = option('--output');
if (output && !args.includes('--json')) throw new Error('--output requires --json');
if (args.includes('--json')) {
  const json = JSON.stringify({scope, counts: Object.fromEntries(counts), issues, routes: rows}, null, 2);
  if (output && (issues.length === 0 || !args.includes('--check'))) {
    writeFileSync(path.resolve(output), `${json}\n`);
  } else if (!output) console.log(json);
} else {
  console.log(`${scope} outcome routes · source inventory (not gameplay/visual coverage)`);
  console.log([...counts].map(([name, n]) => `${name}=${n}`).join(' · '));
  if (!args.includes('--check')) {
    console.log(rows.map(r => [
      r.number ?? '—', r.surface, r.route, r.name ?? '—', r.source ?? '—',
      r.mechanisms.join(', '),
    ].join('  |  ')).join('\n'));
  }
}
if (issues.length !== 0) {
  console.error(issues.join('\n'));
  if (args.includes('--check')) process.exitCode = 1;
}
