import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n.dart';
import 'profile_schedule.dart';
import 'profile_schedule_store.dart';

typedef TrailSettingsGame = ({String id, String label});

/// A single editor used by trail entrances. It edits only a draft; Back,
/// Cancel, or dismissing the sheet never changes the route or starts a game.
Future<TrailProfileScheduleState?> showTrailSettings(
  BuildContext context, {
  required List<TrailSettingsGame> games,
  required Set<String> defaultGames,
  required TrailProfileScheduleState current,
  int? defaultLevelsPerGame = TrailProfileSchedule.defaultLevelsPerGame,
}) => showModalBottomSheet<TrailProfileScheduleState>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => SafeArea(
    top: false,
    child: _TrailSettingsSheet(
      games: games,
      defaultGames: defaultGames,
      current: current,
      defaultLevelsPerGame: defaultLevelsPerGame,
    ),
  ),
);

class _TrailSettingsSheet extends StatefulWidget {
  const _TrailSettingsSheet({
    required this.games,
    required this.defaultGames,
    required this.current,
    required this.defaultLevelsPerGame,
  });

  final List<TrailSettingsGame> games;
  final Set<String> defaultGames;
  final TrailProfileScheduleState current;
  final int? defaultLevelsPerGame;

  @override
  State<_TrailSettingsSheet> createState() => _TrailSettingsSheetState();
}

class _TrailSettingsSheetState extends State<_TrailSettingsSheet> {
  late final _available = widget.games.map((game) => game.id).toSet();
  late final _defaults = widget.defaultGames.intersection(_available);
  late Set<String>? _draftGames = _validInitialGames();
  late final _cadence = TextEditingController(
    text: widget.current.levelsPerGame?.toString() ?? '',
  );

  Set<String>? _validInitialGames() {
    final selected = widget.current.selectedGames?.intersection(_available);
    return selected?.isEmpty ?? true ? null : selected;
  }

  @override
  void dispose() {
    _cadence.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selected = _draftGames ?? _defaults;
    final cadence = int.tryParse(_cadence.text);
    final invalid =
        _cadence.text.isNotEmpty && (cadence == null || cadence < 1);
    final defaultCadence = widget.defaultLevelsPerGame;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .72,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                L.t('settings'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            Expanded(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                children: [
                  TextField(
                    key: const Key('trail-settings-cadence'),
                    controller: _cadence,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      labelText: L.t('trailSettingsCadence'),
                      floatingLabelBehavior: FloatingLabelBehavior.always,
                      hintText:
                          defaultCadence?.toString() ??
                          L.t('trailSettingsAuthoredOrder'),
                      errorText: invalid
                          ? L.t('trailSettingsPositiveLevels')
                          : null,
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    L.t('trailSettingsGames'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  for (final game in widget.games)
                    CheckboxListTile(
                      key: ValueKey('trail-settings-game-${game.id}'),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(game.label),
                      value: selected.contains(game.id),
                      onChanged:
                          selected.length == 1 && selected.contains(game.id)
                          ? null
                          : (checked) => setState(() {
                              _draftGames = {...selected};
                              if (checked == true) {
                                _draftGames!.add(game.id);
                              } else {
                                _draftGames!.remove(game.id);
                              }
                            }),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: [
                  TextButton(
                    key: const Key('trail-settings-defaults'),
                    onPressed: () => setState(() {
                      _draftGames = null;
                      _cadence.clear();
                    }),
                    child: Text(L.t('trailSettingsDefaults')),
                  ),
                  TextButton(
                    key: const Key('trail-settings-cancel'),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(L.t('btn_cancel')),
                  ),
                  FilledButton(
                    key: const Key('trail-settings-apply'),
                    onPressed: invalid || selected.isEmpty
                        ? null
                        : () => Navigator.of(context).pop(
                            widget.current.withChoices(
                              selectedGames: _draftGames,
                              levelsPerGame: cadence,
                            ),
                          ),
                    child: Text(L.t('apply')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
