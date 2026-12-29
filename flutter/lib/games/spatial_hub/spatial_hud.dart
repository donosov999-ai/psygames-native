import 'package:flutter/material.dart';

import '../../shell/game_hud.dart';
import '../../shell/l10n.dart';

/// The shell places the level under the header and adapts it to trail steps.
HudItem spatialLevelHud(int index, int total) => HudItem(
  key: const ValueKey('spatial-hud-level'),
  label: L.t('level'),
  value: '${index + 1}/$total',
  icon: Icons.stacked_bar_chart,
  meaning: HudMeaning.level,
);
