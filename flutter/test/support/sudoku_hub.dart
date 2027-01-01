import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/attention_trail/families.dart';
import 'package:psygames_flutter/games/chess_hub/families.dart';
import 'package:psygames_flutter/games/counting_hub/families.dart';
import 'package:psygames_flutter/games/search_hub/families.dart';
import 'package:psygames_flutter/games/sorting_hub/families.dart';
import 'package:psygames_flutter/games/span_hub/families.dart';
import 'package:psygames_flutter/games/spatial_hub/families.dart';
import 'package:psygames_flutter/games/sudoku/hub_families.dart';
import 'package:psygames_flutter/games/words_hub/families.dart';
import 'package:psygames_flutter/shell/hub_family.dart';
import 'package:psygames_flutter/shell/hub_mode_picker.dart';

/// Семьи всех разделов, где карточка держит несколько игр.
final hubFamilies = <HubFamily>[
  for (final MapEntry(:key, :value) in sudokuHubSections.entries)
    HubFamily(key, value),
  ...spatialFamilies,
  ...sortingFamilies,
  ...wordsFamilies,
  ...searchFamilies,
  ...countingFamilies,
  ...attentionFamilies,
  ...spanFamilies,
  ...chessFamilies,
];

/// Адрес карточки раздела, внутри которой лежит игра: первая игра её семьи.
String hubCardOf(String route) =>
    hubFamilies
        .where((family) => family.routes.contains(route))
        .firstOrNull
        ?.routes
        .first ??
    route;

/// Сама карточка: на языке, где первой игры семьи нет, её держит следующая.
Finder hubCard(String route) {
  final family = hubFamilies
      .where((family) => family.routes.contains(route))
      .firstOrNull;
  final keys = {
    for (final game in family?.routes ?? [route]) ValueKey('hub-card-$game'),
  };
  return find.byWidgetPredicate((widget) => keys.contains(widget.key));
}

/// Карточка хаба «Судоку», в которой лежит игра: её адрес — первая игра карточки.
String sudokuHubCard(String route) {
  for (final sections in sudokuHubSections.values) {
    if (sections.any((section) => section.routes.contains(route))) {
      return sections.first.routes.first;
    }
  }
  throw ArgumentError('$route нет в хабе «Судоку»');
}

/// Доводит длинный список режимов до нужной строки, как это делает человек: открывает раздел
/// и листает. Строки достраиваются с прокруткой, поэтому дальней ещё нет на экране.
Future<void> showHubMode(WidgetTester t, String route) async {
  final mode = find.byKey(ValueKey('hub-mode-$route'));
  final list = find.byType(GameModeList);
  for (var i = 0; i < 80 && list.evaluate().isEmpty; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 8)));
    await t.pump(const Duration(milliseconds: 60));
  }
  if (mode.evaluate().isNotEmpty) return;
  for (final HubFamily(:sections) in hubFamilies) {
    final section = sections.indexWhere((section) => section.routes.contains(route));
    final chip = find.byKey(ValueKey('hub-mode-section-$section'));
    if (section < 0 || chip.evaluate().isEmpty) continue;
    await t.ensureVisible(chip);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(chip);
    await t.pump(const Duration(milliseconds: 300));
  }
  final scroll = find.ancestor(of: list, matching: find.byType(Scrollable)).first;
  for (var i = 0; i < 40 && mode.evaluate().isEmpty; i++) {
    await t.drag(scroll, const Offset(0, -900));
    await t.pump(const Duration(milliseconds: 300));
  }
}
