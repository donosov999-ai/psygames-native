import 'package:psygames_flutter/games/sudoku/hub_families.dart';

/// Карточка хаба «Судоку», в которой лежит игра: её адрес — первая игра карточки.
String sudokuHubCard(String route) {
  for (final sections in sudokuHubSections.values) {
    if (sections.any((section) => section.routes.contains(route))) {
      return sections.first.routes.first;
    }
  }
  throw ArgumentError('$route нет в хабе «Судоку»');
}
