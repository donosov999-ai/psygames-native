import { spawnSync } from 'node:child_process';
import {
  existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync,
} from 'node:fs';
import { tmpdir } from 'node:os';
import { basename, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

// Export the playable lab, never the working copy's draft hub registrations.
// The alternate Git index is used only for read-only applicability checks.
const repo = fileURLToPath(new URL('../..', import.meta.url));
const [mainRef, outputArg] = process.argv.slice(2);
if (mainRef == null || outputArg == null) {
  throw Error('Usage: node flutter/tools/export-runner-lab.mjs <main-sha-or-ref> <new-output-directory>');
}
const out = resolve(outputArg);
if (existsSync(out)) throw Error(`Output directory already exists: ${out}`);

function git(args, options = {}) {
  const { statuses = [0], input, index } = options;
  const result = spawnSync('git', args, {
    cwd: repo,
    input,
    env: index == null ? process.env : { ...process.env, GIT_INDEX_FILE: index },
    maxBuffer: 64 * 1024 * 1024,
  });
  if (result.error != null || !statuses.includes(result.status)) {
    throw Error(`git ${args[0]}: ${result.error ?? result.stderr.toString()}`);
  }
  return result;
}
const output = (args) => git(args).stdout.toString();
const nul = (s) => s.split('\0').filter(Boolean);
const base = output(['rev-parse', 'HEAD']).trim();
const main = output(['rev-parse', '--verify', `${mainRef}^{commit}`]).trim();
const tracked = nul(output(['diff', '--name-only', '-z', base, '--', 'flutter', 'frontend']));
const untracked = new Set(nul(output(['ls-files', '--others', '--exclude-standard', '-z', '--', 'flutter', 'frontend'])));

const shared = new Set([
  'flutter/lib/games/find_differences/screen.dart',
  'flutter/lib/games/listening_span/model.dart',
  'flutter/lib/games/listening_span/screen.dart',
  'flutter/lib/games/mahjong/screen.dart',
  'flutter/lib/games/memory_palace/screen.dart',
  'flutter/lib/games/mnemonics/model.dart',
  'flutter/lib/games/mnemonics/screen.dart',
  'flutter/lib/games/number_run/road_3d.dart',
  'flutter/lib/games/ospan/model.dart',
  'flutter/lib/games/ospan/screen.dart',
  'flutter/lib/games/puzzles/engine.dart',
  'flutter/lib/games/schulte/model.dart',
  'flutter/lib/games/schulte/screen.dart',
  'flutter/lib/games/search_runner/level.dart',
  'flutter/lib/games/set_game/screen.dart',
  'flutter/lib/games/sdmt/screen.dart',
  'flutter/lib/games/targets/model.dart',
  'flutter/lib/games/targets/screen.dart',
  'flutter/lib/shell/audio_host.dart',
  'flutter/pubspec.yaml',
  'frontend/src/contexts/LanguageContext.tsx',
  'frontend/src/games/tatham-bridge/psy_play.c',
]);
const explicitExcluded = new Set([
  'flutter/lib/shell/hybrid_app.dart',
  'flutter/lib/shell/trail/hub_roster.dart',
  'flutter/test/runner_span_hub_cards_test.dart',
  'flutter/test/spatial_hub_screen_test.dart',
]);
function included(file) {
  if (explicitExcluded.has(file) || /^flutter\/lib\/games\/[^/]+_hub\//.test(file)) return false;
  return shared.has(file) || /^flutter\/(?:assets\/(?:runner_pilot\/|l10n\/[a-z]+\.json$)|lib\/games\/runner\/|lib\/runner_pilot_preview\.dart$|integration_test\/runner_.*_test\.dart$|test\/(?:fixtures\/runner_.*\.dart$|runner_.*_test\.dart$|(?:goods|sudoku|water)_runner_test\.dart$)|tools\/(?:check-runner-coverage|export-runner-lab)\.mjs$)/.test(file);
}

const changed = [...new Set([...tracked, ...untracked])].sort();
const files = changed.filter(included);
const omitted = changed.filter((path) => !included(path));
if (files.length === 0 || files.some((path) => !existsSync(join(repo, path)))) {
  throw Error('Missing source files or an unexpected deletion; inspect before exporting.');
}
function tree(commit) {
  return new Map(nul(output(['ls-tree', '-rz', commit, '--', 'flutter', 'frontend']))
    .map((line) => {
      const [meta, path] = line.split('\t');
      return [path, meta.split(' ')[2]];
    }));
}
const original = tree(base);
const target = tree(main);
const hashes = output(['hash-object', '--', ...files]).trim().split('\n');
const rows = files.map((path, i) => {
  const from = original.get(path), there = target.get(path), ours = hashes[i];
  const state = there === ours ? 'identical'
    : there === from ? (there == null ? 'new' : 'ready')
    : there == null ? 'removed-in-main' : 'review';
  return { path, state, baseBlob: from ?? null, mainBlob: there ?? null, runnerBlob: ours };
});
function patch(path) {
  return untracked.has(path)
    ? git(['diff', '--no-index', '--binary', '--', '/dev/null', path], { statuses: [0, 1] }).stdout
    : git(['diff', '--binary', base, '--', path]).stdout;
}
const patches = new Map(files.map((path) => [path, patch(path)]));
function bundle(items) {
  return Buffer.concat(items.map(({ path }) => patches.get(path)));
}
const fullPatch = bundle(rows);
const safeRows = rows.filter(({ state }) => state === 'new' || state === 'ready');
const safePatch = bundle(safeRows);
const overlaps = rows.filter(({ state }) => state === 'review' || state === 'removed-in-main');
const generated = overlaps.filter(({ path }) => /^flutter\/assets\/l10n\//.test(path));
const manualRows = overlaps.filter((row) => !generated.includes(row));
const againstMain = new Map();
let mainPatch = null;
const temp = mkdtempSync(join(tmpdir(), 'psygames-runner-review-'));
try {
  const index = join(temp, 'index');
  const check = (commit, input) => {
    git(['read-tree', commit], { index });
    git(['apply', '--cached', '--check', '-'], { index, input });
  };
  check(base, fullPatch);
  if (safeRows.length > 0) check(main, safePatch);
  for (const row of manualRows) {
    git(['read-tree', main], { index });
    const attempt = git(['apply', '--cached', '--3way', '-'], {
      index, input: patches.get(row.path), statuses: [0, 1, 128],
    });
    if (attempt.status !== 0) {
      row.threeWay = 'conflict';
      continue;
    }
    const result = git(['diff', '--cached', '--binary', main, '--', row.path], { index }).stdout;
    if (result.length > 0) {
      row.threeWay = 'clean-with-current-main';
      againstMain.set(row.path, result);
    } else {
      row.threeWay = 'changes-already-in-main';
    }
  }
  if (manualRows.every((row) => row.threeWay !== 'conflict')) {
    const candidate = Buffer.concat([safePatch, ...againstMain.values()]);
    if (candidate.length > 0) {
      check(main, candidate);
      mainPatch = candidate;
    }
  }
} finally {
  rmSync(temp, { recursive: true, force: true });
}

const root = 'flutter/lib/games/runner/';
const source = (path) => readFileSync(join(repo, path), 'utf8');
const nativeBoardDispatch = source(root + 'native_route_board_runner.dart');
const previewPath = 'flutter/lib/runner_pilot_preview.dart';
const preview = source(previewPath);
const members = new Map();
const modelPaths = new Map();
for (const path of files.filter((p) => p.startsWith(root) && p.endsWith('.dart'))) {
  for (const [, name] of source(path).matchAll(/^(?:abstract |final |sealed )?class (\w+)/gm)) {
    if (!modelPaths.has(name)) modelPaths.set(name, path);
  }
}
const directModels = {
  vocabularyRunnerRoute: 'pilot_run.dart', spaceRunnerRoute: 'pilot_run.dart',
  rotationFlightRoute: 'rotation_flight.dart', sprintRunnerRoute: 'sprint_runner.dart',
  sudokuRunnerRoute: 'sudoku_runner.dart', goodsRunnerRoute: 'goods_runner.dart',
  waterRunnerRoute: 'water_runner.dart', hanoiRunnerRoute: 'hanoi_runner.dart',
  visualRunnerRoute: 'visual_runner.dart', digitSpanRunnerRoute: 'digit_span_runner.dart',
  phonemeRunnerRoute: 'phoneme_runner.dart', flankerRunnerRoute: 'flanker_runner.dart',
  wordPairsRunnerRoute: 'word_pairs_runner.dart', breathRunnerRoute: 'breath_runner.dart',
  scholarsRunnerRoute: 'scholars_runner.dart', patternRunnerRoute: 'pattern_runner.dart',
  scaleRunnerRoute: 'scale_runner.dart', lexicalRunnerRoute: 'lexical_runner.dart',
  schulteRunnerRoute: 'schulte_runner.dart', stroopRunnerRoute: 'stroop_runner.dart',
  sokobanRunnerRoute: 'sokoban_runner.dart', semanticRunnerRoute: 'semantic_runner.dart',
};
const directRoutes = new Map([...source(root + 'pilot_screen.dart').matchAll(
  /^const (\w+Route) = '(\/games\/[^']+)';/gm,
)].map(([, name, route]) => [name, route]));
for (const [, constant, key, body] of preview.matchAll(
  /RunnerPreviewCard\(\s*entry:\s*(\w+Route),\s*key:\s*const Key\('([^']+)'\),([\s\S]*?)(?=RunnerPreviewCard\(|\n\];)/g,
)) {
  const builder = /builder:\s*\(_\)\s*=>\s*([\w.]+)\(/.exec(body)?.[1];
  if (!builder || !directRoutes.has(constant)) throw Error(`Unresolved preview card: ${key}`);
  members.set(directRoutes.get(constant), {
    key, builder, path: root + 'pilot_screen.dart', modelPath: root + directModels[constant],
  });
}
for (const [mode, constant] of [['balls', 'ballsRunnerRoute'], ['nuts', 'nutsRunnerRoute']]) {
  members.set(directRoutes.get(constant), {
    key: `preview-${mode}`, builder: `WaterRunnerEntry(mode: TubeRunnerMode.${mode})`,
    path: root + 'tube_runner_mode.dart', modelPath: root + 'water_runner.dart',
  });
}
for (const [type, file, builder, slugIndex] of [
  ['NativeBoardKind', 'native_board_runner.dart', 'NativeBoardRunnerEntry', 3],
  ['CognitiveRunnerKind', 'cognitive_runner_kind.dart', 'CognitiveRunnerEntry', 2],
  ['FollowupRunnerKind', 'followup_runner_kind.dart', 'FollowupRunnerEntry', 2],
  ['LabRunnerKind', 'lab_runner_kind.dart', 'FollowupRunnerEntry', 2],
]) {
  const path = root + file, dart = source(path);
  const values = dart.slice(dart.indexOf(`enum ${type} `), dart.indexOf(`  const ${type}(`));
  for (const item of values.matchAll(/^  (\w+)\(\s*'([^']+)'(?:,\s*'([^']+)')?/gm)) {
    const slug = item[slugIndex];
    const factory = new RegExp(`\\b${item[1]}\\s*=>\\s*([\\w.]+)\\(([^\\n]*)`).exec(dart);
    const nativeKind = factory?.[1] === 'NativeRouteBoardRunner.load'
      ? /NativeRouteBoardKind\.(\w+)/.exec(factory[2])?.[1] : null;
    const model = nativeKind == null ? factory?.[1] ?? null
      : new RegExp(`NativeRouteBoardKind\\.${nativeKind}\\s*=>\\s*(\\w+)\\(`).exec(nativeBoardDispatch)?.[1] ?? factory[1];
    members.set(`/games/${slug}-runner`, {
      key: `preview-${slug}`, builder: `${builder}(kind: ${type}.${item[1]})`, model, path,
      modelPath: modelPaths.get(model?.split('.')[0]) ?? path,
    });
  }
}
const inventory = JSON.parse(source(root + 'rollout_inventory.json'));
const games = new Map(inventory.groups.flatMap((hub) => hub.levels.filter((game) =>
  game.levelId != null).map((game) => [game.levelId, { ...game, hub: hub.name }])));
const routeIndex = inventory.playablePilots.map((item) => {
  const link = members.get(item.entry);
  if (link == null) throw Error(`No standalone launcher for ${item.entry}`);
  return { ...item, ...link, original: games.get(item.levelId) ?? null };
});
if (members.size !== routeIndex.length) throw Error('Catalogue and manifest have different route counts.');

mkdirSync(out, { recursive: true });
const identical = rows.filter(({ state }) => state === 'identical');
for (const row of generated) row.threeWay = 'regenerate-localizations';
mkdirSync(join(out, 'shared-review'));
for (const [i, row] of manualRows.entries()) {
  row.reviewPatch = `shared-review/${String(i + 1).padStart(2, '0')}-${basename(row.path)}.patch`;
  writeFileSync(join(out, row.reviewPatch), patches.get(row.path));
  if (againstMain.has(row.path)) {
    row.mainPatch = row.reviewPatch.replace(/\.patch$/, '.against-main.patch');
    writeFileSync(join(out, row.mainPatch), againstMain.get(row.path));
  }
}
writeFileSync(join(out, 'runner-lab-reference-base.patch'), fullPatch);
writeFileSync(join(out, 'runner-lab-clean-files.patch'), safePatch);
if (mainPatch != null) writeFileSync(join(out, 'runner-lab-against-main.patch'), mainPatch);
writeFileSync(join(out, 'FILES.json'), JSON.stringify({ base, comparedMain: main, combinedPatch: mainPatch == null ? null : 'runner-lab-against-main.patch', rows, omitted }, null, 2) + '\n');
writeFileSync(join(out, 'GAMES.json'), JSON.stringify(routeIndex, null, 2) + '\n');
const levelCount = routeIndex.filter((it) => it.levelId != null).length;
writeFileSync(join(out, 'GAMES.md'), [
  '# PsyGames — входы в отдельные раннеры',
  '',
  'Proposed route — справочный ID для интеграции, не маршрут, добавленный в приложение этим пакетом.',
  '',
  '| Хаб | Игра | Proposed route | Вход для проверок | Вызов | Файл логики |',
  '| --- | --- | --- | --- | --- | --- |',
  ...routeIndex.map(({ original, entry, key, builder, modelPath }) =>
    `| ${original?.hub ?? 'Демо'} | ${original?.title ?? 'Орбита'} | \`${entry}\` | \`${key}\` | \`${builder}\` | \`${modelPath}\` |`),
  '',
].join('\n'));
writeFileSync(join(out, 'README.md'), [
  '# PsyGames 3D — пакет для ручной интеграции',
  '',
  `Готовых входов в отдельном каталоге: ${levelCount}/${inventory.counts.level} + демо «Орбита». Пакет не изменяет хабы, обычные тропы, навигационный реестр или TestFlight.`,
  `База исходного патча: \`${base}\`. Сверено с main: \`${main}\`.`,
  '',
  '- **GAMES.md** — исходная игра, будущий адрес, ключ тестового каталога и точный вызов для каждого уровня.',
  ...(mainPatch == null ? [] : ['- **runner-lab-against-main.patch** — один выборочный патч на указанный снимок main, включая сведённые общие исходники. Совместное `git apply --cached --check` прошло. Проверь пересечения ниже; не применяй этот файл вместе с чистым и отдельными патчами.']),
  `- **runner-lab-clean-files.patch** — ${safeRows.length} файлов, отсутствующих или нетронутых в указанном main; \`git apply --cached --check\` прошёл на его снимке. Это заготовка без пересекающихся изменений, не автономная полная сборка.`,
  `- **shared-review/** — ${manualRows.length} общих исходника, для которых сохранены отдельные куски. Файл \`*.against-main.patch\` означает, что Git свёл этот кусок с текущим main в проверочном индексе; это предложение для ревью, main не менялся.`,
  `- ${generated.length} сгенерированных словарей не склеивать вручную: после согласования изменений \`LanguageContext.tsx\` заново запустить \`node tools/embed-l10n.mjs\` из flutter/.`,
  `- **FILES.json** — состояние каждого файла; ${identical.length} уже совпадают и не включены в чистый патч.`,
  '- **runner-lab-reference-base.patch** — полный diff лаборатории только относительно указанной старой базы. На текущий main целиком не накатывать.',
  '',
  'Запуск после подготовки исходников: из flutter/ выполнить `flutter run -d <ID> -t lib/runner_pilot_preview.dart`. Это локальный нативный каталог, WebView не открывается. Подключение карточек в хабах — отдельная работа Claude.',
  '',
  '## Пересечения с main',
  '',
  ...(manualRows.length ? manualRows.map(({ path, reviewPatch, mainPatch, threeWay }) =>
    `- \`${path}\` → [исходный кусок](${reviewPatch})${mainPatch ? `; [результат сведения с main](${mainPatch})` :
      threeWay === 'changes-already-in-main' ? '; изменения уже есть в main' : '; нужен ручной разбор'}`) : ['Пересечений в исходниках нет для проверенной ревизии.']),
  '',
  '## Не переносить из черновой ветки',
  '',
  ...omitted.map((path) => `- \`${path}\``),
  '',
].join('\n'));
console.log(JSON.stringify({ base, main, levelCount, files: files.length, safe: safeRows.length,
  overlappingSources: manualRows.length, threeWayClean: againstMain.size,
  regenerated: generated.length, identical: identical.length, omitted: omitted.length,
  combinedPatch: mainPatch != null, out }, null, 2));
