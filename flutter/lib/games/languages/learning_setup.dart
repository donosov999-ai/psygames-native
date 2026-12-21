import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import 'lang_names.dart';
import 'learning_profile.dart';
import 'learning_course.dart';
import 'placement_sources.dart';
import 'placement_check.dart';
import 'wiki_vocab_check.dart';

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
  String words(Iterable<String> ids) => ids
      .map((id) => example[id]?[lang] ?? '')
      .where((word) => word.isNotEmpty)
      .take(3)
      .join(' · ');
  final bands = course.bands[lang];
  final ranked = bands == null
      ? orderedVocabulary(vocabulary, lang, 0, course: course)
      : const <String>[];
  final ordered = bands ?? [ranked.take(20).toList(), ranked.skip(20).toList()];
  var total = 0;
  final milestones = [for (final band in ordered) total += band.length];
  final hasWordRecognition = wordRecognitionAsset(lang) != null;
  final hasOpenVltExercise = lang == 'en' && bands != null;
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
      title: Text(L.t('pgStudyWhereToStart')),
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
              label: Text(L.t('pgStudyCheckMyVocabulary')),
            ),
            Text(
              L.f('pgStudyPlacementQuestionCount', {
                'value1': '$placementItemsPerBand',
                'value2': '${check.bandCount * placementItemsPerBand}',
              }),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
          ],
          Text(
            L.t('pgStudyChooseASetManually'),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          for (final (index, band) in ordered.indexed)
            if (index == 0 || band.isNotEmpty)
              ListTile(
                key: Key('learning-start-group-$index'),
                contentPadding: EdgeInsets.zero,
                title: Text(learningBandName(index)),
                subtitle: Text(
                  [
                    if (bands != null)
                      L.f('pgStudyVocabularyMilestone', {
                        'value1': '${milestones[index]}',
                      }),
                    if (words(band) case final sample when sample.isNotEmpty)
                      sample,
                  ].join(' · '),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.pop(context, index),
              ),
          if (hasWordRecognition || hasOpenVltExercise) ...[
            const Divider(),
            OutlinedButton(
              onPressed: () async {
                final next = await _otherTests(
                  context,
                  lang: lang,
                  hasWordRecognition: hasWordRecognition,
                  hasLocalCheck: check != null,
                  hasOpenVltExercise: hasOpenVltExercise,
                );
                if (next != null && context.mounted) {
                  Navigator.pop(context, next);
                }
              },
              child: Text(L.t('pgStudyOtherVocabularyTests')),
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
      title: Text(L.t('pgStudyChooseAStartingSet')),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            L.f('pgStudyCorrectByGroup', {
              'value1': selectedCheck.rightPerBand
                  .map((n) => '$n/$placementItemsPerBand')
                  .join(' · '),
            }),
          ),
        ),
        for (var index = 0; index < ordered.length; index++)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, index),
            child: Text(
              selection == -1 && index == suggested
                  ? '${learningBandName(index)} · ${L.t('pgStudyRecommended')}'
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
  required bool hasWordRecognition,
  required bool hasLocalCheck,
  required bool hasOpenVltExercise,
}) => showDialog<int>(
  context: context,
  builder: (context) => SimpleDialog(
    title: Text(L.t('pgStudyOtherVocabularyTests')),
    children: [
      if (hasWordRecognition)
        SimpleDialogOption(
          onPressed: () async {
            final findSet = await showWikiVocabCheck(
              context,
              language: lang,
              canFindStartingSet: hasLocalCheck,
            );
            if (context.mounted && findSet == true) {
              Navigator.pop(context, -1);
            }
          },
          child: _testDescription(
            context,
            L.t('pgStudyWordRecognition'),
            L.t('pgStudyItemsDistinguishRealWordsFrom'),
          ),
        ),
      if (hasOpenVltExercise)
        SimpleDialogOption(
          onPressed: () => Navigator.pop(context, -2),
          child: _testDescription(
            context,
            L.t('pgStudyTypeWordsFromOpenvltMaterials'),
            L.t('pgStudyPsygamesExerciseRecallEnglishWords'),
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
  0 => L.t('pgStudyLevelBeginner'),
  1 => L.t('pgStudyLevelElementary'),
  2 => L.t('pgStudyLevelIntermediate'),
  _ => L.t('pgStudyLevelUpperIntermediate'),
};

String? learningBandStatus(
  LearningStore store,
  String language,
  LanguageLearning learning,
) {
  final progress = store.progress(language, learning);
  if (learning.startGroup == null || progress == null) return null;
  if (progress.complete) {
    return L.t('pgStudyAllSetsUnlocked');
  }
  return L.f('pgStudyNextSet', {
    'value1': learningBandName(progress.group),
    'value2': '${progress.mastered}',
    'value3': '${progress.needed}',
  });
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
                ? L.t('pgStudyFromOpenvltMaterials')
                : L.t('pgStudyPsygamesVocabularyCheck'),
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
                    labelText: L.t('pgStudyTypeTheWord'),
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () {
                    if (entered.trim().isNotEmpty) answer(entered);
                  },
                  child: Text(L.t('pgStudyAnswer')),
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
                child: Text(L.t('pgStudyIDonTKnow')),
              ),
            ],
          ),
        );
      },
    ),
  );
}

void showLearningEmpty(BuildContext context) {
  ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(L.t('pgStudyNoWordsFitThisRound'))));
}

/// Честный конец доступной части курса анаграмм: контент закончился
/// структурно, а не «не подобрался в этой партии». Не путать с
/// [showLearningEmpty], которая предлагает вернуться позже.
void showCourseEnd(BuildContext context) {
  ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(L.t('anagramCourseEnd'))));
}

/// Пустая раздача курса: [courseEnd] — признак структурного конца доступной
/// части; тогда объясняем конец курса, иначе оставляем прежнее сообщение.
Future<void> showCourseEmpty(
  BuildContext context,
  Future<bool> courseEnd,
) async {
  final ended = await courseEnd;
  if (!context.mounted) return;
  ended ? showCourseEnd(context) : showLearningEmpty(context);
}
