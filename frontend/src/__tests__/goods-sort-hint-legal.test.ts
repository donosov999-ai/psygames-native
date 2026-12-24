/* psygames-goods-sort-hint-legal · VER 1 · 22.08.2026 */
/**
 * ПОДСКАЗКА НЕ ПОКАЗЫВАЕТ ХОД, КОТОРЫЙ ИГРА ОТВЕРГНЕТ. И ДОСКА НЕ РАЗДАЁТСЯ РЕШЁННОЙ.
 *
 * 🔴 ПОДСКАЗКА. Прежний `findHint` звался с ёмкостью по умолчанию (три) и про
 * строгую укладку не знал вовсе — а с 18-го уровня ниши бывают на два и на четыре,
 * с 14-го через два на третий укладка строгая. Человек тратил одну из трёх
 * подсказок, тащил товар в подсвеченную нишу — и не происходило ничего: ни тычка,
 * ни звука. Подсказка сама туда и показала.
 *
 * 🔴 ГОТОВАЯ ТРОЙКА В РАЗДАЧЕ. Замер по 300 раздач на уровень: с двадцатого — там
 * появляются ниши на четыре — доска приезжала с уже сложенной тройкой в 5,3 %
 * случаев (L20 — 5,3 %, L26 — 4,7 %, L38 — 6,0 %). Она схлопывается первым же
 * касанием: очко и место в нише достаются ни за что, а задача короче на три товара.
 *
 * ⚠️ ПРОВЕРЯЕМ ТЕМ ЖЕ, ЧЕМ ИГРА ПРИНИМАЕТ ХОД (`placementOk` с настоящей ёмкостью
 * и настоящим признаком строгой укладки), а не своей копией правила.
 */
// Лист без React: 14 мс против 3298 мс у экрана (замер 06.09.2026).
import { capsFor, dealBoard, findHint, placementOk, strictPlacement } from '@/src/games/goods-sort/core/level';
import { makeBoard, tripleIn } from '@/src/games/goods-sort/core/board';
import { hintMove } from '@/src/games/goods-sort/core/solver';

const POOL = Array.from({ length: 60 }, (_, i) => i % 14);
const LEVELS = [3, 18, 20, 26, 38, 41];
const DEALS = 20;

describe('сортировка товаров: раздача', () => {
  it('есть что проверять — доски настоящие', () => {
    const d = dealBoard(26, POOL);
    expect(d.cells.length).toBeGreaterThan(6);
    expect(d.cells.flat().length).toBeGreaterThan(10);
  });

  it('🔴 ни одна раздача не приезжает с готовой тройкой', () => {
    const bad: string[] = [];
    for (const L of LEVELS) {
      for (let k = 0; k < DEALS; k++) {
        const d = dealBoard(L, POOL);
        const at = d.cells.findIndex((c) => tripleIn(c) !== null);
        if (at >= 0 && bad.length < 3) bad.push(`L${L}: ниша ${at} = [${d.cells[at]?.join(',')}]`);
      }
    }
    expect(bad).toEqual([]);
  });

  /** ⚠️ Встречно: пересборка не должна выродить доску в пустую или однотипную. */
  it('🔴 доска осталась задачей, а не опустела ради условия', () => {
    for (const L of LEVELS) {
      const d = dealBoard(L, POOL);
      const items = d.cells.flat();
      const types = new Set(items).size;
      expect(`L${L}: товаров ${items.length > 6}, типов ${types >= 2}`).toBe(`L${L}: товаров true, типов true`);
    }
  });
});

describe('сортировка товаров: подсказка', () => {
  it('🔴 ход из решателя законен по настоящим ёмкостям и укладке', () => {
    const bad: string[] = [];
    let found = 0;
    for (const L of LEVELS) {
      const strict = strictPlacement(L);
      for (let k = 0; k < DEALS; k++) {
        const d = dealBoard(L, POOL);
        const caps = capsFor(L, d.cells.length);
        // Со второго ряда часть троек стоит за спиной: без него доска неполна и решения нет.
        const board = makeBoard(d.cells, caps, d.back ? { back: d.back } : undefined);
        const h = hintMove(board);
        if (!h) continue;
        found++;
        const src = board.cells[h.from] ?? [];
        if (!src.length) { bad.push(`L${L}: ход из пустой ниши`); continue; }
        const top = src[src.length - 1] as number;
        if (!placementOk([...(board.cells[h.to] ?? [])], top, strict, caps[h.to] ?? 3)) {
          if (bad.length < 3) bad.push(`L${L}: ${h.from}→${h.to}, товар ${top}, ниша [${board.cells[h.to]?.join(',')}], ёмкость ${caps[h.to]}`);
        }
      }
    }
    expect(`подсказок найдено: ${found > 40}`).toBe('подсказок найдено: true');   // выборка не выродилась
    expect(bad).toEqual([]);
  });

  /**
   * ⚠️ И ЧТО ЭКРАН БЕРЁТ ХОД ИМЕННО ОТТУДА, пропуская его через свою же проверку
   * приёма. Правило можно починить в ядре и не подключить — ровно так оно и жило.
   */
  it('🔴 экран зовёт решатель и сверяет ход тем, чем принимает', () => {
    const fs = require('fs');
    const path = require('path');
    const src: string = fs.readFileSync(path.resolve(__dirname, '../../app/games/goods-sort.tsx'), 'utf8');
    const body = src.slice(src.indexOf('const showHint'), src.indexOf('const reshuffle'));
    // 30.08.2026: ёмкости берутся через `capsForBoard(level, cells)` — длина ответа
    // равна длине доски по построению (боевой краш «ниш 9, ёмкостей 7»).
    // ⚠️ Хвост аргументов открыт намеренно. Смысл проверки — «решатель зовётся с
    // НАСТОЯЩИМИ ёмкостями живой доски», а не «строка выглядит вот так». Замкнутый
    // на скобку образец краснел 06.09.2026 на верном коде, когда к доске добавился
    // третий аргумент (ниши-джокеры): проверка ловила форму записи, а не смысл.
    expect(body).toMatch(/hintMove\(makeBoard\(cells, capsForBoard\(level, cells\)/);
    expect(body).toMatch(/canPlaceInto\(found\.fromCell, found\.toCell, found\.fromIdx\)/);
    // и найденный ход берётся ИМЕННО у решателя, а старая формула — только запасной путь
    expect(body).toMatch(/const found = fromSolver \?\? findHint\(/);
    // и подсказка не списывается раньше проверки
    expect(body.indexOf('canPlaceInto(found.fromCell')).toBeLessThan(body.indexOf('setHints'));
  });

  /**
   * 🔴 ПРОВЕРЯЕТСЯ РАЗДАННЫМИ ДОСКАМИ, А НЕ ТЕКСТОМ `dealBoard`.
   *
   * Прежняя редакция вырезала тело функции «от `export function dealBoard` до
   * `export function levelCfg`» и искала в нём `tripleIn(cell) !== null`.
   * 06.09.2026 обе функции уехали в лист `core/level` — раздача не изменилась,
   * а срез стал пустым и гейт покраснел. Переименуй кто-нибудь переменную `cell`
   * — покраснел бы так же, на верном коде.
   *
   * Смысл правила простой и проверяемый: НИ ОДНА розданная доска не приходит с
   * уже сложенной тройкой. Тройка на старте — даровое очко и сбитый счёт ходов:
   * игрок ничего не сделал, а уровень уже сдвинулся.
   */
  it('🔴 раздача не выдаёт доску с готовой тройкой — на 60 уровнях', () => {
    const пул = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11];
    const плохо: string[] = [];
    let досок = 0;
    for (let L = 1; L <= 60; L += 1) {
      for (const narrow of [false, true]) {
        const { cells } = dealBoard(L, пул, narrow);
        досок += 1;
        const готовые = cells
          .map((c, i) => (tripleIn(c) !== null ? i : -1))
          .filter((i) => i >= 0);
        if (готовые.length) плохо.push(`L${L}${narrow ? ' (телефон)' : ''}: ниши ${готовые.join(', ')}`);
      }
    }
    // Есть что проверять: досок роздано столько, сколько уровней на обе сетки.
    expect(досок).toBe(120);
    expect(плохо).toEqual([]);
  });
});

declare const __dirname: string;
declare function require(id: string): any;
