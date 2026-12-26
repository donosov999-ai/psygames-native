/** Язык в бете: страница работает на английском, подписи — на языке беты. */
import { translateFor } from '../contexts/LanguageContext';
import tr from '../contexts/translations/tr';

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

  test('ключа в бете нет — английский, а не имя ключа', () => {
    const plain = translateFor('en', 'puzzlesUnrulyIntroDesc');
    expect(plain).not.toBe('puzzlesUnrulyIntroDesc');
    w.window!.__psyCaptionLang = 'tr';
    expect(translateFor('en', 'puzzlesUnrulyIntroDesc')).toBe(plain);
  });

  test('готовые языки бета не задевает', () => {
    const de = translateFor('de', 'slotMorning'), en = translateFor('en', 'slotMorning');
    w.window!.__psyCaptionLang = 'tr';
    expect(translateFor('de', 'slotMorning')).toBe(de);
    w.window!.__psyCaptionLang = 'en';
    expect(translateFor('en', 'slotMorning')).toBe(en);
  });
});
