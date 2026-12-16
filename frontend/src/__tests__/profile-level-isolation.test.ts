/**
 * ВОССТАНОВЛЕНИЕ УРОВНЯ — ОБЩЕЕ ДЛЯ ВСЕХ ПРОФИЛЕЙ.
 *
 * Раньше ключи прогресса были per-profile, а история раундов — общая; чтобы
 * ребёнок не наследовал уровень взрослого, getMaxLevelFromSessions фильтровал
 * по profile_id. С 17.12.2026 Денис перевёл приложение на личное устройство:
 * прогресс единый, поэтому фильтр убран, а старые per-profile ключи мигрируют
 * в общий максимумом.
 *
 * ⚠️ ЗАОДНО ИСПРАВЛЕНО УТВЕРЖДЕНИЕ. Я писал — в комментариях, в гейте и в списке
 * изменений для пользователя, — что так прогресс переживает ПЕРЕУСТАНОВКУ. Это
 * неверно: история читается локальная, в облако сессии только пишутся (`.select(`
 * нет во всём коде). Снёс приложение — ушла и история. Работает для сброса и смены
 * профиля и для обновления приложения.
 */
declare const __dirname: string;
declare function require(m: string): any;
const { readFileSync, readdirSync } = require('fs');
const { join } = require('path');

const SRC = join(__dirname, '..');
const read = (p: string): string => readFileSync(join(SRC, p), 'utf8');
const API = read('services/api.ts');

describe('уровень восстанавливается из общей истории', () => {
  it('раунд помечается профилем при записи', () => {
    expect(API).toContain('profile_id: session.profile_id');
    expect(API).toContain('__psygames_active_profile_id');
  });

  it('фильтра по профилю больше нет — прогресс общий', () => {
    expect(API).not.toContain('if (s.profile_id !== pid) continue;');
    expect(API).not.toMatch(/if \(!pid\) return 1;/);
  });

  /** Метка нужна локально; в облаке своя колонка person, и строка собирается поимённо. */
  it('метка профиля не уезжает в облако', () => {
    const row = API.slice(API.indexOf('function buildCloudRow'), API.indexOf('// ВАЖНО: НЕ upsert'));
    expect(row).not.toContain('profile_id');
  });
});

describe('обещания совпадают с механикой', () => {
  /**
   * Гейт на честность формулировки: пока сессии в облако только пишутся, ни один
   * текст в приложении не имеет права обещать восстановление после переустановки.
   * Появится чтение из облака — этот тест упадёт, и обещание можно будет вернуть.
   */
  it('чтения сессий из облака нет — значит и обещать нечего', () => {
    // Комментарии срезаем: этот же файл ОБЪЯСНЯЕТ отсутствие чтения и упоминает
    // `.select(` словами — на объяснении гейт срабатывать не должен.
    const code = API.replace(/\/\*[\s\S]*?\*\//g, '').replace(/\/\/[^\n]*/g, '');
    expect(code).not.toContain('.select(');
  });

  it('список изменений не обещает переживание переустановки', () => {
    const wn = read('constants/whatsNew.ts');
    expect(wn).not.toMatch(/при переустановке|after a reinstall/i);
  });

  it('ни один экран не обещает того же', () => {
    const bad: string[] = [];
    const walk = (dir: string) => {
      for (const e of readdirSync(join(SRC, dir), { withFileTypes: true })) {
        const rel = `${dir}/${e.name}`;
        if (e.isDirectory()) { walk(rel); continue; }
        if (!/\.tsx?$/.test(e.name)) continue;
        if (rel.includes('__tests__')) continue;
        const src = read(rel);
        // Ищем обещание в ТЕКСТЕ для человека — строках в кавычках, не в комментариях.
        for (const m of src.matchAll(/['"`]([^'"`\n]{0,200}(?:при переустановке|after a reinstall)[^'"`\n]{0,200})['"`]/gi)) {
          bad.push(`${rel}: ${m[1].slice(0, 60)}`);
        }
      }
    };
    walk('constants');
    walk('components');
    expect(bad).toEqual([]);
  });
});
