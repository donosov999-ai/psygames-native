#!/usr/bin/env node
/* psygames-export-sudoku-boards · VER 1 · 01.10.2026 · psygames-sudoku-claude-mac */
/**
 * ДОСКИ «СУДОКУ» ДЛЯ НАТИВНОГО ЭКРАНА — ПРОГОНОМ ЖИВОГО ГЕНЕРАТОРА НА TS.
 *
 * 🔴 ЗАЧЕМ ФАЙЛ (задача 6e9cedbc). Нативный экран играет доски ДАННЫМИ
 * (`flutter/lib/games/sudoku/levels.dart`, `modes.dart`), а генератор живёт в вебе
 * (`frontend/src/services/sudoku-grade.ts`). 23.09.2026 доски выгрузили боевым путём, но
 * сам скрипт выгрузки в репозиторий не попал: замер 30.09 и 01.10 — ни одного упоминания
 * четырёх файлов вне загрузчиков Dart. Без него новое правило не доезжает до экрана, а
 * поле, дописанное в JSON руками, стирает первая же пересборка.
 *
 * Пишет четыре файла в `flutter/assets/levels/`:
 *   · sudoku-ladder.json         — `levelConfig` 1…SUDOKU_LAST_LEVEL и `RATING_LADDER` банка;
 *   · sudoku-bank.json           — байт в байт `frontend/src/services/sudoku-bank/boards.json`;
 *   · sudoku-variant-boards.json — по --per-level досок на каждую НЕбанковскую ступень тем же
 *     путём, что экран (`app/games/sudoku.tsx`, buildBoard): `logicalBuilder(ступень, blanks, …,
 *     {budgetMs: 2200, tier: roadTier(ступень, дорога по умолчанию), look:
 *     selectionLookForLevel(ступень)})` и цикл шагов `runSteps` — без кадров экрана;
 *   · sudoku-road-boards.json    — доски дорог «полегче» и «пожёстче»: по --per-road на каждую
 *     вариантную ступень, полоса `roadTier`, пустые `roadLevelConfig` (как веб-экран на дороге);
 *   · sudoku-modes.json          — небоскрёбы и неравенства: `sideBoardForStep`, по --per-step
 *     досок на ступень мини-лестницы.
 * И эталоны правил для пробы `flutter/test/sudoku_rules_test.dart` —
 * `flutter/test/fixtures/sudoku-rules-reference.json`: по доске на КАЖДЫЙ вариант лестницы и
 * режимов, 40 ходов «цифра в клетку» с ответом живого ядра (`isValid` И `overlayOk` — натив
 * держит оба в одной `isValid`). 🔴 Эталоны 23.09 выгружались без скрипта и без вариантов с
 * показанными подсказками (чётность, Кропки, сэндвич) — поэтому их выброс из разбора натива
 * прошёл пробу и уехал в Play 2.56.2 (задача 450c0211).
 *
 * НОВОЕ ПРАВИЛО ДОЕЗЖАЕТ САМО. Список ступеней — это `levelConfig`: поставил вариант на
 * ступень там — следующий прогон выгрузит его доски. Геометрия переносится полями результата
 * генератора как есть (GEOMETRY_FIELDS ниже). Генератор вернул поле, которого в списке нет, —
 * скрипт ПАДАЕТ, а не теряет его молча: новое поле — строка в GEOMETRY_FIELDS и чтение в
 * `BoardGeometry.fromJson` (`flutter/lib/games/sudoku/rules.dart`).
 *
 * КАЖДАЯ ДОСКА ПРОВЕРЯЕТСЯ ДО ЗАПИСИ тем же ядром:
 *   · подсказки совпадают с решением, решение законно по правилам своего варианта;
 *   · решение единственно — `countSolutions(…, limit 2)`; исчерпанный бюджет перебора
 *     считается «не единственно» — ошибка в безопасную сторону;
 *   · мера сходится — повторный `gradePuzzle` закрывает доску той же ступенью, что записана;
 *   · на ступени нет двух одинаковых досок.
 * Не прошла — пересборка с другим зерном; не вышло за 6 попыток — скрипт падает с причиной.
 *
 * ЗЕРНО. `Math.random` всего ядра подменён сеяным генератором; зерно — (база, ступень, номер
 * доски, попытка). Но сборка зависит ещё и от бюджета по НАСТЕННЫМ часам (2200 мс, как у
 * экрана): на нагруженной машине копание успевает меньше. Поэтому пересборку сравнивать
 * СМЫСЛОМ — число досок, ступени техник, варианты, — а не байтами; сводку скрипт печатает сам.
 *
 * Запуск (из корня репозитория):
 *   node flutter/tools/export-sudoku-boards.cjs                       — всё (десятки минут)
 *   node flutter/tools/export-sudoku-boards.cjs --levels=42-45,50     — только эти ступени,
 *                                                                       остальные из файла
 *   node flutter/tools/export-sudoku-boards.cjs --no-boards --no-modes — лестница, банк, эталоны
 *                                                                       правил (секунды)
 *   --extend-modes --no-boards --no-roads --no-rules дописывает только новые ступени режимов.
 *   флаги: --per-level=12 --per-step=6 --per-road=6 --seed=1 --modes=towers,unequal,killer,free --no-roads --no-rules --dry
 *          (собрать и проверить, ничего не записывая)
 * После выгрузки: cd flutter && flutter test test/sudoku_levels_test.dart
 * Сторож расхождения веба и натива: frontend/src/__tests__/sudoku-native-boards-drift.test.ts.
 */
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const root = path.resolve(__dirname, '../..');
const src = path.join(root, 'frontend/src');
const outDir = path.join(root, 'flutter/assets/levels');
const ts = require(path.join(root, 'frontend/node_modules/typescript'));
const meow9 = require('./meow9-ladder.cjs');

// ── Флаги ───────────────────────────────────────────────────────────────────────────
const KNOWN = new Set(['levels', 'per-level', 'per-step', 'per-road', 'seed', 'modes', 'dry', 'no-boards', 'no-roads', 'no-modes', 'no-rules', 'extend-modes', 'variant-modes', 'seconds', 'out']);
const args = {};
for (const a of process.argv.slice(2)) {
  const m = /^--([a-z-]+)(?:=(.*))?$/.exec(a);
  if (!m || !KNOWN.has(m[1])) throw Error(`непонятный аргумент «${a}»; есть: ${[...KNOWN].map((k) => '--' + k).join(' ')}`);
  args[m[1]] = m[2] ?? true;
}
const PER_LEVEL = Number(args['per-level'] ?? 12);
const PER_STEP = Number(args['per-step'] ?? 6);
const BASE_SEED = Number(args.seed ?? 1);
const DRY = Boolean(args.dry || args['variant-modes']);
const ATTEMPTS = 6;

// ── Ядро на TS — в ОДНОЙ песочнице: у всех модулей общий Math, значит и сеяный random ──
let rngState = 1;
function rng() {   // mulberry32
  rngState = (rngState + 0x6d2b79f5) | 0;
  let t = rngState;
  t = Math.imul(t ^ (t >>> 15), t | 1);
  t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
}
function seedFor(...parts) {   // FNV-1a по строке частей
  let h = 0x811c9dc5;
  for (const ch of parts.join('|')) h = Math.imul(h ^ ch.codePointAt(0), 0x01000193);
  return h | 0;
}
const ctx = vm.createContext({ console, __rng: rng });
vm.runInContext('Math.random = __rng;', ctx);

// Подписи вариантов ядро берёт из словаря (React-контекст) — выгрузке они не нужны.
const STUBS = { [path.join(src, 'contexts/LanguageContext')]: { translateFor: (_lang, key) => key },
  // Кэш уровней держит хранилище телефона; выгрузке нужны только чистые функции дорог.
  [path.join(src, 'services/levelCache')]: {} };

const seen = new Map();
function resolve(from, dep) {
  let p;
  if (dep.startsWith('@/')) p = path.join(root, 'frontend', dep.slice(2));
  else if (dep.startsWith('.')) p = path.resolve(path.dirname(from), dep);
  else throw Error(`ядро судоку обязано быть чистым, а ${path.relative(root, from)} зовёт «${dep}»`);
  const bare = p.replace(/\.(ts|tsx|js)$/, '');
  if (STUBS[bare]) return { stub: bare };
  for (const c of [p, `${bare}.ts`, `${bare}.tsx`, path.join(bare, 'index.ts')]) {
    if (fs.existsSync(c) && fs.statSync(c).isFile()) return { file: c };
  }
  throw Error(`не найден модуль «${dep}» из ${path.relative(root, from)}`);
}
function load(file) {
  if (seen.has(file)) return seen.get(file).exports;
  const module = { exports: {} };
  seen.set(file, module);
  if (file.endsWith('.json')) {
    module.exports = JSON.parse(fs.readFileSync(file, 'utf8'));
    return module.exports;
  }
  const js = ts.transpileModule(fs.readFileSync(file, 'utf8'), {
    fileName: file,
    compilerOptions: { target: ts.ScriptTarget.ES2022, module: ts.ModuleKind.CommonJS, esModuleInterop: true },
  }).outputText;
  const run = vm.runInContext(`(function (module, exports, require) {${js}\n})`, ctx, { filename: file });
  run(module, module.exports, (dep) => {
    const r = resolve(file, dep);
    return r.stub ? STUBS[r.stub] : load(r.file);
  });
  return module.exports;
}
const core = load(path.join(src, 'services/sudoku-core.ts'));
const grade = load(path.join(src, 'services/sudoku-grade.ts'));
const roads = load(path.join(src, 'services/sudoku-roads.ts'));
const schro = load(path.join(src, 'services/sudoku-schrodinger.ts'));
const mods = load(path.join(src, 'services/sudoku-modifiers.ts'));
const sideModes = load(path.join(src, 'services/sudoku-modes.ts'));
const bank = load(path.join(src, 'services/sudoku-bank/index.ts'));

// Конец лестницы — константа экрана; экран целиком в песочницу не грузится (React Native).
const screenSrc = fs.readFileSync(path.join(root, 'frontend/app/games/sudoku.tsx'), 'utf8');
const lastMatch = /const SUDOKU_LAST_LEVEL = (\d+);/.exec(screenSrc);
if (!lastMatch) throw Error('в frontend/app/games/sudoku.tsx не найдена «const SUDOKU_LAST_LEVEL = N;» — где теперь конец лестницы?');
const LAST = Number(lastMatch[1]);

const today = new Date();
const STAMP = `${String(today.getDate()).padStart(2, '0')}.${String(today.getMonth() + 1).padStart(2, '0')}.${today.getFullYear()}`;
const write = (name, obj) => {
  if (DRY) return;
  fs.writeFileSync(path.join(outDir, name), `${JSON.stringify(obj)}\n`);
};
const readOld = (name) => {
  try { return JSON.parse(fs.readFileSync(path.join(outDir, name), 'utf8')); } catch { return null; }
};

// ── 1. Лестница и банк — быстро и без случайности ─────────────────────────────────────
// Банк — классика 9×9 и ступени со своей полосой банка (`bankRating`: Wordoku, звери).
const isBankLevel = (cfg) => (cfg.variant === 'none' || cfg.bankRating !== undefined) && cfg.N === bank.BANK_N;
const bankBands = new Map();
for (const r of JSON.parse(fs.readFileSync(path.join(src, 'services/sudoku-bank/boards.json'), 'utf8')).rows) bankBands.set(Math.round(r.r * 10), (bankBands.get(Math.round(r.r * 10)) ?? 0) + 1);
const ladder = [];
for (let lv = 1; lv <= LAST; lv++) {
  const c = core.levelConfig(lv);
  if (c.bankRating !== undefined && (bankBands.get(Math.round(c.bankRating * 10)) ?? 0) < 20) {
    throw Error(`ступень ${lv}: полоса банка ${c.bankRating} — ${bankBands.get(Math.round(c.bankRating * 10)) ?? 0} досок, нужно ≥ 20`);
  }
  ladder.push({
    level: lv, n: c.N, br: c.BR, bc: c.BC, blanks: c.blanks, variant: c.variant, hintMax: c.hintMax, lives: c.lives,
    ...(c.bankRating !== undefined ? { rating: c.bankRating } : {}),
  });
}
if (!args['extend-modes']) write('sudoku-ladder.json', {
  выгружено: STAMP,
  источник: 'frontend/src/services/sudoku-core.ts levelConfig + sudoku-bank RATING_LADDER',
  ladder,
  // Последняя полоса в TS открыта (`upTo: Infinity`), а JSON пишет Infinity как null —
  // и Dart (`(r['upTo'] as num)`) упал бы на загрузке. Выгрузка 23.09 писала 1e9: держим её.
  ratingRows: bank.RATING_LADDER.map((r) => ({ upTo: Number.isFinite(r.upTo) ? r.upTo : 1000000000, rating: r.rating })),
});
if (!DRY) fs.copyFileSync(path.join(src, 'services/sudoku-bank/boards.json'), path.join(outDir, 'sudoku-bank.json'));
console.error(`лестница: ${LAST} ступеней, полос банка ${bank.RATING_LADDER.length}; банк скопирован${DRY ? ' (--dry: не записано)' : ''}`);

// ── 2. Проверка доски тем же ядром ────────────────────────────────────────────────────
const GEOMETRY_FIELDS = ['regions', 'parity', 'kropki', 'sandwich', 'thermo', 'arrow', 'cages', 'whisper', 'renban', 'regionsum', 'palindrome', 'between', 'lockout', 'xv', 'littlekiller', 'xsums', 'cipher', 'fog', 'chaos'];
const MODE_FIELDS = ['towers', 'unequal'];
/** Поля, которые ядро проверяет как ПОКАЗАННЫЕ подсказки (`overlayOk`): единственность и мера
 *  обязаны их видеть. Пропустить поле — доска «не единственна» (01.10: так выгрузка сама
 *  поймала линии шёпота, не попавшие в прежний явный список). */
const OVERLAY_FIELDS = ['parity', 'kropki', 'sandwich', 'unequal', 'towers', 'whisper', 'renban', 'regionsum', 'palindrome', 'between', 'lockout', 'xv', 'littlekiller', 'xsums', 'cipher'];
// Клетка — одна цифра, поэтому строка без разделителя. 🔴 НО у клеток Шрёдингера коды 1..10 и
// 100+ (encodeS): склеенные, они неоднозначны («10» — код 10 или код 1 и пустая клетка), и натив
// читал бы мусор. Доска, где есть код больше 9, пишется через запятую; обычные — как прежде.
const toStr = (g) => (g.some((row) => row.some((v) => v > 9))
  ? g.map((row) => row.join(',')).join(',')
  : g.map((row) => row.join('')).join(''));

/** Причина брака или null. `gen` — результат генератора, `tier` — что пойдёт в файл. */
function defect(gen, N, BR, BC, variant, tier) {
  const unknown = Object.keys(gen).filter((k) => !['puzzle', 'solution', ...GEOMETRY_FIELDS, ...MODE_FIELDS].includes(k) && gen[k] != null);
  if (unknown.length) {
    throw Error(`генератор вернул поле(я) ${unknown.join(', ')} (вариант ${variant}), а выгрузка их не переносит — `
      + 'добавь в GEOMETRY_FIELDS и в BoardGeometry.fromJson, иначе доска уедет без правила');
  }
  const P = gen.puzzle, S = gen.solution;
  // Клетки Шрёдингера: в доске коды encodeS (цифры 0–9 и пары) — своя проверка тем же ядром.
  if (variant === 'schrodinger') return defectSchrodinger(P, S, tier);
  if (variant === 'doublers' || variant === 'negators') return defectModifiers(P, S, gen.cages, variant, tier);
  const ov = Object.fromEntries(OVERLAY_FIELDS.map((f) => [f, gen[f]]));
  // Самосборка: областей в доске нет — их обязаны вывести подсказки границ; дальше доска проверяется
  // как кривые блоки по выведенным областям (единственность цифр — перебором).
  let regions = gen.regions, countAs = variant;
  if (gen.chaos) {
    if (gen.regions) return 'разбиение самосборки уехало в доску — игрок увидел бы ответ';
    const cg = grade.gradeChaos(P, gen.chaos, N, BR, BC);
    if (!cg.regions) return 'подсказки границ не выводят разбиение';
    regions = cg.regions; countAs = 'jigsaw';
  }
  for (let r = 0; r < N; r++) {
    for (let c = 0; c < N; c++) {
      const v = S[r][c];
      if (!(v >= 1 && v <= N)) return `решение неполное в ${r},${c}`;
      if (P[r][c] !== 0 && P[r][c] !== v) return `подсказка ${r},${c} не совпадает с решением`;
      const g = S.map((row) => row.slice());
      g[r][c] = 0;
      if (!core.isValid(g, r, c, v, N, BR, BC, variant, regions, gen.thermo, gen.arrow, gen.cages, gen.unequal, gen.towers)
        || !core.overlayOk(g, r, c, v, N, ov)) return `решение нарушает правило «${variant}» в ${r},${c}`;
    }
  }
  // Исчерпанный бюджет countSolutions возвращает как «limit решений» — различаем по остатку.
  // Замер 01.10.2026: из 876 досок бюджет кончился у двух (L36 kropki, L44 thermo), обе на
  // деле единственны (582 747 и 445 371 шаг); пересборка такой доски дешевле лишних 30 с.
  const budget = { steps: 400000 };
  const solutions = core.countSolutions(P.map((row) => row.slice()), N, BR, BC, countAs, regions, 2,
    budget, gen.thermo, gen.arrow, gen.cages, ov);
  if (budget.steps < 0) return 'перебор не уложился в 400 000 шагов — единственность не доказана';
  if (solutions !== 1) return solutions === 0 ? 'решений нет' : 'решение НЕ единственно';
  // Туман — не подсказка, а закрытый обзор: мера та, что копала доску, — под туманом (gradeFog).
  const again = gen.chaos ? grade.gradeChaos(P, gen.chaos, N, BR, BC)
    : gen.fog ? grade.gradeFog(P, gen.fog, { N, BR, BC, variant: 'none' })
    : grade.gradePuzzle(P, { N, BR, BC, variant, regions: gen.regions, thermo: gen.thermo, arrow: gen.arrow,
      cages: gen.cages, ...ov });
  if (!again.solved) return 'мера не закрывает доску';
  if (again.tier !== tier) return `мера не сходится: записано ${tier}, повторный замер ${again.tier}`;
  return null;
}

/** Брак доски Шрёдингера: ряды честные, подсказки совпадают с решением, решение одно, мера сходится. */
function defectSchrodinger(P, S, tier) {
  const sol = schro.decodeGridS(S), puz = schro.decodeGridS(P);
  for (let i = 0; i < 9; i++) {
    for (const cells of [
      Array.from({ length: 9 }, (_, j) => [i, j]),
      Array.from({ length: 9 }, (_, j) => [j, i]),
      Array.from({ length: 9 }, (_, j) => [Math.floor(i / 3) * 3 + Math.floor(j / 3), (i % 3) * 3 + (j % 3)]),
    ]) {
      const ds = cells.flatMap(([r, c]) => sol[r][c]).sort((a, b) => a - b).join('');
      if (ds !== '0123456789') return `ряд ${i}: цифры 0–9 не по разу`;
      if (cells.filter(([r, c]) => sol[r][c].length === 2).length !== 1) return `ряд ${i}: клеток Шрёдингера не одна`;
    }
  }
  for (let r = 0; r < 9; r++) for (let c = 0; c < 9; c++) {
    if (P[r][c] !== 0 && P[r][c] !== S[r][c]) return `подсказка ${r},${c} не совпадает с решением`;
  }
  const budget = { steps: 400000 };
  const n = schro.countS(puz, 2, budget);
  if (budget.steps < 0) return 'перебор не уложился в 400 000 шагов — единственность не доказана';
  if (n !== 1) return n === 0 ? 'решений нет' : 'решение НЕ единственно';
  const again = grade.gradeSchrodinger(P);
  if (!again.solved) return 'мера не закрывает доску';
  if (again.tier !== tier) return `мера не сходится: записано ${tier}, повторный замер ${again.tier}`;
  return null;
}

/**
 * Брак доски удвоителей/отрицательных: решение — честное судоку, подсказки совпадают, группы есть и
 * без повторов, цифры И нарушители единственны перебором, мера сходится. Нарушителей в доске нет —
 * их выводит игрок; перебор находит их сам.
 */
function defectModifiers(P, S, cages, kind, tier) {
  if (!cages) return 'у доски нет групп — суммам не на чем стоять';
  for (let i = 0; i < 9; i++) {
    for (const cells of [
      Array.from({ length: 9 }, (_, j) => [i, j]),
      Array.from({ length: 9 }, (_, j) => [j, i]),
      Array.from({ length: 9 }, (_, j) => [Math.floor(i / 3) * 3 + Math.floor(j / 3), (i % 3) * 3 + (j % 3)]),
    ]) if (cells.map(([r, c]) => S[r][c]).sort().join('') !== '123456789') return `ряд ${i}: не судоку`;
  }
  for (let r = 0; r < 9; r++) for (let c = 0; c < 9; c++) {
    if (P[r][c] !== 0 && P[r][c] !== S[r][c]) return `подсказка ${r},${c} не совпадает с решением`;
  }
  for (const cs of cages.cells.filter(Boolean)) if (new Set(cs.map(([r, c]) => S[r][c])).size !== cs.length) return 'цифры в группе повторяются';
  const budget = { steps: 400000 };
  const n = mods.countM(P, cages, kind, 2, budget);
  if (budget.steps < 0) return 'перебор не уложился в 400 000 шагов — единственность не доказана';
  if (n !== 1) return n === 0 ? 'решений нет' : 'решение НЕ единственно';
  const again = grade.gradeModifiers(P, cages, kind);
  if (!again.solved) return 'мера не закрывает доску';
  if (again.tier !== tier) return `мера не сходится: записано ${tier}, повторный замер ${again.tier}`;
  return null;
}

/** Собрать доску, пока не пройдёт проверку; на ступени без повторов. */
function buildChecked(label, taken, make, maxAttempts = ATTEMPTS) {
  const why = [];
  for (let attempt = 0; attempt < maxAttempts; attempt++) {
    const started = Date.now();
    const { gen, tier, N, BR, BC, variant, rejected } = make(attempt);
    let d = rejected ?? (tier === null ? 'мера не закрыла доску при сборке' : null);
    if (!d) d = defect(gen, N, BR, BC, variant, tier);
    const key = toStr(gen.puzzle);
    if (!d && taken.has(key)) d = 'повтор доски на ступени';
    if (!d) { taken.add(key); return { gen, tier, ms: Date.now() - started, attempts: attempt + 1 }; }
    // Брак печатается сразу: «не единственно» здесь значит, что ВЕБ выдаёт такую доску людям.
    console.error(`  ↻ ${label}, попытка ${attempt + 1}: ${d}`);
    why.push(d);
  }
  throw Error(`${label}: ни одна из ${maxAttempts} попыток не прошла проверку — ${why.join(' · ')}`);
}

const histogram = (xs) => {
  const m = new Map();
  for (const x of xs) m.set(x, (m.get(x) ?? 0) + 1);
  return [...m].sort((a, b) => (a[0] ?? -1) - (b[0] ?? -1)).map(([k, v]) => `${k ?? '—'}×${v}`).join(' ');
};

// ── 2б. Режимы-варианты: доски сложнее лестницы ───────────────────────────────────────
/*
 * Каждый вариант лестницы открывается и отдельным режимом (`/games/sudoku?mode=thermo`).
 * Первые уровни режима — те же ступени лестницы, дальше шесть уровней сложнее. Сложность —
 * ступень техник, а при равной ступени цена вывода (`Grade.cost`): заготавливаем много досок,
 * проверяем каждую и берём самые дорогие по возрастанию. Перебор не допускается: доска обязана
 * браться логикой.
 *   node flutter/tools/export-sudoku-boards.cjs --variant-modes=thermo --seconds=120 --out=/путь
 */
if (args['variant-modes']) {
  const HARD_LEVELS = 6, HARD_PER_LEVEL = 4;
  const gradeAny = (P, g, variant, N, BR, BC) => variant === 'schrodinger' ? grade.gradeSchrodinger(P)
    : variant === 'doublers' || variant === 'negators' ? grade.gradeModifiers(P, g.cages, variant)
    : g.chaos ? grade.gradeChaos(P, g.chaos, N, BR, BC)
    : g.fog ? grade.gradeFog(P, g.fog, { N, BR, BC, variant: 'none' })
    : grade.gradePuzzle(P, { N, BR, BC, variant, ...g });
  const parse = (p, N) => {
    const xs = p.includes(',') ? p.split(',').map(Number) : [...p].map(Number);
    return Array.from({ length: N }, (_, r) => xs.slice(r * N, r * N + N));
  };
  // «XV» и аргайл копание логикой бросает на полпути (замер 30.12.2026: 50 цифр на доске, ступень 1),
  // поэтому у них цифры снимаем по одной с готового решения, пока доска берётся логикой.
  const DIG_FROM_FULL = new Set(['xv', 'argyle']);
  const digFromFull = (gen, c, variant) => {
    const P = gen.solution.map((row) => row.slice());
    const order = Array.from({ length: c.N * c.N }, (_, i) => i);
    for (let i = order.length - 1; i > 0; i--) { const j = Math.floor(rng() * (i + 1)); [order[i], order[j]] = [order[j], order[i]]; }
    let last = null;
    for (const i of order) {
      const y = Math.floor(i / c.N), x = i % c.N, was = P[y][x];
      P[y][x] = 0;
      const g = gradeAny(P, gen, variant, c.N, c.BR, c.BC);
      if (g.solved && g.tier <= 7 && grade.solvedSameBoard(g, gen.solution)) last = g; else P[y][x] = was;
    }
    return { gen: { ...gen, puzzle: P }, grade: last };
  };
  const mid = (xs) => [...xs].sort((a, b) => a - b)[Math.floor(xs.length / 2)];
  for (const variant of String(args['variant-modes']).split(',')) {
    const own = ladder.filter((row) => row.variant === variant);
    if (!own.length) throw Error(`--variant-modes: варианта «${variant}» нет в лестнице`);
    const now = readOld('sudoku-variant-boards.json').boards.filter((b) => b.variant === variant)
      .map((b) => gradeAny(parse(b.puzzle, b.n), b.geometry, variant, b.n, b.br, b.bc));
    const top = own[own.length - 1], c = core.levelConfig(top.level);
    const taken = new Set(), pool = [], bad = new Map();
    const until = Date.now() + Number(args.seconds ?? 120) * 1000;
    for (let i = 0; Date.now() < until; i++) {
      rngState = seedFor(BASE_SEED, 'variant-mode', variant, i);
      const r = grade.generateLogical(top.level, c.blanks, c.N, c.BR, c.BC, variant,
        { budgetMs: 1500, tier: { min: 7, max: 7 }, digCap: 72 });
      if (DIG_FROM_FULL.has(variant)) Object.assign(r, digFromFull(r.gen, c, variant));
      let why = r.grade.solved && r.grade.tier <= 7 ? null : 'не берётся логикой';
      const key = toStr(r.gen.puzzle);
      if (!why && taken.has(key)) why = 'повтор';
      if (!why) why = defect(r.gen, c.N, c.BR, c.BC, variant, r.grade.tier);
      if (why) { bad.set(why, (bad.get(why) ?? 0) + 1); continue; }
      taken.add(key);
      const geometry = {};
      for (const f of GEOMETRY_FIELDS) if (r.gen[f] != null) geometry[f] = r.gen[f];
      pool.push({ variant, n: c.N, br: c.BR, bc: c.BC, puzzle: key, solution: toStr(r.gen.solution),
        tier: r.grade.tier, cost: r.grade.cost, geometry });
    }
    const need = HARD_LEVELS * HARD_PER_LEVEL;
    pool.sort((a, b) => a.tier - b.tier || a.cost - b.cost);
    const hard = pool.slice(-need).map((b, i) => ({ step: own.length + 1 + Math.floor(i / HARD_PER_LEVEL), ...b }));
    const steps = [...new Set(hard.map((b) => b.step))].map((s) => hard.filter((b) => b.step === s));
    console.log(`${variant.padEnd(13)} было ${own.length} ур., ступень ${mid(now.map((g) => g.tier))} цена ${mid(now.map((g) => g.cost))}`
      + ` (макс ${Math.max(...now.map((g) => g.cost))}); набрано ${pool.length}; новые: `
      + steps.map((bs) => `${mid(bs.map((b) => b.tier))}/${mid(bs.map((b) => b.cost))}`).join(' ')
      + `  брак ${JSON.stringify(Object.fromEntries(bad))}`);
    fs.writeFileSync(path.join(String(args.out), `${variant}.json`), JSON.stringify(hard));
  }
  process.exit(0);
}

// ── 3. Доски вариантных ступеней ──────────────────────────────────────────────────────
function parseLevels(spec) {
  const set = new Set();
  for (const part of String(spec).split(',')) {
    const m = /^(\d+)(?:-(\d+))?$/.exec(part.trim());
    if (!m) throw Error(`--levels: непонятно «${part}»`);
    for (let lv = Number(m[1]); lv <= Number(m[2] ?? m[1]); lv++) set.add(lv);
  }
  return set;
}

if (!args['no-boards']) {
  const boardLevels = ladder.filter((row) => !isBankLevel(core.levelConfig(row.level))).map((row) => row.level);
  const only = args.levels ? parseLevels(args.levels) : null;
  if (only) {
    for (const lv of only) {
      if (!boardLevels.includes(lv)) throw Error(`--levels: ступень ${lv} не вариантная (банк или за концом лестницы ${LAST})`);
    }
  }
  const old = readOld('sudoku-variant-boards.json');
  const oldByLevel = new Map();
  for (const b of old?.boards ?? []) (oldByLevel.get(b.level) ?? oldByLevel.set(b.level, []).get(b.level)).push(b);

  const road = roads.DEFAULT_SUDOKU_ROAD;
  const boards = [];
  const report = [];
  const t0 = Date.now();
  for (const lv of boardLevels) {
    const c = core.levelConfig(lv);
    if (only && !only.has(lv)) {
      const kept = oldByLevel.get(lv) ?? [];
      const stale = kept.filter((b) => b.variant !== c.variant || b.n !== c.N || b.br !== c.BR || b.bc !== c.BC);
      if (!kept.length || stale.length) {
        throw Error(`ступень ${lv}: в файле ${kept.length ? `вариант ${kept[0].variant}` : 'досок нет'}, а levelConfig даёт ${c.variant} `
          + `${c.N}×${c.N} — пересобери её: --levels=${lv}`);
      }
      boards.push(...kept);
      continue;
    }
    if (c.variant === 'friends') {
      // «Мяу — друзья» 9×9: генератора на TS нет — доски из выгрузки MindLab (meow9-ladder.cjs).
      const rows = meow9.friendsRows(lv, core.levelConfig, readOld(meow9.MEOW9_ASSET));
      const line = `L${String(lv).padStart(2)} ${c.variant.padEnd(12)} ${rows.length} досок из ${meow9.MEOW9_ASSET}`;
      console.error(line);
      report.push(line);
      boards.push(...rows);
      continue;
    }
    const taken = new Set();
    const made = [];
    for (let i = 0; i < PER_LEVEL; i++) {
      const r = buildChecked(`ступень ${lv} (${c.variant}), доска ${i + 1}`, taken, (attempt) => {
        rngState = seedFor(BASE_SEED, 'level', lv, i, attempt);
        const b = grade.logicalBuilder(lv, c.blanks, c.N, c.BR, c.BC, c.variant, {
          budgetMs: 2200, tier: roads.roadTier(lv, road), look: grade.selectionLookForLevel(lv),
        });
        let best;
        for (let n = 1; n <= Math.max(1, b.steps); n++) {
          best = b.step(n);
          if (b.enough(best)) break;
        }
        return { gen: best.gen, tier: best.grade.solved ? best.grade.tier : null, N: c.N, BR: c.BR, BC: c.BC, variant: c.variant };
      });
      const geometry = {};
      for (const f of GEOMETRY_FIELDS) if (r.gen[f] != null) geometry[f] = r.gen[f];
      made.push({ level: lv, variant: c.variant, n: c.N, br: c.BR, bc: c.BC,
        puzzle: toStr(r.gen.puzzle), solution: toStr(r.gen.solution), tier: r.tier, geometry, _ms: r.ms, _attempts: r.attempts });
    }
    const before = oldByLevel.get(lv) ?? [];
    const line = `L${String(lv).padStart(2)} ${c.variant.padEnd(12)} было ${String(before.length).padStart(2)} [${histogram(before.map((b) => b.tier))}]`
      + ` → стало ${made.length} [${histogram(made.map((b) => b.tier))}]`
      + `  ${Math.round(made.reduce((s, b) => s + b._ms, 0) / 1000)} с, попыток сверх одной: ${made.reduce((s, b) => s + b._attempts - 1, 0)}`;
    console.error(line);
    report.push(line);
    for (const b of made) { delete b._ms; delete b._attempts; boards.push(b); }
  }
  write('sudoku-variant-boards.json', { выгружено: STAMP, boards });
  console.error(`вариантные доски: ${boards.length} на ${boardLevels.length} ступенях за ${Math.round((Date.now() - t0) / 1000)} с`
    + `${only ? ` (пересобраны: ${[...only].join(', ')})` : ''}`);
}

// ── 3б. Доски дорог «полегче» и «пожёстче» ─────────────────────────────────────────────
/*
 * 🔴 ДОРОГА — ЭТО ДРУГАЯ ДОСКА, А НЕ ДРУГАЯ ЦИФРА (задача b5df5096, сверка 138f7818). Веб на
 * дороге строит доску со сдвинутой полосой техник (`roadTier`) и своим числом пустых
 * (`roadLevelConfig`) — это и есть «полегче / пожёстче» (services/sudoku-roads.ts, шапка
 * «ЧЕМ ДОРОГИ ОТЛИЧАЮТСЯ НА САМОМ ДЕЛЕ»). Нативный экран играет доски данными, поэтому для
 * каждой вариантной ступени здесь по --per-road досок на каждую НЕобычную дорогу тем же путём,
 * что веб-экран на этой дороге. Обычная дорога — sudoku-variant-boards.json выше. Банковские
 * ступени дорога сдвигает полосой банка (bankRating со сдвигом), досок им не нужно.
 */
if (!args['no-roads']) {
  const PER_ROAD = Number(args['per-road'] ?? 6);
  const extra = roads.SUDOKU_ROADS.filter((r) => r !== roads.DEFAULT_SUDOKU_ROAD);
  const levels = ladder.filter((row) => !isBankLevel(core.levelConfig(row.level))).map((row) => row.level);
  const only = args.levels ? parseLevels(args.levels) : null;
  const old = readOld('sudoku-road-boards.json');
  const keep = (lv, road) => (old?.boards ?? []).filter((b) => b.level === lv && b.road === road);
  const wasRefused = (lv, road) => (old?.отказ ?? []).some((x) => x.level === lv && x.road === road);
  /*
   * ⚠️ ДОРОГА НЕ ИМЕЕТ ПРАВА ИДТИ НЕ В ТУ СТОРОНУ. Замер первой выгрузки (02.10.2026): XV на
   * «пожёстче» дал доски ступени 1 при 4 у обычной — с отрицательным условием знаки на лишних
   * пустых клетках решают всё одиночками. Если средняя ступень досок дороги уходит от обычной
   * НЕ туда на полступени и больше (меньше — шум шести досок против двенадцати), доски дороги
   * на этой ступени не пишутся: дорога играет обычные, а жизни и подсказки у неё свои.
   */
  const normalMean = new Map();
  for (const b of readOld('sudoku-variant-boards.json')?.boards ?? []) {
    const m = normalMean.get(b.level) ?? { sum: 0, n: 0 };
    m.sum += b.tier ?? 0; m.n += 1; normalMean.set(b.level, m);
  }
  const mean = (xs) => xs.reduce((s, x) => s + (x ?? 0), 0) / Math.max(1, xs.length);
  const refused = [];
  const boards = [];
  const t0 = Date.now();
  for (const road of extra) {
    for (const lv of levels) {
      const c = roads.roadLevelConfig(lv, road);
      // «Мяу — друзья»: доски — выгрузка MindLab (meow9-ladder.cjs), правила друзей в TS-генераторе
      // нет; дорога на этих ступенях играет обычные доски «Мяу» (жизни и подсказки — свои).
      if (c.variant === 'friends') {
        refused.push({ level: lv, road, variant: c.variant, причина: 'доски «Мяу» — выгрузка MindLab, дорога играет обычные' });
        continue;
      }
      if (only && !only.has(lv)) {
        const kept = keep(lv, road);
        if (!kept.length && wasRefused(lv, road)) {
          refused.push(...(old?.отказ ?? []).filter((x) => x.level === lv && x.road === road));
          continue;
        }
        if (!kept.length || kept.some((b) => b.variant !== c.variant || b.n !== c.N)) {
          throw Error(`дорога ${road}, ступень ${lv}: в файле ${kept.length ? `вариант ${kept[0].variant}` : 'досок нет'}, `
            + `а levelConfig даёт ${c.variant} ${c.N}×${c.N} — пересобери её: --levels=${lv}`);
        }
        boards.push(...kept);
        continue;
      }
      const taken = new Set();
      const made = [];
      for (let i = 0; i < PER_ROAD; i++) {
        const r = buildChecked(`дорога ${road}, ступень ${lv} (${c.variant}), доска ${i + 1}`, taken, (attempt) => {
          rngState = seedFor(BASE_SEED, 'road', road, lv, i, attempt);
          const b = grade.logicalBuilder(lv, c.blanks, c.N, c.BR, c.BC, c.variant, {
            budgetMs: 2200, tier: roads.roadTier(lv, road), look: grade.selectionLookForLevel(lv),
          });
          let best;
          for (let n = 1; n <= Math.max(1, b.steps); n++) {
            best = b.step(n);
            if (b.enough(best)) break;
          }
          return { gen: best.gen, tier: best.grade.solved ? best.grade.tier : null, N: c.N, BR: c.BR, BC: c.BC, variant: c.variant };
        });
        const geometry = {};
        for (const f of GEOMETRY_FIELDS) if (r.gen[f] != null) geometry[f] = r.gen[f];
        made.push({ level: lv, road, variant: c.variant, n: c.N, br: c.BR, bc: c.BC,
          puzzle: toStr(r.gen.puzzle), solution: toStr(r.gen.solution), tier: r.tier, geometry });
      }
      const band = roads.roadTier(lv, road);
      const nm = normalMean.get(lv);
      const own = mean(made.map((b) => b.tier));
      const base = nm ? nm.sum / nm.n : null;
      const wrongWay = base != null && (road === 'hard' ? own <= base - 0.5 : own >= base + 0.5);
      console.error(`${road.padEnd(4)} L${String(lv).padStart(3)} ${c.variant.padEnd(12)} полоса ${band.min}–${band.max}: [${histogram(made.map((b) => b.tier))}]`
        + (wrongWay ? `  ✗ средняя ${own.toFixed(1)} против ${base.toFixed(1)} у обычной — не пишу, дорога играет обычные` : ''));
      if (wrongWay) {
        refused.push({ level: lv, road, variant: c.variant, причина: `средняя ступень ${own.toFixed(1)} против ${base.toFixed(1)} у обычной` });
        continue;
      }
      boards.push(...made);
    }
  }
  write('sudoku-road-boards.json', { выгружено: STAMP, отказ: refused, boards });
  console.error(`доски дорог: ${boards.length} (${extra.join(', ')} × ${levels.length} ступеней) за ${Math.round((Date.now() - t0) / 1000)} с`);
}

// ── 4. Мини-лестницы режимов ──────────────────────────────────────────────────────────
if (!args['no-modes']) {
  const wanted = args.modes ? String(args.modes).split(',') : ['towers', 'unequal', 'killer', 'free'];
  const old = readOld('sudoku-modes.json');
  const modesOut = { ...(old?.modes ?? {}) };
  /*
   * 🔴 «КИЛЛЕР» И «СВОБОДНО» (задача 55b97845, 01.10.2026). На веб-экране это два из пяти
   * режимов переключателя; нативный экран перехватил /games/sudoku, и до них в приложении
   * стало не дойти. Доски — тем же путём, что веб-экран (app/games/sudoku.tsx, startGame):
   *   · killer — классическая единственная доска generatePuzzle(killerBlanksForStep(ступень))
   *     и суммы поверх неё на 1–6. На 7–12 суммы учитываются при выкалывании.
   *   · free — классика generatePuzzle(blanksFor(размер, сложность)); «ступень» здесь —
   *     пресет выбора: 1–3 → 6×6 лёгкая/средняя/сложная, 4–6 → 9×9, 7–9 → 4×4, 10–12 → 8×8.
   */
  const FREE_PRESETS = [
    [6, 'easy'], [6, 'medium'], [6, 'hard'],
    [9, 'easy'], [9, 'medium'], [9, 'hard'],
    [4, 'easy'], [4, 'medium'], [4, 'hard'],
    [8, 'easy'], [8, 'medium'], [8, 'hard'],
  ];
  const freeBlanks = { 4: { easy: 6, medium: 8, hard: 10 }, 8: { easy: 24, medium: 32, hard: 40 } };
  const existing = mode => args['extend-modes'] ? [...(old?.modes?.[mode] ?? [])] : [];
  const firstMissing = rows => Math.max(0, ...rows.map(row => row.step)) + 1;
  for (const mode of ['killer', 'free'].filter((m) => wanted.includes(m))) {
    const rows = existing(mode);
    const t0 = Date.now();
    const steps = mode === 'killer' ? core.killerStepCount() : FREE_PRESETS.length;
    for (let step = firstMissing(rows); step <= steps; step++) {
      const [size, difficulty] = mode === 'killer' ? [9, null] : FREE_PRESETS[step - 1];
      const { N, BR, BC } = size === 4 ? { N: 4, BR: 2, BC: 2 }
        : size === 8 ? { N: 8, BR: 2, BC: 4 } : core.dimsForSize(size);
      const blanks = mode === 'killer' ? core.killerBlanksForStep(step)
        : freeBlanks[size]?.[difficulty] ?? core.blanksFor(size, difficulty);
      const taken = new Set();
      for (let i = 0; i < PER_STEP; i++) {
        const r = buildChecked(`${mode} ступень ${step}, доска ${i + 1}`, taken, (attempt) => {
          rngState = seedFor(BASE_SEED, mode, step, i, attempt);
          const advancedKiller = mode === 'killer' && step > 6;
          const variant = advancedKiller ? 'killer' : 'none';
          const g = core.generatePuzzle(blanks, N, BR, BC, variant);
          const gen = { puzzle: g.puzzle, solution: g.solution };
          if (mode === 'killer') gen.cages = g.cages ?? core.generateCages(g.solution, N);
          const m = grade.gradePuzzle(g.puzzle, { N, BR, BC, variant, cages: gen.cages });
          const exact = !advancedKiller || g.puzzle.flat().filter(v => v === 0).length === blanks;
          return { gen, tier: m.solved && exact ? m.tier : null, N, BR, BC, variant };
        });
        rows.push({ step, blanks, ...(mode === 'free' ? { size, difficulty } : {}),
          puzzle: toStr(r.gen.puzzle), solution: toStr(r.gen.solution), tier: r.tier,
          ...(mode === 'killer' ? { cages: r.gen.cages } : {}) });
      }
    }
    const before = old?.modes?.[mode] ?? [];
    console.error(`${mode}: было ${before.length} [${histogram(before.map((b) => b.tier))}] → стало ${rows.length} [${histogram(rows.map((b) => b.tier))}]`
      + ` за ${Math.round((Date.now() - t0) / 1000)} с`);
    modesOut[mode] = rows;
  }
  for (const mode of wanted.filter((m) => m !== 'killer' && m !== 'free')) {
    if (mode !== 'towers' && mode !== 'unequal') throw Error(`--modes: нет режима «${mode}»`);
    const { N, BR, BC } = core.dimsForSize(mode === 'towers' ? 6 : 9);
    const rows = existing(mode);
    const t0 = Date.now();
    for (let step = firstMissing(rows); step <= sideModes.sideStepCount(mode); step++) {
      const cfg = sideModes.sideStepCfg(mode, step);
      const taken = new Set(rows.map(row => row.puzzle));
      // На верхних ступенях неравенств одинаковый класс приёма:
      // отбираем по минимальной суммарной цене подтверждённого вывода.
      const minCost = mode === 'unequal' && step >= 9 ? [98, 106, 114, 130][step - 9] : null;
      for (let i = 0; i < PER_STEP; i++) {
        const r = buildChecked(`${mode} ступень ${step}, доска ${i + 1}`, taken, (attempt) => {
          rngState = seedFor(BASE_SEED, mode, step, i, attempt);
          const b = sideModes.sideBoardForStep(mode, step);
          // signsNeeded=false — доска закрывается без знаков, режим теряет смысл: в брак.
          const gen = { puzzle: b.puzzle, solution: b.solution, towers: b.towers, unequal: b.unequal };
          const cost = minCost == null ? null
            : grade.gradePuzzle(b.puzzle, { N, BR, BC, variant: mode, unequal: b.unequal }).cost;
          const rejected = minCost != null && cost < minCost ? `цена вывода ${cost} ниже ${minCost}` : null;
          return { gen, tier: b.signsNeeded ? b.tier : null, N, BR, BC, variant: mode, rejected };
        }, minCost == null ? ATTEMPTS : 48);
        rows.push({ step, blanks: cfg.blanks, band: { min: cfg.band.min, max: cfg.band.max },
          puzzle: toStr(r.gen.puzzle), solution: toStr(r.gen.solution), tier: r.tier,
          towers: r.gen.towers ?? null, unequal: r.gen.unequal ?? null, signsNeeded: true });
      }
    }
    const before = old?.modes?.[mode] ?? [];
    console.error(`${mode}: было ${before.length} [${histogram(before.map((b) => b.tier))}] → стало ${rows.length} [${histogram(rows.map((b) => b.tier))}]`
      + ` за ${Math.round((Date.now() - t0) / 1000)} с`);
    modesOut[mode] = rows;
  }
  write('sudoku-modes.json', { выгружено: STAMP, modes: modesOut });
}
// ── 5. Эталоны правил для пробы натива ────────────────────────────────────────────────
// Варианты берутся из лестницы — новое правило попадает в эталоны само, — плюс режимы вне
// лестницы. Доска — полное решение с 27 пустыми клетками; ходы — 20 цифр решения и 20
// соседних (заведомо спорных), в любую клетку: проба сама освобождает клетку перед ходом.
if (!args['no-rules']) {
  // 'friends' — условие на всё решение, а не запрет хода: эталона ходов у него нет (meow9-ladder.cjs).
  // RULES_AHEAD — правила, собранные раньше своих ступеней (номера ставит раздел уровней, план
  // LEVELS_PLAN.md): натив сверяется с живым ядром уже сейчас, а не после раскладки лестницы.
  const RULES_AHEAD = ['argyle', 'littlekiller', 'xsums', 'cipher'];
  const onLadder = new Set(ladder.map((l) => l.variant));
  const variants = [...new Set(ladder.map((l) => l.variant).filter((v) => v !== 'friends')), 'killer', 'unequal', 'towers',
    ...RULES_AHEAD.filter((v) => !onLadder.has(v))];
  const out = [];
  const perRule = [];
  for (const variant of variants) {
    // ⚠️ ДОСКА ОБЯЗАНА БУДИТЬ ПРАВИЛО (01.10.2026, lockout): на первой доске пустые клетки линий
    // ни разу не попали в связывающее положение (у обоих концов пусто) — правило не решило ни
    // одного хода, и сторож разборчивости покраснел. Пробуем до 10 досок; первая сеется как
    // прежде, поэтому у вариантов, где правило уже работало, эталоны не меняются.
    let best = null;
    for (let attempt = 0; attempt < 10; attempt++) {
      rngState = attempt === 0 ? seedFor(BASE_SEED, 'rules', variant) : seedFor(BASE_SEED, 'rules', variant, attempt);
      const { N, BR, BC } = core.dimsForSize(variant === 'towers' ? 6 : 9);
      const killer = variant === 'killer';
      const gen = core.generatePuzzle(0, N, BR, BC, killer ? 'none' : variant);
      const sol = gen.solution;
      // Подсказки — ВСЕ, без прореживания и без снятия меток с заполненных клеток: ход ставится
      // в освобождённую клетку, и метка на ней обязана работать.
      // Шифр: буквы лежат не в оверлеях решения, а в сетке генератора (какие клетки показаны буквой).
      const ov = killer ? {} : variant === 'cipher' ? { cipher: gen.cipher } : core.overlaysFromSolution(sol, N, variant);
      const extras = {};
      if (gen.regions) extras.regions = gen.regions;
      if (gen.thermo) extras.thermo = gen.thermo;
      if (gen.arrow) extras.arrow = gen.arrow;
      const cages = killer ? core.generateCages(sol, N, rng) : gen.cages;
      if (cages) extras.cages = cages;
      for (const f of OVERLAY_FIELDS) if (ov[f] != null) extras[f] = ov[f];
      const grid = sol.map((row) => row.slice());
      const cells = Array.from({ length: N * N }, (_, i) => i).sort(() => rng() - 0.5);
      const blanks = Math.round(N * N / 3);
      for (const i of cells.slice(0, blanks)) grid[Math.floor(i / N)][i % N] = 0;
      // ⚠️ Неверная цифра — из тех, что ДОПУСКАЕТ КЛАССИКА (строка, столбец, блок): иначе её
      // отсекает строка раньше правила варианта, и проба зеленеет при выключенном правиле.
      // Так и было 01.10: мутация «шёпот не проверяется» прошла эталоны, где неверная цифра
      // бралась соседней (+1). Счёт «решило правило варианта» печатается ниже.
      const plain = (g, r, c, v) => core.isValid(g, r, c, v, N, BR, BC, variant === 'jigsaw' ? 'jigsaw' : 'none', extras.regions);
      const judge = (g, r, c, v) => core.isValid(g, r, c, v, N, BR, BC, killer ? 'none' : variant, extras.regions, extras.thermo,
        extras.arrow, extras.cages, extras.unequal, extras.towers) && core.overlayOk(g, r, c, v, N, ov);
      const cases = [];
      let byRule = 0;
      for (let k = 0; k < 40; k++) {
        // Из неверных половина ищется там, где «нельзя» говорит само правило варианта (если такие
        // ходы на доске есть), остальные — любые допустимые классикой: проба видит и запрет, и
        // разрешение правила.
        const wantRule = k % 4 === 1;
        let r = 0, c = 0, val = 0;
        for (let tries = 0; tries < 200; tries++) {
          const i = Math.floor(rng() * N * N);
          r = Math.floor(i / N); c = i % N;
          const right = sol[r][c];
          if (k % 2 === 0) { val = right; break; }
          const g = grid.map((row) => row.slice());
          g[r][c] = 0;
          const alt = [];
          for (let v = 1; v <= N; v++) if (v !== right && plain(g, r, c, v)) alt.push(v);
          const ruled = alt.filter((v) => !judge(g, r, c, v));
          const pool = wantRule && ruled.length ? ruled : alt;
          val = pool.length ? pool[Math.floor(rng() * pool.length)] : (right % N) + 1;
          if (wantRule ? ruled.length > 0 : alt.length > 0) break;
        }
        const g = grid.map((row) => row.slice());
        g[r][c] = 0;
        const ok = judge(g, r, c, val);
        if (!ok && plain(g, r, c, val)) byRule++;
        // Причина отказа неверной цифры — живой `rejectionReason` (словарь в выгрузке — заглушка,
        // отдаёт КЛЮЧ): '' — молчим (базовый конфликт), иначе ключ правила или sudokuWhyNotLocal.
        // Геометрия — полная (клетки-суммы, линии, метки): контракт функции, его и сверяет натив.
        if (val !== sol[r][c]) {
          const placed = g.map((row) => row.slice());
          placed[r][c] = val;
          // Киллер — режим без варианта с клетками-суммами: экран веба зовёт причину с 'none'.
          const why = core.rejectionReason(placed, r, c, val, N, BR, BC, killer ? 'none' : variant, 'ru', {
            regions: extras.regions, thermo: extras.thermo, arrow: extras.arrow, cages: extras.cages,
            sandwich: extras.sandwich,
            unequal: extras.unequal, towers: extras.towers, parity: extras.parity, kropki: extras.kropki,
            whisper: extras.whisper, renban: extras.renban, regionsum: extras.regionsum,
            palindrome: extras.palindrome, between: extras.between, lockout: extras.lockout, xv: extras.xv,
            littlekiller: extras.littlekiller, xsums: extras.xsums, cipher: extras.cipher,
          });
          cases.push({ r, c, val, ok, why });
        } else {
          cases.push({ r, c, val, ok });
        }
      }
      const entry = { variant, n: N, br: BR, bc: BC, solution: sol, grid, extras, cases };
      if (!best || byRule > best.byRule) best = { entry, byRule };
      if (byRule >= 5 || variant === 'none' || variant === 'jigsaw') break;
    }
    out.push(best.entry);
    perRule.push(`${variant} ${best.byRule}`);
  }
  const okCount = out.reduce((s, b) => s + b.cases.filter((x) => x.ok).length, 0);
  console.error(`  ходов, где «нельзя» сказало правило варианта, а не классика: ${perRule.join(', ')}`);
  if (!DRY) {
    fs.writeFileSync(path.join(root, 'flutter/test/fixtures/sudoku-rules-reference.json'),
      `${JSON.stringify({ выгружено: STAMP, источник: 'flutter/tools/export-sudoku-boards.cjs', ladder, boards: out })}\n`);
  }
  console.error(`эталоны правил: ${out.length} вариантов (${variants.join(', ')}), ходов ${out.length * 40}, законных ${okCount}`);

  // ── 5б. Эталон тумана: ходы не запрещает, а расчищает ─────────────────────────────────
  // Эталон ходов выше туману не годится: правило не говорит «нельзя» ни одной цифре (сторож
  // разборчивости покраснел бы). Здесь партия: верные и неверные цифры в открытые клетки и пара
  // ходов под туман; после каждого — что открыто по живому `fogRevealed`. Натив повторяет партию
  // своей расчисткой. Доска — боевым путём (`generateLogical`, вариант 'fog'), бюджет с запасом:
  // срок не срабатывает, значит доска зависит только от зерна.
  rngState = seedFor(BASE_SEED, 'rules', 'fog');
  const fogGen = grade.generateLogical(137, 81, 9, 3, 3, 'fog', { budgetMs: 600000, tier: { min: 1, max: 6 } });
  if (fogGen.fellBack) throw Error('эталон тумана: генератор ушёл запасным путём');
  const fb = fogGen.gen;
  const grid = fb.puzzle.map((row) => row.slice());
  const mask = () => grade.fogRevealed(fb.fog, grid, fb.solution).map((row) => row.map((v) => (v ? 1 : 0)).join(''));
  const steps = [];
  for (let k = 0; k < 48; k++) {
    const open = grade.fogRevealed(fb.fog, grid, fb.solution);
    const cells = [];
    for (let r = 0; r < 9; r++) for (let c = 0; c < 9; c++) if (grid[r][c] === 0 && (k % 12 === 11 ? !open[r][c] : open[r][c])) cells.push([r, c]);
    if (!cells.length) break;
    const [r, c] = cells[Math.floor(rng() * cells.length)];
    const right = fb.solution[r][c];
    const val = k % 3 === 1 ? (right % 9) + 1 : right;   // каждая третья — неверная
    grid[r][c] = val;
    const kept = val === right && k % 12 !== 11;   // неверную и ход под туман игрок стирает
    steps.push({ r, c, val, open: mask(), kept });
    if (!kept) grid[r][c] = 0;
  }
  if (!DRY) {
    fs.writeFileSync(path.join(root, 'flutter/test/fixtures/sudoku-fog-reference.json'),
      `${JSON.stringify({ выгружено: STAMP, источник: 'flutter/tools/export-sudoku-boards.cjs', puzzle: fb.puzzle, solution: fb.solution, fog: fb.fog, tier: fogGen.grade.tier, steps })}\n`);
  }
  console.error(`эталон тумана: ходов ${steps.length}, на старте открыто ${grade.fogRevealed(fb.fog, fb.puzzle, fb.solution).flat().filter(Boolean).length} из 81, ступень ${fogGen.grade.tier}`);

  // ── 5в. Эталон самосборки: доска боевым путём и её области (ответ — только для пробы натива) ──
  // Натив разбиение не решает — игрок выводит его сам; проба сверяет подсказки границ с ответом
  // своим счётом, рисунок доски без блоков и проверку хода без блоков.
  rngState = seedFor(BASE_SEED, 'rules', 'chaos');
  const chaosGen = grade.generateLogical(141, 81, 9, 3, 3, 'chaos', { budgetMs: 600000, tier: { min: 1, max: 6 } });
  if (chaosGen.fellBack) throw Error('эталон самосборки: генератор ушёл запасным путём');
  const cgb = chaosGen.gen;
  const chaosGrade = grade.gradeChaos(cgb.puzzle, cgb.chaos, 9, 3, 3);
  if (!DRY) {
    fs.writeFileSync(path.join(root, 'flutter/test/fixtures/sudoku-chaos-reference.json'),
      `${JSON.stringify({ выгружено: STAMP, источник: 'flutter/tools/export-sudoku-boards.cjs', puzzle: cgb.puzzle, solution: cgb.solution, chaos: cgb.chaos, regions: chaosGrade.regions, tier: chaosGrade.tier })}\n`);
  }
  // ── 5г. Эталон Шрёдингера: доска боевым путём (коды encodeS) — натив сверяет разбор кода ──
  rngState = seedFor(BASE_SEED, 'rules', 'schrodinger');
  const sg = grade.generateLogical(145, 81, 9, 3, 3, 'schrodinger', {});
  const sdef = defectSchrodinger(sg.gen.puzzle, sg.gen.solution, sg.grade.tier);
  if (sdef) throw Error(`эталон Шрёдингера: ${sdef}`);
  if (!DRY) {
    fs.writeFileSync(path.join(root, 'flutter/test/fixtures/sudoku-schrodinger-reference.json'),
      `${JSON.stringify({ выгружено: STAMP, источник: 'flutter/tools/export-sudoku-boards.cjs', puzzle: sg.gen.puzzle, solution: sg.gen.solution, tier: sg.grade.tier })}\n`);
  }
  console.error(`эталон Шрёдингера: клеток-подсказок ${sg.gen.puzzle.flat().filter((v) => v).length}, пар показано ${sg.gen.puzzle.flat().filter((v) => v >= 100).length}, ступень ${sg.grade.tier}`);
  // ── 5д. Эталоны удвоителей и отрицательных: доска боевым путём + ответ-нарушители (только для пробы) ──
  const modRef = {};
  for (const kind of ['doublers', 'negators']) {
    rngState = seedFor(BASE_SEED, 'rules', kind);
    const mb = mods.generateBoardM(kind, rng);
    if (!mb) throw Error(`эталон «${kind}»: группы не вывели нарушителей`);
    const mg = grade.gradeModifiers(mb.puzzle, mb.cages, kind);
    const mdef = defectModifiers(mb.puzzle, mb.solution.digits, mb.cages, kind, mg.tier);
    if (mdef) throw Error(`эталон «${kind}»: ${mdef}`);
    modRef[kind] = { puzzle: mb.puzzle, solution: mb.solution.digits, mods: mb.solution.mods,
      cages: { cageOf: mb.cages.cageOf, sum: mb.cages.sum, anchor: mb.cages.anchor, cells: mb.cages.cells }, tier: mg.tier };
    console.error(`эталон «${kind}»: цифр ${mb.puzzle.flat().filter((v) => v).length}, групп ${mb.cages.cells.length}, ступень ${mg.tier}`);
  }
  if (!DRY) {
    fs.writeFileSync(path.join(root, 'flutter/test/fixtures/sudoku-modifiers-reference.json'),
      `${JSON.stringify({ выгружено: STAMP, источник: 'flutter/tools/export-sudoku-boards.cjs', ...modRef })}\n`);
  }
  console.error(`эталон самосборки: подсказок границ ${cgb.chaos.flat().filter((v) => v >= 0).length}, цифр ${cgb.puzzle.flat().filter((v) => v).length}, ступень ${chaosGrade.tier}`);
}

console.error(DRY ? '--dry: собрано и проверено, файлы не тронуты' : `записано в ${path.relative(root, outDir)}/`);
