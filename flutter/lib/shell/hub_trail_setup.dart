import 'package:flutter/material.dart';

import 'game_shell.dart';
import 'l10n.dart';
import 'level_map.dart';
import 'trail_step_preview.dart';

/// The numbered start screen for mixed-game trails. The shell deliberately
/// displays no game names, modes, source levels or task labels.
class HubTrailSetup extends StatefulWidget {
  const HubTrailSetup({
    super.key,
    required this.title,
    required this.startKey,
    required this.last,
    required this.current,
    required this.stars,
    required this.onStart,
    this.previewAt,
    this.busy = false,
    this.allowReplay = true,
    this.canReplayAt,
    this.onTrailSettings,
    this.skipAction,
    this.settings,
    this.status,
  });

  final String title;
  final Key startKey;
  final int last;
  final int? current;
  final Map<int, int> stars;
  final ValueChanged<int> onStart;
  final TrailStepPreview? Function(int number)? previewAt;
  final bool busy;
  final bool allowReplay;
  final bool Function(int)? canReplayAt;
  final VoidCallback? onTrailSettings;
  final VoidCallback? skipAction;
  final Widget? settings;
  final Widget? status;

  @override
  State<HubTrailSetup> createState() => _HubTrailSetupState();
}

class _HubTrailSetupState extends State<HubTrailSetup> {
  int? _picked;

  @override
  void didUpdateWidget(HubTrailSetup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.current != widget.current || oldWidget.last != widget.last) {
      _picked = null;
    }
  }

  bool _unlocked(int step) =>
      step == widget.current || (widget.stars[step] ?? 0) > 0;

  bool _selectable(int step) =>
      step == widget.current ||
      (widget.allowReplay && (widget.canReplayAt?.call(step) ?? true));

  @override
  Widget build(BuildContext context) {
    final picked = _picked;
    final selected = picked != null && _unlocked(picked) && _selectable(picked)
        ? picked
        : widget.current;
    final preview = selected == null ? null : widget.previewAt?.call(selected);
    return GameShell(
      title: widget.title,
      allowPause: false,
      levelMap: false,
      auroraTransparentField: true,
      hud: [
        if (selected != null)
          HudItem(
            label: L.t('level'),
            value: '$selected',
            icon: Icons.trending_up,
          ),
      ],
      hudTrailing: widget.onTrailSettings == null
          ? null
          : IconButton(
              key: const Key('hub-trail-settings'),
              tooltip: L.t('settings'),
              icon: const Icon(Icons.settings_outlined),
              onPressed: widget.busy ? null : widget.onTrailSettings,
            ),
      startAction: selected == null
          ? null
          : GameStartAction(
              key: widget.startKey,
              onTap: widget.busy
                  ? null
                  : () {
                      if (_picked != null) setState(() => _picked = null);
                      widget.onStart(selected);
                    },
            ),
      field: (_, height) => SizedBox(
        height: height,
        child: SingleChildScrollView(
          key: const Key('hub-trail-setup'),
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.last > 0) ...[
                if (preview != null) ...[
                  TrailStepPreviewCard(
                    key: const Key('hub-trail-preview'),
                    preview: preview,
                  ),
                  const SizedBox(height: 18),
                ],
                LevelSetupTrail(
                  current: selected ?? widget.last,
                  best: widget.current ?? widget.last,
                  last: widget.last,
                  stars: widget.stars,
                  isUnlocked: _unlocked,
                  canSelect: _selectable,
                  allowPickCurrent: selected == null,
                  readOnly: widget.busy || !widget.allowReplay,
                  onPick: (step) => setState(() => _picked = step),
                ),
                if (widget.current == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(L.t('outcomeAllLevelsComplete')),
                  ),
                if (widget.skipAction != null && widget.current != null) ...[
                  const SizedBox(height: 18),
                  OutlinedButton.icon(
                    key: const Key('hub-trail-skip'),
                    onPressed: widget.busy ? null : widget.skipAction,
                    icon: const Icon(Icons.skip_next),
                    label: Text(L.t('skip')),
                  ),
                ],
              ],
              ?widget.status,
              if (widget.settings case final settings?) ...[
                const SizedBox(height: 18),
                settings,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
