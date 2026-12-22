import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

String _text(Object? value) => value is String ? value : '';

List<Map<String, Object?>> _rows(Object? value) => value is List
    ? [
        for (final item in value)
          if (item is Map) Map<String, Object?>.from(item),
      ]
    : const [];

class WorkoutTrailEditorButton extends StatelessWidget {
  const WorkoutTrailEditorButton({
    super.key,
    required this.model,
    required this.onSave,
  });

  final Map<String, Object?> model;
  final Future<void> Function(String slot, List<String>? ids) onSave;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      OutlinedButton.icon(
        key: const Key('workout-trail-editor'),
        icon: const Icon(Icons.tune),
        label: Text(_text(model['label'])),
        onPressed: model['busy'] == true
            ? null
            : () => showModalBottomSheet<void>(
                context: context,
                useSafeArea: true,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (_) => _WorkoutTrailEditor(model, onSave),
              ),
      ),
      if (model['error'] case final String error)
        Semantics(
          liveRegion: true,
          child: Text(
            error,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
    ],
  );
}

class _WorkoutTrailEditor extends StatefulWidget {
  const _WorkoutTrailEditor(this.model, this.onSave);

  final Map<String, Object?> model;
  final Future<void> Function(String slot, List<String>? ids) onSave;

  @override
  State<_WorkoutTrailEditor> createState() => _WorkoutTrailEditorState();
}

class _WorkoutTrailEditorState extends State<_WorkoutTrailEditor> {
  late final slots = {
    for (final row in _rows(widget.model['slots'])) _text(row['key']): row,
  };
  late String slot = slots.containsKey(widget.model['picked'])
      ? _text(widget.model['picked'])
      : slots.keys.first;
  late List<String> ids = initialIds;
  bool saving = false;

  List<String> get initialIds =>
      (slots[slot]?['ids'] as List? ?? const []).whereType<String>().toList();

  String label(String key) => _text(widget.model[key]);

  void move(int i, int offset) => setState(() {
    final id = ids.removeAt(i);
    ids.insert(i + offset, id);
  });

  Future<void> save(List<String>? next) async {
    setState(() => saving = true);
    try {
      await widget.onSave(slot, next);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (slots.isEmpty) return const SizedBox.shrink();
    final entries = {
      for (final row in _rows(slots[slot]?['entries']))
        _text(row['id']): _text(row['title']),
    };
    final changed = !listEquals(initialIds, ids);
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: FractionallySizedBox(
        heightFactor: .84,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView(
                  children: [
                    Text(label('label'), style: theme.textTheme.titleLarge),
                    DropdownButton<String>(
                      key: const Key('workout-trail-slot'),
                      value: slot,
                      isExpanded: true,
                      items: [
                        for (final entry in slots.entries)
                          DropdownMenuItem(
                            value: entry.key,
                            child: Text(_text(entry.value['title'])),
                          ),
                      ],
                      onChanged: saving || changed
                          ? null
                          : (next) {
                              if (next != null) {
                                setState(() {
                                  slot = next;
                                  ids = initialIds;
                                });
                              }
                            },
                    ),
                    if (slot != 'night') Text(label('easyStart')),
                    const SizedBox(height: 12),
                    Text(label('ordered'), style: theme.textTheme.titleMedium),
                    if (ids.isEmpty) Text(label('empty')),
                    for (int i = 0; i < ids.length; i++)
                      Card(
                        key: ValueKey('workout-order-${ids[i]}'),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${i + 1}. ${entries[ids[i]] ?? ''}',
                                ),
                              ),
                              IconButton(
                                tooltip: label('earlier'),
                                onPressed: i == 0 || saving
                                    ? null
                                    : () => move(i, -1),
                                icon: const Icon(Icons.keyboard_arrow_up),
                              ),
                              IconButton(
                                tooltip: label('later'),
                                onPressed: i == ids.length - 1 || saving
                                    ? null
                                    : () => move(i, 1),
                                icon: const Icon(Icons.keyboard_arrow_down),
                              ),
                              IconButton(
                                tooltip: label('remove'),
                                onPressed: saving
                                    ? null
                                    : () => setState(() => ids.removeAt(i)),
                                icon: const Icon(Icons.remove_circle_outline),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (entries.keys.any((id) => !ids.contains(id))) ...[
                      const SizedBox(height: 12),
                      Text(
                        label('available'),
                        style: theme.textTheme.titleMedium,
                      ),
                      for (final entry in entries.entries)
                        if (!ids.contains(entry.key))
                          ListTile(
                            key: ValueKey('workout-add-${entry.key}'),
                            dense: true,
                            title: Text(entry.value),
                            trailing: const Icon(Icons.add_circle_outline),
                            onTap: saving
                                ? null
                                : () => setState(() => ids.add(entry.key)),
                          ),
                    ],
                  ],
                ),
              ),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: saving || slots[slot]?['custom'] != true
                        ? null
                        : () => save(null),
                    child: Text(label('defaults')),
                  ),
                  TextButton(
                    onPressed: saving
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: Text(label('cancel')),
                  ),
                  FilledButton(
                    onPressed: ids.isEmpty || saving
                        ? null
                        : () => save([...ids]),
                    child: Text(label('save')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
