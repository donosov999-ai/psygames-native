import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../hub_family.dart';
import '../hub_screen.dart' show HubModeSection;
import '../l10n.dart';
import 'profile_schedule.dart';
import 'profile_schedule_store.dart';

/// A single editor used by trail entrances. It edits only a draft; Back,
/// Cancel, or dismissing the sheet never changes the route or starts a game.
Future<TrailProfileScheduleState?> showTrailSettings(
  BuildContext context, {
  required List<TrailSettingsGame> games,
  required Set<String> defaultGames,
  required TrailProfileScheduleState current,
  Map<String, List<TrailSettingsGame>> modes = const {},
  List<HubFamily> families = const [],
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
      modes: modes,
      families: families,
      defaultLevelsPerGame: defaultLevelsPerGame,
    ),
  ),
);

class _TrailSettingsSheet extends StatefulWidget {
  const _TrailSettingsSheet({
    required this.games,
    required this.defaultGames,
    required this.current,
    required this.modes,
    required this.families,
    required this.defaultLevelsPerGame,
  });

  final List<TrailSettingsGame> games;
  final Set<String> defaultGames;
  final TrailProfileScheduleState current;

  /// Режимы внутри игр: у каждого своя галочка, а очередь в тропе у игры общая.
  final Map<String, List<TrailSettingsGame>> modes;

  /// Семьи раздела: список игр разложен по ним, как на витрине.
  final List<HubFamily> families;
  final int? defaultLevelsPerGame;

  @override
  State<_TrailSettingsSheet> createState() => _TrailSettingsSheetState();
}

/// Строка настроек — одна игра или один режим. [game] — чья у неё очередь в тропе.
typedef _Row = ({String id, String label, String game});

class _TrailSettingsSheetState extends State<_TrailSettingsSheet> {
  late final _rows = <String, _Row>{
    for (final game in widget.games)
      for (final mode in widget.modes[game.id] ?? [game])
        mode.id: (id: mode.id, label: mode.label, game: game.id),
  };
  late final _available = widget.games.map((game) => game.id).toSet();
  late final _defaults = _rowsOf(widget.defaultGames.intersection(_available));

  /// Семьи, в которых есть хоть одна игра тропы. Игра без семьи идёт в конце сама по себе.
  late final _families = _place();

  List<HubFamily> _place() {
    final rest = _rows.keys.toSet().difference({
      for (final family in widget.families) ...family.routes,
    });
    String path(String route) => Uri.parse(route).path;
    List<String> rows(HubModeSection section) => [
      ...section.routes.where(_rows.containsKey),
      // Режим, который на витрине выбирают в самой игре (поля пентамино), — рядом с ней.
      for (final route in section.routes)
        for (final id in rest.where((id) => path(id) == path(route)).toList())
          if (rest.remove(id)) id,
    ];
    return [
      for (final family in widget.families)
        HubFamily(
          family.titleKey,
          [
            for (final section in family.sections)
              if (rows(section) case final ids when ids.isNotEmpty)
                HubModeSection(section.titleKey, ids),
          ],
          labels: family.labels,
          prefixes: family.prefixes,
        ),
    ].where((family) => family.sections.isNotEmpty).toList();
  }

  late final _loose = _rows.keys.toSet().difference({
    for (final family in _families) ...family.routes,
  });

  /// 🔴 ИГРЫ СЕМЬИ ВИДНЫ СРАЗУ. Свёрнутая «Стрелки 5/5» читалась как одна игра: «нельзя настроить,
  /// какая игра попадает в тропу» (Денис 02.01.2027). Короткий список раскрыт целиком, у длинного
  /// под именем семьи написано, что внутри.
  static const _openUpTo = 24;
  late final _open = <HubFamily>{
    if (_families.length == 1 || _rows.length <= _openUpTo) ..._families,
  };

  Set<String> _rowsOf(Set<String> games) => {
    for (final row in _rows.values)
      if (games.contains(row.game)) row.id,
  };

  /// Включённые строки; пусто — игрок ничего не менял и играет набор по умолчанию.
  late Set<String>? _draft = _savedRows();
  late final _cadence = TextEditingController(
    text: widget.current.levelsPerGame?.toString() ?? '',
  );

  Set<String>? _savedRows() {
    final saved = widget.current;
    final games = saved.selectedGames?.intersection(_available);
    if ((games?.isEmpty ?? true) && saved.offModes.isEmpty) return null;
    final rows = (games?.isEmpty ?? true ? _defaults : _rowsOf(games!))
        .difference(saved.offModes);
    return rows.isEmpty ? null : rows;
  }

  void _set(Iterable<String> rows, bool on) => setState(() {
    final next = {..._draft ?? _defaults};
    on ? next.addAll(rows) : next.removeAll(rows);
    // В тропе остаётся хотя бы одна игра.
    if (next.isNotEmpty) _draft = next;
  });

  TrailProfileScheduleState _choice(int? cadence) {
    final on = _draft;
    final games = on == null ? null : {for (final id in on) _rows[id]!.game};
    return widget.current.withChoices(
      selectedGames: games,
      offModes: games == null
          ? const []
          : _rowsOf(games).difference(on!).toList(),
      levelsPerGame: cadence,
    );
  }

  /// Имя игры в семье то же, что на витрине раздела.
  String _label(_Row row, HubFamily? family) {
    if (family?.labels[row.id] case final key?) return L.t(key);
    final prefix = family?.prefixes[row.id];
    final name = prefix == null ? '' : L.t(prefix);
    return prefix == null || name == row.label
        ? row.label
        : '$name · ${row.label}';
  }

  Widget _game(String id, Set<String> selected, [HubFamily? family]) {
    final on = selected.contains(id);
    return CheckboxListTile(
      key: ValueKey('trail-settings-game-$id'),
      // Галочка стоит на одной вертикали с галочками семей.
      contentPadding: EdgeInsetsDirectional.only(
        start: family != null ? 20 : (_families.isEmpty ? 0 : 4),
      ),
      controlAffinity: ListTileControlAffinity.leading,
      title: Text(
        _label(_rows[id]!, family),
        // Среди семей игра стоит наравне с ними.
        style: family == null && _families.isNotEmpty
            ? const TextStyle(fontWeight: FontWeight.w700)
            : null,
      ),
      value: on,
      onChanged: selected.length == 1 && on ? null : (value) => _set([id], value!),
    );
  }

  List<Widget> _family(HubFamily family, Set<String> selected) {
    final routes = family.routes.toList();
    if (routes.length == 1) return [_game(routes.single, selected)];
    final on = routes.where(selected.contains).length;
    final open = _open.contains(family);
    return [
      ListTile(
        key: ValueKey('trail-settings-family-${family.titleKey}'),
        contentPadding: EdgeInsets.zero,
        horizontalTitleGap: 12,
        leading: Checkbox(
          key: ValueKey('trail-settings-family-all-${family.titleKey}'),
          semanticLabel: L.t(family.titleKey),
          tristate: true,
          value: on == routes.length ? true : (on == 0 ? false : null),
          onChanged: (_) => _set(routes, on < routes.length),
        ),
        title: Text(
          L.t(family.titleKey),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: open || on == 0 ? null : Text(
          [
            for (final id in routes)
              if (selected.contains(id)) _label(_rows[id]!, family),
          ].join(', '),
          key: ValueKey('trail-settings-family-games-${family.titleKey}'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$on/${routes.length}'),
            Icon(open ? Icons.expand_less : Icons.expand_more),
          ],
        ),
        onTap: () => setState(
          () => open ? _open.remove(family) : _open.add(family),
        ),
      ),
      if (open)
        for (final section in family.sections) ...[
          if (family.sections.length > 1)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 20, top: 8),
              child: Text(
                L.t(section.titleKey),
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
          for (final id in section.routes) _game(id, selected, family),
        ],
    ];
  }

  @override
  void dispose() {
    _cadence.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selected = _draft ?? _defaults;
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
                  for (final family in _families)
                    ..._family(family, selected),
                  for (final id in _rows.keys)
                    if (_loose.contains(id)) _game(id, selected),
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
                      _draft = null;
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
                        : () => Navigator.of(context).pop(_choice(cadence)),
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
