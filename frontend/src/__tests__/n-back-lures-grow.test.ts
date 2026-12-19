import { levelParams } from '@/app/games/n-back';
import { lureRateFor } from '@/src/games/nback/sequence';

describe('n-back: приманки как ось роста', () => {
  it('штатная доля без уровневой настройки по-прежнему застывает на n=4', () => {
    expect(lureRateFor(4)).toBeCloseTo(0.2, 5);
    expect(lureRateFor(5)).toBeCloseTo(0.2, 5);
    expect(lureRateFor(6)).toBeCloseTo(0.2, 5);
  });

  it('доля стоит внутри размерного круга и растёт только между ранними кругами', () => {
    const expected = new Map([[9, 0.2], [16, 0.26], [23, 0.4], [30, 0.45], [37, 0.45], [44, 0.45]]);
    for (const [start, rate] of expected) {
      for (let offset = 0; offset < 7; offset++) {
        expect(levelParams(start + offset).lureRate).toBeCloseTo(rate, 5);
      }
    }
  });

  it('после предела приманок уровни различают другие оси', () => {
    expect(levelParams(60).gapMs).toBeGreaterThan(levelParams(37).gapMs);
    expect(levelParams(60).gridSize).not.toBe(levelParams(59).gridSize);
    expect(levelParams(43).switchEvery).toBe(1);
  });

  it('доля остаётся в допустимых границах', () => {
    for (let level = 1; level <= 200; level++) {
      const rate = levelParams(level).lureRate ?? 0;
      expect(rate).toBeGreaterThanOrEqual(0);
      expect(rate).toBeLessThanOrEqual(0.5);
    }
  });
});
