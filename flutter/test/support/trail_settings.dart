import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

List<Widget> _rows(WidgetTester t) {
  final list = t.widget<ListView>(
    find.ancestor(
      of: find.byKey(const Key('trail-settings-cadence'), skipOffstage: false),
      matching: find.byType(ListView),
    ),
  );
  return (list.childrenDelegate as SliverChildListDelegate).children;
}

/// Раскрывает все семьи в настройках тропы и отдаёт строки игр. Строк бывают сотни, а на экране
/// построены только видимые, поэтому берётся сам список, а не найденное на экране.
Future<List<CheckboxListTile>> trailSettingsGames(WidgetTester t) async {
  final families = [
    for (final row in _rows(t).whereType<ListTile>()) row.key! as ValueKey<String>,
  ];
  for (final key in families) {
    final row = _rows(t).whereType<ListTile>().singleWhere((row) => row.key == key);
    final open = ((row.trailing! as Row).children.last as Icon).icon == Icons.expand_less;
    if (open) continue;
    row.onTap!();
    await t.pumpAndSettle();
  }
  return _rows(t).whereType<CheckboxListTile>().toList();
}

/// Адреса игр, у которых в настройках тропы есть своя строка.
Future<Set<String>> trailSettingsRoutes(WidgetTester t) async => {
  for (final row in await trailSettingsGames(t))
    (row.key! as ValueKey<String>).value.substring('trail-settings-game-'.length),
};

Future<void> setTrailGame(WidgetTester t, String route, bool on) async {
  final row = (await trailSettingsGames(t)).singleWhere(
    (row) => row.key == ValueKey('trail-settings-game-$route'),
  );
  if (row.value == on) return;
  row.onChanged!(on);
  await t.pumpAndSettle();
}
