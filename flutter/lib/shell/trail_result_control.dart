import 'package:flutter/widgets.dart';

/// The trail, not the guest game, owns Next/Retry for its ranked stages.
/// The guest still renders and reports its normal result screen.
class TrailResultControl extends InheritedWidget {
  const TrailResultControl({
    super.key,
    required this.primary,
    required this.skip,
    required super.child,
  });

  /// Null until the guest has actually submitted its result. Provisional
  /// board confirmation buttons still belong to the guest.
  final VoidCallback? Function() primary;

  /// Optional skip action for adaptive trails. Null when the trail does not
  /// support skipping the current task.
  final VoidCallback? Function() skip;

  static VoidCallback? primaryOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<TrailResultControl>()?.primary();

  static VoidCallback? skipOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<TrailResultControl>()?.skip();

  @override
  bool updateShouldNotify(TrailResultControl oldWidget) =>
      primary != oldWidget.primary || skip != oldWidget.skip;
}
