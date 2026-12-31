/** Язык в бете: страница работает на английском, подписи — на языке беты. */
import { readFileSync } from 'fs';
import { join } from 'path';
import { captionLang, translateFor } from '../contexts/LanguageContext';
import { getAiInsight } from '../services/aiInsight';
import tr from '../contexts/translations/tr';
import zhHant from '../contexts/translations/zh-Hant';
import vi from '../contexts/translations/vi';
import id from '../contexts/translations/id';
import pl from '../contexts/translations/pl';
import th from '../contexts/translations/th';

const w = globalThis as unknown as { window?: { __psyCaptionLang?: string } };

describe('подписи языка в бете', () => {
  const had = w.window;
  beforeEach(() => { w.window = w.window ?? {}; });
  afterEach(() => { delete w.window!.__psyCaptionLang; w.window = had; });

  test('приложение назвало турецкий — подписи турецкие', () => {
    w.window!.__psyCaptionLang = 'tr';
    for (const key of ['slotMorning', 'complexAssessment', 'warmupChooseHint', 'feedbackTitle']) {
      expect((tr as Record<string, string>)[key]).toBeTruthy();
      expect(translateFor('en', key)).toBe((tr as Record<string, string>)[key]);
    }
  });

  // Словари беты теперь полные, поэтому нехватку проба делает сама: убирает строку и возвращает.
  test('ключа в бете нет — английский, а не имя ключа', () => {
    const key = 'puzzlesUnrulyIntroDesc', dict = tr as Record<string, string>, own = dict[key];
    const plain = translateFor('en', key);
    expect(plain).not.toBe(key);
    w.window!.__psyCaptionLang = 'tr';
    expect(translateFor('en', key)).toBe(own);
    delete dict[key];
    try {
      expect(translateFor('en', key)).toBe(plain);
    } finally { dict[key] = own; }
  });

  test('готовые языки бета не задевает', () => {
    const de = translateFor('de', 'slotMorning'), en = translateFor('en', 'slotMorning');
    w.window!.__psyCaptionLang = 'tr';
    expect(translateFor('de', 'slotMorning')).toBe(de);
    w.window!.__psyCaptionLang = 'en';
    expect(translateFor('en', 'slotMorning')).toBe(en);
  });

  test('ИИ-разбор просят на языке подписей', async () => {
    const asked: string[] = [];
    const realFetch = globalThis.fetch;
    globalThis.fetch = (async (_: unknown, init: { body: string }) => {
      asked.push(JSON.parse(init.body).lang);
      return { ok: false };
    }) as unknown as typeof fetch;
    try {
      w.window!.__psyCaptionLang = 'tr';
      await getAiInsight('weekly_digest', 'p', 'beta-1', 'en', 'default', {});
      await getAiInsight('weekly_digest', 'p', 'beta-2', 'de', 'default', {});
      w.window!.__psyCaptionLang = 'xx';
      await getAiInsight('weekly_digest', 'p', 'beta-3', 'en', 'default', {});
    } finally { globalThis.fetch = realFetch; }
    expect(asked).toEqual(['tr', 'de', 'en']);
    expect(captionLang('en')).toBe('en');
  });

  /** Подпись карточки человек видит в каждом разделе: английская среди турецких — брешь, а не бета. */
  test.each(Object.entries({ tr, 'zh-Hant': zhHant, vi, id, pl, th }))('%s: у всех карточек разделов есть своя подпись', (code, dict) => {
    w.window!.__psyCaptionLang = code;
    expect(translateFor('en', 'slotMorning')).toBe((dict as Record<string, string>).slotMorning);
    const root = join(__dirname, '../../../flutter/assets');
    const read = (f: string) => JSON.parse(readFileSync(join(root, f), 'utf8'));
    const en = read('l10n/en.json') as Record<string, unknown>;
    const missing = new Set<string>();
    const walk = (node: unknown): void => {
      if (typeof node === 'string') {
        if (node in en && !(dict as Record<string, string>)[node]) missing.add(node);
      } else if (node && typeof node === 'object') Object.values(node).forEach(walk);
    };
    ['hubs.json', 'catalog.json', 'home.json', 'game_suites.json'].forEach((f) => walk(read(f)));
    expect([...missing]).toEqual([]);
  });
});
