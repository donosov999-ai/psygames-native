import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../shell/l10n.dart';
import 'lang_names.dart';
import 'learning_profile.dart';
import 'learning_course.dart';
import 'placement_sources.dart';
import 'placement_check.dart';
import 'wiki_vocab_check.dart';

String learningText(String russian, String english) =>
    L.locale == 'ru' ? russian : english;

/// A short placement chooses which words to offer first. It never writes
/// review grades or marks untested vocabulary as known.
Future<bool> prepareLearning({
  required BuildContext context,
  required LearningStore store,
  required Iterable<String> languages,
  required String anchor,
  required List<Map<String, String>> vocabulary,
  required LangNames names,
  required bool auto,
}) async {
  // A workout starts immediately. Keep the placement choice available
  // the next time the learner opens the game directly.
  if (auto) return true;
  for (final lang in languages) {
    if (store.read(lang).startGroup != null) continue;
    if (!context.mounted) return false;
    final group = await chooseLearningStart(
      context: context,
      vocabulary: vocabulary,
      lang: lang,
      anchor: anchor,
      names: names,
      course: store.course,
    );
    if (group == null) return false;
    await store.setStart(lang, group);
  }
  return true;
}

Future<int?> chooseLearningStart({
  required BuildContext context,
  required List<Map<String, String>> vocabulary,
  required String lang,
  required String anchor,
  required LangNames names,
  LearningCourse course = LearningCourse.empty,
}) async {
  final example = <String, Map<String, String>>{
    for (final row in vocabulary)
      if (vocabularyId(row) != null) vocabularyId(row)!: row,
  };
  final ranked = orderedVocabulary(vocabulary, lang, 0, course: course);
  String words(Iterable<String> ids) => ids
      .map((id) => example[id]?[lang] ?? '')
      .where((word) => word.isNotEmpty)
      .take(3)
      .join(' · ');
  final base = words(ranked);
  final bands = course.bands[lang];
  final extra = words(bands == null ? ranked.skip(20) : bands[1]);
  final advanced = words(bands == null ? const [] : bands[2]);
  final wiki = wikiVocabUrl(lang);
  final openVlt = openVltUrl(lang);
  final lexTale = lexTaleUrl(lang);
  final itt = ittVocabularyUrl(lang);
  final check = PlacementCheck.build(
    course: course,
    vocabulary: vocabulary,
    language: lang,
    anchor: anchor,
  );
  final selection = await showDialog<int>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Text(learningText('С чего начать?', 'Where to start?')),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            names.name(lang),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          if (check != null) ...[
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: () => Navigator.pop(context, -1),
              icon: const Icon(Icons.fact_check_outlined),
              label: Text(
                learningText(
                  'Проверить словарный запас',
                  'Check my vocabulary',
                ),
              ),
            ),
            Text(
              learningText(
                '8–24 вопроса на понимание слов из игр.',
                '8–24 questions about the meaning of words used in games.',
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
          ],
          Text(
            learningText('Выбрать набор вручную', 'Choose a set manually'),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          for (final (index, samples) in [base, extra, advanced].indexed)
            if (index == 0 || samples.isNotEmpty)
              ListTile(
                key: Key('learning-start-group-$index'),
                contentPadding: EdgeInsets.zero,
                title: Text(learningBandName(index)),
                subtitle: samples.isEmpty ? null : Text(samples),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.pop(context, index),
              ),
          if (wiki != null ||
              openVlt != null ||
              lexTale != null ||
              itt != null) ...[
            const Divider(),
            OutlinedButton(
              onPressed: () async {
                final next = await _otherTests(
                  context,
                  lang: lang,
                  wiki: wiki,
                  openVlt: openVlt,
                  lexTale: lexTale,
                  itt: itt,
                  hasLocalCheck: check != null,
                  hasOpenVltExercise: bands != null,
                );
                if (next != null && context.mounted) {
                  Navigator.pop(context, next);
                }
              },
              child: Text(
                learningText(
                  'WikiVocab и другие тесты',
                  'WikiVocab and other tests',
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
  if (selection != -1 && selection != -2) return selection;
  if (!context.mounted) return null;
  final selectedCheck = selection == -2
      ? await PlacementCheck.fromOpenVlt()
      : check;
  if (!context.mounted || selectedCheck == null) return null;
  final suggested = await _placement(
    context,
    selectedCheck,
    openVlt: selection == -2,
  );
  if (suggested == null || !context.mounted) return null;
  return showDialog<int>(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(
        learningText('Выберите стартовый набор', 'Choose a starting set'),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            learningText(
              'Верных ответов по группам: ${selectedCheck.rightPerBand.map((n) => '$n/$placementItemsPerBand').join(' · ')}',
              'Correct by group: ${selectedCheck.rightPerBand.map((n) => '$n/$placementItemsPerBand').join(' · ')}',
            ),
          ),
        ),
        for (var index = 0; index < selectedCheck.bandCount; index++)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, index),
            child: Text(
              selection == -1 && index == suggested
                  ? '${learningBandName(index)} · ${learningText('рекомендовано', 'recommended')}'
                  : learningBandName(index),
            ),
          ),
      ],
    ),
  );
}

Future<int?> _otherTests(
  BuildContext context, {
  required String lang,
  required Uri? wiki,
  required Uri? openVlt,
  required Uri? lexTale,
  required Uri? itt,
  required bool hasLocalCheck,
  required bool hasOpenVltExercise,
}) => showDialog<int>(
  context: context,
  builder: (context) => SimpleDialog(
    title: Text(
      learningText('Другие словарные тесты', 'Other vocabulary tests'),
    ),
    children: [
      if (wiki != null)
        SimpleDialogOption(
          onPressed: () async {
            final findSet = await showWikiVocabCheck(
              context,
              language: lang,
              canFindStartingSet: hasLocalCheck,
              openOriginal: () => _openTest(context, wiki),
            );
            if (context.mounted && findSet == true) {
              Navigator.pop(context, -1);
            }
          },
          child: _testDescription(
            context,
            'WikiVocab',
            learningText(
              '60 заданий: отличить реальные слова от вымышленных.',
              '60 items: distinguish real words from invented ones.',
            ),
          ),
        ),
      if (openVlt != null && hasOpenVltExercise)
        SimpleDialogOption(
          onPressed: () => Navigator.pop(context, -2),
          child: _testDescription(
            context,
            learningText(
              'Вписать слова по материалам OpenVLT',
              'Type words from OpenVLT materials',
            ),
            learningText(
              'Восстановить пропущенное английское слово.',
              'PsyGames exercise: recall English words in sentences.',
            ),
          ),
        ),
      if (openVlt != null)
        SimpleDialogOption(
          onPressed: () => _openTest(context, openVlt),
          child: _testDescription(
            context,
            learningText(
              'OpenVLT на сайте авторов',
              'OpenVLT on the original site',
            ),
            learningText(
              'Адаптивный тест по английскому. Нужен вход на сайте EnglishCentral.',
              'Adaptive English test. Sign in on EnglishCentral.',
            ),
          ),
        ),
      if (itt != null)
        SimpleDialogOption(
          onPressed: () => _openTest(context, itt),
          child: _testDescription(
            context,
            'ITT Leipzig',
            learningText(
              'Тесты на понимание и подбор слов. Выберите язык на сайте.',
              'Tests of receptive and productive vocabulary. Choose a language on the site.',
            ),
          ),
        ),
      if (lexTale != null)
        SimpleDialogOption(
          onPressed: () => _openTest(context, lexTale),
          child: _testDescription(
            context,
            'LexTALE · GitHub Pages',
            learningText(
              'Узнавание слов. Выберите язык в браузере.',
              'Word recognition in your browser. Choose your language on the site.',
            ),
          ),
        ),
    ],
  ),
);

Widget _testDescription(
  BuildContext context,
  String title,
  String description,
) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(title, style: Theme.of(context).textTheme.titleSmall),
    Text(description),
  ],
);

String learningBandName(int band) => switch (band) {
  0 => learningText('Базовые слова', 'Basic words'),
  1 => learningText('База уже знакома', 'I know the basics'),
  _ => learningText('Менее частотные слова', 'Less common words'),
};

String? learningBandStatus(
  LearningStore store,
  String language,
  LanguageLearning learning,
) {
  final progress = store.progress(language, learning);
  if (learning.startGroup == null || progress == null) return null;
  if (progress.complete) {
    return learningText('Все наборы открыты', 'All sets unlocked');
  }
  return learningText(
    '${learningBandName(progress.group)} · До перехода: ${progress.mastered}/${progress.needed}',
    '${learningBandName(progress.group)} · Next set: ${progress.mastered}/${progress.needed}',
  );
}

Future<int?> _placement(
  BuildContext context,
  PlacementCheck check, {
  required bool openVlt,
}) {
  var entered = '';
  return showDialog<int>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        final question = check.question;
        void answer(String? choice) {
          entered = '';
          if (check.answer(choice)) {
            Navigator.pop(context, check.recommendation);
          } else {
            setState(() {});
          }
        }

        return AlertDialog(
          scrollable: true,
          title: Text(
            openVlt
                ? learningText(
                    'По материалам OpenVLT',
                    'From OpenVLT materials',
                  )
                : learningText(
                    'Проверка слов PsyGames',
                    'PsyGames vocabulary check',
                  ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${learningBandName(check.band)} · ${check.number}/$placementItemsPerBand',
              ),
              const SizedBox(height: 12),
              Text(
                question.word,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              if (question.hint case final hint?) ...[
                Text(hint),
                const SizedBox(height: 12),
                TextFormField(
                  key: ValueKey(question.id),
                  autocorrect: false,
                  enableSuggestions: false,
                  onChanged: (value) => entered = value,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (value) {
                    if (value.trim().isNotEmpty) answer(value);
                  },
                  decoration: InputDecoration(
                    labelText: learningText('Введите слово', 'Type the word'),
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () {
                    if (entered.trim().isNotEmpty) answer(entered);
                  },
                  child: Text(learningText('Ответить', 'Answer')),
                ),
              ],
              for (final option in question.options) ...[
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                  ),
                  onPressed: () => answer(option),
                  child: Text(option),
                ),
                const SizedBox(height: 6),
              ],
              TextButton(
                onPressed: () => answer(null),
                child: Text(learningText('Не знаю', 'I don’t know')),
              ),
            ],
          ),
        );
      },
    ),
  );
}

Future<void> _openTest(BuildContext context, Uri url) async {
  try {
    if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
  } catch (_) {
    // Platforms without an external browser show the same fallback.
  }
  if (!context.mounted) return;
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
    SnackBar(
      content: Text(
        learningText(
          'Не удалось открыть сайт теста',
          'Could not open the test site',
        ),
      ),
    ),
  );
}

void showLearningEmpty(BuildContext context) {
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
    SnackBar(
      content: Text(
        learningText(
          'Нет подходящих слов для этой партии. Попробуйте другую игру или вернитесь к повтору позже.',
          'No words fit this round. Try another game or come back for reviews later.',
        ),
      ),
    ),
  );
}
