import 'dart:convert';

import 'package:flutter/material.dart';

import 'gem_palette_material.dart';
import 'gem_palette_presets.dart';
import 'profile_order.dart';
import 'shared_state.dart';

const crystalKeyPrefix = 'psygames_crystal_palette_v1_';
const crystalEnabledKey = '${crystalKeyPrefix}enabled';

/// Decorative appearance only. Never used for game stimuli, scores or access.
class CrystalPalette extends ThemeExtension<CrystalPalette> {
  const CrystalPalette({
    required this.enabled,
    required this.recipe,
    this.tabBackgroundHue,
  });
  final bool enabled;
  final GemPalettePreset recipe;

  /// A manually selected tab background survives crystal preset changes.
  /// Null keeps the previous profile/preset behaviour.
  final double? tabBackgroundHue;
  bool get effective => enabled && GemPaletteEngine.available;

  static GemPalettePreset profile(String id) => profileGemPresets.firstWhere(
    (p) => p.profileId == id,
    orElse: () => extraGemPresets.firstWhere((p) => p.id == 'sapphire'),
  );

  static Iterable<GemPalettePreset> get selectableProfiles =>
      profileGemPresets.where((p) => !ProfileOrder.retired.contains(p.profileId));

  static CrystalPalette read(SharedState state, {String? profileId}) {
    final id = profileId ?? state.activeProfile;
    final fallback = profile(id);
    final enabled = state.get(crystalEnabledKey) == '1';
    try {
      final raw = state.get('$crystalKeyPrefix$id');
      if (raw == null) {
        return CrystalPalette(enabled: enabled, recipe: fallback);
      }
      final data = jsonDecode(raw) as Map;
      final tabHue = data['tabBackgroundHue'];
      double number(String key, double initial, double lo, double hi) {
        final v = data[key];
        return v is num && v.isFinite ? v.toDouble().clamp(lo, hi) : initial;
      }

      return CrystalPalette(
        enabled: enabled,
        tabBackgroundHue: tabHue is num && tabHue.isFinite
            ? tabHue.toDouble().clamp(0, 360)
            : null,
        recipe: GemPalettePreset(
          id: data['id'] is String ? data['id'] as String : 'custom',
          label: '',
          stone: '',
          hue: number('hue', fallback.hue, 0, 360),
          saturation: number('saturation', fallback.saturation, 0, 1.3),
          lightness: number('lightness', fallback.lightness, -1, 1),
          backgroundHue: number(
            'backgroundHue',
            fallback.backgroundHue,
            0,
            360,
          ),
          glow: number('glow', fallback.glow, 0, 1),
        ),
      );
    } catch (_) {
      return CrystalPalette(enabled: false, recipe: fallback);
    }
  }

  String encode() => jsonEncode({
    'enabled': enabled,
    'id': recipe.id,
    'hue': recipe.hue,
    'saturation': recipe.saturation,
    'lightness': recipe.lightness,
    'backgroundHue': recipe.backgroundHue,
    if (tabBackgroundHue != null) 'tabBackgroundHue': tabBackgroundHue,
    'glow': recipe.glow,
  });

  Future<void> save(SharedState state, {String? profileId}) async {
    await state.set(
      '$crystalKeyPrefix${profileId ?? state.activeProfile}',
      encode(),
    );
    await state.set(crystalEnabledKey, enabled ? '1' : '0');
  }

  static CrystalPalette? of(BuildContext context) {
    final p = Theme.of(context).extension<CrystalPalette>();
    return p?.enabled == true && GemPaletteEngine.available ? p : null;
  }

  Color get foreground => gemForeground(
    hue: recipe.hue,
    saturation: recipe.saturation,
    lightness: recipe.lightness,
  );

  /// Shared decorative tones. They track the equipped stone and never replace
  /// semantic colours (stars, errors, time-of-day art, gameplay stimuli).
  Color chromeTone({required double lightness, required double strength}) =>
      HSLColor.fromAHSL(
        1,
        recipe.hue % 360,
        (recipe.saturation * strength).clamp(0.0, .78),
        lightness,
      ).toColor();

  /// Recolour only the furnished decoration, not its text or child widgets.
  /// Keep most of the source luminance, including dark facets and highlights.
  ColorFilter chromeSurface({bool emphasized = false}) {
    final tint = chromeTone(
      lightness: emphasized ? .69 : .76,
      strength: emphasized ? 2.0 : 1.45,
    );
    const luma = [.2126, .7152, .0722];
    return ColorFilter.matrix([
      for (final component in [tint.r, tint.g, tint.b]) ...[
        for (final weight in luma) weight * (.48 + component * .52),
        0,
        component * 13,
      ],
      0,
      0,
      0,
      1,
      0,
    ]);
  }

  Color? tabBackground(bool dark) {
    final hue = tabBackgroundHue ?? (effective ? recipe.backgroundHue : null);
    if (hue == null) return null;
    return HSVColor.fromAHSV(
      1,
      hue,
      dark ? .5 : .04,
      dark ? .09 : .98,
    ).toColor();
  }

  ImageProvider image(String asset, {double scale = 1}) =>
      GemPaletteImage(asset: asset, recipe: recipe, scale: scale);

  @override
  CrystalPalette copyWith({
    bool? enabled,
    GemPalettePreset? recipe,
    double? tabBackgroundHue,
    bool resetTabBackground = false,
  }) => CrystalPalette(
    enabled: enabled ?? this.enabled,
    recipe: recipe ?? this.recipe,
    tabBackgroundHue: resetTabBackground
        ? null
        : tabBackgroundHue ?? this.tabBackgroundHue,
  );
  @override
  CrystalPalette lerp(covariant CrystalPalette? other, double t) =>
      t < .5 ? this : other ?? this;
}
