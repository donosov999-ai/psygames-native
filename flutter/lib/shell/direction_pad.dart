import 'package:flutter/material.dart';

import 'aurora_scope.dart';
import 'game_colors.dart';
import 'game_play_surface.dart';
import 'l10n.dart';
import 'shared_state.dart';
import 'tap_latency.dart';

enum PadDirection {
  up(Icons.arrow_upward),
  down(Icons.arrow_downward),
  left(Icons.arrow_back),
  right(Icons.arrow_forward),
  upLeft(Icons.north_west),
  upRight(Icons.north_east),
  downLeft(Icons.south_west),
  downRight(Icons.south_east);

  const PadDirection(this.icon);
  final IconData icon;
  String get label => switch (this) {
    up => L.t('directionPadUp'),
    down => L.t('directionPadDown'),
    left => L.t('a11yLeft'),
    right => L.t('a11yRight'),
    upLeft => L.t('directionPadUpLeft'),
    upRight => L.t('directionPadUpRight'),
    downLeft => L.t('directionPadDownLeft'),
    downRight => L.t('directionPadDownRight'),
  };
}

class DirectionPadAction {
  const DirectionPadAction({
    required this.key,
    required this.onPressed,
    this.icon,
    this.label,
  });

  final Key key;
  final VoidCallback? onPressed;
  final IconData? icon;
  final String? label;
}

/// The two-row Choice RT layout, shared by all directional exercises.
/// Diagonal inputs are added outside the cardinal positions, not in a third row.
/// Physical positions stay in place in RTL and when a slot is inactive.
class DirectionPad extends StatelessWidget {
  const DirectionPad({
    super.key,
    required this.slots,
    this.cell = 44,
    this.gap = 4,
    this.rowGap = 2,
    this.emptyKey,
    this.latencyTag,
    this.buttonStyle,
    this.buttonWrapper,
  });

  final Map<PadDirection, DirectionPadAction> slots;
  final double cell;
  final double gap;
  final double rowGap;
  final Key? emptyKey;
  final String? latencyTag;
  final ButtonStyle? buttonStyle;
  final Widget Function(PadDirection direction, Widget button)? buttonWrapper;

  @override
  Widget build(BuildContext context) {
    final theme = AuroraFrame.of(context) ?? Theme.of(context);
    final crystal = GamePlaySurface.usesCrystal(context);
    final board = GamePlaySurface.boardOf(context);
    final chrome = ChromePalette.of(theme.brightness == Brightness.dark);
    final fill = crystal ? board.cellAlt : theme.colorScheme.secondaryContainer;
    final ink = crystal ? board.onCell : theme.colorScheme.onSecondaryContainer;
    final outline = crystal
        ? chrome.goldSoft
        : theme.colorScheme.outlineVariant;
    final diagonal = slots.keys.any(
      (d) => d.index >= PadDirection.upLeft.index,
    );
    Widget slot(PadDirection? direction) {
      final action = slots[direction];
      if (action == null) {
        return SizedBox.square(
          key: direction == null ? null : emptyKey,
          dimension: cell,
        );
      }
      Widget button = Tooltip(
        message: action.label ?? direction!.label,
        child: FilledButton(
          key: action.key,
          style: buttonStyle ?? FilledButton.styleFrom(
            backgroundColor: fill,
            foregroundColor: ink,
            side: BorderSide(color: outline, width: 1.3),
            padding: EdgeInsets.zero,
            minimumSize: Size.square(cell),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
            ),
          ),
          onPressed: action.onPressed,
          child: Icon(
            action.icon ?? direction!.icon,
            size: cell >= 60 ? 28 : 22,
          ),
        ),
      );
      if (latencyTag case final tag?) {
        button = TapLatency(where: tag, child: button);
      }
      if (buttonWrapper case final wrap?) {
        button = wrap(direction!, button);
      }
      return SizedBox.square(dimension: cell, child: button);
    }

    Widget row(List<PadDirection?> positions) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < positions.length; i++) ...[
          if (i > 0) SizedBox(width: gap),
          slot(positions[i]),
        ],
      ],
    );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          row([
            if (diagonal) PadDirection.upLeft,
            null,
            PadDirection.up,
            null,
            if (diagonal) PadDirection.upRight,
          ]),
          SizedBox(height: rowGap),
          row([
            if (diagonal) PadDirection.downLeft,
            PadDirection.left,
            PadDirection.down,
            PadDirection.right,
            if (diagonal) PadDirection.downRight,
          ]),
        ],
      ),
    );
  }
}

/// Shared on-screen preference, independent per game (or per distinct mode).
/// Games with no alternate input can declare it required, not disable play.
class DirectionControlsPreference {
  const DirectionControlsPreference(
    this.state,
    this.gameId, {
    required this.defaultVisible,
    this.requiredForPlay = false,
  });

  final SharedState state;
  final String gameId;
  final bool defaultVisible;
  final bool requiredForPlay;

  String get _key => '${SharedState.prefix}direction_controls_$gameId';

  bool get visible =>
      requiredForPlay ||
      (switch (state.get(_key)) {
        '1' => true,
        '0' => false,
        _ => defaultVisible,
      });

  Future<void> setVisible(bool value) async {
    if (!requiredForPlay) await state.set(_key, value ? '1' : '0');
  }

  Widget watch(Widget Function(bool shown) build) =>
      ValueListenableBuilder<int>(
        valueListenable: state.writes,
        builder: (_, _, _) => build(visible),
      );

  Widget checkbox() => watch(
    (shown) => Material(
      type: MaterialType.transparency,
      child: CheckboxListTile(
        key: const Key('game-direction-controls'),
        title: Text(L.t('directionPadShow')),
        subtitle: requiredForPlay ? Text(L.t('directionPadRequired')) : null,
        value: shown,
        onChanged: requiredForPlay
            ? null
            : (next) async {
                if (next != null) await setVisible(next);
              },
      ),
    ),
  );
}

/// Resolve intentional swipes only; a diagonal near 45° is not a row/column move.
PadDirection? lineSwipeDirection(Offset delta) {
  final x = delta.dx.abs();
  final y = delta.dy.abs();
  if (x >= 24 && x >= 1.25 * y) {
    return delta.dx < 0 ? PadDirection.left : PadDirection.right;
  }
  if (y >= 24 && y >= 1.25 * x) {
    return delta.dy < 0 ? PadDirection.up : PadDirection.down;
  }
  return null;
}
