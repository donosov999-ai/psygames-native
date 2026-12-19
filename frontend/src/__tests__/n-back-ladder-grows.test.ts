import { levelParams, NB_SWITCH_FROM } from '@/app/games/n-back';

const signature = (level: number) => JSON.stringify(levelParams(level));

describe('n-back: размерные круги и глубина', () => {
  it('сначала весь 1-back от 3×3 до 9×9, затем звук без смены доски', () => {
    for (let level = 1; level <= 7; level++) {
      expect(levelParams(level)).toMatchObject({
        N: 1,
        modality: 'single',
        gridSize: level + 2,
        showMs: 700,
        gapMs: 1100,
      });
    }
    expect(levelParams(8)).toMatchObject({ N: 1, modality: 'dual', gridSize: 9 });
  });

  it.each([2, 3, 4, 5, 6])('N=%d проходит полный круг размеров без роста внутри круга', (n) => {
    const start = 9 + (n - 2) * 7;
    const first = levelParams(start);
    for (let offset = 0; offset < 7; offset++) {
      const params = levelParams(start + offset);
      expect(params).toMatchObject({ N: n, modality: 'dual', gridSize: offset + 3 });
      expect(params.showMs).toBe(first.showMs);
      expect(params.gapMs).toBe(first.gapMs);
      expect(params.lureRate).toBe(first.lureRate);
    }
  });

  it('глубина ограничена шестью, а размерные круги продолжаются', () => {
    expect(levelParams(36).N).toBe(5);
    expect(levelParams(37).N).toBe(6);
    expect(levelParams(60)).toMatchObject({ N: 6, gridSize: 5 });
  });

  it('ни одного полного клона уровня на L1…L60', () => {
    const clones: string[] = [];
    for (let level = 2; level <= 60; level++) {
      if (signature(level) === signature(level - 1)) clones.push(`L${level}=L${level - 1}`);
    }
    expect(clones).toEqual([]);
  });

  it('интервал не растёт внутри круга и продолжает расти между поздними кругами', () => {
    const starts = [9, 16, 23, 30, 37, 44, 51, 58];
    const gaps = starts.map((level) => levelParams(level).gapMs);
    for (let index = 1; index < gaps.length; index++) {
      expect(gaps[index]).toBeGreaterThanOrEqual(gaps[index - 1]);
    }
    expect(levelParams(60).gapMs).toBeGreaterThan(levelParams(37).gapMs);
  });

  it('сохраняет существующее учащение смены глубины', () => {
    expect(levelParams(NB_SWITCH_FROM - 1).switchEvery).toBeUndefined();
    expect([27, 28, 30, 33, 34, 40, 41, 42, 43, 44, 60].map((level) =>
      `L${level}:${levelParams(level).switchEvery}`).join(' '))
      .toBe('L27:10 L28:9 L30:7 L33:4 L34:4 L40:4 L41:3 L42:2 L43:1 L44:1 L60:1');
  });
});
