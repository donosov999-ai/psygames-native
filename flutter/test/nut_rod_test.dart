import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/sort_tubes/nut_rod.dart';

/// Денис 24.12.2026: «гайки криво ложатся на шуруп, просвечивают».
void main() {
  const nuts = [
    (asset: 'assets/nuts/nut-green.webp', mark: 'З'),
    (asset: 'assets/nuts/nut-red.webp', mark: 'К'),
    (asset: 'assets/nuts/nut-blue.webp', mark: 'С'),
  ];

  testWidgets('верхняя гайка закрывает нижнюю, болт выходит из её отверстия', (tester) async {
    final g = NutRodGeometry.fit(90, 260, 4);
    await tester.pumpWidget(MaterialApp(
      home: Center(child: NutRod(geometry: g, own: 4, nuts: nuts)),
    ));
    final stack = tester.widget<Stack>(
        find.descendant(of: find.byType(NutRod), matching: find.byType(Stack)).first);
    final keys = [for (final c in stack.children) if (c.key != null) (c.key! as ValueKey<String>).value];
    expect(keys, ['nut-0', 'nut-1', 'nut-2', 'bolt-front'], reason: 'рисуем снизу вверх, болт последним');

    final r = [for (var k = 0; k < 3; k += 1) tester.getRect(find.byKey(ValueKey('nut-$k')))];
    for (var k = 1; k < 3; k += 1) {
      expect((r[k].width - r[0].width).abs() + (r[k].height - r[0].height).abs(), lessThan(0.01), reason: 'гайки всех цветов одного размера');
      expect(r[k].center.dx, closeTo(r[0].center.dx, 0.01), reason: 'и на одной оси');
      final holeBottom =
          r[k - 1].top + g.nutH * (NutRodGeometry.holeCy + NutRodGeometry.holeRy);
      expect(r[k].bottom, greaterThan(holeBottom), reason: 'отверстие нижней закрыто целиком');
    }
  });

  test('полный стержень помещается в столб при любой вместимости', () {
    for (var cap = 2; cap <= 8; cap += 1) {
      for (final w in [44.0, 90.0, 144.0]) {
        final g = NutRodGeometry.fit(w, w * 2.7, cap);
        expect(g.boltHeight(cap), lessThanOrEqualTo(w * 2.7 + 0.01), reason: 'cap $cap, w $w');
        expect(g.nutW, lessThanOrEqualTo(w));
      }
    }
  });
}
