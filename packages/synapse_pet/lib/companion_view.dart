// Shared companion layout. Apps supply facts and callbacks; no app-owned copy.
// The existing controller owns speech/poses. Consumers own facts, persistence,
// progression, economy, navigation and localized copy. No fabricated care state.
import 'dart:async';

import 'package:flutter/material.dart';
import 'synapse_pet.dart';

/// A progress snapshot supplied by the application's acknowledged result store.
/// sourceId describes provenance for the adapter's tests, not an invented level.
class SynapseCompanionProgress {
  const SynapseCompanionProgress({
    required this.title,
    required this.detail,
    required this.sourceId,
    required this.completed,
    required this.target,
  });
  final String title, detail, sourceId;
  final int completed, target;
  double? get fraction => target > 0 && completed >= 0 && sourceId.isNotEmpty
      ? (completed / target).clamp(0.0, 1.0)
      : null;
}

/// Optional actions reflect real app capabilities; unsupported actions are omitted.
/// Any cost/limitation is explicit in caption and enforced by the consumer callback.
class SynapseCompanionAction {
  const SynapseCompanionAction({
    required this.id,
    required this.label,
    required this.icon,
    this.perform,
    this.caption,
  });
  final String id, label;
  final IconData icon;
  final FutureOr<void> Function()? perform;
  final String? caption;
}

/// PsyGames-style content, themed by its host. The host retains its route/back bar.
/// This component deliberately has no store, advisor fork, timers, token provider,
/// game result generator, unlock thresholds or app-specific lesson navigation.
class SynapseCompanionView extends StatefulWidget {
  const SynapseCompanionView({
    super.key,
    required this.controller,
    required this.name,
    required this.careHeading,
    required this.actionErrorText,
    this.actions = const [],
    this.progress,
    this.description,
    this.statusText,
    this.onRenameRequested,
    this.renameLabel,
    this.footer,
    this.compact = false,
    this.onPetTap,
    this.petTapLabel,
    this.assetsDir = 'assets/synapse',
    this.assetsPackage = 'synapse_pet',
    this.animationBuilder,
  });
  final SynapseController controller;
  final String name, careHeading, actionErrorText;
  final List<SynapseCompanionAction> actions;
  final SynapseCompanionProgress? progress;
  final String? description, statusText, renameLabel;
  final FutureOr<void> Function()? onRenameRequested;
  final Widget? footer;

  /// Кнопки ухода одним рядом прямо под котом, как в PsyGames; подсказка — под ними.
  /// При крупном системном шрифте ряд сам становится 2×2.
  final bool compact;

  /// Нажатие на самого кота; [petTapLabel] — для чтения с экрана.
  final VoidCallback? onPetTap;
  final String? petTapLabel;
  final String assetsDir;
  final String? assetsPackage;
  final Widget Function(BuildContext, String, VoidCallback)? animationBuilder;

  @override
  State<SynapseCompanionView> createState() => _SynapseCompanionViewState();
}

class _SynapseCompanionViewState extends State<SynapseCompanionView> {
  String? _busy, _error;

  Future<void> _perform(String id, FutureOr<void> Function() callback) async {
    if (_busy != null) return;
    setState(() {
      _busy = id;
      _error = null;
    });
    try {
      await Future<void>.sync(callback);
    } catch (_) {
      if (mounted) setState(() => _error = widget.actionErrorText);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Widget _pet(double size) {
    final pet = SynapsePet(
      controller: widget.controller,
      size: size,
      assetsDir: widget.assetsDir,
      assetsPackage: widget.assetsPackage,
      animationBuilder: widget.animationBuilder,
    );
    if (widget.onPetTap == null) return pet;
    return Semantics(
      button: true,
      label: widget.petTapLabel,
      child: GestureDetector(
        key: const Key('synapse-companion-pet'),
        behavior: HitTestBehavior.opaque,
        onTap: widget.onPetTap,
        child: pet,
      ),
    );
  }

  Widget _compactActions(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          const gap = 6.0;
          final columns = MediaQuery.textScalerOf(context).scale(1) > 1.25 ? 2 : 4;
          final width = (box.maxWidth - (columns - 1) * gap) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final action in widget.actions)
                SizedBox(
                  width: width,
                  child: FilledButton.tonal(
                    key: Key('synapse-companion-action-${action.id}'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                      minimumSize: const Size(48, 68),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: _busy == null && action.perform != null
                        ? () => _perform(action.id, action.perform!)
                        : null,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(action.icon, size: 24),
                        const SizedBox(height: 4),
                        // Длинное слово («Streicheln») ужимаем, а не рвём посередине.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(action.label, maxLines: 1, style: const TextStyle(fontSize: 13)),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, bounds) {
          final width = bounds.maxWidth.clamp(0.0, 520.0);
          final portrait = (width * .56).clamp(150.0, 240.0);
          return SingleChildScrollView(
            key: const Key('synapse-companion-scroll'),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.center,
                        children: [
                          Text(
                            widget.name,
                            key: const Key('synapse-companion-name'),
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (widget.onRenameRequested != null &&
                              widget.renameLabel != null)
                            IconButton(
                              key: const Key('synapse-companion-rename'),
                              tooltip: widget.renameLabel,
                              onPressed: _busy == null
                                  ? () => _perform(
                                        'rename',
                                        widget.onRenameRequested!,
                                      )
                                  : null,
                              icon: const Icon(Icons.edit_outlined, size: 20),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Center(child: _pet(portrait)),
                    if (widget.compact && widget.actions.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _compactActions(context),
                    ],
                    if (widget.description != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        widget.description!,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                    if (widget.progress case final progress?) ...[
                      const SizedBox(height: 24),
                      Text(
                        progress.title,
                        key: const Key('synapse-companion-progress-title'),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleLarge,
                      ),
                      if (progress.fraction case final fraction?) ...[
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            key: const Key('synapse-companion-progress'),
                            value: fraction,
                            minHeight: 6,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Text(
                        progress.detail,
                        key: const Key('synapse-companion-progress-detail'),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                    if (widget.statusText != null) ...[
                      const SizedBox(height: 16),
                      Text(widget.statusText!, textAlign: TextAlign.center),
                    ],
                    if (!widget.compact && widget.actions.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      Text(
                        widget.careHeading,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      LayoutBuilder(
                        builder: (context, actionsBounds) {
                          // Larger accessibility text needs wider cards, not
                          // words split across narrow two-column buttons.
                          final textScale =
                              MediaQuery.textScalerOf(context).scale(14) / 14;
                          final minCardWidth = 132 * textScale.clamp(1.0, 4.0);
                          final columns = ((actionsBounds.maxWidth + 10) /
                                  (minCardWidth + 10))
                              .floor()
                              .clamp(1, 3);
                          final actionWidth =
                              (actionsBounds.maxWidth - (columns - 1) * 10) /
                                  columns;
                          return Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              for (final action in widget.actions)
                                SizedBox(
                                  width: actionWidth,
                                  child: FilledButton.tonal(
                                    key: Key(
                                      'synapse-companion-action-${action.id}',
                                    ),
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.all(12),
                                      minimumSize: const Size(48, 88),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                    ),
                                    onPressed:
                                        _busy == null && action.perform != null
                                            ? () => _perform(
                                                  action.id,
                                                  action.perform!,
                                                )
                                            : null,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (_busy == action.id)
                                          const SizedBox(
                                            width: 24,
                                            height: 24,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        else
                                          Icon(action.icon, size: 26),
                                        const SizedBox(height: 6),
                                        Text(
                                          action.label,
                                          textAlign: TextAlign.center,
                                        ),
                                        if (action.caption != null) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            action.caption!,
                                            textAlign: TextAlign.center,
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _error!,
                          key: const Key('synapse-companion-action-error'),
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    ],
                    if (widget.footer != null) ...[
                      const SizedBox(height: 24),
                      widget.footer!,
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
