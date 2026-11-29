import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/centered_game_field.dart';

void main() {
  const field = Key('field-bounds');
  const content = Key('game-content');
  const last = Key('last-action');

  Widget screen(double height, Widget child) => MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(
          key: field,
          width: 300,
          height: height,
          child: CenteredGameField(
            padding: const EdgeInsets.all(12),
            child: child,
          ),
        ),
      ),
    ),
  );

  testWidgets('short content is centered in the allocated field', (
    tester,
  ) async {
    await tester.pumpWidget(
      screen(240, const SizedBox(key: content, height: 120)),
    );
    expect(
      tester.getCenter(find.byKey(content)),
      tester.getCenter(find.byKey(field)),
    );
  });

  testWidgets(
    'tall content starts at the top and can scroll to the last action',
    (tester) async {
      await tester.pumpWidget(
        screen(
          180,
          const Column(
            children: [
              SizedBox(key: content, height: 240),
              SizedBox(
                key: last,
                height: 60,
                width: 100,
                child: ColoredBox(color: Colors.blue),
              ),
            ],
          ),
        ),
      );
      expect(
        tester.getTopLeft(find.byKey(content)).dy,
        tester.getTopLeft(find.byKey(field)).dy + 12,
      );
      expect(find.byKey(last).hitTestable(), findsNothing);
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -170),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(last).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
