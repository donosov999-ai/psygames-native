import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import 'prime_combinations.dart';

String _label(String ru, String en) => L.locale == 'ru' ? ru : en;

class PrimeCombinationsScreen extends StatefulWidget {
  const PrimeCombinationsScreen({super.key});

  static String get title => _label('Простые числа', 'Prime combinations');

  static void open(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const PrimeCombinationsScreen()),
    );
  }

  @override
  State<PrimeCombinationsScreen> createState() =>
      _PrimeCombinationsScreenState();
}

class _PrimeCombinationsScreenState extends State<PrimeCombinationsScreen> {
  final _entries = List.filled(4, '');
  var _active = 0;
  List<int>? _result;

  void _update(String next) {
    setState(() {
      _entries[_active] = next;
      _result = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final parsed = _entries.map(int.tryParse).toList();
    final ready = parsed.every(
      (number) =>
          number != null && number.abs() <= PrimeCombinations.inputLimit,
    );
    final result = _result;
    final solved = result?.length == PrimeCombinations.maximum;
    final current = _entries[_active];
    final digits = current.startsWith('-')
        ? current.length - 1
        : current.length;
    return GameShell(
      title: PrimeCombinationsScreen.title,
      onBack: () => Navigator.of(context).pop(),
      allowPause: false,
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            _label(
              'Введи четыре целых числа от −999 до 999. Формула берёт три разных места и считает A + B − C. Подбери числа так, чтобы получить как можно больше разных простых результатов.',
              'Enter four integers from −999 to 999. The expression A + B − C takes numbers from three different slots. Find as many distinct prime results as possible.',
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final (index, entry) in _entries.indexed)
                ChoiceChip(
                  key: ValueKey('prime-combinations-slot-$index'),
                  label: Text(entry.isEmpty ? '—' : entry.replaceAll('-', '−')),
                  selected: index == _active,
                  onSelected: (_) => setState(() => _active = index),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Wrap(
              spacing: 5,
              runSpacing: 4,
              children: [
                for (final digit in '0123456789'.split(''))
                  OutlinedButton(
                    key: ValueKey('prime-combinations-digit-$digit'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      padding: const EdgeInsets.all(7),
                    ),
                    onPressed: digits == 3
                        ? null
                        : () => _update('$current$digit'),
                    child: Text(digit),
                  ),
                OutlinedButton(
                  onPressed: () => _update(
                    current.startsWith('-')
                        ? current.substring(1)
                        : '-$current',
                  ),
                  child: const Text('±'),
                ),
                IconButton(
                  tooltip: _label(
                    'Удалить последний символ',
                    'Delete last symbol',
                  ),
                  onPressed: current.isEmpty
                      ? null
                      : () => _update(current.substring(0, current.length - 1)),
                  icon: const Icon(Icons.backspace_outlined),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('prime-combinations-check'),
            onPressed: ready
                ? () => setState(() {
                    _result = PrimeCombinations.generate(parsed.cast<int>());
                  })
                : null,
            child: Text(_label('Проверить', 'Check')),
          ),
          if (result != null) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(
                solved
                    ? _label(
                        'Найдены все 12 простых чисел',
                        'All 12 primes found',
                      )
                    : '${_label('Простых чисел', 'Primes found')} ${result.length}/12',
                key: ValueKey(
                  solved
                      ? 'prime-combinations-solved'
                      : 'prime-combinations-improve',
                ),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (result.isNotEmpty)
              Text(
                result.join('  ·  '),
                key: const Key('prime-combinations-results'),
              ),
          ],
        ],
      ),
    );
  }
}
