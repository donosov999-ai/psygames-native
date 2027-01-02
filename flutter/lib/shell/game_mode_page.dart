import 'package:flutter/material.dart';

import 'aurora_scope.dart';
import 'game_rules.dart';
import 'level_ladder.dart';

/// Opens a registered mode while preserving the parent game's settings page.
/// The same route must be registered in HybridApp.native for direct launches.
Future<void> openGameMode(
  BuildContext context, {
  required String route,
  required WidgetBuilder builder,
}) async {
  final previousRoute = GameRules.currentRoute;
  final previousLadder = LevelLadder.current;
  GameRules.currentRoute = route;
  try {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        settings: RouteSettings(name: route),
        builder: (context) =>
            AuroraGameScope(route: route, child: builder(context)),
      ),
    );
  } finally {
    GameRules.currentRoute = previousRoute;
    if (previousLadder != null) await previousLadder.load();
  }
}
