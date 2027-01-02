/* psygames-object-tracker-native-rules · VER 1 · 02.01.2027 */
/**
 * ПРАВИЛА УРОВНЕЙ «ТРЕКЕРА», КОТОРЫХ НЕТ В ВЕБЕ, — помехи на высоких уровнях (задача 256576e5).
 *
 * Механика живёт в приложении (`flutter/lib/games/object_tracker/circle.dart`, trackerFlashFrom,
 * trackerShutterFrom, trackerSwapFrom — те же числа); веб её не повторяет. Новая помеха всегда
 * стоит в первом раунде уровня, на котором объявлена. Тексты — `lr_object_tracker_<ключ>_title|rule|example`.
 */
import type { LevelRule } from '@/src/components/LevelRules';

export const OT_NATIVE_RULES: LevelRule[] = [
  { key: 'flash', fromLevel: 12 },
  { key: 'shutter', fromLevel: 20 },
  { key: 'swap', fromLevel: 30 },
];
