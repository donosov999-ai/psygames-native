/* psygames-flutter-profiles-asset-fresh · VER 3 · 21.10.2026 */
/**
 * ПРОФИЛИ ДЛЯ НАТИВНЫХ НАСТРОЕК — ВЫГРУЗКОЙ ИЗ ЖИВОГО TS, И СВЕЖЕСТЬ ПОД СТОРОЖЕМ (задача eae0879c).
 *
 * 🔴 ПОЧЕМУ ВЫГРУЗКА, А НЕ КОПИЯ. Поля карточек и порядок — `PROFILES`
 * (`src/constants/profiles.ts`). Переписать это в Dart —
 * завести второй источник правды, который разойдётся с первым молча. Поэтому натив читает
 * `flutter/assets/profiles.json`, а эта проба держит его свежим.
 *
 * ⚠️ ЭТО СТОРОЖ, А НЕ ТОЛЬКО ВЫГРУЗЧИК: без переменной WRITE он сравнивает и КРАСНЕЕТ, если
 * профили в вебе поменяли, а ассет нет. Перевыпуск — из `frontend/`:
 *   WRITE=1 npx jest -i --runTestsByPath src/__tests__/flutter-profiles-asset-fresh.test.ts
 */
import { PROFILES, PUBLIC_GAME_COUNT, ALWAYS_ALLOWED } from '@/src/constants/profiles';
import { заводскойСостав } from '@/src/services/playlistOverride';
import { GAMES } from '@/src/constants/games';

declare function require(id: string): any;
declare const __dirname: string;
declare const process: { env: Record<string, string | undefined> };
const fs = require('fs') as { readFileSync(p: string, e: string): string; writeFileSync(p: string, d: string, e: string): void; existsSync(p: string): boolean };
const path = require('path') as { resolve(...p: string[]): string };
const OUT = path.resolve(__dirname, '../../../flutter/assets/profiles.json');

/** Поля, которые читает экран настроек (`app/settings.tsx`): карточка, лист деталей, подвал. */
const FIELDS = [
  'id', 'group', 'emoji', 'color', 'allowed_games', 'session_minutes',
  'audience', 'audience_en', 'long_description', 'long_description_en',
  'warmup_enabled', 'financial_brain_day_enabled', 'assessment_enabled',
] as const;

function build(): string {
  const profiles = PROFILES.map((p) => {
    const o: Record<string, unknown> = {};
    for (const f of FIELDS) if ((p as any)[f] !== undefined) o[f] = (p as any)[f];
    // Единица — словарём натива (`unitMin`), а не русским хвостом в данных: «5-15 мин» → «5-15».
    if (typeof o.session_minutes === 'string') o.session_minutes = (o.session_minutes as string).replace(/\s*мин\.?\s*$/, '');
    return o;
  });
  // Игры из списков профилей — для листа деталей: имя ключом словаря и категория (значок).
  const ids = new Set<string>();
  for (const p of PROFILES) if (Array.isArray(p.allowed_games)) p.allowed_games.forEach((g) => ids.add(g));
  const games: Record<string, { nameKey: string; category: string }> = {};
  for (const g of GAMES) if (ids.has(g.id)) games[g.id] = { nameKey: g.nameKey, category: g.category };
  /*
   * 🔴 VER 2 (07.10, вариант Б d6a60b02, «Прогресс» на Dart): доступ игры профилю — `isGameAllowed`.
   * Правило короткое (закрыто файлом → нет; `all` → да; открыто всем → да; иначе список), но его
   * данные живут в TS: список «открыто всем» и заводской слой файла состава (`заводскойСостав`,
   * разобранный своим разборщиком ~280 строк). Выгружаем оба: Dart накладывает слой как `наложить`
   * и не заводит второго разборщика.
   */
  const заводской = заводскойСостав()?.профили ?? {};
  const factoryOverlay: Record<string, { игры?: unknown; убрать?: unknown }> = {};
  const catalogPlaylists: Record<string, unknown> = {};
  for (const [id, мой] of Object.entries(заводской)) {
    const o: { игры?: unknown; убрать?: unknown } = {};
    if ((мой as any).игры !== undefined) o.игры = (мой as any).игры;
    if ((мой as any).убрать !== undefined) o.убрать = (мой as any).убрать;
    if (Object.keys(o).length) factoryOverlay[id] = o;
    if (мой.каталог !== undefined) catalogPlaylists[id] = мой.каталог;
  }
  const data = {
    // 21.10.2026 (d5e5814a): замков и цен нет — флагов монетизации тоже.
    flags: { PUBLIC_GAME_COUNT },
    profiles,
    games,
    alwaysAllowed: [...ALWAYS_ALLOWED].sort(),
    factoryOverlay,
    catalogPlaylists,
  };
  // По записи на строку верхнего уровня: два PR, тронувшие разные профили, сводятся сами.
  const top = (k: string, v: unknown) =>
    Array.isArray(v)
      ? `${JSON.stringify(k)}:[\n${v.map((x) => JSON.stringify(x)).join(',\n')}\n]`
      : `${JSON.stringify(k)}:${JSON.stringify(v)}`;
  return `{\n${Object.entries(data).map(([k, v]) => top(k, v)).join(',\n')}\n}\n`;
}

describe('flutter/assets/profiles.json — свежая выгрузка профилей', () => {
  it('совпадает с живым TS', () => {
    const now = build();
    if (process.env.WRITE === '1') fs.writeFileSync(OUT, now, 'utf8');
    const was = fs.existsSync(OUT) ? fs.readFileSync(OUT, 'utf8') : '';
    // Сообщение — команда, а не загадка: тот, кто правил профили, чинит одним запуском.
    expect({ fresh: was === now, regenerate: 'cd frontend && WRITE=1 npx jest -i --runTestsByPath src/__tests__/flutter-profiles-asset-fresh.test.ts' })
      .toEqual({ fresh: true, regenerate: expect.any(String) });
  });
});
