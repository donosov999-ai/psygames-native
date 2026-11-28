import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../shell/l10n.dart';
import 'placement_sources.dart';

const _perKind = 30;
const _displayTime = Duration(seconds: 2);

typedef WikiVocabItem = ({String word, bool real});

List<WikiVocabItem> sampleWikiVocab(String csv, Random random) {
  final lines = const LineSplitter().convert(csv.replaceFirst('\uFEFF', ''));
  if (lines.isEmpty || lines.first != 'stimulus,correct_answer') {
    throw const FormatException('Unexpected WikiVocab header');
  }
  final labels = <String, Set<bool>>{};
  for (final line in lines.skip(1)) {
    if (line.trim().isEmpty) continue;
    final columns = line.split(',');
    if (columns.length != 2 ||
        columns.first.trim().isEmpty ||
        columns.first.contains('"') ||
        (columns.last != 'correct' && columns.last != 'incorrect')) {
      throw const FormatException('Unexpected WikiVocab row');
    }
    final word = columns.first.trim();
    labels.putIfAbsent(word, () => {}).add(columns.last == 'correct');
  }
  final words = <WikiVocabItem>[];
  final nonwords = <WikiVocabItem>[];
  for (final entry in labels.entries) {
    if (entry.value.length != 1) continue;
    final real = entry.value.single;
    (real ? words : nonwords).add((word: entry.key, real: real));
  }
  if (words.length < _perKind || nonwords.length < _perKind) {
    throw const FormatException('Incomplete WikiVocab bank');
  }
  words.shuffle(random);
  nonwords.shuffle(random);
  return [...words.take(_perKind), ...nonwords.take(_perKind)]..shuffle(random);
}

Future<bool?> showWikiVocabCheck(
  BuildContext context, {
  required String language,
  required bool canFindStartingSet,
  required VoidCallback openOriginal,
}) => showDialog<bool>(
  context: context,
  builder: (_) => _WikiVocabDialog(
    language: language,
    canFindStartingSet: canFindStartingSet,
    openOriginal: openOriginal,
  ),
);

class _WikiVocabDialog extends StatefulWidget {
  const _WikiVocabDialog({
    required this.language,
    required this.canFindStartingSet,
    required this.openOriginal,
  });

  final String language;
  final bool canFindStartingSet;
  final VoidCallback openOriginal;

  @override
  State<_WikiVocabDialog> createState() => _WikiVocabDialogState();
}

class _WikiVocabDialogState extends State<_WikiVocabDialog> {
  http.Client? _client;
  List<WikiVocabItem>? _items;
  Timer? _timer;
  var _index = 0;
  var _realCorrect = 0;
  var _fakeCorrect = 0;
  var _loading = false;
  var _failed = false;
  var _visible = false;

  String _text(String ru, String en) => L.locale == 'ru' ? ru : en;

  Future<void> _start() async {
    if (_loading) return;
    final id = wikiVocabLanguageIds[widget.language];
    if (id == null) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    final client = http.Client();
    _client = client;
    try {
      final items = await _fetch(
        client,
        id,
      ).timeout(const Duration(seconds: 10));
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
        _reveal();
      });
    } on Exception {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    } finally {
      if (identical(_client, client)) {
        _client = null;
        client.close();
      }
    }
  }

  Future<List<WikiVocabItem>> _fetch(http.Client client, String id) async {
    final url = Uri.https('vocabtest.org', '/data/tests/wikivocab/$id.csv');
    final request = http.Request('GET', url)..followRedirects = false;
    final response = await client.send(request);
    if (response.statusCode != 200) {
      throw const FormatException('Unexpected WikiVocab status');
    }
    const byteLimit = 256 * 1024;
    final bytes = <int>[];
    await for (final chunk in response.stream) {
      if (bytes.length + chunk.length > byteLimit) {
        throw const FormatException('Unexpected WikiVocab response');
      }
      bytes.addAll(chunk);
    }
    return sampleWikiVocab(utf8.decode(bytes), Random());
  }

  void _reveal() {
    _timer?.cancel();
    _visible = true;
    _timer = Timer(_displayTime, () {
      setState(() => _visible = false);
    });
  }

  void _answer(bool real) {
    final items = _items!;
    if (_index >= items.length) return;
    if (items[_index].real == real) {
      if (real) {
        _realCorrect++;
      } else {
        _fakeCorrect++;
      }
    }
    setState(() {
      _index++;
      if (_index < items.length) {
        _reveal();
      } else {
        _timer?.cancel();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _client?.close();
    _client = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final finished = items != null && _index == items.length;
    return AlertDialog(
      scrollable: true,
      title: const Text('WikiVocab'),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (items == null) ...[
            Text(
              _text(
                '60 заданий: отличите реальные слова от вымышленных. Написание видно 2 секунды, ответить можно после этого. Для загрузки заданий нужен интернет.',
                '60 trials: distinguish real words from invented ones. Each word is visible for 2 seconds. You can answer after it disappears. Internet is required to load the items.',
              ),
            ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: LinearProgressIndicator(),
              ),
            if (_failed)
              Text(
                _text(
                  'Не удалось загрузить задания. Попробуйте ещё раз или откройте тест авторов.',
                  'Could not load the items. Try again or open the original test.',
                ),
              ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _loading ? null : _start,
              child: Text(
                _text(
                  _failed ? 'Повторить загрузку' : 'Начать тест',
                  _failed ? 'Retry download' : 'Start test',
                ),
              ),
            ),
            TextButton(
              onPressed: widget.openOriginal,
              child: Text(_text('Открыть тест авторов', 'Open original test')),
            ),
          ] else if (finished) ...[
            Text(
              _text(
                'Верно: ${_realCorrect + _fakeCorrect} из ${items.length}',
                'Correct: ${_realCorrect + _fakeCorrect} of ${items.length}',
              ),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              _text(
                'Реальные слова: $_realCorrect/$_perKind\nВымышленные слова: $_fakeCorrect/$_perKind',
                'Real words: $_realCorrect/$_perKind\nInvented words: $_fakeCorrect/$_perKind',
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _text(
                'Результат показывает точность распознавания слов. Стартовый набор можно выбрать вручную или подобрать по словарю PsyGames.',
                'The result shows word recognition accuracy. Choose a starting set manually or find one using the PsyGames dictionary.',
              ),
            ),
            if (widget.canFindStartingSet)
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(
                  _text('Подобрать набор PsyGames', 'Find a PsyGames set'),
                ),
              ),
          ] else ...[
            Text('${_index + 1}/${items.length}', textAlign: TextAlign.center),
            const SizedBox(height: 12),
            Text(
              _visible ? items[_index].word : '…',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => _answer(true),
              child: Text(_text('Реальное слово', 'Real word')),
            ),
            OutlinedButton(
              onPressed: () => _answer(false),
              child: Text(_text('Вымышленное слово', 'Invented word')),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            _text(
              finished ? 'К выбору набора' : 'Назад',
              finished ? 'Back to starting sets' : 'Back',
            ),
          ),
        ),
      ],
    );
  }
}
