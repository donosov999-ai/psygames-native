import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'crystal_palette.dart';
import 'design_template.dart';
import 'gem_palette_material.dart';
import 'gem_palette_presets.dart';
import 'l10n.dart';
import 'main_tab_backdrop.dart';
import 'native_tabs.dart';
import 'shared_state.dart';
import 'tab_chrome.dart';

const crystalPresetKeys = <String>[
  'gemDiamond',
  'gemBlackDiamond',
  'gemPinkDiamond',
  'gemSapphire',
  'cosName_accent_emerald',
  'gemRuby',
  'gemAmethyst',
  'gemPaletteHue',
  'gemPaletteLightness',
  'gemPaletteSaturation',
  'gemPaletteBackground',
  'gemPaletteGlow',
];

class CrystalSettingsScreen extends StatefulWidget {
  const CrystalSettingsScreen({
    super.key,
    required this.state,
    this.origin,
    this.backgroundOnly = false,
  });
  final SharedState state;
  final String? origin;
  final bool backgroundOnly;
  @override
  State<CrystalSettingsScreen> createState() => _CrystalSettingsScreenState();
}

class _CrystalSettingsScreenState extends State<CrystalSettingsScreen> {
  late CrystalPalette _draft;
  late final String _profileId;
  bool _saving = false, _ready = false;
  @override
  void initState() {
    super.initState();
    _profileId = widget.state.activeProfile;
    _draft = CrystalPalette.read(widget.state);
    GemPaletteEngine.initialize().then((_) {
      if (mounted) setState(() => _ready = GemPaletteEngine.available);
    });
  }

  void _number({
    double? hue,
    double? saturation,
    double? lightness,
    double? glow,
  }) {
    final p = _draft.recipe;
    setState(
      () => _draft = _draft.copyWith(
        recipe: GemPalettePreset(
          id: 'custom',
          label: '',
          stone: '',
          hue: hue ?? p.hue,
          saturation: saturation ?? p.saturation,
          lightness: lightness ?? p.lightness,
          backgroundHue: p.backgroundHue,
          glow: glow ?? p.glow,
        ),
      ),
    );
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await _draft.save(widget.state, profileId: _profileId);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(L.t('gemPaletteSaveError'))));
      }
    }
  }

  Widget _preview(BuildContext context) => Theme(
    data: appShellTheme(
      widget.state,
      brightness: Theme.of(context).brightness,
      templateOverride: UiTemplate.aurora,
      crystalOverride: _draft,
    ),
    child: Builder(
      builder: (context) => RepaintBoundary(
        key: const ValueKey('crystal-shell-preview'),
        child: IgnorePointer(
          child: ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                removeBottom: true,
                child: MainTabBackdrop(
                  state: widget.state,
                  origin: widget.origin,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AuroraTabHeader(
                        route: '/games',
                        title: L.t('tabGames'),
                        pet: const Icon(Icons.pets_outlined),
                        onOpen: (_) {},
                      ),
                      const SizedBox(height: 64),
                      NativeTabBar(
                        active: '/games',
                        onTap: (_) {},
                        accent: Theme.of(context).colorScheme.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _backgroundChoice() {
    final hue = _draft.tabBackgroundHue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(L.t('gemPaletteBackground')),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            ChoiceChip(
              key: const ValueKey('crystal-background-profile'),
              label: Text(L.t('theme_profile')),
              selected: hue == null,
              onSelected: (on) {
                if (on) {
                  setState(
                    () => _draft = _draft.copyWith(resetTabBackground: true),
                  );
                }
              },
            ),
            ChoiceChip(
              key: const ValueKey('crystal-background-custom'),
              label: Text(L.t('gemPaletteCustom')),
              selected: hue != null,
              onSelected: (on) {
                if (on) {
                  setState(
                    () => _draft = _draft.copyWith(
                      tabBackgroundHue: hue ?? _draft.recipe.backgroundHue,
                    ),
                  );
                }
              },
            ),
          ],
        ),
        Slider(
          key: const ValueKey('gemPaletteBackground'),
          value: hue ?? _draft.recipe.backgroundHue,
          label: L.t('gemPaletteBackground'),
          min: 0,
          max: 360,
          onChanged: _saving
              ? null
              : (v) => setState(
                  () => _draft = _draft.copyWith(
                    tabBackgroundHue: v.roundToDouble(),
                  ),
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _draft.recipe;
    Widget control(
      String key,
      double value,
      double min,
      double max,
      ValueChanged<double> change,
    ) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${L.t(key)}: ${value.toStringAsFixed(2)}'),
        Slider(
          key: ValueKey(key),
          label: L.t(key),
          value: value,
          min: min,
          max: max,
          onChanged: _ready ? change : null,
        ),
      ],
    );
    final options = [...CrystalPalette.selectableProfiles, ...extraGemPresets];
    final value = options.any((v) => v.id == p.id) ? p.id : 'custom';
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.backgroundOnly
              ? L.t('gemPaletteBackground')
              : L.t('gemPaletteTitle'),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!widget.backgroundOnly) ...[
                    SwitchListTile(
                      key: const ValueKey('crystal-enabled'),
                      title: Text(L.t('gemPaletteEnabled')),
                      subtitle: Text(L.t('gemPaletteHint')),
                      value: _draft.enabled,
                      onChanged: (_ready || _draft.enabled)
                          ? (v) => setState(
                              () => _draft = _draft.copyWith(enabled: v),
                            )
                          : null,
                    ),
                    if (!_ready) Text(L.t('gemPaletteUnavailable')),
                    DropdownButton<String>(
                      key: const ValueKey('crystal-preset'),
                      itemHeight:
                          MediaQuery.textScalerOf(context).scale(24) * 2 + 16,
                      isExpanded: true,
                      value: value,
                      items: [
                        DropdownMenuItem(
                          value: 'custom',
                          child: Text(L.t('gemPaletteCustom')),
                        ),
                        for (final option in options)
                          DropdownMenuItem(
                            value: option.id,
                            child: Text(
                              option.profileId != null
                                  ? L.t('profileName_${option.profileId}')
                                  : L.t(
                                      crystalPresetKeys[extraGemPresets.indexOf(
                                        option,
                                      )],
                                    ),
                              maxLines: 2,
                            ),
                          ),
                      ],
                      onChanged: _ready
                          ? (id) {
                              if (id == 'custom') return;
                              setState(
                                () => _draft = _draft.copyWith(
                                  recipe: options.firstWhere((p) => p.id == id),
                                ),
                              );
                            }
                          : null,
                    ),
                    const SizedBox(height: 12),
                  ],
                  _preview(context),
                  const SizedBox(height: 12),
                  _backgroundChoice(),
                  if (!widget.backgroundOnly) ...[
                    control(
                      'gemPaletteHue',
                      p.hue,
                      0,
                      360,
                      (v) => _number(hue: v),
                    ),
                    control(
                      'gemPaletteLightness',
                      p.lightness,
                      -1,
                      1,
                      (v) => _number(lightness: v),
                    ),
                    control(
                      'gemPaletteSaturation',
                      p.saturation,
                      0,
                      1.3,
                      (v) => _number(saturation: v),
                    ),
                    control(
                      'gemPaletteGlow',
                      p.glow,
                      0,
                      1,
                      (v) => _number(glow: v),
                    ),
                    TextButton(
                      onPressed: () => setState(
                        () => _draft = _draft.copyWith(
                          recipe: CrystalPalette.profile(_profileId),
                        ),
                      ),
                      child: Text(L.t('theme_profile')),
                    ),
                  ],
                  FilledButton(
                    key: const ValueKey('crystal-save'),
                    onPressed:
                        _saving ||
                            (!widget.backgroundOnly &&
                                _draft.enabled &&
                                !_ready)
                        ? null
                        : _save,
                    child: Text(L.t('apply')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
