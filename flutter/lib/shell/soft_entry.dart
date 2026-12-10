import 'package:flutter/widgets.dart';

import 'game_preset.dart';
import 'level_ladder.dart';
import 'shared_state.dart';

String regularAfterIntroKey(SharedState state, String game) =>
    '${SharedState.prefix}${game}_intro_done_${state.activeProfile}';

void useRegularLevelPreset() {
  final params = Map<String, String>.of(GamePreset.params)
    ..remove('menuReplayLevel')
    ..remove('puzzleSizeLadder')
    ..['auto'] = '1'
    ..['resume'] = '1';
  GamePreset.set(params);
}

/// Replace the child in its host route so Back continues to lead to the hub.
class SoftEntryRoute extends StatefulWidget {
  const SoftEntryRoute({
    super.key,
    required this.state,
    required this.game,
    required this.intro,
    required this.regular,
  });

  final SharedState state;
  final String game;
  final Widget Function(VoidCallback completed) intro;
  final WidgetBuilder regular;

  @override
  State<SoftEntryRoute> createState() => _SoftEntryRouteState();
}

class _SoftEntryRouteState extends State<SoftEntryRoute> {
  bool _regular = false;
  bool _switching = false;

  Future<void> _complete() async {
    if (_switching) return;
    _switching = true;
    try {
      await widget.state.set(
        regularAfterIntroKey(widget.state, widget.game),
        '1',
      );
      if (!mounted) return;
      useRegularLevelPreset();
      LevelLadder.newScreen();
      setState(() => _regular = true);
    } finally {
      _switching = false;
    }
  }

  @override
  Widget build(BuildContext context) => KeyedSubtree(
    key: ValueKey(_regular),
    child: _regular ? widget.regular(context) : widget.intro(_complete),
  );
}
