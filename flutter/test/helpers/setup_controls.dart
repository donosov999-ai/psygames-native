import 'package:flutter_test/flutter_test.dart';

/// Exercise setup controls through the same scrollable home as a player.
Future<void> tapSetupControl(WidgetTester tester, Finder control) async {
  await tester.ensureVisible(control);
  await tester.pump();
  expect(control.hitTestable(), findsOneWidget);
  await tester.tap(control);
}
