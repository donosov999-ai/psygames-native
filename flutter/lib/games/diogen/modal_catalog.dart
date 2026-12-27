import '../../shell/l10n.dart';

part 'modal_catalog.g.dart';

final diogenModeByRoute = Map<String, DiogenMode>.unmodifiable({
  for (final mode in diogenModalModes) mode.route: mode,
});

/// Runtime metadata for modes that belong to a parent card.
class DiogenMode {
  const DiogenMode(
    this.id,
    this.route,
    this.parent,
    this.icon,
    this.nameKey,
    this.ruleKey,
    this.hintKey,
  );

  final String id, route, parent, icon, nameKey, ruleKey;
  final String? hintKey;

  String get rule => L.t(ruleKey);
}
