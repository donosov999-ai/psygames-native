import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/hub_mode_picker.dart';
import 'package:psygames_flutter/shell/l10n.dart';

/// Решение Дениса 01.01.2027: в «Судоку с условиями» 129 режимов, и найти нужный было нечем.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => L.load('ru'));

  List<HubModeOption> modes(int count) => [
    for (var i = 1; i <= count; i++)
      (
        route: '/games/sudoku?mode=world-rule-$i',
        name: i == 7 ? 'Стрелки' : 'Правило $i',
        description: '',
        art: null,
        icon: Icons.grid_on,
        level: i,
        levelKey: null,
      ),
  ];

  final search = find.byKey(const ValueKey('hub-mode-search'));
  final rows = find.byWidgetPredicate(
    (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('hub-mode-/'),
  );

  Future<void> mount(WidgetTester t, int count, {double width = 390, double scale = 1}) async {
    t.view.physicalSize = Size(width, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: HubModePicker(
        title: 'Семья',
        options: modes(count),
        initialRoute: modes(count).first.route,
        tabAccent: Colors.amber,
        aliases: const {'/games/sudoku?mode=world-rule-9': ['девятка']},
      ),
    ));
    await t.pumpAndSettle();
  }

  testWidgets('поиск стоит над длинным списком и не мешает короткому', (t) async {
    await mount(t, 12);
    expect(search, findsNothing);
    await mount(t, 13);
    expect(search.hitTestable(), findsOneWidget);
  });

  testWidgets('ищет по имени и по второму имени, выбор переживает очистку', (t) async {
    await mount(t, 129);
    await t.enterText(search, 'стрел');
    await t.pumpAndSettle();
    expect(rows, findsOneWidget);
    await t.tap(rows);
    await t.pumpAndSettle();
    await t.enterText(search, 'девятка');
    await t.pumpAndSettle();
    expect(find.text('Правило 9'), findsOneWidget);
    expect(rows, findsOneWidget);
    await t.enterText(search, 'нет такого');
    await t.pumpAndSettle();
    expect(rows, findsNothing);
    expect(find.text(L.t('catalogNothing')), findsOneWidget);
    await t.enterText(search, '');
    await t.pumpAndSettle();
    expect(rows, findsNWidgets(129));
    expect(
      t.widget<ListTile>(find.byKey(const ValueKey('hub-mode-/games/sudoku?mode=world-rule-7'))).selected,
      isTrue,
    );
  });

  testWidgets('узкий экран и крупный шрифт: ничего не вылезает', (t) async {
    await mount(t, 40, width: 320, scale: 2);
    await t.enterText(search, 'правило');
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
