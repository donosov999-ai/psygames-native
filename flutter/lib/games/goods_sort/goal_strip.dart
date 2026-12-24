import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import 'model.dart';

/// ЦЕЛЬ УРОВНЯ НАД ШКАФОМ, названные товары — картинками.
///
/// Раньше цель жила серым значком внизу без текста, а «Убрать названные» (15
/// уровней из 60) не показывала, КАКИЕ товары названы: `goal.types` не рисовал
/// никто. Правило уровня при этом обещает «показаны картинками» и «написана над
/// шкафом».
///
/// На самих полках названные товары не метятся намеренно: метка на накрытом
/// товаре выдала бы то, что уровень скрывает.
class GoodsGoalStrip extends StatelessWidget {
  const GoodsGoalStrip({super.key, required this.goal, required this.text, required this.left});

  final Goal goal;
  final String text;

  /// Виды, которые ещё есть в партии: на полках, в задних рядах и в очереди.
  final Set<int> left;

  static const double height = 36;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      key: const Key('goods-goal'),
      label: '${L.t('goalLabel')}: $text',
      excludeSemantics: true,
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Флажок — тот же знак, что стоит на нишах цели «освободить».
                Icon(goal.kind == 'free' ? Icons.flag : Icons.task_alt, size: 18, color: scheme.primary),
                const SizedBox(width: 6),
                Text(text, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: scheme.onSurface)),
                if (goal.kind == 'pick')
                  for (final type in goal.types) _Named(type: type, done: !left.contains(type)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Named extends StatelessWidget {
  const _Named({required this.type, required this.done});
  final int type;
  final bool done;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 8),
        child: SizedBox(
          width: 32,
          height: 34,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Opacity(
                opacity: done ? 0.35 : 1,
                child: Image.asset('assets/goods/good$type.webp',
                    key: Key('goods-goal-$type'), width: 32, height: 34, fit: BoxFit.contain),
              ),
              if (done)
                Icon(Icons.check_circle,
                    key: Key('goods-goal-$type-done'), size: 20, color: Theme.of(context).colorScheme.primary),
            ],
          ),
        ),
      );
}
