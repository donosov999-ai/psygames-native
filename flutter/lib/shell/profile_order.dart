import 'profile_order_data.dart';

/// Recommendations only. Never used to hide games or as a progress key.
abstract final class ProfileOrder {
  static final retired = Set<String>.unmodifiable(
    (profileOrderData['retired']! as List<Object>).cast<String>(),
  );
  static String active(String id) =>
      retired.contains(id) ? profileOrderData['fallback']! as String : id;

  static Map<String, Object>? _rules(String profile) =>
      (profileOrderData['profiles']! as Map<String, Object>)[profile]
          as Map<String, Object>?;

  static List<String> hubs(String profile) =>
      (_rules(profile)?['hubs'] as List<Object>?)?.cast<String>() ?? const [];

  static List<String> games(String profile, String hub) =>
      ((_rules(profile)?['games'] as Map<String, Object>?)?[hub]
              as List<Object>?)
          ?.cast<String>() ??
      const [];

  static List<T> first<T>(List<T> items, List<String> pins, String Function(T) id) {
    if (pins.isEmpty) return items;
    final ranks = {for (final route in pins) route: <T>[]};
    final rest = <T>[];
    for (final item in items) {
      (ranks[id(item)] ?? rest).add(item);
    }
    return [...ranks.values.expand((items) => items), ...rest];
  }
}
