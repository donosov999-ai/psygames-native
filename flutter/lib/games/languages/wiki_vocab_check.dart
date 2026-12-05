import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/game_clock.dart';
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
}) => showDialog<bool>(
  context: context,
  builder: (_) => _WikiVocabDialog(
    language: language,
    canFindStartingSet: canFindStartingSet,
  ),
);

class _WikiVocabDialog extends StatefulWidget {
  const _WikiVocabDialog({
    required this.language,
    required this.canFindStartingSet,
  });

  final String language;
  final bool canFindStartingSet;

  @override
  State<_WikiVocabDialog> createState() => _WikiVocabDialogState();
}

class _WikiVocabDialogState extends State<_WikiVocabDialog> {
  List<WikiVocabItem>? _items;
  GameTimer? _timer;
  var _index = 0;
  var _realCorrect = 0;
  var _fakeCorrect = 0;
  var _loading = false;
  var _failed = false;
  var _visible = false;

  Future<void> _start() async {
    if (_loading) return;
    final asset = wordRecognitionAsset(widget.language);
    if (asset == null) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final csv = await DefaultAssetBundle.of(context).loadString(asset);
      final items = sampleWikiVocab(csv, Random());
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
        _reveal();
      });
    } on FlutterError {
      _showLoadError();
    } on FormatException {
      _showLoadError();
    }
  }

  void _showLoadError() {
    if (!mounted) return;
    setState(() {
      _loading = false;
      _failed = true;
    });
  }

  void _reveal() {
    _timer?.cancel();
    _visible = true;
    _timer = gameTimeout(_displayTime, () {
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final finished = items != null && _index == items.length;
    return AlertDialog(
      scrollable: true,
      title: Text(L.t('pgStudyWordRecognition')),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (items == null) ...[
            Text(L.t('pgStudyTrialsDistinguishRealWordsFrom')),
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: LinearProgressIndicator(),
              ),
            if (_failed) Text(L.t('pgStudyCouldNotLoadTheItems')),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _loading ? null : _start,
              child: Text(
                _failed ? L.t('pgStudyRetryLoading') : L.t('pgStudyStartTest'),
              ),
            ),
          ] else if (finished) ...[
            Text(
              L.f('pgStudyCorrectOf2', {
                'value1': '${_realCorrect + _fakeCorrect}',
                'value2': '${items.length}',
              }),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              L.f('pgStudyRealWordsInventedWords', {
                'value1': '$_realCorrect',
                'value2': '$_perKind',
                'value3': '$_fakeCorrect',
              }),
            ),
            const SizedBox(height: 12),
            Text(L.t('pgStudyTheResultShowsWordRecognition')),
            if (widget.canFindStartingSet)
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(L.t('pgStudyFindAPsygamesSet')),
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
              onPressed: _visible ? null : () => _answer(true),
              child: Text(L.t('pgStudyRealWord')),
            ),
            OutlinedButton(
              onPressed: _visible ? null : () => _answer(false),
              child: Text(L.t('pgStudyInventedWord')),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            finished ? L.t('pgStudyBackToStartingSets') : L.t('a11yBack'),
          ),
        ),
      ],
    );
  }
}
