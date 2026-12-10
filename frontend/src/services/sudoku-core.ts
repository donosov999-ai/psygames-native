/* psygames-sudoku-core · VER 1 · 07.09.2026 */
/**
 * sudoku-core — чистая логика судоку (генерация, варианты, солвер), вынесена из
 * app/games/sudoku.tsx (v1.111.0) для unit-тестов и unique-check.
 *
 * v1.111.0: generatePuzzle выкалывает клетки С ПРОВЕРКОЙ ЕДИНСТВЕННОСТИ решения
 * (баг-репорт Вали 2026-07-05: пазл с двумя решениями = несправедливая «ошибка»,
 * т.к. ввод сверяется с одним зашитым solution).
 */

import { translateFor } from '../contexts/LanguageContext';

export type Cell = number; // 0 = empty
export type Variant = 'none' | 'diagonal' | 'antiknight' | 'hyper' | 'nonconsec' | 'jigsaw' | 'antiking' | 'evenodd' | 'kropki' | 'sandwich' | 'thermo' | 'arrow' | 'thermocage' | 'unequal' | 'towers' | 'sandparity' | 'thermoknight' | 'killerdiag' | 'whisper' | 'renban' | 'regionsum' | 'palindrome' | 'between' | 'lockout' | 'xv' | 'argyle' | 'littlekiller' | 'xsums' | 'cipher' | 'fog' | 'chaos' | 'schrodinger' | 'doublers' | 'negators' | 'killer' | 'wordoku' | 'animals' | 'friends';
// 'friends' — «Мяу — друзья» 9×9 (у кота мышь рядом): генератора на TS нет, доски ступеней — только
// выгрузкой MindLab (flutter/tools/meow9-ladder.cjs, export_kids_boards.py --meow9).

export const HYPER_BOXES = [[1, 1], [1, 5], [5, 1], [5, 5]] as const;   // Windoku: 4 доп. зоны 3×3 (левые-верхние углы)
export const KNIGHT = [[-2, -1], [-2, 1], [-1, -2], [-1, 2], [1, -2], [1, 2], [2, -1], [2, 1]] as const;
export const KING = [[-1, -1], [-1, 1], [1, -1], [1, 1]] as const;   // anti-king: диагональные соседи (ортогональные уже закрыты строкой/столбцом)
export const ORTHO = [[-1, 0], [1, 0], [0, -1], [0, 1]] as const;

// C2: размер РАЗВЯЗАН от сложности — селектор 6×6 / 9×9; сложность = плотность пустых клеток.
export function dimsForSize(size: 6 | 9) {
  return size === 9 ? { N: 9, BR: 3, BC: 3 } : { N: 6, BR: 2, BC: 3 };
}
export function blanksFor(size: 6 | 9, diff: 'easy' | 'medium' | 'hard') {
  if (size === 9) return diff === 'easy' ? 36 : diff === 'medium' ? 46 : 54;   // из 81
  return diff === 'easy' ? 12 : diff === 'medium' ? 18 : 24;                    // из 36
}

/**
 * 🔴 АРГАЙЛ (пункт 10 цепочки «14 усложнений», задача 2345d346; решение Дениса 30.09 «Берём»).
 * Узор «ромб» поверх 9×9: восемь отмеченных диагоналей, на каждой цифры не повторяются.
 * Диагонали задаются разностью r−c (±1 — по 8 клеток, ±4 — по 5) и суммой r+c (7 и 9 — по 8
 * клеток, 4 и 12 — по 5). Это классическая раскладка Argyle (アーガイル): обобщение варианта
 * «диагонали» с двух главных на восемь коротких. Ни одна диагональ не полная (≤ 8 клеток), поэтому
 * правило режет кандидатов как сосед, но «единственного места» в диагонали не даёт.
 */
export const ARGYLE_DIFFS = [-4, -1, 1, 4] as const;
export const ARGYLE_SUMS = [4, 7, 9, 12] as const;

/** Клетки отмеченных диагоналей аргайла, на которых лежит (r, c) — без неё самой. */
export function argylePeers(r: number, c: number, N: number): [number, number][] {
  const out: [number, number][] = [];
  if (N !== 9) return out;
  if ((ARGYLE_DIFFS as readonly number[]).includes(r - c)) {
    for (let i = 0; i < N; i++) { const j = i - (r - c); if (j >= 0 && j < N && i !== r) out.push([i, j]); }
  }
  if ((ARGYLE_SUMS as readonly number[]).includes(r + c)) {
    for (let i = 0; i < N; i++) { const j = r + c - i; if (j >= 0 && j < N && i !== r) out.push([i, j]); }
  }
  return out;
}

/**
 * Диагонали узора отрезками в долях клетки ([x1, y1, x2, y2], x — столбец, y — строка): линия идёт
 * через центры клеток и кончается на краях доски. r−c = k → y = x + k; r+c = m → y = m + 1 − x.
 */
export function argyleSegments(N = 9): [number, number, number, number][] {
  const out: [number, number, number, number][] = [];
  for (const k of ARGYLE_DIFFS) out.push(k > 0 ? [0, k, N - k, N] : [-k, 0, N, N + k]);
  for (const m of ARGYLE_SUMS) out.push(m + 1 <= N ? [0, m + 1, m + 1, 0] : [m + 1 - N, N, N, m + 1 - N]);
  return out;
}

/**
 * 🔴 МАЛЫЙ КИЛЛЕР (пункт 8 цепочки «14 усложнений», задача 2dddd227; решение Дениса 30.09 «Берём»).
 * Число снаружи доски со стрелкой — сумма цифр на диагонали, куда смотрит стрелка. Цифры на такой
 * диагонали МОГУТ повторяться (если их не запрещают строка, столбец и блок) — сверено 07.10 по трём
 * языкам: sudokustreak.com/en/types/little-killer, sudoku.by/little-killer, zhuanlan.zhihu.com/p/667286724
 * («箭头对角线上数字可以重复»).
 * Подсказки смотрят только ВНИЗ: ↘ с верхнего и левого поля, ↙ с верхнего и правого. Поле под доской
 * не нужно, и одно гнездо поля держит не больше одной подсказки. Диагонали короче трёх клеток не
 * берём: одна клетка — это данная цифра, две — почти она.
 * (r, c) — первая клетка диагонали у края, (dr, dc) — шаг внутрь.
 */
export type LittleKillerClue = { r: number; c: number; dr: 1; dc: 1 | -1; sum: number };
/** Сколько диагоналей показать. На трудность число почти не влияет: 10 → 5 диагоналей — цена вывода
 *  145 → 127, ступень 4 (замер 07.10, копание добирает своё); ось трудности — `digCap` ступени. */
export const LITTLE_KILLER_CLUES = 10;

/** Лежит ли клетка на диагонали подсказки. */
export function onLittleKiller(k: LittleKillerClue, r: number, c: number): boolean {
  return r >= k.r && (k.dc === 1 ? r - c === k.r - k.c : r + c === k.r + k.c);
}

/** Клетки диагонали подсказки — от края внутрь. */
export function littleKillerCells(k: LittleKillerClue, N: number): [number, number][] {
  const out: [number, number][] = [];
  for (let r = k.r, c = k.c; r >= 0 && r < N && c >= 0 && c < N; r += k.dr, c += k.dc) out.push([r, c]);
  return out;
}

/** Гнездо подсказки в поле: сторона и номер (у верхнего поля −1 и N — углы). */
export function littleKillerSlot(k: LittleKillerClue): { side: 'top' | 'left' | 'right'; i: number } {
  if (k.r === 0) return { side: 'top', i: k.c - k.dc };
  return k.dc === 1 ? { side: 'left', i: k.r - 1 } : { side: 'right', i: k.r - 1 };
}

/** Подсказки из решения: `count` случайных диагоналей длиной от 3, по одной на гнездо. */
export function littleKillerFromSolution(sol: Cell[][], N: number, count = LITTLE_KILLER_CLUES): LittleKillerClue[] {
  const all: LittleKillerClue[] = [];
  for (let c = 0; c <= N - 3; c++) all.push({ r: 0, c, dr: 1, dc: 1, sum: 0 });        // ↘ с верха
  for (let r = 1; r <= N - 3; r++) all.push({ r, c: 0, dr: 1, dc: 1, sum: 0 });        // ↘ слева
  for (let c = 2; c < N; c++) all.push({ r: 0, c, dr: 1, dc: -1, sum: 0 });            // ↙ с верха
  for (let r = 1; r <= N - 3; r++) all.push({ r, c: N - 1, dr: 1, dc: -1, sum: 0 });   // ↙ справа
  const taken = new Set<string>();
  const out: LittleKillerClue[] = [];
  for (const k of shuffle(all)) {
    if (out.length >= count) break;
    const s = littleKillerSlot(k);
    if (taken.has(s.side + s.i)) continue;
    taken.add(s.side + s.i);
    out.push({ ...k, sum: littleKillerCells(k, N).reduce((t, [r, c]) => t + sol[r][c], 0) });
  }
  return out;
}

/**
 * Не спорит ли цифра `n` в (r, c) с суммами диагоналей — по ИЗВЕСТНЫМ цифрам: известные плюс по
 * единице на каждую пустую не больше суммы, известные плюс по N на пустую — не меньше. Повтор цифр
 * на диагонали разрешён, поэтому других ограничений у правила нет.
 */
export function littleKillerOk(grid: Cell[][], r: number, c: number, n: number, clues: LittleKillerClue[], N: number): boolean {
  for (const k of clues) {
    if (!onLittleKiller(k, r, c)) continue;
    let s = 0, e = 0;
    for (const [i, j] of littleKillerCells(k, N)) {
      const v = i === r && j === c ? n : grid[i][j];
      if (v === 0) e++; else s += v;
    }
    if (s + e > k.sum || s + N * e < k.sum) return false;
  }
  return true;
}

/**
 * 🔴 X-СУММЫ (пункт 9 цепочки «14 усложнений», задача 5ea317fc; решение Дениса 30.09 «Берём»).
 * Число у края строки или столбца — сумма первых X цифр с этой стороны, где X — первая из них (она
 * входит в сумму: подсказка 6 при первой 2 — это 2 + следующая 4). Сверено 07.10 по четырём языкам:
 * logic-masters.de (000LZO), janko.at (Varianten/053), cn.sudoku.today (前X数和数独), разбор на русском.
 * Подсказки — слева у строк и сверху у столбцов, как поля сэндвича (вёрстка та же); часть скрыта
 * (−1). Форма — та же `{ rows, cols }`, что у сэндвича.
 */
export type XsumsClues = { rows: number[]; cols: number[] };
/** Сколько из 18 сумм показать. На трудность число почти не влияет: 12 → 6 сумм — цена вывода
 *  125 → 115, ступень 4 (замер 07.10, копание добирает своё); ось трудности — `digCap` ступени. */
export const XSUMS_SHOWN = 12;

/** Сумма первых X цифр ряда, X — первая цифра. */
export function xsumOf(line: readonly number[]): number {
  let t = 0;
  for (let k = 0; k < line[0]; k++) t += line[k];
  return t;
}

export function xsumsFromSolution(sol: Cell[][], N: number, shown = XSUMS_SHOWN): XsumsClues {
  const rows = sol.map((row) => xsumOf(row));
  const cols = Array.from({ length: N }, (_, c) => xsumOf(sol.map((row) => row[c])));
  const hide = shuffle(Array.from({ length: 2 * N }, (_, i) => i)).slice(0, Math.max(0, 2 * N - shown));
  for (const i of hide) { if (i < N) rows[i] = -1; else cols[i - N] = -1; }
  return { rows, cols };
}

/**
 * Не спорит ли ряд с подсказкой по ИЗВЕСТНЫМ цифрам. Пока первая цифра пуста, X неизвестен — молчим;
 * известна — сумма её первых X клеток держится в коридоре: известные плюс по 1 на пустую не больше
 * подсказки, известные плюс по N на пустую — не меньше.
 */
export function xsumLineOk(line: readonly number[], clue: number, N: number): boolean {
  if (clue < 0) return true;
  const x = line[0];
  if (x === 0) return true;
  let s = 0, e = 0;
  for (let k = 0; k < x; k++) { if (line[k] === 0) e++; else s += line[k]; }
  return s + e <= clue && clue <= s + N * e;
}

export function xsumsOk(grid: Cell[][], r: number, c: number, n: number, xs: XsumsClues, N: number): boolean {
  const row = grid[r].slice(); row[c] = n;
  if (!xsumLineOk(row, xs.rows[r], N)) return false;
  const col = grid.map((x) => x[c]); col[r] = n;
  return xsumLineOk(col, xs.cols[c], N);
}

/**
 * 🔴 ШИФР (пункт 2 цепочки «14 усложнений», задача 1f8fbd7f; решение Дениса 30.09 «Берём»).
 * Часть цифр решения зашифрована буквами: у такой цифры часть подсказок показана её буквой,
 * остальные — открыто. Одинаковые буквы — одинаковые цифры, разные буквы — разные цифры; код
 * выводится вместе с доской. Образцы правила: gmpuzzles.com/blog/tag/cipher.
 * 🔴 БУКВЫ ОБЯЗАНЫ БЫТЬ СМЕШАНЫ С ЦИФРАМИ. Первая редакция шифровала КАЖДУЮ подсказку зашифрованной
 * цифры — замер 07.10: перестановка зашифрованных цифр давала другое верное решение, доска была
 * единственной лишь с точностью до неё (это и есть «просто замена значка», пункт 1); генератор не
 * смог выкопать ни одной доски (0–3 пустых при 45 буквах, 8 из 8 — запасным путём). Открытые
 * подсказки той же цифры ломают симметрию: по ним и выводится, какая буква — какая цифра.
 * Клетка-буква — НЕ данная цифра: в задании 0, буква лежит в оверлее `cipher` (номер 1..9 = A..I).
 */
export const CIPHER_DIGITS = 5;
/** Доля подсказок зашифрованной цифры, показанных буквой. Точное число — по замеру. */
export const CIPHER_SHARE = 0.5;
export const CIPHER_LETTERS = 'ABCDEFGHI';

/**
 * Буквы на полной доске: `count` цифр шифруются своими буквами, и у каждой из них буквой показана
 * доля `share` клеток (остальные открыто). Сетка фиксируется до копания — копание лишь убирает
 * подсказки, а какая из оставшихся буква, а какая цифра, не меняется.
 */
export function cipherLetters(sol: Cell[][], N: number, count = CIPHER_DIGITS, share = CIPHER_SHARE): number[][] {
  const key = new Array<number>(N + 1).fill(0);
  const digits = shuffle(Array.from({ length: N }, (_, i) => i + 1)).slice(0, Math.min(count, N - 1));
  const letters = shuffle(Array.from({ length: N }, (_, i) => i + 1));
  digits.forEach((d, i) => { key[d] = letters[i]; });
  return sol.map((row) => row.map((v) => (key[v] && Math.random() < share ? key[v] : 0)));
}

/** Задание с цифрами-подсказками → задание игрока: подсказки на клетках-буквах становятся буквами. */
export function encodeCipher(puzzle: Cell[][], letters: number[][]): { puzzle: Cell[][]; cipher: number[][] } {
  const cipher = puzzle.map((row, r) => row.map((v, c) => (v !== 0 ? letters[r][c] : 0)));
  return { puzzle: puzzle.map((row, r) => row.map((v, c) => (cipher[r][c] ? 0 : v))), cipher };
}

/** Не спорит ли цифра n в (r, c) с буквами: та же буква — та же цифра, другая буква — другая. */
export function cipherOk(grid: Cell[][], r: number, c: number, n: number, cipher: number[][], N: number): boolean {
  const L = cipher[r][c];
  if (!L) return true;
  for (let i = 0; i < N; i++) for (let j = 0; j < N; j++) {
    const M = cipher[i][j];
    if (!M || (i === r && j === c)) continue;
    const v = grid[i][j];
    if (v === 0) continue;
    if (M === L ? v !== n : v === n) return false;
  }
  return true;
}

export function inHyper(r: number, c: number): readonly [number, number] | null {
  for (const [hr, hc] of HYPER_BOXES) if (r >= hr && r < hr + 3 && c >= hc && c < hc + 3) return [hr, hc];
  return null;
}

/** v1.137: подписи/правила вариантов живут в словаре LanguageContext
 *  (sudokuVariant* / sudokuRule*) — берутся через translateFor, чтобы 10
 *  оверлейных языков не падали на английский. lang — код языка ('ru'|'en'|…). */
const VARIANT_KEY_SUFFIX: Record<Exclude<Variant, 'none' | 'friends' | 'killer' | 'wordoku' | 'animals'>, string> = {
  diagonal: 'Diagonal', antiknight: 'Antiknight', hyper: 'Hyper', nonconsec: 'Nonconsec',
  jigsaw: 'Jigsaw', antiking: 'Antiking', evenodd: 'Evenodd', kropki: 'Kropki',
  sandwich: 'Sandwich', thermo: 'Thermo', arrow: 'Arrow', thermocage: 'Thermocage',
  unequal: 'Unequal',
  towers: 'Towers',
  sandparity: 'Sandparity', thermoknight: 'Thermoknight', killerdiag: 'Killerdiag',
  whisper: 'Whisper',
  renban: 'Renban',
  regionsum: 'Regionsum',
  palindrome: 'Palindrome',
  between: 'Between',
  lockout: 'Lockout',
  xv: 'Xv',
  argyle: 'Argyle',
  littlekiller: 'Littlekiller',
  xsums: 'Xsums',
  cipher: 'Cipher',
  fog: 'Fog',
  chaos: 'Chaos',
  schrodinger: 'Schrodinger',
  doublers: 'Doublers',
  negators: 'Negators',
};
// «Мяу — друзья»: имя и правило — одна короткая строка «🐱 рядом с 🐭», та же, что у натива
// (sdkRule_friends, 12 языков); отдельных sudokuVariant*/sudokuRule* у варианта нет.
// Киллер на лестнице (08.10): имя и правило — те же строки, что у режима «Киллер» (sudokuModeKiller,
// sudokuKillerRule; 12 языков), а не новые sudokuVariant*/sudokuRule*.
export function variantLabel(v: Variant, lang: string): string {
  if (v === 'none') return '';
  if (v === 'friends') return translateFor(lang, 'sdkRule_friends');
  if (v === 'killer') return translateFor(lang, 'sudokuModeKiller');
  // Wordoku и звери на лестнице (08.10) — классика значками: строки скина (12 языков), без новых ключей.
  if (v === 'wordoku') return translateFor(lang, 'sudokuSkinLetters');
  if (v === 'animals') return translateFor(lang, 'sudokuSkinAnimals');
  return translateFor(lang, 'sudokuVariant' + VARIANT_KEY_SUFFIX[v]);
}
export function variantRule(v: Variant, lang: string): string {
  if (v === 'none') return '';
  if (v === 'friends') return translateFor(lang, 'sdkRule_friends');
  if (v === 'killer') return translateFor(lang, 'sudokuKillerRule');
  if (v === 'wordoku') return translateFor(lang, 'sudokuSkinLetters');
  if (v === 'animals') return translateFor(lang, 'sudokuSkinAnimals');
  return translateFor(lang, 'sudokuRule' + VARIANT_KEY_SUFFIX[v]);
}

/**
 * ⚠️ `rnd` — не украшение. Бездна материализует доску ИЗ СИДА И ПУТИ каждый раз
 * заново (перезапуск приложения, возврат по крошкам), поэтому украшения доски —
 * термометры и клетки-суммы — обязаны выпадать теми же. `Math.random()` дал бы
 * человеку другой узор на той же доске, а с ним и другую партию.
 * Классические вызовы ничего не передают и работают как раньше.
 */
export function shuffle<T>(arr: T[], rnd: () => number = Math.random): T[] { const a = [...arr]; for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(rnd() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; }

// Jigsaw: 9 связных регионов по 9 клеток. Region-growing «расти меньший растущий», рестарт при тупике.
export function generateRegions(N: number): number[][] {
  for (let attempt = 0; attempt < 400; attempt++) {
    const reg: number[][] = Array.from({ length: N }, () => Array(N).fill(-1));
    const sizes = Array(N).fill(0);
    shuffle(Array.from({ length: N * N }, (_, i) => i)).slice(0, N).forEach((p, id) => { reg[Math.floor(p / N)][p % N] = id; sizes[id] = 1; });
    let filled = N, stuck = false;
    while (filled < N * N) {
      // анти-orphan: назначаем самую «угловую» неназначенную клетку (мин. свободных соседей),
      // у которой есть растущий сосед-регион, её НАИМЕНЬШЕМУ соседнему региону → карманы не остаются.
      let target = -1, tFree = 99, tReg = -1;
      for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) if (reg[r][c] === -1) {
        let free = 0; const adj: number[] = [];
        for (const [dr, dc] of ORTHO) { const nr = r + dr, nc = c + dc; if (nr >= 0 && nr < N && nc >= 0 && nc < N) { const v = reg[nr][nc]; if (v === -1) free++; else if (sizes[v] < N) adj.push(v); } }
        if (!adj.length) continue;
        if (free < tFree) { tFree = free; target = r * N + c; tReg = adj.sort((a, b) => sizes[a] - sizes[b])[0]; }
      }
      if (target < 0) { stuck = true; break; }
      reg[Math.floor(target / N)][target % N] = tReg; sizes[tReg]++; filled++;
    }
    if (!stuck && filled === N * N && sizes.every((s) => s === N)) return reg;
  }
  // фолбэк: квадратные блоки
  const { BR, BC } = dimsForSize(N as 6 | 9);
  const perRow = Math.floor(N / BC);
  const reg: number[][] = Array.from({ length: N }, () => Array(N).fill(0));
  for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) reg[r][c] = Math.floor(r / BR) * perRow + Math.floor(c / BC);
  return reg;
}

// KILLER: отдельный режим.
export function killerBlanks(diff: 'easy' | 'medium' | 'hard'): number {
  return diff === 'easy' ? 44 : diff === 'medium' ? 52 : 60;   // из 81 — cages помогают дедукции, можно больше пустых
}

/**
 * ЛЕСТНИЦА КИЛЛЕРА — ШЕСТЬ СТУПЕНЕЙ ВМЕСТО ТРЁХ КНОПОК.
 *
 * 🔴 ЗАЧЕМ. Режим жил на трёх фиксированных сложностях (44 / 52 / 60 пустых), и
 * замер 07.09.2026 показал, чего это стоило: **на «Легко» клетки-суммы декоративны —
 * 12 досок из 12 решаются без них вообще**, то есть киллер там не киллер. Та же
 * болезнь, что была у небоскрёбов на нижних ступенях.
 *
 * ⚠️ ГРАНИЦЫ ВЗЯТЫ ЗАМЕРОМ, А НЕ НА ГЛАЗ (по 16 досок на глубину):
 *   пусто 44 → cost 72,  без сумм решается 16/16   ← суммы не нужны вовсе
 *   пусто 48 → cost 88,  без сумм 15/16
 *   пусто 52 → cost 108, без сумм 15/16
 *   пусто 56 → cost 119, без сумм 11/16            ← дальше цена не растёт
 *   пусто 60 → cost 122, без сумм 12/16
 *   пусто 63 → cost 118 · пусто 66 → cost 121,5    ← плато
 * Решаемость при этом 16/16 НА ВСЕХ глубинах, включая 66: у киллера, в отличие от
 * небоскрёбов, потолка по решаемости нет — суммы дают слишком много сведений.
 * Поэтому верх лестницы стоит там, где кончается РОСТ (56…60), а не там, где
 * кончается решаемость.
 *
 * 🚫 ДВЕ ДРУГИЕ ОСИ ПРОВЕРЕНЫ И ОТКЛОНЕНЫ ЗАМЕРОМ — чтобы их не искали заново:
 *   · доля доски под группами (100→30% при глубине 56): cost ПАДАЕТ 122 → 77,
 *     решаемость 14/14 — доска становится беднее, а не труднее;
 *   · размер групп (2..2 … 4..6): две меры противоречат друг другу — у мелких
 *     групп суммы нужнее (без них 7/14 против 10–11/14), но cost там НИЖЕ
 *     (97,5 против 118–120). Какая из величин «трудность», замер не решает.
 * Значит рост дальше 56 даёт не устройство групп, а ось другого класса —
 * цена ошибки, время, непредсказуемость.
 */
export const KILLER_LADDER: readonly number[] = [44, 48, 52, 54, 56, 60, 61, 62, 63, 64, 65, 66];

export function killerStepCount(): number {
  return KILLER_LADDER.length;
}

/** Пустых клеток на ступени лестницы киллера (шаг вне диапазона зажимается). */
export function killerBlanksForStep(step: number): number {
  const i = Math.min(KILLER_LADDER.length - 1, Math.max(0, Math.round(step) - 1));
  return KILLER_LADDER[i] as number;
}

/**
 * КЛЕТКИ-СУММЫ. `cageOf[r][c]` — номер группы, −1 = клетка вне групп (так живёт
 * ThermoCage: суммы закрывают только часть доски, вторую половину подсказок даёт
 * термометр).
 *
 * ⚠️ `cells` лежит РЯДОМ с картой, а не считается по месту. Правило суммы проверяется
 * в солвере на КАЖДЫЙ кандидат каждой клетки; собирать состав группы обходом доски —
 * это N² на вызов, и перебор встаёт. Собрать из снимка партии: `cageCells()`.
 */
export interface CageMap { cageOf: number[][]; sum: number[]; anchor: number[]; cells: [number, number][][] }

/** Состав групп по карте — снимок незаконченной партии хранит только cageOf/sum/anchor. */
export function cageCells(cageOf: number[][], N: number): [number, number][][] {
  const cells: [number, number][][] = [];
  for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) {
    const id = cageOf[r][c];
    if (id < 0) continue;
    if (!cells[id]) cells[id] = [];
    cells[id].push([r, c]);
  }
  return cells;
}

/** Собрать CageMap из полей снимка партии (rehydrate после перезапуска приложения). */
export function cageMapFrom(cageOf: number[][], sum: number[], anchor: number[], N: number): CageMap {
  return { cageOf, sum, anchor, cells: cageCells(cageOf, N) };
}

// Разбиение решения на cages: связные группы 2–4 клеток с РАЗНЫМИ цифрами (правило Killer) + сумма каждой.
export function generateCages(sol: Cell[][], N: number, rnd: () => number = Math.random): CageMap {
  const cageOf: number[][] = Array.from({ length: N }, () => Array(N).fill(-1));
  const sum: number[] = [], anchor: number[] = [];
  let cid = 0;
  for (const start of shuffle(Array.from({ length: N * N }, (_, i) => i), rnd)) {
    const sr = Math.floor(start / N), sc = start % N;
    if (cageOf[sr][sc] !== -1) continue;
    const target = 2 + Math.floor(rnd() * 3);   // 2..4 клетки
    const cells: [number, number][] = [[sr, sc]];
    const digits = new Set<number>([sol[sr][sc]]);
    cageOf[sr][sc] = cid;
    while (cells.length < target) {
      const fr: [number, number][] = [];
      for (const [r, c] of cells) for (const [dr, dc] of ORTHO) { const nr = r + dr, nc = c + dc; if (nr >= 0 && nr < N && nc >= 0 && nc < N && cageOf[nr][nc] === -1 && !digits.has(sol[nr][nc])) fr.push([nr, nc]); }
      if (!fr.length) break;
      const [nr, nc] = fr[Math.floor(rnd() * fr.length)];
      cageOf[nr][nc] = cid; cells.push([nr, nc]); digits.add(sol[nr][nc]);
    }
    cid++;
  }
  // вливаем одиночные cage в соседний (разные цифры, цель < 5) — чтобы не было «1-клеточных» групп
  const cellsOf = (id: number) => { const a: [number, number][] = []; for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) if (cageOf[r][c] === id) a.push([r, c]); return a; };
  for (let id = 0; id < cid; id++) {
    const cells = cellsOf(id);
    if (cells.length !== 1) continue;
    const [r, c] = cells[0], d = sol[r][c];
    for (const [dr, dc] of shuffle(ORTHO.map((x) => x), rnd)) {
      const nr = r + dr, nc = c + dc; if (nr < 0 || nr >= N || nc < 0 || nc >= N) continue;
      const nid = cageOf[nr][nc]; if (nid === id) continue;
      const tgt = cellsOf(nid);
      if (tgt.length >= 5 || tgt.some(([rr, cc]) => sol[rr][cc] === d)) continue;
      cageOf[r][c] = nid; break;
    }
  }
  // суммы + якоря по финальным cage (id могут иметь пропуски после слияния — это ок)
  for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) {
    const id = cageOf[r][c];
    sum[id] = (sum[id] || 0) + sol[r][c];
    anchor[id] = anchor[id] === undefined ? r * N + c : Math.min(anchor[id], r * N + c);
  }
  return { cageOf, sum, anchor, cells: cageCells(cageOf, N) };
}

/**
 * ThermoCage: клетки-суммы ОСТРОВАМИ. Берём готовое разбиение `generateCages` и
 * оставляем только группы, не соприкасающиеся сторонами.
 *
 * Почему не всю доску, как в killer:
 *   · суммы обязаны быть ЧАСТЬЮ подсказок — вторую часть даёт термометр, а залитая
 *     целиком доска его прячет под тонировкой;
 *   · подкрас группы на экране берётся из её номера (`id % 6` в sudoku.tsx), поэтому
 *     две соседние группы могут получить один цвет и слиться в одну. Пока группы не
 *     касаются сторонами, спутать их нельзя: между ними всегда есть клетка без заливки.
 *
 * Группы строятся ИЗ РЕШЕНИЯ (цифры внутри разные, сумма считается по нему) — значит
 * решение удовлетворяет и суммам, и термометру одновременно, и противоречия на
 * пересечении двух правил взяться неоткуда.
 */
export function generateThermoCages(sol: Cell[][], N: number, rnd: () => number = Math.random): CageMap {
  let best: CageMap | null = null;
  let bestCells = -1;
  for (let attempt = 0; attempt < 8; attempt++) {
    const full = generateCages(sol, N, rnd);
    const ids: number[] = [];
    for (let id = 0; id < full.cells.length; id++) if (full.cells[id] && full.cells[id].length >= 2) ids.push(id);
    // соседство групп по стороне
    const adj = new Map<number, Set<number>>();
    for (let id = 0; id < full.cells.length; id++) if (full.cells[id]) adj.set(id, new Set());
    for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) for (const [dr, dc] of ORTHO) {
      const nr = r + dr, nc = c + dc;
      if (nr < 0 || nr >= N || nc < 0 || nc >= N) continue;
      const a = full.cageOf[r][c], b = full.cageOf[nr][nc];
      if (a === b || a < 0 || b < 0) continue;
      adj.get(a)!.add(b); adj.get(b)!.add(a);
    }
    const keep: number[] = [];
    let covered = 0;
    for (const id of shuffle(ids, rnd)) {
      if (keep.some((k) => adj.get(id)!.has(k))) continue;
      keep.push(id); covered += full.cells[id].length;
    }
    if (covered <= bestCells) continue;
    // перенумеровываем оставшиеся подряд: сумма и якорь адресуются номером группы
    const cageOf: number[][] = Array.from({ length: N }, () => Array(N).fill(-1));
    keep.forEach((id, i) => { for (const [r, c] of full.cells[id]) cageOf[r][c] = i; });
    const sum: number[] = [], anchor: number[] = [];
    for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) {
      const id = cageOf[r][c];
      if (id < 0) continue;
      sum[id] = (sum[id] || 0) + sol[r][c];
      anchor[id] = anchor[id] === undefined ? r * N + c : Math.min(anchor[id], r * N + c);
    }
    best = { cageOf, sum, anchor, cells: cageCells(cageOf, N) };
    bestCells = covered;
  }
  return best!;
}

// SUDOKU-LVL: уровневая прогрессия. 1–4 = 6×6, 5–8 = 9×9, 9–13 = диагональ, далее фазы-варианты.
export interface LevelCfg {
  size: 6 | 9; N: number; BR: number; BC: number; blanks: number; variant: Variant; hintMax: number; lives: number;
  /**
   * Сколько клеток 9×9 логический путь вправе выкопать на ступени (по умолчанию MAX_BLANKS_9 = 64) —
   * ось трудности внутри блока у правил-подсказок. ЗАМЕР 07.10.2026 (8 досок): X-суммы 64 → 70 —
   * цена вывода 129 → 151, малый киллер 145 → 159; к 76 рост насыщается (156 / 163). А «меньше
   * подсказок правила» трудность НЕ поднимает: X-суммы 12 → 6 сумм — цена 125 → 115, малый киллер
   * 10 → 5 диагоналей — 145 → 127 (копание добирает своё). Скрипты: ~/dev/psygames/sudoku-chat/measure/.
   */
  digCap?: number;
  /**
   * Рейтинг полосы банка (Sukaku Explainer), из которой ступень берёт доску. Задан — доска из банка,
   * как у классики 54–80, а не логическим путём; см. `SKIN_BANK_RATINGS`.
   */
  bankRating?: number;
}

/**
 * 🔴 WORDOKU И ЗВЕРИ — ДОСКИ ИЗ БАНКА С РЕЙТИНГОМ, ПО ОДНОЙ ПОЛОСЕ НА СТУПЕНЬ БЛОКА.
 *
 * Это классика со значками, а копание логикой у классики насыщается: замер 08.10.2026 (зерно
 * фиксировано, по 8 досок, ~/dev/psygames/sudoku-chat/measure/ladder-axes-20261008.test.ts) —
 * ни digCap 60/64/70, ни полоса техник 3–4 … 6–6 не двигают ничего: ~56 пустых, ступень 3–4, то
 * есть уровень классики ~37 на ступени 153. Классика 54–80 играет банк с рейтингом 6,3–7,8, а
 * банк от 5,4 наша мера не решает вовсе (ступень 9 у 18/18 на каждой полосе, bank-grade-measure).
 * Ось — данные: полосы банка 8,3 / 8,5 / 8,9 / 9,0 — только ПОЛНЫЕ, по 40 досок (8,6/8,7/8,8/9,1/9,2
 * набраны неполными: 13/2/17/3/1). Значки экран накладывает на любую доску по её решению.
 */
export const SKIN_BANK_RATINGS: readonly number[] = [8.3, 8.5, 8.9, 9.0];

export function levelConfig(level: number): LevelCfg {
  const lv = Math.max(1, level);
  const size: 6 | 9 = lv <= 4 ? 6 : 9;
  const { N, BR, BC } = dimsForSize(size);
  let variant: Variant = 'none';
  if (lv >= 9 && lv <= 13) variant = 'diagonal';
  else if (lv >= 14 && lv <= 17) variant = 'antiknight';
  else if (lv >= 18 && lv <= 21) variant = 'hyper';
  else if (lv >= 22 && lv <= 25) variant = 'nonconsec';
  else if (lv >= 26 && lv <= 29) variant = 'antiking';
  else if (lv >= 30 && lv <= 33) variant = 'evenodd';
  else if (lv >= 34 && lv <= 37) variant = 'kropki';
  else if (lv >= 38 && lv <= 41) variant = 'sandwich';
  else if (lv >= 42 && lv <= 45) variant = 'thermo';
  else if (lv >= 46 && lv <= 49) variant = 'arrow';
  /**
   * 🔴 THERMOCAGE И JIGSAW ПОМЕНЯНЫ МЕСТАМИ (27.08.2026, задача 25a92d61).
   * После liftByClueRemoval у джигсо честно достижима ступень 6 (замер: 7/20
   * боевых досок), у термоклетки потолок 5 (шестёрка не выпала ни разу из 15).
   * В старом порядке лестница ЗАКАНЧИВАЛАСЬ более лёгким вариантом — обещание
   * уровня 54 было ниже уровня 53. Джигсо теперь вершина. Больше в порядке
   * ничего не тронуто: оси сэндвича/кропки (подсказки по позиции блока)
   * привязаны к своим уровням и живут как жили.
   */
  else if (lv >= 50 && lv <= 53) variant = 'thermocage';
  /**
   * 🔴 КРИВЫЕ БЛОКИ ПЕРЕЕХАЛИ ВЫШЕ ПОЯСА ALS (23.09.2026, отчёт Дениса fdf6f8e4,
   * задача 3d4d4578): «Кривые блоки нужно поставить после Пояс ALS, потому что
   * Пояс ALS легче, чем кривые блоки».
   *
   * ЗАМЕР ЖИВЫМИ ПАРТИЯМИ (cognitive_sessions, game_type='sudoku', 23.09.2026;
   * один игрок, обе полосы пройдены целиком):
   *   54–57 кривые блоки — медиана 3625 с, 2,00 ошибки, 1,00 подсказка на партию;
   *   58–65 пояс ALS    — медиана 1930 с, 0,67 ошибки, 0,33 подсказки.
   * Все три признака в одну сторону: пояс легче почти вдвое. Соседи по лестнице
   * это подтверждают: 45–49 стрелы 1755 с, 50–53 термоклетки 1534 с — джигсо
   * торчал пиком посреди ровного подъёма.
   * ⚠️ Выборка мала (2 и 3 партии), поэтому замер назван числами, а не «доказано».
   * Шкалы у полос разные: у варианта — наша ступень техник, у банка — SE-рейтинг,
   * и сравнивать их можно только по игроку. Отсюда и решение по игроку.
   *
   * ЧТО СТАЛО: 54–61 — пояс ALS (банк), 62–65 — кривые блоки, 66+ — цепи, как было.
   * Полосы рейтингов банка сдвинуты в `sudoku-bank/index.ts` тем же заходом.
   */
  else if (lv >= 62 && lv <= 65) variant = 'jigsaw';
  /**
   * 🔴 ПОЯСА ALS И ЦЕПЕЙ (58–80, правка 28.08.2026): выше джигсо лестница снова
   * КЛАССИКА — и это не откат, а смена оси. Сложность тут растёт не правилом
   * варианта, а рейтингом доски: классика 9×9 уходит в банк (bankBoardForLevel),
   * и лестница полос ведёт SE 6.3 → 7.8 (ALS-XZ → ALS-цепи → AIC → вынуждающие
   * цепи → доска-легенда). Замер 28.08: полные полосы (по 40 досок) в банке уже
   * лежат — расширение не потребовало ни одной новой доски.
   */
  // lv 54–61 и 66–80 — variant остаётся 'none': пояса банка (после перестановки 23.09).
  /**
   * 🔴 КОМБО-ПОЯС 81–92 (X4, задача 154dfceb, путь референса «Термоклетка»):
   * выше банка сложность снова растёт ПРАВИЛОМ, но теперь — СЛОЖЕНИЕМ двух осей.
   * Обе оси каждой пары игроку знакомы по одиночным уровням. Порядок пар — по
   * замеру достижимой ступени (scripts/measure/combo-tiers.measure.ts (лаборатория, 6000 мс) и combo-tiers-combat.measure.ts (боевой путь экрана)), как джигсо/
   * термоклетка: сложнее — выше.
   */
  // Порядок пар — ЗАМЕРЕН 29.08 (по 15 боевых досок, 0 фолбэков; combo-tiers.measure):
  //   thermoknight верх: ступени 3×7 4×4 5×3 6×1 (медиана 4) — слабейший, идёт первым
  //   sandparity верх:   4×7 5×7 6×1 (медиана 5)
  //   killerdiag верх:   3×2 4×5 5×8 (медиана 5, самая плотная пятёрка) — вершина
  else if (lv >= 81 && lv <= 84) variant = 'thermoknight';
  else if (lv >= 85 && lv <= 88) variant = 'sandparity';
  else if (lv >= 89 && lv <= 92) variant = 'killerdiag';
  /**
   * 🔴 НЕМЕЦКИЙ ШЁПОТ — СТУПЕНИ 93–96 (01.10.2026, задача 5b0b7ca2). В КОНЕЦ лестницы, а не
   * внутрь: вставка посредине сдвинула бы номера уровней у людей, уже прошедших дальше.
   * Место по замеру: на 58 пустых доски шёпота встают ступенью 4–5 (как комбо-пояс 81–92),
   * без линий не решаются логикой ни одна из 30 — правило работает, а не украшает.
   */
  else if (lv >= 93 && lv <= 96) variant = 'whisper';
  /**
   * 🔴 РЕНБАН — СТУПЕНИ 97–100 (01.10.2026, пункт 4 цепочки «14 усложнений», задача 031a7684).
   * Тоже в конец лестницы — по той же причине, что шёпот. Место по замеру (см. VARIANT_TIER_CEILING).
   */
  else if (lv >= 97 && lv <= 100) variant = 'renban';
  /**
   * 🔴 ЛИНИИ РАВНЫХ СУММ — СТУПЕНИ 101–104 (01.10.2026, пункт 5 цепочки, задача b0a1feef).
   * Тоже в конец лестницы. Место по замеру (см. VARIANT_TIER_CEILING).
   */
  else if (lv >= 101 && lv <= 104) variant = 'regionsum';
  /** ПАЛИНДРОМ — СТУПЕНИ 105–108 (задача 25679487). В конец лестницы, место по замеру. */
  else if (lv >= 105 && lv <= 108) variant = 'palindrome';
  /** МЕЖДУ КОНЦАМИ — СТУПЕНИ 109–112 (задача 25679487). В конец лестницы, место по замеру. */
  else if (lv >= 109 && lv <= 112) variant = 'between';
  /** ЗАПОР — СТУПЕНИ 113–116 (задача 25679487). В конец лестницы, место по замеру. */
  else if (lv >= 113 && lv <= 116) variant = 'lockout';
  /** XV — СТУПЕНИ 117–120 (пункт 7 цепочки, задача 7eacd001). В конец лестницы, место по замеру. */
  else if (lv >= 117 && lv <= 120) variant = 'xv';
  // 121–124 «аргайл» (6aecf181 п.10, задача 2345d346): правило готово раньше блоков плана v4
  // 121–176 (Wordoku, звери, «Мяу», киллер, наши режимы, Тэтхэм) — встаёт сразу за XV, чтобы
  // лестница не рвалась (sudoku-levels, 07.10.2026).
  else if (lv >= 121 && lv <= 124) variant = 'argyle';
  // 125–128 «малый киллер» (6aecf181 п.8, задача 2dddd227) — тем же порядком: готовое правило
  // сразу за аргайлом, блоки плана сдвинуты ещё на +4.
  else if (lv >= 125 && lv <= 128) variant = 'littlekiller';
  // 129–132 «X-суммы» (6aecf181 п.9, задача 5ea317fc) — тем же порядком, сразу за малым киллером.
  else if (lv >= 129 && lv <= 132) variant = 'xsums';
  // 133–136 «шифр» (6aecf181 п.2, задача 1f8fbd7f) — тем же порядком, сразу за X-суммами.
  else if (lv >= 133 && lv <= 136) variant = 'cipher';
  // 137–140 «туман войны» (6aecf181 п.11, задача efb63126) — тем же порядком, сразу за шифром.
  else if (lv >= 137 && lv <= 140) variant = 'fog';
  // 141–144 «самосборка» (6aecf181 п.12, задача 6cee3610) — тем же порядком, сразу за туманом.
  else if (lv >= 141 && lv <= 144) variant = 'chaos';
  // 145–148 «клетки Шрёдингера» (6aecf181 п.13, задача f46c796c) — тем же порядком, сразу за самосборкой.
  else if (lv >= 145 && lv <= 148) variant = 'schrodinger';
  // 149–152 «Мяу — друзья» 9×9 (план уровней, задача e7260a11): доски — выгрузкой MindLab
  // (flutter/assets/levels/sudoku-meow9-boards.json, #211), генератора на TS нет; готово раньше
  // Wordoku и зверей — встаёт первым.
  else if (lv >= 149 && lv <= 152) variant = 'friends';
  // 153–180 — блоки плана, собранные разделом вариантами лестницы 08.10 (#310–#313, задача e7260a11):
  // Wordoku и звери (#313), киллер (#311), наши небоскрёбы и неравенства (#312), удвоители и
  // отрицательные (#310, «клетки-нарушители» типы 2–3).
  else if (lv >= 153 && lv <= 156) variant = 'wordoku';
  else if (lv >= 157 && lv <= 160) variant = 'animals';
  else if (lv >= 161 && lv <= 164) variant = 'killer';
  else if (lv >= 165 && lv <= 168) variant = 'towers';
  else if (lv >= 169 && lv <= 172) variant = 'unequal';
  else if (lv >= 173 && lv <= 176) variant = 'doublers';
  else if (lv >= 177) variant = 'negators';
  /**
   * 🔴 НЕРАВЕНСТВА (футосики) СОБРАНЫ, НО УРОВНЕЙ НЕ ПОЛУЧИЛИ — ЗАМЕР 26.08.2026.
   *
   * Движок варианта готов и проверен: знаки выводятся из решения
   * (`unequalFromSolution`), правило стоит в `isValid`, единственность считается СО
   * знаками (`overlayOk`), оценщик их знает, прореживание по уровням работает.
   * Решение удовлетворяет своим знакам — 0 нарушений на 4 досках.
   *
   * ⚠️ НО ВАРИАНТ ОКАЗАЛСЯ ЛЁГКИМ, И ЭТО ЗАМЕРЕНО, А НЕ ПРЕДПОЛОЖЕНО:
   *   L58 знаков 43 → ступени 1,1,1,1,1 · пустых 38
   *   L59 знаков 35 → 2,1,1,1,1 · пустых 44
   *   L60 знаков 27 → 1,1,1,1,1 · пустых 38
   *   L61 знаков 22 → 1,2,1,2,1 · пустых 42
   * Ступень 1–2 при ЛЮБОЙ плотности знаков, и копается 38–44 клетки против 58–64 у
   * остальных вариантов. Поставить такой вариант в конец лестницы значит уронить
   * сложность на последних уровнях — ровно тот дефект, который чинили этим же днём
   * (см. `VARIANT_TIER_CEILING`). Поэтому уровней ему не дано.
   *
   * ПОЧЕМУ ТАК ВЫШЛО — и это главное для того, кто вернётся. Знаки работают у нас
   * как ФИЛЬТР по уже известным соседям, а настоящая сила футосики в ЦЕПОЧКАХ:
   * «a < b < c в одной строке» вычёркивает крайние значения ещё до того, как хоть
   * одна из трёх клеток заполнена. Такой техники в лестнице `TECHNIQUE_TIER` нет, и
   * пока её нет, знаки только ОБЛЕГЧАЮТ доску, а не усложняют.
   * Что нужно, чтобы вариант заслужил уровни: добавить технику «цепочка неравенств»
   * в лестницу и перемерить потолок. Тогда же решить, куда его ставить.
   */
  // v1.113.0: ЕДИНАЯ монотонная кривая для всего 9×9-диапазона (было: диагональ росла до 58
  // пустых к L13, затем при смене правила на L14 сбрасывалась на 44 — резкий провал сложности,
  // баг-репорт Вали «как level 20 может быть легче level 12»). Раньше расчёт зависел от variant
  // и сбрасывался на границе фаз; теперь variant НЕ участвует — только уровень. +1 пустая клетка
  // за уровень, потолок 58 (тот же безопасный максимум, что раньше держала классика/диагональ)
  // достигается к L29 и дальше держится ровно — новое правило само добавляет сложность поверх.
  const blanks = size === 6
    ? Math.min(24, 8 + lv * 3)                                   // L1..4 → 11,14,17,20
    : Math.min(58, 34 + (lv - 5));                               // L5+ → 34..58, без сбросов на границах правил
  const hintMax = lv <= 4 ? 3 : lv <= 8 ? 2 : 1;
  // Ось трудности ВНУТРИ блока у правил-подсказок — лимит копания (`digCap`, PR #258), а не число
  // подсказок: замер раздела 07.10 — X-суммы 64 → 70 цена 129 → 151, малый киллер 145 → 159;
  // к 76 насыщается (выкапывается не больше ~68). Ступени блока: 64 → 67 → 70 → 70.
  // Киллер лестницы (замер раздела 08.10: 64 — ступень 4 у 18/18, 70 — пятёрка у 8/18) — та же
  // ось. Наши небоскрёбы и неравенства — 56 → 64 (замер 08.10: цена 67 → 94 и 88 → 140).
  // Удвоители и отрицательные — 58 → 70 (замер раздела 08.10, по 18 досок: шагов на суммах
  // 40 → 51 и 38 → 52; без лимита копание само насыщается у ~68, и блок шёл ровно).
  const digCap = variant === 'littlekiller' || variant === 'xsums' || variant === 'killer'
    ? [64, 67, 70, 70][(lv - 1) % 4]
    : variant === 'towers' || variant === 'unequal'
      ? [56, 60, 64, 64][(lv - 1) % 4]
      : variant === 'doublers' || variant === 'negators'
        ? [58, 62, 66, 70][(lv - 1) % 4]
        : undefined;
  // «Мяу»: пустых столько, сколько у выгруженных досок ступени (подсказок 30 → 28 → 26 → 24) —
  // выгрузчик (meow9-ladder.cjs) сверяет и падает при расхождении.
  const blanksOut = variant === 'friends' ? 81 - [30, 28, 26, 24][(lv - 1) % 4] : blanks;
  const bankRating = variant === 'wordoku' || variant === 'animals' ? SKIN_BANK_RATINGS[(lv - 1) % 4] : undefined;
  return {
    size, N, BR, BC, blanks: blanksOut, variant, hintMax, lives: livesFor(lv),
    ...(digCap ? { digCap } : {}), ...(bankRating !== undefined ? { bankRating } : {}),
  };
}

/**
 * 🔴 ЦЕНА ОШИБКИ — ОСЬ СТУПЕНИ (пункт 14 цепочки усложнений, задача 1fa57de3; решение
 * Дениса 30.09 «Берём»). До 01.10 лимит был 3 ошибки на всех 92 ступенях (failurePolicy
 * 'standard'), и ось не стреляла: замер 09.09 по cognitive_sessions — 51 партия за 90 дней,
 * лимит сработал 1 раз из 46 и только на ступенях 1–10, наверху (31–55) — не больше двух
 * ошибок за партию. Поэтому лимит убывает к верху: на входе прощает, наверху — нет.
 *
 *   1–4 (6×6, знакомство) — 5 · 5–8 (классика 9×9) — 4 · 9–29 — 3 ·
 *   30–80 (вариантные правила, пояса ALS и цепей) — 2 · 81+ (комбо-пояс) — 1.
 *
 * ⚠️ ТАБЛИЦА ПЕРВАЯ, НЕ ОКОНЧАТЕЛЬНАЯ. Выборка 09.09 почти вся от одного человека, а
 * малость ошибок может быть следствием осторожной игры под лимитом. Калибруется после
 * включения: отчёт партии несёт лимит (details.lives), и считается, какая доля партий
 * каждой полосы кончается ошибками. Самурай держит такую ось давно (LEVEL_ERRORS).
 */
export const SUDOKU_TWO_LIFE_START = 81;

export function livesFor(level: number): number {
  const lv = Math.max(1, level);
  // 76 — решение Дениса 08.10: три ошибки, а не две. Валя застряла на 76-й: 04.10 четыре проигрыша,
  // три из них за ~70 с — ошибки пальцем на самой трудной доске банка, а не незнание правила.
  if (lv === 76) return 3;
  return lv <= 4 ? 5 : lv <= 8 ? 4 : lv <= 29 ? 3 : 2;
}

export type SudokuDifficultyTier = 'beginner' | 'easy' | 'medium' | 'hard' | 'expert' | 'extreme';

/**
 * Читаемая ступень сложности для карты уровней. Это не отдельная шкала:
 * первые две ступени следуют из числа подсказок, средние — из плотности пустых
 * клеток, старшие — из уже существующих семейств variant в levelConfig.
 */
export function sudokuDifficultyTier(level: number): SudokuDifficultyTier {
  const cfg = levelConfig(level);
  if (cfg.hintMax >= 3) return 'beginner';
  if (cfg.hintMax === 2) return 'easy';
  if (cfg.blanks < 43) return 'medium';       // diagonal, L9–13
  if (cfg.blanks < 51) return 'hard';         // anti-knight + hyper, L14–21
  if (cfg.variant === 'nonconsec' || cfg.variant === 'antiking' || cfg.variant === 'evenodd') return 'expert';
  return 'extreme';                           // kropki и все следующие варианты, L34+
}

// THERMO: prev/next-карта на клетку (строгое возрастание вдоль пути от колбы). null = клетка не на термометре.
export type ThermoPN = ({ prev: [number, number] | null; next: [number, number] | null } | null)[][];
export function generateThermo(N: number): ThermoPN {
  const used: boolean[][] = Array.from({ length: N }, () => Array(N).fill(false));
  const paths: [number, number][][] = [];
  for (let attempt = 0; attempt < 40 && paths.length < 6; attempt++) {
    const starts: [number, number][] = [];
    for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) if (!used[r][c]) starts.push([r, c]);
    if (!starts.length) break;
    const [sr, sc] = starts[Math.floor(Math.random() * starts.length)];
    const len = 3 + Math.floor(Math.random() * 3);   // 3..5 (≤ N, цифры строго растут)
    const path: [number, number][] = [[sr, sc]]; used[sr][sc] = true; let cr = sr, cc = sc;
    for (let s = 1; s < len; s++) {
      const nb = ORTHO.map(([dr, dc]) => [cr + dr, cc + dc] as [number, number]).filter(([nr, nc]) => nr >= 0 && nr < N && nc >= 0 && nc < N && !used[nr][nc]);
      if (!nb.length) break;
      const [nr, nc] = nb[Math.floor(Math.random() * nb.length)];
      used[nr][nc] = true; path.push([nr, nc]); cr = nr; cc = nc;
    }
    if (path.length >= 3) paths.push(path);
  }
  const pn: ThermoPN = Array.from({ length: N }, () => Array(N).fill(null));
  for (const path of paths) for (let k = 0; k < path.length; k++) {
    const [r, c] = path[k];
    pn[r][c] = { prev: k > 0 ? path[k - 1] : null, next: k < path.length - 1 ? path[k + 1] : null };
  }
  return pn;
}

// ARROW: кружок (path[0], = сумма) + стрелка (path[1..], в сумме = кружок).
export type ArrowCell = { circle: [number, number]; arrows: [number, number][]; isCircle: boolean; prev: [number, number] | null; next: [number, number] | null };
export type ArrowMap = (ArrowCell | null)[][];
export function generateArrow(N: number): ArrowMap {
  const used: boolean[][] = Array.from({ length: N }, () => Array(N).fill(false));
  const groups: [number, number][][] = [];
  for (let attempt = 0; attempt < 30 && groups.length < 6; attempt++) {
    const starts: [number, number][] = [];
    for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) if (!used[r][c]) starts.push([r, c]);
    if (!starts.length) break;
    const [sr, sc] = starts[Math.floor(Math.random() * starts.length)];
    const len = 2 + Math.floor(Math.random() * 2);   // стрелка 2-3 клетки → сумма ≤ N=9
    const path: [number, number][] = [[sr, sc]]; used[sr][sc] = true; let cr = sr, cc = sc;
    for (let s = 1; s <= len; s++) {
      const nb = ORTHO.map(([dr, dc]) => [cr + dr, cc + dc] as [number, number]).filter(([nr, nc]) => nr >= 0 && nr < N && nc >= 0 && nc < N && !used[nr][nc]);
      if (!nb.length) break;
      const [nr, nc] = nb[Math.floor(Math.random() * nb.length)];
      used[nr][nc] = true; path.push([nr, nc]); cr = nr; cc = nc;
    }
    if (path.length >= 3) groups.push(path);   // кружок + ≥2 стрелки
  }
  const map: ArrowMap = Array.from({ length: N }, () => Array(N).fill(null));
  for (const g of groups) {
    const circle = g[0], arrows = g.slice(1);
    for (let k = 0; k < g.length; k++) {
      const [r, c] = g[k];
      map[r][c] = { circle, arrows, isCircle: k === 0, prev: k > 0 ? g[k - 1] : null, next: k < g.length - 1 ? g[k + 1] : null };
    }
  }
  return map;
}

/**
 * 🔴 ГЕОМЕТРИЯ ВЫВОДИТСЯ ИЗ ГОТОВОГО РЕШЕНИЯ, А НЕ ИЩЕТСЯ ПОД НЕЁ РЕШЕНИЕ.
 *
 * Как было. `generateThermo`/`generateArrow`/`generateRegions` рисуют фигуру ВСЛЕПУЮ,
 * и дальше `generatePuzzle` до шестидесяти раз пытается найти сетку, которая под неё
 * подойдёт. Замер 23.08.2026: одна такая укладка термометра стоила 2 443–5 432 мс,
 * у джигсо в комментарии прямо стояло «~90% раскладок нерешаемы». Это и была вся
 * секундная цена сборки — не оценщик техник, как я считал раньше.
 *
 * Как стало. Сначала обычное решение (20–36 мс), потом фигура кладётся ПО нему:
 * термометр идёт только в соседа с большей цифрой, стрелка набирает ровно сумму
 * кружка, регион джигсо принимает только новую для себя цифру. Проверять нечего —
 * фигура согласована с решением по построению, ретраев ноль.
 * Замер того же шага: 2 443 мс → 0,078 мс.
 *
 * Порядок не выдуман: ровно так уже работал `generateThermoCages` («сначала решение
 * ПОД термометр, потом суммы ИЗ этого решения») — здесь он просто доведён до конца,
 * потому что и сам термометр незачем искать перебором.
 *
 * ⚠️ Возврат `null` = не сложилось. Вызывающий обязан иметь запасной путь: у джигсо
 * рост регионов может упереться в тупик, и тогда честнее откатиться на старый способ,
 * чем отдать доску с дырявым разбиением.
 */
export function thermoFromSolution(sol: Cell[][], N: number, rnd: () => number = Math.random): ThermoPN {
  const used: boolean[][] = Array.from({ length: N }, () => Array(N).fill(false));
  const paths: [number, number][][] = [];
  for (let attempt = 0; attempt < 40 && paths.length < 6; attempt++) {
    const starts: [number, number][] = [];
    for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) if (!used[r][c]) starts.push([r, c]);
    if (!starts.length) break;
    const [sr, sc] = starts[Math.floor(rnd() * starts.length)];
    const len = 3 + Math.floor(rnd() * 3);   // 3..5, как было
    const path: [number, number][] = [[sr, sc]]; let cr = sr, cc = sc;
    for (let s = 1; s < len; s++) {
      // ЕДИНСТВЕННОЕ отличие от прежнего обхода: сосед обязан нести цифру БОЛЬШЕ текущей.
      const nb = ORTHO.map(([dr, dc]) => [cr + dr, cc + dc] as [number, number])
        .filter(([nr, nc]) => nr >= 0 && nr < N && nc >= 0 && nc < N && !used[nr][nc]
          && !path.some(([pr, pc]) => pr === nr && pc === nc)
          && sol[nr][nc] > sol[cr][cc]);
      if (!nb.length) break;
      const [nr, nc] = nb[Math.floor(rnd() * nb.length)];
      path.push([nr, nc]); cr = nr; cc = nc;
    }
    if (path.length >= 3) { paths.push(path); for (const [r, c] of path) used[r][c] = true; }
  }
  const pn: ThermoPN = Array.from({ length: N }, () => Array(N).fill(null));
  for (const path of paths) for (let k = 0; k < path.length; k++) {
    const [r, c] = path[k];
    pn[r][c] = { prev: k > 0 ? path[k - 1] : null, next: k < path.length - 1 ? path[k + 1] : null };
  }
  return pn;
}

/**
 * 🔴 НЕМЕЦКИЙ ШЁПОТ (пункт 3 цепочки «14 усложнений», задача 5b0b7ca2; решение Дениса 30.09
 * «Берём»): соседние по зелёной линии цифры отличаются минимум на 5. Отсюда пятёрке на линии
 * не стоять вовсе (ни 0, ни 10 в судоку нет), а 4 и 6 соседствуют только с 9 и 1 — в этом
 * и сила правила: оно режет кандидатов ещё до первой цифры.
 *
 * Линии строятся ИЗ решения, как термометры (`thermoFromSolution`): шаг — к ортогональному
 * соседу, чья цифра отличается на ≥ WHISPER_GAP; длина 3…6, до шести линий, без пересечений.
 * Хранятся тем же видом prev/next — отрисовка линии и её разбор у натива общие с термометром.
 */
export const WHISPER_GAP = 5;
export function whisperFromSolution(sol: Cell[][], N: number, rnd: () => number = Math.random): ThermoPN {
  const used: boolean[][] = Array.from({ length: N }, () => Array(N).fill(false));
  const paths: [number, number][][] = [];
  for (let attempt = 0; attempt < 60 && paths.length < 6; attempt++) {
    const starts: [number, number][] = [];
    for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) if (!used[r][c] && sol[r][c] !== 5) starts.push([r, c]);
    if (!starts.length) break;
    const [sr, sc] = starts[Math.floor(rnd() * starts.length)];
    const len = 3 + Math.floor(rnd() * 4);   // 3..6
    const path: [number, number][] = [[sr, sc]]; let cr = sr, cc = sc;
    for (let s = 1; s < len; s++) {
      const nb = ORTHO.map(([dr, dc]) => [cr + dr, cc + dc] as [number, number])
        .filter(([nr, nc]) => nr >= 0 && nr < N && nc >= 0 && nc < N && !used[nr][nc]
          && !path.some(([pr, pc]) => pr === nr && pc === nc)
          && Math.abs(sol[nr][nc] - sol[cr][cc]) >= WHISPER_GAP);
      if (!nb.length) break;
      const [nr, nc] = nb[Math.floor(rnd() * nb.length)];
      path.push([nr, nc]); cr = nr; cc = nc;
    }
    if (path.length >= 3) { paths.push(path); for (const [r, c] of path) used[r][c] = true; }
  }
  const pn: ThermoPN = Array.from({ length: N }, () => Array(N).fill(null));
  for (const path of paths) for (let k = 0; k < path.length; k++) {
    const [r, c] = path[k];
    pn[r][c] = { prev: k > 0 ? path[k - 1] : null, next: k < path.length - 1 ? path[k + 1] : null };
  }
  return pn;
}

/**
 * 🔴 РЕНБАН (пункт 4 цепочки «14 усложнений», задача 031a7684; решение Дениса 30.09 «Берём»):
 * на фиолетовой линии стоят цифры, идущие подряд (3-4-5-6), в ЛЮБОМ порядке и без повторов.
 * Правило не про соседей, а про всю линию сразу: длина L задаёт ширину окна значений, и уже
 * две известные цифры на линии зажимают остальных в окно max−min ≤ L−1.
 *
 * Линии строятся ИЗ решения: случайный путь по ортогональным соседям длиной 3…5, у которого
 * цифры разные и образуют отрезок подряд. До шести линий, без пересечений. Хранятся тем же
 * видом prev/next, что термометр и шёпот.
 */
export function renbanFromSolution(sol: Cell[][], N: number, rnd: () => number = Math.random): ThermoPN {
  const used: boolean[][] = Array.from({ length: N }, () => Array(N).fill(false));
  const paths: [number, number][][] = [];
  for (let attempt = 0; attempt < 120 && paths.length < 6; attempt++) {
    const starts: [number, number][] = [];
    for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) if (!used[r][c]) starts.push([r, c]);
    if (!starts.length) break;
    const [sr, sc] = starts[Math.floor(rnd() * starts.length)];
    const len = 3 + Math.floor(rnd() * 3);   // 3..5
    const path: [number, number][] = [[sr, sc]];
    const vals = [sol[sr][sc]];
    let cr = sr, cc = sc;
    for (let s = 1; s < len; s++) {
      // Сосед годен, если с его цифрой набор ещё может стать отрезком длины len.
      const nb = ORTHO.map(([dr, dc]) => [cr + dr, cc + dc] as [number, number])
        .filter(([nr, nc]) => nr >= 0 && nr < N && nc >= 0 && nc < N && !used[nr][nc]
          && !path.some(([pr, pc]) => pr === nr && pc === nc)
          && !vals.includes(sol[nr][nc])
          && Math.max(...vals, sol[nr][nc]) - Math.min(...vals, sol[nr][nc]) <= len - 1);
      if (!nb.length) break;
      const [nr, nc] = nb[Math.floor(rnd() * nb.length)];
      path.push([nr, nc]); vals.push(sol[nr][nc]); cr = nr; cc = nc;
    }
    if (path.length >= 3 && Math.max(...vals) - Math.min(...vals) === path.length - 1) {
      paths.push(path); for (const [r, c] of path) used[r][c] = true;
    }
  }
  const pn: ThermoPN = Array.from({ length: N }, () => Array(N).fill(null));
  for (const path of paths) for (let k = 0; k < path.length; k++) {
    const [r, c] = path[k];
    pn[r][c] = { prev: k > 0 ? path[k - 1] : null, next: k < path.length - 1 ? path[k + 1] : null };
  }
  return pn;
}

/** Все клетки линии (prev/next), на которой стоит (r, c); пусто — клетка не на линии. */
export function lineCells(pn: ThermoPN, r: number, c: number): [number, number][] {
  if (!pn[r]?.[c]) return [];
  let cur: [number, number] = [r, c];
  for (let guard = 0; guard < 81; guard++) {
    const prev = pn[cur[0]][cur[1]]!.prev;
    if (!prev) break;
    cur = prev;
  }
  const out: [number, number][] = [];
  for (let guard = 0; guard < 81; guard++) {
    out.push(cur);
    const next = pn[cur[0]][cur[1]]!.next;
    if (!next) break;
    cur = next;
  }
  return out;
}

/** Нарушает ли цифра n в (r, c) линию ренбана: повтор на линии или разброс шире длины. */
export function renbanOk(grid: Cell[][], r: number, c: number, n: number, pn: ThermoPN): boolean {
  const cells = lineCells(pn, r, c);
  if (!cells.length) return true;
  const vals: number[] = [];
  for (const [lr, lc] of cells) {
    const v = lr === r && lc === c ? n : grid[lr][lc];
    if (v === 0) continue;
    if (vals.includes(v)) return false;
    vals.push(v);
  }
  return Math.max(...vals) - Math.min(...vals) <= cells.length - 1;
}

/**
 * 🔴 ЛИНИИ РАВНЫХ СУММ (Region Sum Lines; пункт 5 цепочки «14 усложнений», задача b0a1feef;
 * решение Дениса 30.09 «Берём»): синяя линия проходит через несколько блоков, и в КАЖДОМ
 * блоке сумма её цифр одна и та же. Правило связывает блоки: одиночная клетка на линии в
 * одном блоке равна сумме двух-трёх клеток в соседнем.
 *
 * Линии — ИЗ решения: случайный путь 3…7 клеток, который задевает ≥ 2 блока и у которого
 * суммы по блокам совпали (замер 01.10: ~2 % путей, ≈ 6 линий на доску за 400 попыток).
 * До пяти линий, без общих клеток. Хранятся тем же видом prev/next.
 */
export function regionSumFromSolution(sol: Cell[][], N: number, BR: number, BC: number, rnd: () => number = Math.random): ThermoPN {
  const used: boolean[][] = Array.from({ length: N }, () => Array(N).fill(false));
  const boxOf = (r: number, c: number) => Math.floor(r / BR) * (N / BC) + Math.floor(c / BC);
  const paths: [number, number][][] = [];
  for (let attempt = 0; attempt < 800 && paths.length < 5; attempt++) {
    const len = 3 + Math.floor(rnd() * 5);   // 3..7
    let r = Math.floor(rnd() * N), c = Math.floor(rnd() * N);
    if (used[r][c]) continue;
    const path: [number, number][] = [[r, c]];
    for (let s = 1; s < len; s++) {
      const nb = ORTHO.map(([dr, dc]) => [r + dr, c + dc] as [number, number])
        .filter(([nr, nc]) => nr >= 0 && nr < N && nc >= 0 && nc < N && !used[nr][nc]
          && !path.some(([pr, pc]) => pr === nr && pc === nc));
      if (!nb.length) break;
      [r, c] = nb[Math.floor(rnd() * nb.length)];
      path.push([r, c]);
    }
    const sums = new Map<number, number>();
    for (const [pr, pc] of path) sums.set(boxOf(pr, pc), (sums.get(boxOf(pr, pc)) ?? 0) + sol[pr][pc]);
    if (path.length < 3 || sums.size < 2) continue;
    const vals = [...sums.values()];
    if (!vals.every((v) => v === vals[0])) continue;
    paths.push(path);
    for (const [pr, pc] of path) used[pr][pc] = true;
  }
  const pn: ThermoPN = Array.from({ length: N }, () => Array(N).fill(null));
  for (const path of paths) for (let k = 0; k < path.length; k++) {
    const [r, c] = path[k];
    pn[r][c] = { prev: k > 0 ? path[k - 1] : null, next: k < path.length - 1 ? path[k + 1] : null };
  }
  return pn;
}

/**
 * Не нарушает ли цифра n в (r, c) линию равных сумм. Клетки линии делятся на группы по
 * блокам; у заполненной группы сумма точная, у неполной — коридор [сумма + наименьшее
 * добивание, сумма + наибольшее] (разные цифры: 1+2+…, N+(N−1)+…). Все группы обязаны
 * иметь общую сумму: коридоры пересекаются, а точные суммы равны.
 */
export function regionSumOk(grid: Cell[][], r: number, c: number, n: number, pn: ThermoPN, N: number, BR: number, BC: number): boolean {
  const cells = lineCells(pn, r, c);
  if (!cells.length) return true;
  const boxOf = (rr: number, cc: number) => Math.floor(rr / BR) * (N / BC) + Math.floor(cc / BC);
  const groups = new Map<number, { sum: number; empty: number }>();
  for (const [lr, lc] of cells) {
    const v = lr === r && lc === c ? n : grid[lr][lc];
    const g = groups.get(boxOf(lr, lc)) ?? { sum: 0, empty: 0 };
    if (v === 0) g.empty++; else g.sum += v;
    groups.set(boxOf(lr, lc), g);
  }
  let lo = -Infinity, hi = Infinity;
  for (const { sum, empty } of groups.values()) {
    lo = Math.max(lo, sum + (empty * (empty + 1)) / 2);
    hi = Math.min(hi, sum + empty * N - (empty * (empty - 1)) / 2);
  }
  return lo <= hi;
}

/**
 * 🔴 ПАЛИНДРОМ (пункт 6 цепочки «14 усложнений», задача 25679487; решение Дениса 30.09
 * «Берём»): цифры на серой линии читаются одинаково с обоих концов — клетка i равна клетке
 * L−1−i (формулировка сверена 01.10.2026: «read the same forwards and backwards», logic-masters.de).
 * Зеркальные клетки обязаны лежать в разных строках, столбцах и блоках, поэтому длина
 * линии нечётная (у чётной две средние клетки — соседи, равными быть не могут).
 *
 * Линии — ИЗ решения: случайные пути 3…7, которые оказались палиндромами (замер 01.10:
 * ~0,8 % путей, ≈ 6 линий на доску; длины 3 — 87 %, 5 — 12 %, 7 — 2 %). Длинные ценнее —
 * у них больше зеркальных пар, поэтому сперва берутся линии ≥ 5, потом добираются тройки.
 * До пяти линий без общих клеток; форма prev/next.
 */
export function palindromeFromSolution(sol: Cell[][], N: number, rnd: () => number = Math.random): ThermoPN {
  const used: boolean[][] = Array.from({ length: N }, () => Array(N).fill(false));
  const found: [number, number][][] = [];
  for (let attempt = 0; attempt < 3000 && found.length < 40; attempt++) {
    const len = 3 + 2 * Math.floor(rnd() * 3);   // 3, 5, 7
    let r = Math.floor(rnd() * N), c = Math.floor(rnd() * N);
    const path: [number, number][] = [[r, c]];
    for (let s = 1; s < len; s++) {
      const nb = ORTHO.map(([dr, dc]) => [r + dr, c + dc] as [number, number])
        .filter(([nr, nc]) => nr >= 0 && nr < N && nc >= 0 && nc < N && !path.some(([pr, pc]) => pr === nr && pc === nc));
      if (!nb.length) break;
      [r, c] = nb[Math.floor(rnd() * nb.length)];
      path.push([r, c]);
    }
    const L = path.length;
    if (L < 3 || L % 2 === 0) continue;
    let mirror = true;
    for (let i = 0; i < Math.floor(L / 2) && mirror; i++) {
      const [a1, b1] = path[i], [a2, b2] = path[L - 1 - i];
      if (sol[a1][b1] !== sol[a2][b2]) mirror = false;
    }
    if (mirror) found.push(path);
  }
  found.sort((a, b) => b.length - a.length);
  const paths: [number, number][][] = [];
  for (const path of found) {
    if (paths.length >= 5) break;
    if (path.some(([r, c]) => used[r][c])) continue;
    paths.push(path);
    for (const [r, c] of path) used[r][c] = true;
  }
  const pn: ThermoPN = Array.from({ length: N }, () => Array(N).fill(null));
  for (const path of paths) for (let k = 0; k < path.length; k++) {
    const [r, c] = path[k];
    pn[r][c] = { prev: k > 0 ? path[k - 1] : null, next: k < path.length - 1 ? path[k + 1] : null };
  }
  return pn;
}

/** Цифра n в (r, c) не спорит с зеркальной клеткой линии-палиндрома (если та заполнена). */
export function palindromeOk(grid: Cell[][], r: number, c: number, n: number, pn: ThermoPN): boolean {
  const cells = lineCells(pn, r, c);
  if (!cells.length) return true;
  const i = cells.findIndex(([lr, lc]) => lr === r && lc === c);
  const [mr, mc] = cells[cells.length - 1 - i];
  if (mr === r && mc === c) return true;                       // середина нечётной линии
  const o = grid[mr][mc];
  return o === 0 || o === n;
}

/**
 * 🔴 «МЕЖДУ КОНЦАМИ» (Between line; пункт 6 цепочки «14 усложнений», задача 25679487, правило 2
 * из 3): на линии с кружками на концах каждая цифра лежит СТРОГО между цифрами двух кружков.
 * Отсюда кружки — самая большая и самая маленькая цифра линии, и средние клетки зажаты окном.
 * Формулировка сверена 01.10.2026: logic-masters.de, «Intro to Between Lines» (id 0008DQ): «strictly
 * between the digits on the circled ends of the line».
 *
 * Линии — ИЗ решения: пути 3…6, у которых средние строго между концами (замер 01.10: ~14 %
 * путей; длины 3 — 60 %, 4 — 20 %, 5 — 17 %, 6 — 3 %). Длинные сперва; до пяти без общих клеток.
 */
export function betweenFromSolution(sol: Cell[][], N: number, rnd: () => number = Math.random): ThermoPN {
  const used: boolean[][] = Array.from({ length: N }, () => Array(N).fill(false));
  const found: [number, number][][] = [];
  for (let attempt = 0; attempt < 1500 && found.length < 40; attempt++) {
    const len = 3 + Math.floor(rnd() * 4);   // 3..6
    let r = Math.floor(rnd() * N), c = Math.floor(rnd() * N);
    const path: [number, number][] = [[r, c]];
    for (let s = 1; s < len; s++) {
      const nb = ORTHO.map(([dr, dc]) => [r + dr, c + dc] as [number, number])
        .filter(([nr, nc]) => nr >= 0 && nr < N && nc >= 0 && nc < N && !path.some(([pr, pc]) => pr === nr && pc === nc));
      if (!nb.length) break;
      [r, c] = nb[Math.floor(rnd() * nb.length)];
      path.push([r, c]);
    }
    const L = path.length;
    if (L < 3) continue;
    const a = sol[path[0][0]][path[0][1]], b = sol[path[L - 1][0]][path[L - 1][1]];
    const lo = Math.min(a, b), hi = Math.max(a, b);
    if (path.slice(1, -1).every(([pr, pc]) => sol[pr][pc] > lo && sol[pr][pc] < hi)) found.push(path);
  }
  found.sort((x, y) => y.length - x.length);
  const paths: [number, number][][] = [];
  for (const path of found) {
    if (paths.length >= 5) break;
    if (path.some(([r, c]) => used[r][c])) continue;
    paths.push(path);
    for (const [r, c] of path) used[r][c] = true;
  }
  const pn: ThermoPN = Array.from({ length: N }, () => Array(N).fill(null));
  for (const path of paths) for (let k = 0; k < path.length; k++) {
    const [r, c] = path[k];
    pn[r][c] = { prev: k > 0 ? path[k - 1] : null, next: k < path.length - 1 ? path[k + 1] : null };
  }
  return pn;
}

/**
 * Цифра n в (r, c) не ломает линию «между концами». Известные цифры: при обоих концах — каждая
 * средняя строго между ними; при одном конце — все средние по ОДНУ сторону от него и не равны
 * ему; средняя не может быть крайней из известных, если оба конца ещё пусты, — это не утверждаем.
 */
export function betweenOk(grid: Cell[][], r: number, c: number, n: number, pn: ThermoPN): boolean {
  const cells = lineCells(pn, r, c);
  if (!cells.length) return true;
  const at = ([lr, lc]: [number, number]) => (lr === r && lc === c ? n : grid[lr][lc]);
  const a = at(cells[0]), b = at(cells[cells.length - 1]);
  const mids = cells.slice(1, -1).map(at).filter((v) => v !== 0);
  if (a && b) {
    if (a === b) return false;
    const lo = Math.min(a, b), hi = Math.max(a, b);
    return mids.every((v) => v > lo && v < hi);
  }
  const end = a || b;
  if (!end || !mids.length) return true;
  return mids.every((v) => v > end) || mids.every((v) => v < end);
}

/**
 * 🔴 LOCKOUT (пункт 6 цепочки «14 усложнений», задача 25679487, правило 3
 * из 3): цифры в ромбах на концах линии отличаются минимум на 4, а каждая цифра линии лежит ВНЕ
 * отрезка между ними и не равна им: ромбы «запирают» середину шкалы.
 * Формулировка сверена 01.10.2026: wooferzfg.me/puzzles/build_your_own_lockout_lines.html («cannot be
 * between or equal to the digits on the diamond endpoints… must differ by at least 4»), logic-wiz.com.
 *
 * Линии — ИЗ решения: пути 3…6 с концами через ≥ 4 и средними вне их отрезка (замер 01.10: ~5,6 %
 * путей; длины 3 — 63 %, 4 — 28 %, 5 — 7 %, 6 — 2 %). Длинные сперва; до пяти без общих клеток.
 */
export function lockoutFromSolution(sol: Cell[][], N: number, rnd: () => number = Math.random): ThermoPN {
  const used: boolean[][] = Array.from({ length: N }, () => Array(N).fill(false));
  const found: [number, number][][] = [];
  for (let attempt = 0; attempt < 1500 && found.length < 40; attempt++) {
    const len = 3 + Math.floor(rnd() * 4);   // 3..6
    let r = Math.floor(rnd() * N), c = Math.floor(rnd() * N);
    const path: [number, number][] = [[r, c]];
    for (let s = 1; s < len; s++) {
      const nb = ORTHO.map(([dr, dc]) => [r + dr, c + dc] as [number, number])
        .filter(([nr, nc]) => nr >= 0 && nr < N && nc >= 0 && nc < N && !path.some(([pr, pc]) => pr === nr && pc === nc));
      if (!nb.length) break;
      [r, c] = nb[Math.floor(rnd() * nb.length)];
      path.push([r, c]);
    }
    const L = path.length;
    if (L < 3) continue;
    const a = sol[path[0][0]][path[0][1]], b = sol[path[L - 1][0]][path[L - 1][1]];
    const lo = Math.min(a, b), hi = Math.max(a, b);
    if (hi - lo >= 4 && path.slice(1, -1).every(([pr, pc]) => sol[pr][pc] < lo || sol[pr][pc] > hi)) found.push(path);
  }
  found.sort((x, y) => y.length - x.length);
  const paths: [number, number][][] = [];
  for (const path of found) {
    if (paths.length >= 5) break;
    if (path.some(([r, c]) => used[r][c])) continue;
    paths.push(path);
    for (const [r, c] of path) used[r][c] = true;
  }
  const pn: ThermoPN = Array.from({ length: N }, () => Array(N).fill(null));
  for (const path of paths) for (let k = 0; k < path.length; k++) {
    const [r, c] = path[k];
    pn[r][c] = { prev: k > 0 ? path[k - 1] : null, next: k < path.length - 1 ? path[k + 1] : null };
  }
  return pn;
}

/**
 * Цифра n в (r, c) не ломает lockout-линию. Известные цифры: при обоих концах — они отличаются
 * минимум на 4, а каждая средняя вне отрезка [меньший, больший]; при одном конце — средние ему
 * не равны.
 */
export function lockoutOk(grid: Cell[][], r: number, c: number, n: number, pn: ThermoPN): boolean {
  const cells = lineCells(pn, r, c);
  if (!cells.length) return true;
  const at = ([lr, lc]: [number, number]) => (lr === r && lc === c ? n : grid[lr][lc]);
  const a = at(cells[0]), b = at(cells[cells.length - 1]);
  const mids = cells.slice(1, -1).map(at).filter((v) => v !== 0);
  if (a && b) {
    if (Math.abs(a - b) < 4) return false;
    const lo = Math.min(a, b), hi = Math.max(a, b);
    return mids.every((v) => v < lo || v > hi);
  }
  const end = a || b;
  return !end || mids.every((v) => v !== end);
}

/**
 * 🔴 XV (пункт 7 цепочки «14 усложнений», задача 7eacd001; решение Дениса 30.09 «Берём»):
 * X на грани двух клеток — их сумма 10, V — сумма 5. И ОТРИЦАТЕЛЬНОЕ УСЛОВИЕ: показаны ВСЕ X и
 * V, значит у соседей без знака сумма не 5 и не 10. Формулировка сверена 01.10.2026 с
 * logic-masters.de («Cells connected by an X must sum to 10. Cells connected by an V must sum to
 * 5. All X's and V's are given.»).
 *
 * Знаки — прямо из решения, все пары с суммой 5 и 10; прореживать их НЕЛЬЗЯ — отрицательное
 * условие стало бы ложью. Карта как у кропки: h — грань вправо, v — грань вниз; 1 = V, 2 = X.
 */
export type XvMap = { h: number[][]; v: number[][] };
export function xvFromSolution(sol: Cell[][], N: number): XvMap {
  const mark = (a: number, b: number) => (a + b === 10 ? 2 : a + b === 5 ? 1 : 0);
  const h = Array.from({ length: N }, () => Array(N).fill(0));
  const v = Array.from({ length: N }, () => Array(N).fill(0));
  for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) {
    if (c < N - 1) h[r][c] = mark(sol[r][c], sol[r][c + 1]);
    if (r < N - 1) v[r][c] = mark(sol[r][c], sol[r + 1][c]);
  }
  return { h, v };
}

/** Цифра n в (r, c) не спорит ни с одним знаком XV у известных соседей (и с их отсутствием). */
export function xvOk(grid: Cell[][], r: number, c: number, n: number, xv: XvMap, N: number): boolean {
  const edges: [number, number, number][] = [];
  if (c < N - 1) edges.push([xv.h[r][c], r, c + 1]);
  if (c > 0) edges.push([xv.h[r][c - 1], r, c - 1]);
  if (r < N - 1) edges.push([xv.v[r][c], r + 1, c]);
  if (r > 0) edges.push([xv.v[r - 1][c], r - 1, c]);
  for (const [d, nr, nc] of edges) {
    const o = grid[nr][nc];
    if (o === 0) continue;
    const sum = n + o;
    if (d === 2 ? sum !== 10 : d === 1 ? sum !== 5 : sum === 5 || sum === 10) return false;
  }
  return true;
}

export function arrowFromSolution(sol: Cell[][], N: number): ArrowMap {
  const used: boolean[][] = Array.from({ length: N }, () => Array(N).fill(false));
  const groups: [number, number][][] = [];
  for (let attempt = 0; attempt < 60 && groups.length < 6; attempt++) {
    const starts: [number, number][] = [];
    for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) if (!used[r][c] && sol[r][c] >= 3) starts.push([r, c]);   // кружку нужно ≥2 слагаемых, минимум 1+2
    if (!starts.length) break;
    const [sr, sc] = starts[Math.floor(Math.random() * starts.length)];
    const target = sol[sr][sc];
    // Набираем стрелку, пока сумма не станет РОВНО цифрой кружка. Ветвление мелкое
    // (≤4 соседа, длина ≤3), поэтому обычный обход с возвратом, без эвристик.
    const path: [number, number][] = [[sr, sc]];
    let found: [number, number][] | null = null;
    const walk = (cr: number, cc: number, sum: number) => {
      if (found) return;
      if (sum === target && path.length >= 3) { found = path.slice(); return; }
      if (sum >= target || path.length > 4) return;
      const nb = ORTHO.map(([dr, dc]) => [cr + dr, cc + dc] as [number, number])
        .filter(([nr, nc]) => nr >= 0 && nr < N && nc >= 0 && nc < N && !used[nr][nc]
          && !path.some(([pr, pc]) => pr === nr && pc === nc));
      for (const [nr, nc] of shuffle(nb)) {
        path.push([nr, nc]);
        walk(nr, nc, sum + sol[nr][nc]);
        path.pop();
        if (found) return;
      }
    };
    walk(sr, sc, 0);
    if (found) { groups.push(found); for (const [r, c] of found as [number, number][]) used[r][c] = true; }
  }
  const map: ArrowMap = Array.from({ length: N }, () => Array(N).fill(null));
  for (const g of groups) {
    const circle = g[0], arrows = g.slice(1);
    for (let k = 0; k < g.length; k++) {
      const [r, c] = g[k];
      map[r][c] = { circle, arrows, isCircle: k === 0, prev: k > 0 ? g[k - 1] : null, next: k < g.length - 1 ? g[k + 1] : null };
    }
  }
  return map;
}

/** Разбиение на N связных областей по N клеток, где внутри области все цифры решения РАЗНЫЕ.
 *  `null` = рост упёрся в тупик за отведённые попытки; вызывающий откатывается на старый путь. */
export function regionsFromSolution(sol: Cell[][], N: number): number[][] | null {
  // 🔴 СТАРТУЕМ С ЗАВЕДОМО ВЕРНОГО РАЗБИЕНИЯ И НЕ ВЫХОДИМ ИЗ ВЕРНЫХ. Обычные блоки
  // судоку УЖЕ дают ровно то, что нужно джигсо: девять связных областей по девять
  // клеток, и внутри каждой все цифры разные (это и есть правило судоку). Дальше
  // меняем местами пограничные клетки двух соседних областей — ход принимается,
  // только если обе остаются связными и обе сохраняют девять разных цифр.
  //
  // ⚠️ Почему не рост с нуля. Пробовал двумя способами — по одной области целиком
  // (провал 7 из 8) и все разом по кругу (провал 30 из 30). Причина у обоих одна:
  // к концу роста у каждой области уже есть почти все девять цифр, и оставшейся
  // клетке некуда приткнуться — её цифра занята у всех соседей. Ход от готового
  // разбиения этой ямы не имеет вовсе: неверного состояния не существует.
  const inv = N === 9 ? [3, 3] : [2, 3];
  const [bR, bC] = inv;
  const reg: number[][] = Array.from({ length: N }, () => Array(N).fill(0));
  for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) reg[r][c] = Math.floor(r / bR) * (N / bC) + Math.floor(c / bC);

  const cellsOf = (id: number): [number, number][] => {
    const out: [number, number][] = [];
    for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) if (reg[r][c] === id) out.push([r, c]);
    return out;
  };
  const connected = (cs: [number, number][]): boolean => {
    const key = (r: number, c: number) => r * N + c;
    const set = new Set(cs.map(([r, c]) => key(r, c)));
    const seen = new Set([key(cs[0][0], cs[0][1])]);
    const q: [number, number][] = [cs[0]];
    while (q.length) {
      const [r, c] = q.pop() as [number, number];
      for (const [dr, dc] of ORTHO) {
        const nr = r + dr, nc = c + dc, k = key(nr, nc);
        if (set.has(k) && !seen.has(k)) { seen.add(k); q.push([nr, nc]); }
      }
    }
    return seen.size === cs.length;
  };

  // 🔴 ХОД — ОБМЕН ДВУХ КЛЕТОК С ОДИНАКОВОЙ ЦИФРОЙ. Обычный обмен соседей невозможен
  // по построению, и это стоит записать, чтобы не переоткрывать: область содержит все
  // девять цифр, поэтому, отдав клетку с цифрой d, она обязана получить обратно ИМЕННО
  // d — иначе цифра задвоится. А две ортогонально соседние клетки судоку лежат в одной
  // строке или столбце и одинаковыми быть не могут. Первая редакция меняла именно
  // соседей и дала 0 удачных ходов из 30 досок — разбиение осталось блоками.
  // Поэтому меняем не соседей, а любые две клетки одной цифры, каждая из которых стоит
  // на границе с чужой областью: A отдаёт d и получает d, B тоже — счёт цифр сходится.
  const border = (r: number, c: number, other: number): boolean =>
    ORTHO.some(([dr, dc]) => { const nr = r + dr, nc = c + dc; return nr >= 0 && nr < N && nc >= 0 && nc < N && reg[nr][nc] === other; });

  // Крутим, пока форма достаточно не разойдётся с блоками: при малом смещении
  // (первый замер дал минимум 4 клетки из 81) джигсо визуально неотличим от обычного
  // судоку, и правило варианта перестаёт что-либо значить.
  // ⚠️ Порог четверть доски, а не треть: цепочка обменов упирается в потолок около
  // 28 клеток из 81, и цель 27 держала цикл до конца бюджета (81 мс) да ещё роняла
  // 6 досок из 30 в отказ. Четверть берётся быстро и с запасом до потолка.
  const boxOf = (r: number, c: number) => Math.floor(r / bR) * (N / bC) + Math.floor(c / bC);
  const displaced = () => { let d = 0; for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) if (reg[r][c] !== boxOf(r, c)) d++; return d; };
  const TARGET = Math.round(N * N / 4);
  const moves = N * N * 24;
  let done = 0;
  // Несколько заходов: цепочка обменов случайна, и редкий заход (замер: 4 из 30) глохнет,
  // не добрав смещения. Заход стоит ~11 мс, а отказ роняет джигсо на старый слепой путь
  // ценой 20+ с (замер: одна доска L53 из шести стоила 22 430 мс) — поэтому заходов
  // восемь, а не три: дешевле повторить здесь, чем один раз уйти в фолбэк.
  for (let round = 0; round < 8 && displaced() < TARGET; round++)
  for (let m = 0; m < moves && displaced() < TARGET; m++) {
    const d = 1 + Math.floor(Math.random() * N);
    const spots: [number, number][] = [];
    for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) if (sol[r][c] === d) spots.push([r, c]);
    const pair = shuffle(spots);
    let moved = false;
    for (let i = 0; i < pair.length && !moved; i++) for (let j = i + 1; j < pair.length && !moved; j++) {
      const [r1, c1] = pair[i], [r2, c2] = pair[j];
      const a1 = reg[r1][c1], b1 = reg[r2][c2];
      if (a1 === b1) continue;
      if (!border(r1, c1, b1) || !border(r2, c2, a1)) continue;
      reg[r1][c1] = b1; reg[r2][c2] = a1;
      if (connected(cellsOf(a1)) && connected(cellsOf(b1))) { moved = true; done++; }
      else { reg[r1][c1] = a1; reg[r2][c2] = b1; }
    }
  }
  // Разбиение верно при любом числе удавшихся ходов (стартовое уже верно), но доска,
  // оставшаяся блоками, — это обычное судоку с чужой подписью. Такую не отдаём.
  if (done < N || displaced() < Math.round(TARGET * 0.7)) return null;
  return reg;
}

/**
 * НЕРАВЕНСТВА (футосики) — ЗНАКИ МЕЖДУ СОСЕДЯМИ.
 *
 * Правило одно: там, где показан знак, левая (верхняя) клетка строго больше или
 * строго меньше правой (нижней). Ровно одно добавленное требование — отношение
 * ПОРЯДКА между соседями, а не позиция и не сумма (§25.1 плана слияния).
 *
 * ⚠️ ЗНАКИ ВЫВОДЯТСЯ ИЗ ГОТОВОГО РЕШЕНИЯ. Это тот же порядок, который 26.08.2026
 * дал ×122 на укладке термометра: рисовать ограничение вслепую и потом искать под
 * него сетку — лишний перебор на ровном месте. Здесь искать нечего вовсе: у любой
 * пары соседей отношение уже определено решением, знак только показывает его.
 *
 * `h[r][c]` — грань между (r,c) и (r,c+1); `v[r][c]` — между (r,c) и (r+1,c).
 * 0 = знака НЕТ (о паре ничего не сказано), 1 = первая МЕНЬШЕ второй, 2 = БОЛЬШЕ.
 * ⚠️ Отсутствие знака НЕ означает «равны» — равных соседей в судоку не бывает.
 * Это же должно быть сказано в правилах варианта, иначе человек примет пустую
 * грань за подсказку.
 */
export type UnequalMap = { h: number[][]; v: number[][] };

export function unequalFromSolution(sol: Cell[][], N: number, density: number): UnequalMap {
  const h = Array.from({ length: N }, () => Array(N).fill(0));
  const v = Array.from({ length: N }, () => Array(N).fill(0));
  const edges: [number[][], number, number, number, number][] = [];
  for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) {
    if (c < N - 1) edges.push([h, r, c, r, c + 1]);
    if (r < N - 1) edges.push([v, r, c, r + 1, c]);
  }
  const keep = Math.max(1, Math.round(edges.length * Math.min(1, Math.max(0, density))));
  for (const [map, ar, ac, br, bc] of shuffle(edges).slice(0, keep)) {
    map[ar][ac] = sol[ar][ac] < sol[br][bc] ? 1 : 2;
  }
  return { h, v };
}

/**
 * НЕБОСКРЁБЫ (towers / skyscrapers) — ПОДСКАЗКА С КРАЯ: СКОЛЬКО ЗДАНИЙ ВИДНО.
 *
 * Цифра в клетке — высота здания. Подсказка на краю строки или столбца говорит,
 * сколько зданий видно, если смотреть с этого края: здание видно, когда оно выше
 * ВСЕХ стоящих перед ним. Добавленное требование ровно одно — надо мысленно
 * выстроить ряд по высоте, а не искать позицию (§25.1 плана слияния).
 *
 * 🔴 ЧЕМ ЭТО ОТЛИЧАЕТСЯ ОТ НЕРАВЕНСТВ, КОТОРЫЕ ОКАЗАЛИСЬ ЛЁГКИМИ. Знак между
 * соседями работает фильтром по УЖЕ известной клетке. Подсказка небоскрёбов
 * ограничивает ВЕСЬ ряд сразу и не требует ни одной заполненной клетки: «1» значит,
 * что самое высокое здание стоит первым, «N» — что ряд строго возрастает. То есть
 * она сужает, а не облегчает. Так ли это на нашей лестнице — решает замер, а не
 * это рассуждение.
 *
 * Подсказки лежат по четырём краям, каждая длиной N; 0 = подсказки НЕТ.
 * `top[c]` — взгляд вниз по столбцу c, `bottom[c]` — вверх, `left[r]` — вправо по
 * строке r, `right[r]` — влево.
 */
export type TowersMap = { top: number[]; bottom: number[]; left: number[]; right: number[] };

/** Сколько зданий видно в ряду с начала. Ряд обязан быть полным. */
export function visibleCount(line: readonly number[]): number {
  let seen = 0;
  let tallest = 0;
  for (const v of line) { if (v > tallest) { seen++; tallest = v; } }
  return seen;
}

export function towersFromSolution(sol: Cell[][], N: number): TowersMap {
  const top: number[] = [], bottom: number[] = [], left: number[] = [], right: number[] = [];
  for (let c = 0; c < N; c++) {
    const col = sol.map((row) => row[c]);
    top.push(visibleCount(col));
    bottom.push(visibleCount([...col].reverse()));
  }
  for (let r = 0; r < N; r++) {
    left.push(visibleCount(sol[r]));
    right.push(visibleCount([...sol[r]].reverse()));
  }
  return { top, bottom, left, right };
}

/**
 * Нарушает ли ряд свою подсказку. Ряд может быть НЕПОЛНЫМ (нули = пусто), и это
 * главное место, где легко ошибиться: считать видимость по неполному ряду нельзя,
 * поэтому проверяются ГРАНИЦЫ — сколько видно минимум и максимум при любом
 * заполнении оставшихся клеток.
 *
 * ⚠️ Оценка сверху намеренно грубая: каждая пустая клетка МОЖЕТ оказаться видимой.
 * Грубая, но ЧЕСТНАЯ: она никогда не отбросит верную доску, а только пропустит
 * часть неверных — их поймает проверка полного ряда.
 *
 * 🔴 НИЖНЯЯ ГРАНИЦА — ТОЛЬКО ПО НАЧАЛУ РЯДА ДО ПЕРВОЙ ПУСТОЙ (задача 2ab36958, 01.10.2026).
 * Прежде снизу стояло «сколько видно среди заполненных», и это было НЕЧЕСТНО: пустая клетка
 * ВПЕРЕДИ может закрыть уже видимые. Ряд [_,2,4,1,6,3] при подсказке 2 отвергался (среди
 * заполненных видно три), а [5,2,4,1,6,3] даёт ровно 2. Замер: в эталонах правил ядро
 * отвергло верную цифру решения в 8 ходах из 20, а оценщик срезал кандидатов неверным
 * доводом. Честно снизу: видимые в начале до первой пустой — они видны при любом заполнении,
 * — плюс самое высокое здание, если его в начале нет: оно где-то дальше и видно всегда.
 */
export function towersLineOk(line: readonly number[], clue: number): boolean {
  if (clue === 0) return true;
  if (line.every((v) => v !== 0)) return visibleCount(line) === clue;
  let seen = 0, tallest = 0, blanks = 0;
  for (const v of line) { if (v === 0) { blanks++; continue; } if (v > tallest) { seen++; tallest = v; } }
  let head = 0, headTop = 0;
  for (const v of line) { if (v === 0) break; if (v > headTop) { head++; headTop = v; } }
  const low = head + (headTop === line.length ? 0 : 1);
  return clue >= low && clue <= seen + blanks;
}

export function isValid(grid: Cell[][], r: number, c: number, val: number, N: number, BR: number, BC: number, variant: Variant = 'none', regions?: number[][], thermo?: ThermoPN, arrow?: ArrowMap, cages?: CageMap, unequal?: UnequalMap, towers?: TowersMap): boolean {
  for (let i = 0; i < N; i++) if (grid[r][i] === val || grid[i][c] === val) return false;
  if ((variant === 'jigsaw' || variant === 'chaos') && regions) {
    const reg = regions[r][c];
    for (let i = 0; i < N; i++) for (let j = 0; j < N; j++) if (regions[i][j] === reg && grid[i][j] === val) return false;   // бокс заменён регионом
  } else if (variant !== 'chaos') {   // самосборка без разбиения: блоков нет, области игрок выводит сам
    const br = Math.floor(r / BR) * BR, bc = Math.floor(c / BC) * BC;
    for (let i = 0; i < BR; i++) for (let j = 0; j < BC; j++) if (grid[br + i][bc + j] === val) return false;
  }
  if (variant === 'diagonal' || variant === 'killerdiag') {
    if (r === c) { for (let i = 0; i < N; i++) if (grid[i][i] === val) return false; }                 // главная диагональ
    if (r + c === N - 1) { for (let i = 0; i < N; i++) if (grid[i][N - 1 - i] === val) return false; }  // побочная
  } else if (variant === 'argyle') {
    for (const [i, j] of argylePeers(r, c, N)) if (grid[i][j] === val) return false;   // восемь диагоналей узора
  } else if (variant === 'antiknight') {
    for (const [dr, dc] of KNIGHT) { const nr = r + dr, nc = c + dc; if (nr >= 0 && nr < N && nc >= 0 && nc < N && grid[nr][nc] === val) return false; }
  } else if (variant === 'thermoknight') {
    // Комбо (X4, задача 154dfceb): ход коня И термометр РАЗОМ — ветка самодостаточна,
    // потому что else-if цепочка отдала бы ход одному правилу из двух (грабля thermocage).
    for (const [dr, dc] of KNIGHT) { const nr = r + dr, nc = c + dc; if (nr >= 0 && nr < N && nc >= 0 && nc < N && grid[nr][nc] === val) return false; }
    if (thermo) {
      const pn = thermo[r][c];
      if (pn) {
        if (pn.prev) { const pv = grid[pn.prev[0]][pn.prev[1]]; if (pv !== 0 && val <= pv) return false; }
        if (pn.next) { const nv = grid[pn.next[0]][pn.next[1]]; if (nv !== 0 && val >= nv) return false; }
      }
    }
  } else if (variant === 'hyper') {
    const h = inHyper(r, c); if (h) { const [hr, hc] = h; for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) if (grid[hr + i][hc + j] === val) return false; }
  } else if (variant === 'nonconsec') {
    for (const [dr, dc] of ORTHO) { const nr = r + dr, nc = c + dc; if (nr >= 0 && nr < N && nc >= 0 && nc < N) { const v = grid[nr][nc]; if (v !== 0 && Math.abs(v - val) === 1) return false; } }
  } else if (variant === 'unequal' && unequal) {
    // Знак проверяется в обе стороны: и как левая клетка пары, и как правая.
    const cmp = (mine: number, other: number, sign: number) => (sign === 1 ? mine < other : mine > other);
    if (c < N - 1 && unequal.h[r][c] !== 0) { const o = grid[r][c + 1]; if (o !== 0 && !cmp(val, o, unequal.h[r][c])) return false; }
    if (c > 0 && unequal.h[r][c - 1] !== 0) { const o = grid[r][c - 1]; if (o !== 0 && !cmp(o, val, unequal.h[r][c - 1])) return false; }
    if (r < N - 1 && unequal.v[r][c] !== 0) { const o = grid[r + 1][c]; if (o !== 0 && !cmp(val, o, unequal.v[r][c])) return false; }
    if (r > 0 && unequal.v[r - 1][c] !== 0) { const o = grid[r - 1][c]; if (o !== 0 && !cmp(o, val, unequal.v[r - 1][c])) return false; }
  } else if (variant === 'towers' && towers) {
    const row = [...grid[r]]; row[c] = val;
    const col = grid.map((rw) => rw[c]); col[r] = val;
    if (!towersLineOk(row, towers.left[r])) return false;
    if (!towersLineOk([...row].reverse(), towers.right[r])) return false;
    if (!towersLineOk(col, towers.top[c])) return false;
    if (!towersLineOk([...col].reverse(), towers.bottom[c])) return false;
  } else if (variant === 'antiking') {
    for (const [dr, dc] of KING) { const nr = r + dr, nc = c + dc; if (nr >= 0 && nr < N && nc >= 0 && nc < N && grid[nr][nc] === val) return false; }
  } else if ((variant === 'thermo' || variant === 'thermocage') && thermo) {
    const pn = thermo[r][c];
    if (pn) {
      if (pn.prev) { const pv = grid[pn.prev[0]][pn.prev[1]]; if (pv !== 0 && val <= pv) return false; }   // строго больше предыдущего на термометре
      if (pn.next) { const nv = grid[pn.next[0]][pn.next[1]]; if (nv !== 0 && val >= nv) return false; }   // строго меньше следующего
    }
  } else if (variant === 'arrow' && arrow) {
    const m = arrow[r][c];
    if (m) {
      const cv = m.isCircle ? val : grid[m.circle[0]][m.circle[1]];
      let asum = 0, empty = 0;
      for (const [ar, ac] of m.arrows) { const v = (ar === r && ac === c) ? val : grid[ar][ac]; if (v === 0) empty++; else asum += v; }
      if (empty === 0) { if (cv !== 0 && cv !== asum) return false; }   // стрелка заполнена → кружок = сумме
      else { if (asum + empty > N) return false; if (cv !== 0 && asum + empty > cv) return false; }   // прун: мин-сумма ≤ кружок и ≤ N
    }
  }
  // ⚠️ КЛЕТКИ-СУММЫ ПРОВЕРЯЮТСЯ ОТДЕЛЬНОЙ ВЕТКОЙ, А НЕ ЧЕРЕЗ `else if`. У ThermoCage
  // на доске два правила РАЗОМ: цепочка термометра и сумма группы. Встань сумма
  // очередным «иначе-если», термометр забрал бы ход первым — и половина ограничений
  // просто не проверялась бы, а единственность решения считалась бы по одному правилу.
  if (cages) {
    const id = cages.cageOf[r][c];
    if (id >= 0) {
      let filled = 0, empty = 0;
      for (const [rr, cc] of cages.cells[id]) {
        if (rr === r && cc === c) continue;
        const v = grid[rr][cc];
        if (v === 0) { empty++; continue; }
        if (v === val) return false;   // цифры внутри клетки-суммы не повторяются
        filled += v;
      }
      const rest = cages.sum[id] - filled - val;
      // Остаток обязан быть набираемым РАЗНЫМИ цифрами: минимум 1+2+…, максимум N+(N−1)+…
      if (rest < (empty * (empty + 1)) / 2) return false;
      if (rest > empty * N - (empty * (empty - 1)) / 2) return false;
    }
  }
  return true;
}

export function solve(grid: Cell[][], N: number, BR: number, BC: number, variant: Variant = 'none', regions?: number[][], budget?: { steps: number }, thermo?: ThermoPN, arrow?: ArrowMap, cages?: CageMap): boolean {
  // MRV: заполняем самую ОГРАНИЧЕННУЮ пустую клетку (минимум кандидатов) — почти без бэктрекинга.
  let bR = -1, bC = -1, bCands: number[] | null = null, bCount = N + 1;
  for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) if (grid[r][c] === 0) {
    const cands: number[] = [];
    for (let n = 1; n <= N; n++) if (isValid(grid, r, c, n, N, BR, BC, variant, regions, thermo, arrow, cages)) cands.push(n);
    if (cands.length < bCount) { bCount = cands.length; bR = r; bC = c; bCands = cands; if (bCount === 0) return false; }
  }
  if (bR < 0) return true;   // пустых нет → решено
  if (budget) { if (budget.steps <= 0) return false; budget.steps--; }   // лимит шагов: нерешаемую jigsaw-раскладку бросаем быстро
  for (const n of shuffle(bCands!)) { grid[bR][bC] = n; if (solve(grid, N, BR, BC, variant, regions, budget, thermo, arrow, cages)) return true; grid[bR][bC] = 0; }
  return false;
}

/**
 * Счёт решений (до limit, обычно 2 — «одно или больше одного»). MRV как solve.
 * При исчерпании бюджета шагов возвращает limit — консервативно считаем
 * «не доказали единственность» (клетку при выкалывании не трогаем).
 * Мутирует grid во время обхода, но возвращает его в исходное состояние.
 */
/**
 * ОВЕРЛЕИ — ПОДСКАЗКИ, КОТОРЫЕ ВИДИТ ИГРОК, НО НЕ ЗНАЛ ДВИЖОК.
 *
 * 🔴 Что было (`TODO(unique)`, снят 23.08.2026). Метки чётности, точки кропки и суммы
 * сэндвича раздаются игроку, но `isValid` про них не знает — значит единственность
 * считалась по БАЗОВОЙ судоку. Подсказка отдавалась даром и никогда не могла оправдать
 * снятие лишней цифры. А/Б на ОДНИХ решениях и одном порядке копания, по 6 досок:
 *   чётность 56,0 → 66,7 пустых · кропки 56,0 → 70,0 · сэндвич 56,2 → 67,0
 *
 * 🔴 И ГЛАВНАЯ ЛОВУШКА, НА КОТОРОЙ Я УЖЕ ОДИН РАЗ СЛОМАЛСЯ. Копать надо ТЕМИ ЖЕ
 * подсказками, что увидит человек. Первая редакция копала полным набором меток, а
 * `thinMarkers` прятал часть ПОСЛЕ — и доска, единственная для движка, оказывалась
 * неоднозначной для игрока. Гейт `sudoku-unique-levels` тут же выдал «L30 evenodd →
 * решений 2»: ровно тот баг, который нашла Валя и ради которого проверку и заводили.
 * Поэтому прореживание передаётся ВНУТРЬ генератора (`thin`), а не применяется после.
 *
 * ⚠️ ОТСУТСТВИЕ ТОЧКИ — НЕ ПОДСКАЗКА. Показываются не все грани, поэтому пустая грань
 * не означает «связи нет». Проверяем ТОЛЬКО показанные.
 * ⚠️ СЭНДВИЧ ПРОВЕРЯЕТСЯ, ТОЛЬКО КОГДА УЧАСТОК ДОСТРОЕН: сумма строго между 1 и 9
 * известна лишь когда обе стоят и всё между ними заполнено.
 */
export interface Overlays {
  parity?: number[][];                        // 1 = чёт, 2 = нечет, 0 = метки нет
  kropki?: { h: number[][]; v: number[][] };  // 2 = чёрная, 1 = белая, 0 = НЕ ПОКАЗАНА
  sandwich?: { rows: number[]; cols: number[] };
  /** Знаки неравенства между соседями: 0 нет, 1 первая МЕНЬШЕ, 2 БОЛЬШЕ. */
  unequal?: UnequalMap;
  /** Небоскрёбы: сколько зданий видно с каждого края. 0 = подсказки нет. */
  towers?: TowersMap;
  /** Немецкий шёпот: линии (как у термометра — prev/next по клеткам); соседи на линии
   *  отличаются минимум на WHISPER_GAP. */
  whisper?: ThermoPN;
  /** Ренбан: линии prev/next; цифры на линии разные и образуют отрезок подряд. */
  renban?: ThermoPN;
  /** Линии равных сумм: в каждом блоке, через который идёт линия, сумма её цифр одна. */
  regionsum?: ThermoPN;
  /** Серая линия читается одинаково с обоих концов: цифры на равном расстоянии от концов совпадают. */
  palindrome?: ThermoPN;
  /** Цифры на линии лежат строго между цифрами в кружках на её концах. */
  between?: ThermoPN;
  /** Цифры в ромбах на концах линии отличаются минимум на 4, а цифры линии лежат вне промежутка между ними. */
  lockout?: ThermoPN;
  /** XV: знаки на гранях (1 = V, сумма 5; 2 = X, сумма 10); показаны все. */
  xv?: XvMap;
  /** Малый киллер: суммы диагоналей по стрелкам снаружи доски. */
  littlekiller?: LittleKillerClue[];
  /** X-суммы: слева у строк и сверху у столбцов; −1 — подсказка скрыта. */
  xsums?: XsumsClues;
  /** Шифр: номер буквы (1..9 = A..I) в клетке-подсказке, 0 — не буква. */
  cipher?: number[][];
}

/** Полные оверлеи из решения — до прореживания. */
export function overlaysFromSolution(sol: Cell[][], N: number, variant: Variant): Overlays {
  if (variant === 'evenodd' || variant === 'sandparity') {
    const parity = Array.from({ length: N }, () => Array(N).fill(0));
    for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) parity[r][c] = sol[r][c] % 2 === 0 ? 1 : 2;
    if (variant === 'evenodd') return { parity };
    // Комбо (X4): чёт/нечет + сэндвич-суммы разом — обе оси оверлейные, isValid не нужен.
    const between = (line: number[]) => {
      const i1 = line.indexOf(1), i9 = line.indexOf(9);
      if (i1 < 0 || i9 < 0) return 0;
      const [a, b] = i1 < i9 ? [i1, i9] : [i9, i1];
      let t = 0; for (let k = a + 1; k < b; k++) t += line[k];
      return t;
    };
    return { parity, sandwich: { rows: sol.map((row) => between(row)), cols: Array.from({ length: N }, (_, c) => between(sol.map((row) => row[c]))) } };
  }
  if (variant === 'kropki') {
    const dot = (a: number, b: number) => (Math.max(a, b) === 2 * Math.min(a, b) ? 2 : Math.abs(a - b) === 1 ? 1 : 0);
    const h = Array.from({ length: N }, () => Array(N).fill(0));
    const v = Array.from({ length: N }, () => Array(N).fill(0));
    for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) {
      if (c < N - 1) h[r][c] = dot(sol[r][c], sol[r][c + 1]);
      if (r < N - 1) v[r][c] = dot(sol[r][c], sol[r + 1][c]);
    }
    return { kropki: { h, v } };
  }
  if (variant === 'towers') {
    return { towers: towersFromSolution(sol, N) };
  }
  if (variant === 'whisper') {
    return { whisper: whisperFromSolution(sol, N) };
  }
  if (variant === 'renban') {
    return { renban: renbanFromSolution(sol, N) };
  }
  if (variant === 'regionsum') {
    const { BR, BC } = dimsForSize(N as 6 | 9);
    return { regionsum: regionSumFromSolution(sol, N, BR, BC) };
  }
  if (variant === 'palindrome') {
    return { palindrome: palindromeFromSolution(sol, N) };
  }
  if (variant === 'between') {
    return { between: betweenFromSolution(sol, N) };
  }
  if (variant === 'xv') {
    return { xv: xvFromSolution(sol, N) };
  }
  if (variant === 'littlekiller') {
    return { littlekiller: littleKillerFromSolution(sol, N) };
  }
  if (variant === 'xsums') {
    return { xsums: xsumsFromSolution(sol, N) };
  }
  if (variant === 'lockout') {
    return { lockout: lockoutFromSolution(sol, N) };
  }
  if (variant === 'unequal') {
    // Знаки СРАЗУ все; сколько показать — решает прореживание уровня, как у кропки.
    return { unequal: unequalFromSolution(sol, N, 1) };
  }
  if (variant === 'sandwich') {
    const between = (line: number[]) => {
      const i1 = line.indexOf(1), i9 = line.indexOf(9);
      if (i1 < 0 || i9 < 0) return 0;
      const [a, b] = i1 < i9 ? [i1, i9] : [i9, i1];
      let t = 0; for (let k = a + 1; k < b; k++) t += line[k];
      return t;
    };
    return { sandwich: { rows: sol.map((row) => between(row)), cols: Array.from({ length: N }, (_, c) => between(sol.map((row) => row[c]))) } };
  }
  return {};
}

/** Не нарушает ли цифра `n` в клетке (r,c) ПОКАЗАННЫЕ игроку подсказки. */
export function overlayOk(grid: Cell[][], r: number, c: number, n: number, N: number, ov?: Overlays): boolean {
  if (!ov) return true;

  if (ov.parity) {
    const m = ov.parity[r][c];
    if (m === 1 && n % 2 !== 0) return false;
    if (m === 2 && n % 2 === 0) return false;
  }

  if (ov.kropki) {
    const rel = (d: number, a: number, b: number) => (d === 2 ? Math.max(a, b) === 2 * Math.min(a, b) : Math.abs(a - b) === 1);
    const edges: [number, number, number][] = [];
    if (c < N - 1) edges.push([ov.kropki.h[r][c], r, c + 1]);
    if (c > 0) edges.push([ov.kropki.h[r][c - 1], r, c - 1]);
    if (r < N - 1) edges.push([ov.kropki.v[r][c], r + 1, c]);
    if (r > 0) edges.push([ov.kropki.v[r - 1][c], r - 1, c]);
    for (const [d, nr, nc] of edges) {
      if (d === 0) continue;                                          // точки НЕ показано — ничего не утверждаем
      const nb = grid[nr][nc];
      if (nb !== 0 && !rel(d, n, nb)) return false;
    }
  }

  if (ov.unequal) {
    // Знак — такая же ПОКАЗАННАЯ подсказка, как точка кропки: единственность обязана
    // считаться с ним. Без этой ветки доска была бы единственной для движка и
    // неоднозначной для человека — ровно тот баг, что уже приходил от Вали на 30-м
    // уровне по маркерным вариантам.
    const cmp = (a: number, b: number, sign: number) => (sign === 1 ? a < b : a > b);
    if (c < N - 1 && ov.unequal.h[r][c] !== 0) { const o = grid[r][c + 1]; if (o !== 0 && !cmp(n, o, ov.unequal.h[r][c])) return false; }
    if (c > 0 && ov.unequal.h[r][c - 1] !== 0) { const o = grid[r][c - 1]; if (o !== 0 && !cmp(o, n, ov.unequal.h[r][c - 1])) return false; }
    if (r < N - 1 && ov.unequal.v[r][c] !== 0) { const o = grid[r + 1][c]; if (o !== 0 && !cmp(n, o, ov.unequal.v[r][c])) return false; }
    if (r > 0 && ov.unequal.v[r - 1][c] !== 0) { const o = grid[r - 1][c]; if (o !== 0 && !cmp(o, n, ov.unequal.v[r - 1][c])) return false; }
  }
  if (ov.towers) {
    // Подсказка с края — ПОКАЗАННАЯ информация, значит единственность обязана
    // считаться с ней. Ряд может быть неполным, поэтому `towersLineOk` проверяет
    // границы, а не готовое число видимых.
    const row = [...grid[r]]; row[c] = n;
    const col = grid.map((rw) => rw[c]); col[r] = n;
    if (!towersLineOk(row, ov.towers.left[r])) return false;
    if (!towersLineOk([...row].reverse(), ov.towers.right[r])) return false;
    if (!towersLineOk(col, ov.towers.top[c])) return false;
    if (!towersLineOk([...col].reverse(), ov.towers.bottom[c])) return false;
  }
  if (ov.whisper) {
    // Линия — ПОКАЗАННАЯ подсказка: единственность обязана с ней считаться.
    const pn = ov.whisper[r][c];
    if (pn) {
      for (const nb of [pn.prev, pn.next]) {
        if (!nb) continue;
        const o = grid[nb[0]][nb[1]];
        if (o !== 0 && Math.abs(n - o) < WHISPER_GAP) return false;
      }
    }
  }
  if (ov.renban && !renbanOk(grid, r, c, n, ov.renban)) return false;   // линия — показанная подсказка
  if (ov.regionsum) {
    const { BR, BC } = dimsForSize(N as 6 | 9);
    if (!regionSumOk(grid, r, c, n, ov.regionsum, N, BR, BC)) return false;
  }
  if (ov.palindrome && !palindromeOk(grid, r, c, n, ov.palindrome)) return false;   // линия — показанная подсказка
  if (ov.between && !betweenOk(grid, r, c, n, ov.between)) return false;   // линия — показанная подсказка
  if (ov.lockout && !lockoutOk(grid, r, c, n, ov.lockout)) return false;   // линия — показанная подсказка
  if (ov.xv && !xvOk(grid, r, c, n, ov.xv, N)) return false;   // знаки и их отсутствие — подсказка
  if (ov.littlekiller && !littleKillerOk(grid, r, c, n, ov.littlekiller, N)) return false;   // суммы диагоналей — подсказка
  if (ov.xsums && !xsumsOk(grid, r, c, n, ov.xsums, N)) return false;   // X-суммы — подсказка
  if (ov.cipher && !cipherOk(grid, r, c, n, ov.cipher, N)) return false;   // буквы шифра — подсказка
  if (ov.sandwich) {
    const check = (line: number[], want: number): boolean => {
      if (want < 0) return true;                                      // сумма СПРЯТАНА (см. thinSandwich) — не подсказка
      const i1 = line.indexOf(1), i9 = line.indexOf(9);
      if (i1 < 0 || i9 < 0) return true;
      const [a, b] = i1 < i9 ? [i1, i9] : [i9, i1];
      let t = 0;
      for (let k = a + 1; k < b; k++) { if (line[k] === 0) return true; t += line[k]; }
      return t === want;
    };
    const row = grid[r].slice(); row[c] = n;
    if (!check(row, ov.sandwich.rows[r])) return false;
    const col = grid.map((x) => x[c]); col[r] = n;
    if (!check(col, ov.sandwich.cols[c])) return false;
  }

  return true;
}

export function countSolutions(grid: Cell[][], N: number, BR: number, BC: number, variant: Variant = 'none', regions?: number[][], limit = 2, budget: { steps: number } = { steps: 8000 }, thermo?: ThermoPN, arrow?: ArrowMap, cages?: CageMap, ov?: Overlays): number {
  let count = 0;
  const walk = (): boolean => {   // true = стоп (достигли limit или кончился бюджет)
    let bR = -1, bC = -1, bCands: number[] | null = null, bCount = N + 1;
    for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) if (grid[r][c] === 0) {
      const cands: number[] = [];
      for (let n = 1; n <= N; n++) if (isValid(grid, r, c, n, N, BR, BC, variant, regions, thermo, arrow, cages) && overlayOk(grid, r, c, n, N, ov)) cands.push(n);
      if (cands.length < bCount) { bCount = cands.length; bR = r; bC = c; bCands = cands; if (bCount === 0) return false; }
    }
    if (bR < 0) { count++; return count >= limit; }
    if (budget.steps-- <= 0) { count = limit; return true; }
    for (const n of bCands!) {
      grid[bR][bC] = n;
      const stop = walk();
      grid[bR][bC] = 0;
      if (stop) return true;
    }
    return false;
  };
  walk();
  return count;
}

// Варианты, чья ПОЛНАЯ логика зашита в isValid → единственность проверяема честно.
// evenodd/kropki/sandwich дают игроку оверлеи-ПОДСКАЗКИ (метки чётности, точки, суммы),
// которых isValid не знает — проверка была бы ложно-строгой (выкалывалось бы слишком мало).
// TODO(unique): научить countSolutions оверлеям и включить эти варианты + killer-cages.
// v1.156 (репорт Вали L30 «два варианта возможно» + эмпирика 20/20 неоднозначных):
// evenodd/kropki/sandwich — маркерные варианты, движок их констрейнт НЕ enforces
// (isValid их не знает → считает как базовый судоку). Раньше они копались БЕЗ
// проверки уникальности → пазл имел 2+ базовых решения → игрок ставил валидную
// альтернативу, а сверка с зашитым solution засчитывала «ошибку» (нечестно, до
// потери всех жизней). Добавлены в проверку: теперь дырки копаются только пока
// БАЗОВОЕ решение единственно → любой верный ход совпадает с solution.
// thermocage здесь ОБЯЗАН быть: единственность решения у него считается по ДВУМ
// правилам сразу (isValid знает и цепочку, и сумму). Доска, единственная по каждому
// правилу порознь, вместе может иметь второе решение — и наоборот.
const UNIQUE_CHECKED: readonly Variant[] = ['none', 'diagonal', 'antiknight', 'hyper', 'nonconsec', 'antiking', 'jigsaw', 'thermo', 'arrow', 'evenodd', 'kropki', 'sandwich', 'thermocage', 'unequal', 'towers', 'sandparity', 'thermoknight', 'killerdiag', 'whisper', 'renban', 'regionsum', 'palindrome', 'between', 'lockout', 'xv', 'argyle', 'littlekiller', 'xsums', 'cipher', 'fog', 'killer', 'wordoku', 'animals'];

/**
 * Готовая сетка для «несоседних чисел» — БЕЗ перебора.
 *
 * Правило «ортогональные соседи не отличаются на единицу» режет пространство так, что
 * обычный поиск залипает: замер одной сетки — 90 СЕКУНД, и это был живой прод (уровни
 * 22–25 подвешивали игру на генерации). Перезапуски с бюджетом шагов дали 6–15 с и
 * дикий разброс, при steps=120 стало ещё хуже — 175 с. Перебор тут просто не тот
 * инструмент.
 *
 * Зато такая сетка СТРОИТСЯ формулой: v(r,c) = (3·(r mod 3) + ⌊r/3⌋ + m·c + shift) mod 9 + 1.
 *   • строки/столбцы/боксы — свойство классической «сдвиговой» сетки судоку;
 *   • по горизонтали соседи отличаются на m (mod 9), по вертикали — на 3 либо на 4–5;
 *     ни одно из этих значений не даёт разницу в единицу, если m ∉ {1, 8}.
 * Множитель m ∈ {2,4,5,7} (взаимно прост с 9 и не даёт единицы), сдвиг 0..8, плюс
 * транспонирование и разворот цифр v→10−v: 144 разные сетки, любая за микросекунды.
 * Все 36 комбинаций m×shift проверены настоящим isValid с правилом nonconsec.
 */
export function buildNonconsecSolution(): Cell[][] {
  const m = [2, 4, 5, 7][Math.floor(Math.random() * 4)];
  const shift = Math.floor(Math.random() * 9);
  let g: Cell[][] = Array.from({ length: 9 }, (_, r) =>
    Array.from({ length: 9 }, (_, c) => ((3 * (r % 3) + Math.floor(r / 3) + m * c + shift) % 9) + 1));
  if (Math.random() < 0.5) g = g[0].map((_, c) => g.map((row) => row[c]));       // транспонирование
  if (Math.random() < 0.5) g = g.map((row) => row.map((v) => 10 - v));           // разворот цифр: |a−b| не меняется
  return g;
}

export function generatePuzzle(blanks: number, N: number, BR: number, BC: number, variant: Variant = 'none', thin?: (ov: Overlays) => Overlays): { puzzle: Cell[][]; solution: Cell[][]; regions?: number[][]; parity?: number[][]; kropki?: { h: number[][]; v: number[][] }; sandwich?: { rows: number[]; cols: number[] }; thermo?: ThermoPN; arrow?: ArrowMap; cages?: CageMap; unequal?: UnequalMap; towers?: TowersMap; whisper?: ThermoPN; renban?: ThermoPN; regionsum?: ThermoPN; palindrome?: ThermoPN; between?: ThermoPN; lockout?: ThermoPN; xv?: XvMap; littlekiller?: LittleKillerClue[]; xsums?: XsumsClues; cipher?: number[][]; fog?: number[][]; chaos?: number[][] } {
  const sol: Cell[][] = Array.from({ length: N }, () => Array(N).fill(0));
  let regions: number[][] | undefined;
  let thermo: ThermoPN | undefined;
  let arrow: ArrowMap | undefined;
  let cages: CageMap | undefined;
  if (variant === 'jigsaw') {
    // 🔴 ПОРЯДОК ОБРАЩЁН (23.08.2026): сначала обычное решение, потом разбиение ПО нему.
    // Прежний путь рисовал регионы вслепую и до 60 раз искал сетку под них — «~90%
    // раскладок нерешаемы» стояло тут же в комментарии. Разбор — в шапке
    // `regionsFromSolution`. Старый путь остался запасным: рост регионов может упереться.
    solve(sol, N, BR, BC, 'none');
    regions = regionsFromSolution(sol, N) ?? undefined;
    if (!regions) {
      let ok = false;
      for (let t = 0; t < 60 && !ok; t++) { regions = generateRegions(N); for (const row of sol) row.fill(0); ok = solve(sol, N, BR, BC, 'jigsaw', regions, { steps: 1500 }); }
      if (!ok) { regions = undefined; for (const row of sol) row.fill(0); solve(sol, N, BR, BC, 'none'); }   // редкий фолбэк на классику
    }
  } else if (variant === 'thermo') {
    solve(sol, N, BR, BC, 'none');
    thermo = thermoFromSolution(sol, N);
  } else if (variant === 'thermocage') {
    // Порядок важен: сначала решение, потом И термометр, И суммы ИЗ этого решения.
    // Обратный порядок (сначала фигура, потом искать решение) — лишний перебор на
    // ровном месте: любые две системы правил, выведенные из одной сетки, совместимы.
    solve(sol, N, BR, BC, 'none');
    thermo = thermoFromSolution(sol, N);
    cages = generateThermoCages(sol, N);
  } else if (variant === 'thermoknight') {
    // Комбо: решение уважает коня СРАЗУ (иначе термометр из решения, где конь
    // нарушен, дал бы доску без решения), термометры — из этого решения.
    solve(sol, N, BR, BC, 'antiknight');
    thermo = thermoFromSolution(sol, N);
  } else if (variant === 'killer') {
    // Киллер на лестнице (08.10): вся доска разбита на группы-суммы (generateCages, как у режима), но
    // копает его логический путь с мерой сумм — доска единственна ТОЛЬКО с суммами. У режима «Киллер»
    // суммы лежат поверх доски, которая единственна и без них (killerBlanksForStep), — там они
    // украшение, а не правило.
    solve(sol, N, BR, BC, 'none');
    cages = generateCages(sol, N);
  } else if (variant === 'killerdiag') {
    // Комбо: решение уважает диагонали, клетки-суммы островами из него же
    // (generateThermoCages — несмотря на имя, она про острова, а не про термометр).
    solve(sol, N, BR, BC, 'diagonal');
    cages = generateThermoCages(sol, N);
  } else if (variant === 'arrow') {
    solve(sol, N, BR, BC, 'none');
    arrow = arrowFromSolution(sol, N);
  } else if (variant === 'nonconsec' && N === 9) {
    const g = buildNonconsecSolution();   // строим формулой, перебор тут не тот инструмент — см. комментарий выше
    for (let r = 0; r < N; r++) for (let c = 0; c < N; c++) sol[r][c] = g[r][c];
  } else {
    solve(sol, N, BR, BC, variant);
  }
  const puzzle: Cell[][] = sol.map((row) => [...row]);
  /**
   * 🔴 ОВЕРЛЕИ СЧИТАЮТСЯ ДО КОПАНИЯ, И УЖЕ ПРОРЕЖЁННЫМИ. Копаем ровно тем набором
   * подсказок, который увидит человек: `thin` приходит от вызывающего (плотность
   * зависит от уровня, см. `markerDensity`). Прежде метки резались ПОСЛЕ генерации,
   * и доска, единственная для движка, оказывалась неоднозначной для игрока —
   * «L30 evenodd → решений 2», тот самый репорт Вали.
   */
  const ov = thin ? thin(overlaysFromSolution(sol, N, variant)) : overlaysFromSolution(sol, N, variant);
  const positions = shuffle(Array.from({ length: N * N }, (_, i) => i));
  const effVariant = (variant === 'jigsaw' && !regions) || (variant === 'thermo' && !thermo) || (variant === 'arrow' && !arrow) || (variant === 'thermocage' && !cages) ? 'none'
    : (variant === 'thermoknight' && !thermo) ? 'antiknight'                      // комбо теряет ось → живёт оставшейся
    : (variant === 'killerdiag' && !cages) ? 'diagonal'
    : variant;   // фолбэк генерации → чекаем как классику
  // Шифр: единственность считается по задаче игрока — подсказки на клетках-буквах там буквы, не цифры.
  const letters = variant === 'cipher' ? cipherLetters(sol, N) : null;
  const solutions = (p: Cell[][]) => {
    if (!letters) return countSolutions(p, N, BR, BC, effVariant, regions, 2, { steps: 8000 }, thermo, arrow, (effVariant === 'thermocage' || effVariant === 'killerdiag' || effVariant === 'killer') ? cages : undefined, ov);
    const enc = encodeCipher(p, letters);
    return countSolutions(enc.puzzle, N, BR, BC, 'none', undefined, 2, { steps: 8000 }, undefined, undefined, undefined, { ...ov, cipher: enc.cipher });
  };
  if (UNIQUE_CHECKED.includes(effVariant)) {
    // v1.111.0 — dig-with-uniqueness: выкалываем клетку только если решение остаётся
    // ЕДИНСТВЕННЫМ (иначе честный игрок мог поставить цифру второго решения и получить
    // несправедливую «ошибку» — ввод сверяется с зашитым solution). Если безопасных
    // клеток меньше blanks — пазл выйдет чуть легче, но честным.
    // Дедлайн: nonconsec на слабом железе мог бы жевать секунды (замер: 0.5–3.3с на M-чипе) —
    // по таймауту прекращаем выкалывание, оставшееся не трогаем (легче, но без фриза UI).
    const deadline = Date.now() + 2500;
    let dug = 0;
    for (const p of positions) {
      if (dug >= blanks || Date.now() > deadline) break;
      const r = Math.floor(p / N), c = p % N;
      const keep = puzzle[r][c];
      puzzle[r][c] = 0;
      if (solutions(puzzle) !== 1) puzzle[r][c] = keep;
      else dug++;
    }
  } else {
    for (let i = 0; i < blanks; i++) {
      const p = positions[i];
      puzzle[Math.floor(p / N)][p % N] = 0;
    }
  }
  // Метка на ЗАПОЛНЕННОЙ клетке ничего не добавляет — цифра и так видна. Снимаем её
  // из показа; на копание это не влияет, там она уже отработала как ограничение.
  const parity = ov.parity ? ov.parity.map((row, r) => row.map((m, c) => (puzzle[r][c] === 0 ? m : 0))) : undefined;
  const kropki = ov.kropki;
  const sandwich = ov.sandwich;
  const unequal = ov.unequal;
  const towers = ov.towers;
  const whisper = ov.whisper;
  const renban = ov.renban;
  const regionsum = ov.regionsum;
  const palindrome = ov.palindrome;
  const between = ov.between;
  const lockout = ov.lockout;
  const xv = ov.xv;
  const littlekiller = ov.littlekiller;
  const xsums = ov.xsums;
  if (letters) {
    const enc = encodeCipher(puzzle, letters);
    return { puzzle: enc.puzzle, solution: sol, cipher: enc.cipher };
  }
  return { puzzle, solution: sol, regions, parity, kropki, sandwich, thermo, arrow, cages, unequal, towers, whisper, renban, regionsum, palindrome, between, lockout, xv, littlekiller, xsums };
}

/**
 * ПОЧЕМУ ЦИФРА НЕ ПОДОШЛА — НАЗЫВАЕМ ПРАВИЛО, А НЕ ПРОСТО ВИБРИРУЕМ.
 *
 * 🔴 ЧТО НАШЛОСЬ 22.08.2026 по отчётам Вали (три подряд за ночь, и в них
 * «я писала о нём раз 10 уже», «удаляю программу»). Она ставила цифру, игра
 * отвечала ошибкой, а по всем правилам, которые Валя знает, цифра подходила.
 *
 * ⚠️ И ГЕНЕРАЦИЯ ПРИ ЭТОМ ИСПРАВНА. Замер 32 досок сэндвича (уровни 38–41):
 * 31 из 32 действительно НЕОДНОЗНАЧНА как обычное судоку — «семёрка и девятка
 * могут стоять по-разному», ровно как она пишет. И НИ ОДНА не неоднозначна по
 * ВИДИМЫМ правилам: подсказка сэндвича разводит их всегда. То есть пазл честный,
 * а человек об этом не знает — в ту же ночь она дважды написала «правила
 * сэндвича непонятны вообще».
 *
 * Поэтому чинить надо не генератор (десять заходов туда и не помогли), а ОТВЕТ.
 * Если цифра проходит по строке, столбцу и боксу, но не совпала с решением —
 * значит её отвергло ДОПОЛНИТЕЛЬНОЕ правило варианта, и назвать его обязаны мы.
 */
export interface RejectionContext {
  regions?: number[][];
  thermo?: ThermoPN;
  arrow?: ArrowMap;
  cages?: CageMap;
  parity?: number[][];
  kropki?: { h: number[][]; v: number[][] };
  /** Суммы сэндвича (07.10.2026: раньше в причину не передавались вовсе — см. шаг 2). */
  sandwich?: { rows: number[]; cols: number[] };
  unequal?: UnequalMap;
  towers?: TowersMap;
  whisper?: ThermoPN;
  renban?: ThermoPN;
  regionsum?: ThermoPN;
  palindrome?: ThermoPN;
  between?: ThermoPN;
  lockout?: ThermoPN;
  xv?: XvMap;
  littlekiller?: LittleKillerClue[];
  xsums?: XsumsClues;
  cipher?: number[][];
}

export function rejectionReason(
  grid: Cell[][], r: number, c: number, n: number, N: number, BR: number, BC: number,
  variant: Variant, lang: string, ctx: RejectionContext = {},
): string {
  const test = grid.map((row) => [...row]);
  test[r][c] = 0;

  /**
   * 1. Базовое правило нарушено — конфликт человек видит сам, доска его подсвечивает.
   *
   * 🔴 07.10.2026 — У «КРИВЫХ БЛОКОВ» БАЗА — ИХ ОБЛАСТИ, А НЕ КВАДРАТЫ 3×3. Первая редакция
   * сверяла базу по стандартным квадратам и у jigsaw молчала на ФАНТОМНОМ конфликте —
   * в квадрате, которого на доске нет (замер эталона правил: 12 из 20 неверных цифр, которые
   * видимые правила разрешают, остались без слова). Теперь база jigsaw — строка, столбец и
   * область; конфликт в области виден на доске так же, как в квадрате у классики.
   */
  // Самосборка: база — строка и столбец (областей на доске нет, их выводит игрок).
  if (!isValid(test, r, c, n, N, BR, BC, variant === 'jigsaw' || variant === 'chaos' ? variant : 'none', ctx.regions)) return '';

  /**
   * 2. Правило варианта нарушено ДОКАЗУЕМО — вот теперь называем именно его.
   *
   * Правило — это движок (`isValid` с геометрией варианта) И показанные подсказки
   * (`overlayOk`: метки чётности, точки Кропки, суммы сэндвича, линии шёпота, ренбана, равных
   * сумм, палиндрома, «между концами», замка, знаки XV) — ровно та пара, что решает «можно ли
   * поставить» в нативе (`isValid` в rules.dart держит обе) и в эталоне правил.
   * 🔴 07.10.2026: до этого подсказки проверялись по одной, и двух не было вовсе — суммы
   * сэндвича (ни в sandwich, ни в sandparity) и метки чётности в sandparity: цифра, которую
   * отвергла сумма, получала «конфликт не местный».
   * 🔴 07.10.2026: КИЛЛЕР — режим без варианта (variant 'none') с клетками-суммами. Шаг
   * пропускался целиком, и нарушение суммы группы называлось «не местным». Теперь клетки-суммы
   * сами включают шаг, а правило называется киллерское (`sudokuKillerRule`).
   */
  if (variant !== 'none' || ctx.cages) {
    const ruleOk = isValid(test, r, c, n, N, BR, BC, variant, ctx.regions, ctx.thermo, ctx.arrow, ctx.cages, ctx.unequal, ctx.towers)
      && overlayOk(test, r, c, n, N, {
        parity: ctx.parity, kropki: ctx.kropki, sandwich: ctx.sandwich, unequal: ctx.unequal, towers: ctx.towers,
        whisper: ctx.whisper, renban: ctx.renban, regionsum: ctx.regionsum, palindrome: ctx.palindrome,
        between: ctx.between, lockout: ctx.lockout, xv: ctx.xv, littlekiller: ctx.littlekiller, xsums: ctx.xsums, cipher: ctx.cipher,
      });
    if (!ruleOk) return variant !== 'none' ? variantRule(variant, lang) : translateFor(lang, 'sudokuKillerRule');
  }

  /**
   * 3. ДОКАЗАТЬ ВИНУ НЕЧЕМ — И ТОГДА МЫ ЕЁ НЕ ПРИПИСЫВАЕМ.
   *
   * 🔴 ПЕРВАЯ РЕДАКЦИЯ ЭТОЙ ФУНКЦИИ ВРАЛА. Она рассуждала так: «цифра прошла по
   * строке, столбцу и боксу — значит виноват вариант». Это неверно: цифра может
   * быть законной по ВСЕМ правилам и просто не совпадать с решением, потому что
   * в этой клетке стоит другая по цепочке выводов. Замер разбора 22.08.2026:
   * ложных обвинений в сэндвиче 100 %, кропки 95,7 %, термометре 95,2 %,
   * джигсо 91,9 %. Человек терял жизнь и читал «нарушено правило сэндвича» там,
   * где сэндвич эту цифру РАЗРЕШАЕТ.
   *
   * Уверенно неправильное объяснение хуже молчания: молчание человек спишет на
   * скупость игры, а ложное обвинение — на её глупость, и перестанет верить всем
   * подсказкам разом.
   *
   * Поэтому здесь честный ответ: конфликт есть, но он НЕ МЕСТНЫЙ — соседей
   * проверять бесполезно, надо смотреть строку, столбец и квадрат целиком.
   */
  return translateFor(lang, 'sudokuWhyNotLocal');
}
