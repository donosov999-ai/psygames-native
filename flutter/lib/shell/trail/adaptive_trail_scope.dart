import 'package:flutter/widgets.dart';

import 'adaptive_trail_controller.dart';

/// Даёт гостевым экранам тропы доступ к адаптивному контроллеру,
/// чтобы они могут выбрать реальный уровень на основе освоенности.
class AdaptiveTrailScope extends InheritedWidget {
  const AdaptiveTrailScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final AdaptiveTrailController controller;

  static AdaptiveTrailController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AdaptiveTrailScope>()?.controller;

  static AdaptiveTrailController of(BuildContext context) {
    final scope = maybeOf(context);
    assert(scope != null, 'No AdaptiveTrailScope in context');
    return scope!;
  }

  @override
  bool updateShouldNotify(AdaptiveTrailScope oldWidget) =>
      controller != oldWidget.controller;
}
