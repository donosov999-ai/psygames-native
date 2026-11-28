import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/audio_host.dart';
import '../../shell/l10n.dart';
import '../../shell/shared_state.dart';
import '../../shell/voice.dart';
import '../hearing_common/playback.dart';
import '../languages/lang_names.dart';
import '../languages/learning_course.dart';
import '../languages/learning_profile.dart';
import '../languages/learning_setup.dart';

const wordRhythmShortGap = Duration(milliseconds: 200);
const wordRhythmLongGap = Duration(milliseconds: 800);
const _rounds = 5;

Future<void> showWordRhythm(
  BuildContext context,
  SharedState state, {
  VoiceLayer? voice,
  Random? random,
}) => showDialog<void>(
  context: context,
  builder: (_) => _WordRhythm(state: state, voice: voice, random: random),
);

class _WordRhythm extends StatefulWidget {
  const _WordRhythm({required this.state, this.voice, this.random});

  final SharedState state;
  final VoiceLayer? voice;
  final Random? random;

  @override
  State<_WordRhythm> createState() => _WordRhythmState();
}

class _WordRhythmState extends State<_WordRhythm> {
  late final _store = LearningStore(widget.state, now: DateTime.now);
  late final _anchor = learningAnchor(widget.state);
  late final _random = widget.random ?? Random();
  late final _data = _load();
  final _playback = HearingPlayback();
  VoiceLayer? _voice;
  String? _target;
  List<String> _words = [];
  var _starting = false;
  var _round = 0;
  var _right = 0;
  var _longGap = 0;
  var _generation = 0;
  String? _message;

  Future<({LangNames names, List<Map<String, String>> rows})> _load() async {
    final names = await LangNames.load();
    final rows = await loadLearningVocabulary();
    await _store.loadCourse();
    return (names: names, rows: rows);
  }

  Future<void> _start(
    String lang,
    LangNames names,
    List<Map<String, String>> rows,
  ) async {
    if (_starting) return;
    setState(() {
      _starting = true;
      _message = null;
    });
    try {
      if (!await prepareLearning(
        context: context,
        store: _store,
        languages: [lang],
        anchor: _anchor,
        vocabulary: rows,
        names: names,
        auto: false,
      )) {
        return;
      }
      final voice = widget.voice ?? await AudioHost.voice(widget.state);
      final systemVoice = await voice.hasSystemVoice(lang);
      if (!mounted || widget.state.activeProfile != _store.profile) return;
      final forms = <String, String>{};
      for (final row in rows) {
        final word = row[lang]?.trim() ?? '';
        final id = vocabularyId(row);
        if (id != null &&
            word.isNotEmpty &&
            (systemVoice || voice.hasRecording(word, lang))) {
          forms[id] = word;
        }
      }
      final selected = _store.select(lang, rows, eligible: forms.keys.toSet());
      // Listening for timing does not teach or admit a word. Previously
      // studied forms can fill a short queue even between reviews.
      final learned = _store.read(lang).words.keys;
      final words = {
        for (final id in [...selected, ...learned]) ?forms[id],
      }.toList();
      if (words.length < 3) {
        _message = systemVoice || words.isNotEmpty
            ? learningText(
                'Для упражнения нужны три доступных слова.',
                'This exercise needs three available words.',
              )
            : learningText(
                'Нет озвучки на этом языке. Выберите другой язык или включите голос в системе.',
                'No voice for this language. Choose another language or enable a system voice.',
              );
        return;
      }
      _voice = voice;
      _words = words;
      _longGap = _random.nextInt(2);
    } on Exception {
      _message = learningText(
        'Не удалось подготовить озвучку. Попробуйте ещё раз.',
        'Could not prepare audio. Try again.',
      );
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _listen() async {
    final voice = _voice;
    if (_playback.playing || voice == null) return;
    final generation = ++_generation;
    final lang = _target!;
    final offset = _round % _words.length;
    final pending = _playback.play(
      () async {
        try {
          for (var index = 0; index < 3; index++) {
            if (!mounted || generation != _generation) return false;
            final word = _words[(offset + index) % _words.length];
            if (!await voice.speak(word, lang)) return false;
            if (index < 2 && mounted && generation == _generation) {
              await Future<void>.delayed(
                index == _longGap ? wordRhythmLongGap : wordRhythmShortGap,
              );
            }
          }
          return true;
        } on Exception {
          return false;
        }
      },
      () {
        if (mounted) setState(() {});
      },
    );
    setState(() {});
    await pending;
  }

  void _answer(int gap) {
    if (!_playback.ready || _playback.playing) return;
    setState(() {
      if (gap == _longGap) _right++;
      _round++;
      _longGap = _random.nextInt(2);
      _playback.reset();
    });
  }

  void _stop() {
    _generation++;
    _playback.reset();
    final voice = _voice;
    _voice = null;
    if (voice != null) unawaited(voice.cancel());
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope<void>(
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) _stop();
    },
    child: AlertDialog(
      scrollable: true,
      title: Text(learningText('Ритм слов', 'Word rhythm')),
      content: FutureBuilder(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Text(
              learningText(
                'Словарь не загрузился.',
                'Could not load the vocabulary.',
              ),
            );
          }
          final data = snapshot.data;
          if (data == null) return const LinearProgressIndicator();
          final langs = data.names.languages.keys.where(
            (lang) => lang != _anchor && _store.course.bands.containsKey(lang),
          );
          final done = _round == _rounds;
          final target = _target;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (done)
                Text(
                  learningText(
                    'Точно: $_right из $_rounds',
                    'Correct: $_right of $_rounds',
                  ),
                )
              else if (_words.isEmpty) ...[
                Text(
                  learningText(
                    'Послушайте три слова и определите, где пауза длиннее.',
                    'Listen to three words and identify the longer pause.',
                  ),
                ),
                DropdownButton<String>(
                  isExpanded: true,
                  value: target,
                  hint: Text(L.t('langToTrain')),
                  items: [
                    for (final lang in langs)
                      DropdownMenuItem(
                        value: lang,
                        child: Text(data.names.name(lang)),
                      ),
                  ],
                  onChanged: _starting
                      ? null
                      : (lang) => setState(() => _target = lang),
                ),
                if (_message case final message?) Text(message),
                OutlinedButton(
                  onPressed: target == null || _starting
                      ? null
                      : () => _start(target, data.names, data.rows),
                  child: Text(L.t('start')),
                ),
                if (_starting) const LinearProgressIndicator(),
              ] else ...[
                Text(
                  learningText(
                    'Вопрос ${_round + 1}/$_rounds',
                    'Round ${_round + 1}/$_rounds',
                  ),
                ),
                Text(
                  learningText(
                    'Где пауза длиннее?',
                    'Where is the longer pause?',
                  ),
                ),
                FilledButton.icon(
                  onPressed: _playback.playing ? null : _listen,
                  icon: const Icon(Icons.volume_up_outlined),
                  label: Text(learningText('Послушать', 'Listen')),
                ),
                if (_playback.failed)
                  Text(
                    learningText(
                      'Не удалось озвучить все слова. Послушайте ещё раз.',
                      'Audio was incomplete. Listen again.',
                    ),
                  ),
                for (final (index, label) in [
                  learningText('После первого слова', 'After the first word'),
                  learningText('После второго слова', 'After the second word'),
                ].indexed)
                  OutlinedButton(
                    onPressed: _playback.ready && !_playback.playing
                        ? () => _answer(index)
                        : null,
                    child: Text(label),
                  ),
              ],
            ],
          );
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(learningText('Закрыть', 'Close')),
        ),
      ],
    ),
  );
}
