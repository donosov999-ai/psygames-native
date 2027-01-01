import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/attention_controls.dart';
import 'package:psygames_flutter/shell/attention_presentation.dart';

void main() {
  test('all nine attention illustrations ship as bundled PNGs', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const ids = [
      'ink-tiles',
      'arrow-tokens',
      'target-stream',
      'go-stop',
      'sorting-cards',
      'target-windows',
      'risk-balloon',
      'deck-backs',
      'ivory-die',
    ];
    for (final id in ids) {
      final data = await rootBundle.load('assets/attention_studio/$id.png');
      expect(data.getUint32(0), 0x89504e47, reason: id);
      expect(data.getUint32(16), greaterThan(100), reason: id);
      expect(data.getUint32(20), greaterThan(100), reason: id);
    }
  });

  testWidgets('attention canvas keeps the full hit region', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(312, 730);
    addTearDown(tester.view.reset);
    var hits = 0;
    const signal = Key('signal');
    final gesture = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => hits++,
      child: const SizedBox.expand(
        child: Center(child: SizedBox(key: signal, width: 40, height: 40)),
      ),
    );
    Future<void> show(Widget child) =>
        tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
    await show(gesture);
    final before = tester.getRect(find.byKey(signal));
    await show(AttentionPlayfield(child: gesture));
    expect(tester.getRect(find.byKey(signal)), before);
    await tester.tapAt(const Offset(3, 100));
    await tester.tapAt(const Offset(150, 370));
    expect(hits, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty, single-row and elevated actions share a fixed dock', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(312, 680);
    addTearDown(tester.view.reset);
    const answer = Key('answer');
    const upper = Key('upper');
    const dock = Key('attention-response-dock');
    const surface = Key('attention-playfield-surface');
    var taps = 0;
    Widget action(Key key) =>
        AttentionAction(buttonKey: key, onPressed: () => taps++);
    Future<void> show(Widget? toolbar) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AttentionRoundBody(
            field: const AttentionPlayfield(child: SizedBox.expand()),
            toolbar: toolbar,
          ),
        ),
      ),
    );

    await show(null);
    final fieldRect = tester.getRect(find.byKey(surface));
    final dockRect = tester.getRect(find.byKey(dock));
    await show(AttentionActionRow(children: [action(answer)]));
    final rowRect = tester.getRect(find.byKey(answer));
    expect(rowRect.height, 64);
    expect(rowRect.bottom, dockRect.bottom - 12);
    await show(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AttentionActionRow(children: [action(upper)]),
          AttentionActionRow(children: [action(answer)]),
        ],
      ),
    );
    expect(tester.getRect(find.byKey(surface)), fieldRect);
    expect(tester.getRect(find.byKey(dock)), dockRect);
    expect(tester.getRect(find.byKey(answer)), rowRect);
    expect(fieldRect.contains(tester.getCenter(find.byKey(upper))), isTrue);
    await tester.tap(find.byKey(upper));
    await tester.tap(find.byKey(answer));
    expect(taps, 2);
    expect(tester.takeException(), isNull);
  });
}
