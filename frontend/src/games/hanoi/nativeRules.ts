/* psygames-hanoi-native-rules · VER 1 · 24.12.2026 */
/**
 * ПРАВИЛА УРОВНЕЙ «ХАНОЙСКОЙ БАШНИ» В ПРИЛОЖЕНИИ.
 *
 * Лестница живёт в Dart (`flutter/lib/games/hanoi/model.dart`, `hanoiLadder`): минимум ходов растёт
 * с каждым уровнем, поэтому число стержней чередуется, а с 13-го уровня идут уже разложенные диски.
 * Веб-лестница другая, и её `HN_RULES` здесь не годятся. Совпадение отрезков с лестницей сторожит
 * проба `flutter/test/hanoi_test.dart`. Тексты — `lr_hanoi_<ключ>_title|rule|example`.
 */
import type { LevelRule } from '@/src/components/LevelRules';

export const HN_NATIVE_RULES: LevelRule[] = [
  { key: 'pegs4', fromLevel: 3, toLevel: 4 },
  { key: 'pegs4', fromLevel: 6, toLevel: 6 },
  { key: 'pegs5', fromLevel: 7, toLevel: 7 },
  { key: 'pegs4', fromLevel: 8, toLevel: 8 },
  { key: 'pegs5', fromLevel: 9, toLevel: 9 },
  { key: 'pegs4', fromLevel: 10, toLevel: 10 },
  { key: 'pegs4', fromLevel: 12, toLevel: 12 },
  { key: 'scatter', fromLevel: 13, toLevel: 17 },
  { key: 'pegs4', fromLevel: 18, toLevel: 18 },
  { key: 'scatter', fromLevel: 19 },
];
