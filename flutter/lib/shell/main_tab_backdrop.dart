import 'package:flutter/material.dart';

import 'asset_json.dart';
import 'chrome_art.dart';
import 'home_inputs.dart' show auroraCosmetics;
import 'shared_state.dart';
import 'web_theme.dart';

/// The main Flutter tabs get one profile backdrop. Individual screens may
/// draw cards or scenes, but must not paint an opaque page over this surface.
class MainTabBackdrop extends StatefulWidget {
  const MainTabBackdrop({
    super.key,
    required this.state,
    this.origin,
    required this.child,
  });

  final SharedState state;
  final String? origin;
  final Widget child;

  static Color surfaceOf(BuildContext context, {Color? fallback}) =>
      context.dependOnInheritedWidgetOfExactType<_MainTabSurface>()?.enabled ==
          true
      ? Colors.transparent
      : fallback ?? WebTheme.of(context).background;

  @override
  State<MainTabBackdrop> createState() => _MainTabBackdropState();
}

class _MainTabBackdropState extends State<MainTabBackdrop> {
  static Map<String, Object?>? _cachedInputs;
  late final Future<Map<String, Object?>> _inputs = _loadInputs();

  static Future<Map<String, Object?>> _loadInputs() async =>
      _cachedInputs ??= await loadJsonAsset('assets/home_inputs.json');

  @override
  Widget build(BuildContext context) {
    final base = WebTheme.of(context).background;
    final aurora = ChromeArt.aurora(context);
    return ListenableBuilder(
      listenable: widget.state,
      child: _MainTabSurface(
        key: const ValueKey('main-tab-content'),
        enabled: aurora,
        child: widget.child,
      ),
      builder: (context, content) => FutureBuilder(
        future: aurora ? _inputs : null,
        builder: (context, snapshot) {
          final cosmetics = auroraCosmetics(
            widget.state,
            snapshot.data ?? _cachedInputs ?? const {},
          );
          final photo = cosmetics.background;
          final origin = widget.origin;
          return ColoredBox(
            key: const ValueKey('main-tab-backdrop'),
            color: base,
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                if (aurora && photo != null && origin != null) ...[
                  Positioned.fill(
                    child: Image.network(
                      Uri.parse(origin).resolve(photo).toString(),
                      key: const ValueKey('main-tab-purchased-bg'),
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0, .45, 1],
                            colors: [
                              base.withValues(alpha: .35),
                              base.withValues(alpha: .6),
                              base.withValues(alpha: .85),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
                if (aurora && cosmetics.accent)
                  Positioned(
                    key: const ValueKey('main-tab-accent-tint'),
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 260,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Theme.of(context).colorScheme.primary
                                  .withValues(alpha: .3),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                content!,
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MainTabSurface extends InheritedWidget {
  const _MainTabSurface({
    super.key,
    required this.enabled,
    required super.child,
  });
  final bool enabled;

  @override
  bool updateShouldNotify(_MainTabSurface oldWidget) =>
      enabled != oldWidget.enabled;
}
