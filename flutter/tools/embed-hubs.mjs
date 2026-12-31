#!/usr/bin/env node
// КАРТОЧКИ РАЗВИЛОК — С КЛЮЧАМИ СЛОВАРЯ, А НЕ С ГОТОВЫМ РУССКИМ ТЕКСТОМ.
//
// 🔴 ЧТО БЫЛО СЛОМАНО. `assets/hubs.json` вёз готовые строки: «Детский мат»,
// «Тактика · мат в 1–2 хода…». Значит ВСЕ 13 развилок показывали один язык —
// русский, — а приложение говорит на двенадцати. Нашёл раздел «Судоку»
// 23.09.2026, и нашёл не гейтом: храповик зашитого текста смотрит КОД, а здесь
// текст лежал в ДАННЫХ и проходил мимо него.
//
// В вебе ключи есть и всегда были: `frontend/src/constants/hubContents.ts`
// хранит `nameKey` и `descKey`. При первой выгрузке их развернули в текст —
// вот эту потерю генератор и чинит.
//
// Запуск: node flutter/tools/embed-hubs.mjs
import { readFileSync, writeFileSync, readdirSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

/**
 * 🔴 ПО ЗАПИСИ НА СТРОКУ, А НЕ ОДНОЙ СТРОКОЙ (01.10.2026). Файл писался `JSON.stringify(…, null, 0)` —
 * целиком в одну строку (en.json — 98 597 знаков), и git сравнивал его одной строкой: ЛЮБЫЕ два PR,
 * добавившие хоть по ключу, конфликтовали всегда. «Шахматы» дважды за утро ловили конфликт к концу
 * CI. Теперь верхние уровни — по записи на строку (порядок тот же), глубже — компактно: git сводит
 * добавления в разных местах сам, а размер почти не растёт.
 */
function jsonLines(v, depth) {
  if (depth <= 0 || v === null || typeof v !== 'object' || Array.isArray(v)) return JSON.stringify(v);
  const items = Object.entries(v).map(([k, x]) => JSON.stringify(k) + ':' + jsonLines(x, depth - 1));
  return items.length ? '{\n' + items.join(',\n') + '\n}' : '{}';
}


const HERE = dirname(fileURLToPath(import.meta.url));
const FLUTTER = join(HERE, '..');
const SRC = join(FLUTTER, '..', 'frontend', 'src', 'constants', 'hubContents.ts');
const OUT = join(FLUTTER, 'assets', 'hubs.json');

const src = readFileSync(SRC, 'utf8');

/** Объект-литерал из TS читаем вычислением: в значениях кавычки и юникод. */
function evalAfter(text, marker) {
  const start = text.indexOf(marker);
  if (start < 0) throw new Error(`не найдено: ${marker}`);
  const open = text.indexOf('{', start);
  let depth = 0;
  for (let i = open; i < text.length; i++) {
    if (text[i] === '{') depth++;
    else if (text[i] === '}' && --depth === 0) {
      const body = text.slice(open, i + 1).replace(/,(\s*[}\]])/g, '$1');
      return new Function('return ' + body)();
    }
  }
  throw new Error(`не закрыт объект: ${marker}`);
}

const table = evalAfter(src, 'export const HUB_CONTENTS');
const out = { hubs: {}, meta: {}, source: 'frontend/src/constants/hubContents.ts' };
out.nestedGameOwners = evalAfter(src, 'const BASE_NESTED_GAME_OWNERS');
out.movedOwners = JSON.parse(readFileSync(join(dirname(SRC), 'movedPuzzleHubs.json'), 'utf8'));
for (const [game, owner] of Object.entries(out.movedOwners)) {
  const hubs = Object.entries(table).filter(([, cards]) => cards.some((card) => card.route === game));
  if (hubs.length !== 1 || hubs[0][0] !== owner) throw new Error(`Некорректный хаб для ${game}`);
}
let cards = 0;
let missing = 0;
for (const [route, list] of Object.entries(table)) {
  out.hubs[route] = list.map((c) => {
    cards++;
    if (!c.nameKey) missing++;
    return {
      route: c.route,
      icon: c.icon,
      // 🔴 КЛЮЧИ, а не текст: экран берёт их через L.t и говорит на всех языках.
      nameKey: c.nameKey ?? null,
      descKey: c.descKey ?? null,
      type: c.type ?? null,
      ...(c.standaloneOnly === true ? { standaloneOnly: true } : {}),
    };
  });
}
if (missing) {
  console.error(`🔴 у ${missing} карточек из ${cards} нет ключа названия — без него перевода не будет`);
  process.exit(1);
}
/*
 * 🔴 РАСКЛАДКА РАЗВИЛОК ПО ПРОФИЛЮ — ВТОРОЙ СЛОЙ, И БЕЗ НЕГО НАТИВ ПОКАЗЫВАЕТ НЕ ТО.
 *
 * ПОЙМАНО 24.09.2026 отчётом Дениса: «в хабах лагает — то старый хаб без Тэтхэма,
 * то новый с Тэтхэмом». Замер по файлу состава против нативного набора:
 *   Головоломки 4 против 40 · Судоку 12 против 5 · Пространство 17 против 9
 *   Сортировка 17 против 8 · Счёт 14 против 7 · Поиск 13 против 8.
 * То есть сорок режимов Тэтхэма давно разнесены по тематическим развилкам
 * решениями Дениса, а нативная сторона осталась на ЗАВОДСКОМ списке. Два разных
 * состава у одной развилки — человек и видел их попеременно.
 *
 * Веб берёт так: `состав?.профили?.[id]?.хабы ?? состав?.хабы ?? заводской`
 * (`ProfileContext.tsx:218`). Повторяем ту же цепочку, чтобы совпадало при ЛЮБОМ
 * профиле, а не только у того, на котором проверяли.
 *
 * ⚠️ Карточку нельзя ПРИДУМАТЬ файлом: строка ищется в заводском реестре, а
 * объект несёт свои ключи. Так же устроен веб (`visibleHubCards`), и расходиться
 * этим двум нельзя.
 */
const СОСТАВ = join(FLUTTER, '..', 'frontend', 'src', 'constants', 'defaultPlaylists.json');
out.layouts = {};
// Карточки, которых нет в заводском реестре (режимы Тэтхэма, разнесённые по
// развилкам). Общая таблица на все профили: карточка одна, профилей тринадцать.
out.extra = {};
for (const {parent, ...card} of JSON.parse(
  readFileSync(join(dirname(SRC), 'nativeNestedModes.json'), 'utf8'),
)) {
  if (out.nestedGameOwners[card.route]) throw new Error('Duplicate mode: ' + card.route);
  out.nestedGameOwners[card.route] = parent;
  out.extra[card.route] = {...card, type: null};
}
// The Word hub already supplies this native card with a language-specific
// progress key. Index it for global search without adding a second hub card.
out.extra['/games/word-connections'] = {
  route: '/games/word-connections',
  icon: 'text',
  nameKey: 'wordConnectionsTitle',
  descKey: 'wordConnectionsRules',
  type: null,
};
// Native submodes are searchable without gaining a second factory card.
for (const [route, icon, nameKey, levelKey] of [
  ['/games/tent-pairs', 'extension-puzzle', 'diogenTentPairs'],
  ['/games/strip-magnets', 'extension-puzzle', 'diogenStripMagnets'],
  ['/games/tower-product', 'business', 'diogenTowerProduct'],
  ['/games/colored-mines', 'warning', 'diogenColoredMines'],
  ['/games/tower-minimax', 'business', 'diogenMinimax'],
  ['/games/sudoku-flame-path', 'grid', 'diogenFlame'],
  ['/games/sudoku-pinocchio', 'grid', 'diogenPinocchio'],
  ['/games/sudoku-clone', 'grid', 'diogenClone'],
  ['/games/sudoku-anti-clone', 'grid', 'diogenAntiClone'],
  ['/games/sudoku-creasing', 'grid', 'diogenCreasing'],
  ['/games/sudoku-alternating-stripes', 'grid', 'diogenStripe'],
  ['/games/square-gardens', 'extension-puzzle', 'diogenGardens', 'puzzles_gardens'],
]) {
  out.extra[route] = { route, icon, nameKey, descKey: nameKey + 'Rule', type: null, ...(levelKey ? { levelKey } : {}) };
}
// The native logic catalog shares IDs, labels, and parents with the searchable
// hub bundle. Its games run in Flutter; no web gameplay route is created.
const logicGames = JSON.parse(readFileSync(join(dirname(SRC), 'diogenLogicGames.json'), 'utf8'));
const logicSource = [
  '// Generated by flutter/tools/embed-hubs.mjs.',
  "part of 'logic_game.dart';",
  '',
  'const diogenLogicGames = <DiogenLogicGame>[',
];
for (const [id, slug, nameKey, icon, parent] of logicGames) {
  const route = '/games/' + slug;
  const card = { route, icon, nameKey, descKey: nameKey + 'Rule', type: null };
  logicSource.push('  DiogenLogicGame(' +
    [id, slug, nameKey, icon, parent].map(x => x === null ? 'null' : "'" + x + "'").join(', ') + '),');
  if (parent === null) {
    out.hubs['/games/sudoku-hub'].push(card);
  } else {
    out.extra[route] = card;
    out.nestedGameOwners[route] = parent;
  }
}
logicSource.push('];', '');
writeFileSync(join(FLUTTER, 'lib', 'games', 'diogen', 'logic_catalog.dart'), logicSource.join('\n'));

const modalModes = JSON.parse(readFileSync(join(dirname(SRC), 'diogenModalModes.json'), 'utf8'));
const modalSource = [
  '// Generated by flutter/tools/embed-hubs.mjs.',
  "part of 'modal_catalog.dart';",
  '',
  'const diogenModalModes = <DiogenMode>[',
];
for (const {id, route, parent, icon, nameKey, ruleKey, hintKey, descKey} of modalModes) {
  if (out.extra[route] || out.nestedGameOwners[route]) {
    throw new Error('Duplicate nested mode: ' + route);
  }
  out.extra[route] = { route, icon, nameKey, descKey: descKey ?? ruleKey, levelKey: id, type: null };
  out.nestedGameOwners[route] = parent;
  const fields = [id, route, parent, icon, nameKey, ruleKey, hintKey ?? null];
  modalSource.push('  DiogenMode(' + fields.map(value => JSON.stringify(value)).join(', ') + '),');
}
modalSource.push('];', '');
writeFileSync(join(FLUTTER, 'lib', 'games', 'diogen', 'modal_catalog.g.dart'), modalSource.join('\n'));

let layoutCards = 0;
try {
  const состав = JSON.parse(readFileSync(СОСТАВ, 'utf8'));
  const заводскиеАдреса = new Set(Object.values(table).flat().map((c) => c.route));
  for (const [профиль, тело] of Object.entries(состав['профили'] ?? {})) {
    const хабы = тело?.['хабы'];
    if (!хабы) continue;
    const свой = {};
    for (const [route, items] of Object.entries(хабы)) {
      /*
       * 🔴 РАСКЛАДКА ХРАНИТСЯ АДРЕСАМИ, А НЕ КОПИЯМИ КАРТОЧЕК.
       *
       * Первая редакция клала в каждую раскладку карточку целиком — вышло 1001
       * копия на тринадцать профилей, ассет распух, и проба развилки покраснела
       * не на смысле, а на времени разбора. Карточка одна на всех: адрес здесь,
       * описание — в заводском реестре или в общей таблице `extra`.
       */
      свой[route] = items
        .map((э) => {
          if (out.nestedGameOwners[typeof э === 'string' ? э : э['маршрут']]) return null;
          if (typeof э === 'string') return заводскиеАдреса.has(э) ? э : null;
          const маршрут = э['маршрут'];
          if (!маршрут || !э['имя']) return null;
          if (!заводскиеАдреса.has(маршрут) && !out.extra[маршрут]) {
            out.extra[маршрут] = {
              route: маршрут,
              icon: э['значок'] ?? 'extension-puzzle',
              nameKey: э['имя'],
              descKey: э['описание'] ?? э['имя'],
              type: null,
            };
          }
          return маршрут;
        })
        .filter(Boolean);
      layoutCards += свой[route].length;
    }
    out.layouts[профиль] = свой;
  }
} catch (e) {
  console.error(`🔴 файл состава не разобран (${СОСТАВ}): ${e.message}`);
  process.exit(1);
}

/*
 * 🔴 КЛЮЧ УРОВНЯ КАРТОЧКИ — ИЗ ЭКРАНА ИГРЫ, А НЕ ИЗ АДРЕСА.
 *
 * Развилка показывает «ур. N» — то, за чем человек в неё и возвращается. Каркас
 * выводил ключ из адреса (`/games/schulte` → `schulte`), и замер 23.09.2026 нашёл
 * три карточки из 113, где это врёт: Шульте пишет уровень как `schulte_table`.
 * С раскладками по профилям (`extra`) таких стало больше: у 45 карточек в адресе
 * РЕЖИМ (`/games/puzzles?mode=Slide`), и вывод из адреса даёт бессмыслицу —
 * человек с десятым уровнем «Клоцек» видел «ур. 1».
 *
 * Поэтому ключ снимается ТЕМ ЖЕ способом, каким его пишет веб-экран:
 *  · обычный адрес — единственный литерал `usePersistentLevel('…')` в экране;
 *  · головоломки — формула `puzzles.tsx` (режим строчными, пробелы → `_`);
 *  · «Лаборатория» — литерал `spatial_lab_<режим>` в её экране;
 *  · нативная игра с режимом (веб-экрана нет, `NATIVE_ONLY_GAMES`) — литерал
 *    `<игра>_<режим>` в её Dart-коде (`flutter/lib/games/<игра>/`). Нет литерала —
 *    генератор ПАДАЕТ: карточка показывала бы уровень из адреса, то есть чужой.
 * Если веб поменяет формулу — генератор падает, а не пишет тихо старый ключ.
 * Поле ставится только там, где ключ ОТЛИЧАЕТСЯ от выводимого из адреса.
 */
const GAMES = join(FLUTTER, '..', 'frontend', 'app', 'games');
const экраны = new Map();
function экран(имя) {
  if (!экраны.has(имя)) {
    let текст = '';
    try { текст = readFileSync(join(GAMES, `${имя}.tsx`), 'utf8'); } catch { /* экрана нет */ }
    экраны.set(имя, текст);
  }
  return экраны.get(имя);
}
const формулаГоловоломок = "`puzzles_${имяРежима.toLowerCase().replace(/\\s+/g, '_')}`";
if (!экран('puzzles').includes(формулаГоловоломок)) {
  console.error('🔴 в puzzles.tsx сменилась формула ключа уровня — поправь embed-hubs.mjs, иначе развилки покажут чужой уровень');
  process.exit(1);
}
// Нативные игры без веб-экрана — по реестру `NATIVE_ONLY_GAMES` (адреса литералами).
const НАТИВНЫЕ = new Set(
  [...readFileSync(join(FLUTTER, '..', 'frontend', 'src', 'constants', 'nativeOnlyGames.ts'), 'utf8')
    .matchAll(/route:\s*'([^']+)'/g)].map((m) => m[1]),
);
function дартИгры(имя) {
  const папка = join(FLUTTER, 'lib', 'games', имя.replace(/-/g, '_'));
  try {
    return readdirSync(папка).filter((f) => f.endsWith('.dart')).map((f) => readFileSync(join(папка, f), 'utf8')).join('\n');
  } catch { return ''; }
}
const безКлюча = [];
function ключУровня(route) {
  const modal = modalModes.find(mode => mode.route === route);
  if (modal) return modal.id;
  const [путь, хвост = ''] = route.split('?');
  const имя = путь.split('/').pop();
  const изАдреса = route.split('/').pop().replace(/-/g, '_');
  const режим = new URLSearchParams(хвост).get('mode');
  let ключ = null;
  if (режим && имя === 'puzzles') {
    ключ = `puzzles_${режим.toLowerCase().replace(/\s+/g, '_')}`;
  } else if (режим && имя === 'spatial-lab') {
    const лит = `spatial_lab_${режим}`;
    if (экран(имя).includes(`'${лит}'`)) ключ = лит;
  } else if (режим && НАТИВНЫЕ.has(route)) {
    const лит = `${имя.replace(/-/g, '_')}_${режим}`;
    if (!дартИгры(имя).includes(`'${лит}'`)) {
      console.error(`🔴 нативная карточка ${route}: в flutter/lib/games/${имя.replace(/-/g, '_')}/ нет ключа лестницы '${лит}'`);
      process.exit(1);
    }
    ключ = лит;
  } else if (!режим) {
    const найдено = new Set([...экран(имя).matchAll(/usePersistentLevel\(\s*'([a-z0-9_]+)'/g)].map((m) => m[1]));
    if (найдено.size === 1) ключ = [...найдено][0];
  }
  if (!ключ) {
    if (режим) безКлюча.push(route);
    return null;
  }
  return ключ === изАдреса ? null : ключ;
}
let сКлючом = 0;
for (const list of [...Object.values(out.hubs), Object.values(out.extra)]) {
  for (const c of list) {
    const k = ключУровня(c.route);
    if (k) { c.levelKey = k; сКлючом++; }
  }
}
out._levelKey = 'Ключ уровня карточки, снятый с веб-экрана игры (embed-hubs.mjs). Пусто — ключ совпадает с выводимым из адреса.';

// Заголовки самих развилок оставляем как были: они лежат отдельной таблицей — это ДАННЫЕ, а не генерат.
// 🔴 Файла нет — первый запуск. Файл есть, но не разбирается (маркеры конфликта после слияния) — СТОП.
// Тихий `catch` здесь 01.10.2026 стёр title/desc/footnote у всех 13 развилок и «Выбери упражнение»
// (цепочка PR #79 → #80 → #81): у трёх развилок без ключей — «Конфликт внимания», «Объём памяти»,
// «Судоку: три доски» — заголовок стал пустым. Та же ловушка, что у embed-l10n.
let прежний = null;
try { прежний = readFileSync(OUT, 'utf8'); } catch { /* первый запуск: файла нет */ }
if (прежний !== null) {
  let old;
  try { old = JSON.parse(прежний); } catch {
    console.error(`🔴 ${OUT} есть, но не разбирается (конфликт слияния?). meta и pick в нём — данные, генератор их не`
      + ' восстановит: сначала разреши конфликт (возьми meta и pick со стороны, где они целы), потом запускай генератор.');
    process.exit(1);
  }
  out.meta = old.meta ?? {};
  out.pick = old.pick;
}

/*
 * 🔴 ЗАГОЛОВОК РАЗВИЛКИ — КЛЮЧОМ СЛОВАРЯ, КАК В ВЕБЕ. Нашёл раздел «Языки»
 * 30.09.2026: `meta` вёз только русский текст («Слух», «Выбери упражнение»),
 * и нативная развилка на остальных одиннадцати языках говорила по-русски, хотя
 * веб-экран той же развилки берёт `titleKey`/`descKey`/`pickKey`/`footnoteKey`.
 * Ключи снимаются с самого веб-экрана — второго реестра нет; текст остаётся
 * запасным для развилок, у экрана которых ключей нет.
 */
const КЛЮЧИ_ЗАГОЛОВКА = ['titleKey', 'descKey', 'pickKey', 'footnoteKey'];
/*
 * ⚠️ ТРИ РАЗВИЛКИ СВОИМ ЭКРАНОМ: `span`, `sudoku-hub`, `attention-conflict` зовут
 * не общий `HubScreen` с пропсами, а `t('…')` прямо в разметке — пропсов там нет,
 * и по одному шаблону `titleKey="…"` они оставались по-русски на всех языках
 * (замер 30.09.2026: у всех трёх все четыре поля есть ключами). Второй шаблон —
 * тот же `t('…')` в элементе героя, подписи выбора и сноски.
 */
const HEADER_CALL_FORM = {
  titleKey: /styles\.heroTitle[^>]*>\s*\{t\('([A-Za-z0-9_]+)'\)\}/,
  descKey: /styles\.heroDesc[^>]*>\s*\{t\('([A-Za-z0-9_]+)'\)\}/,
  pickKey: /styles\.sectionLabel[^>]*>\s*\{t\('([A-Za-z0-9_]+)'\)\}/,
  footnoteKey: /styles\.footnote[^>]*>\s*\{t\('([A-Za-z0-9_]+)'\)\}/,
};
let заголовковСКлючом = 0;
for (const route of Object.keys(out.hubs)) {
  const текст = экран(route.split('/').pop());
  const m = (out.meta[route] ??= {});
  let нашлось = false;
  for (const поле of КЛЮЧИ_ЗАГОЛОВКА) {
    const hit = текст.match(new RegExp(`\\b${поле}="([A-Za-z0-9_]+)"`)) ?? текст.match(HEADER_CALL_FORM[поле]);
    if (hit) { m[поле] = hit[1]; нашлось = true; } else delete m[поле];
  }
  if (нашлось) заголовковСКлючом++;
}
writeFileSync(OUT, jsonLines(out, 2) + '\n');
console.log(`развилок: ${Object.keys(out.hubs).length} · карточек: ${cards} · все с ключами словаря · заголовков с ключом: ${заголовковСКлючом}`);
console.log(`ключ уровня снят с экрана у ${сКлючом} карточек · режимов без ключа: ${безКлюча.length}${безКлюча.length ? ' — ' + безКлюча.join(', ') : ''}`);
console.log(`раскладок по профилям: ${Object.keys(out.layouts).length} · адресов в них: ${layoutCards} · карточек вне реестра: ${Object.keys(out.extra).length}`);
