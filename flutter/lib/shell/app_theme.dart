import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'shared_state.dart';
import 'app_look.dart';
import 'design_template.dart';
import 'crystal_palette.dart';
import 'victory_style.dart';

/// Тема Classic — одна на приложение и на игры, ещё не перенесённые на «Аврору»
/// ([AuroraGameScope]). Две копии разошлись бы при первой правке.
ThemeData classicShellTheme(Brightness brightness) => ThemeData(
  colorSchemeSeed: const Color(0xFF7F7FD5),
  brightness: brightness,
  useMaterial3: true,
);

/// Classic is unchanged. Aurora reuses the equipped/profile accent, not a new
/// universal orange that would erase the identity of the selected profile.
ThemeData appShellTheme(
  SharedState state, {
  Brightness brightness = Brightness.light,
  UiTemplate? templateOverride,
  CrystalPalette? crystalOverride,
}) {
  final template =
      templateOverride ?? parseUiTemplate(state.get(uiTemplateKey));
  var base = classicShellTheme(brightness).copyWith(
    extensions: [VictoryStyle(playful: state.activeProfile == 'kids')],
  );
  if (template == UiTemplate.aurora) {
    base = base.copyWith(
      colorScheme: base.colorScheme.copyWith(primary: AppLook.accentOf(state)),
    );
  }
  final themed = applyUiTemplate(base, template);
  if (template != UiTemplate.aurora) return themed;
  final crystal = crystalOverride ?? CrystalPalette.read(state);
  return themed.copyWith(
    scaffoldBackgroundColor:
        crystal.tabBackground(brightness == Brightness.dark) ??
        themed.scaffoldBackgroundColor,
    extensions: [...themed.extensions.values, crystal],
  );
}

/// Shared with the WebView; an explicit choice always wins over the profile.
ThemeMode appThemeMode(SharedState state) {
  switch (state.get('psygames_theme_override')) {
    case 'light':
      return ThemeMode.light;
    case 'dark':
      return ThemeMode.dark;
    case 'system':
      return ThemeMode.system;
    default:
      return const {
            'execs',
            'drivers',
            'chess',
            'odv999',
            'whatsnew',
          }.contains(state.activeProfile)
          ? ThemeMode.dark
          : ThemeMode.light;
  }
}

/// Default for screens without an AppBar. A scoped route can use the same
/// wrapper with its own brightness; popping it exposes the app default again.
class AppStatusBarStyle extends StatelessWidget {
  const AppStatusBarStyle({super.key, required this.child, this.brightness});

  final Widget child;
  final Brightness? brightness;

  @override
  Widget build(BuildContext context) {
    final mode = brightness ?? Theme.of(context).brightness;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarBrightness: mode,
        statusBarIconBrightness:
            mode == Brightness.dark ? Brightness.light : Brightness.dark,
      ),
      child: child,
    );
  }
}
