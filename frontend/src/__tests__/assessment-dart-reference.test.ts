/* psygames-assessment-dart-reference · VER 1 · 07.12.2026 */
/**
 * 🔴 ОЦЕНКА — ЭТАЛОН ДЛЯ DART (вариант Б d6a60b02, чек-лист тренажёров 07.12.2026, пункт 1).
 *
 * Настоящий `scoreSessions` (`services/assessment.ts`) на фиксированном заходе батареи → образец
 * `flutter/test/fixtures/assessment_score_reference.json`. Dart (`lib/shell/assessment_model.dart`)
 * обязан дать те же сырые значения, z и процентили по ИЗМЕРЕННЫМ доменам.
 * В заходе нарочно: `bart` не сыгран, `digit_span` сыгран назад (чужая настройка). У веба оба домена
 * «средние» (z = 0), у Dart — «не пройден»: это решение Дениса, и проба Dart проверяет именно его.
 * Перезапись — `WRITE=1 npx jest -i --runTestsByPath src/__tests__/assessment-dart-reference.test.ts`.
 */
declare const process: { env: Record<string, string | undefined> };
/* eslint-disable @typescript-eslint/no-require-imports */
const fs = require('fs');
const path = require('path');
/* eslint-enable @typescript-eslint/no-require-imports */

jest.mock('@react-native-async-storage/async-storage', () => ({ getItem: jest.fn(), setItem: jest.fn() }));

import { scoreSessions } from '@/src/services/assessment';

const W = 'run-1';
const p = (game: string, details: Record<string, number>, extra: Record<string, unknown> = {}) => ({
  game_type: game, score: 0, errors: 0, time_seconds: 60, session_tag: 'assessment', warmup_id: W,
  timestamp: '2026-12-01T10:00:00.000Z', details, ...extra,
});

const SESSIONS = [
  p('digit_span', { maxSpan: 7 }, { difficulty: 'medium', mode: 'backward' }),
  p('corsi', { span: 6 }, { difficulty: 'medium', mode: 'forward' }),
  p('n_back', { d_prime: 1.9 }, { difficulty: 'medium', mode: '2-back' }),
  p('posner', { validity_effect_ms: 35 }),
  p('cpt', { rt_variability: 0.31 }, { mode: '2min' }),
  p('sdmt', { rate_per_min: 58 }, { difficulty: 'medium', mode: '60s' }),
  p('flanker', { flanker_effect_ms: 120 }),
  p('switching_task', { switch_cost_ms: 90 }),
  p('pattern', { hit_rate: 0.6 }),
  p('mental_rotation', { angle_response_slope: 6.5 }),
  p('phonemic_fluency', { word_count: 21 }, { difficulty: 'medium', mode: '60s' }),
];

describe('оценка: образец для Dart', () => {
  it('scoreSessions на фиксированном заходе совпадает с образцом', () => {
    const res = scoreSessions(SESSIONS as never);
    const model = {
      sessions: SESSIONS,
      scores: res.scores.map((s) => ({ domain: s.domain, raw_value: s.raw_value, z_score: s.z_score, percentile: s.percentile, level: s.level })),
    };
    const file = path.join(__dirname, '..', '..', '..', 'flutter', 'test', 'fixtures', 'assessment_score_reference.json');
    if (process.env.WRITE === '1') fs.writeFileSync(file, `${JSON.stringify(model, null, 1)}\n`, 'utf8');
    expect(JSON.parse(fs.readFileSync(file, 'utf8'))).toEqual(model);
  });
});
