import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import 'open_response_runner.dart';

class OpenResponseHud extends StatelessWidget {
  const OpenResponseHud({
    super.key,
    required this.run,
    required this.ink,
    required this.onEdit,
  });

  final OpenResponseRunner run;
  final Color ink;
  final VoidCallback onEdit;

  Text _label(String text, {String? id}) => Text(
    text,
    key: id == null ? null : ValueKey(id),
    textAlign: TextAlign.center,
    style: TextStyle(color: ink, fontWeight: FontWeight.w700),
  );

  @override
  Widget build(BuildContext context) {
    final story = run is StoryRecallRoad ? run as StoryRecallRoad : null;
    final fluency = run is PhonemicFluencyRoad
        ? run as PhonemicFluencyRoad
        : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (story != null) ...[
          _label(
            L.t(switch (story.stage) {
              StoryRoadStage.read => 'storyReadPhase',
              StoryRoadStage.distract => 'storyDistractor1',
              StoryRoadStage.distractAgain => 'storyDistractor2',
              StoryRoadStage.recall => 'runnerStoryImmediate',
              StoryRoadStage.recallAgain => 'runnerStoryDelayed',
            }),
            id: 'runner-open-stage',
          ),
          if (story.reading || story.distracting)
            _label('${story.secondsLeft} ${L.t('secShort')}'),
          if (story.reading)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360, maxHeight: 148),
              child: Scrollbar(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  child: _label(
                    story.story.textFor(story.lang),
                    id: 'runner-story-text',
                  ),
                ),
              ),
            ),
          if (story.distracting)
            _label(story.math.text, id: 'runner-story-math'),
        ],
        if (fluency != null) ...[
          _label(
            '${fluency.letter} · ${fluency.secondsLeft} ${L.t('secShort')}',
            id: 'runner-open-stage',
          ),
          if (fluency.last case final word?)
            _label(
              '${word.valid ? '✓' : '×'} ${word.word}',
              id: 'runner-fluency-last',
            ),
        ],
        if (run.acceptingDraft) ...[
          if (run.draft.isNotEmpty)
            Text(
              run.draft,
              key: const Key('runner-open-draft'),
              style: TextStyle(color: ink),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          TextButton.icon(
            key: const Key('runner-open-editor'),
            onPressed: run.canEdit ? onEdit : null,
            style: TextButton.styleFrom(foregroundColor: ink),
            icon: const Icon(Icons.edit_outlined),
            label: Text(L.t('runnerOpenEditor')),
          ),
        ],
      ],
    );
  }
}

class RunnerDraftDialog extends StatefulWidget {
  const RunnerDraftDialog({super.key, required this.run});
  final OpenResponseRunner run;

  @override
  State<RunnerDraftDialog> createState() => _RunnerDraftDialogState();
}

class _RunnerDraftDialogState extends State<RunnerDraftDialog> {
  late String _draft = widget.run.draft;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(L.t('runnerOpenEditor')),
    content: TextFormField(
      key: const Key('runner-open-input'),
      initialValue: _draft,
      onChanged: (value) => _draft = value,
      onFieldSubmitted: widget.run.multiline ? null : (_) => _keep(),
      autofocus: true,
      minLines: widget.run.multiline ? 3 : 1,
      maxLines: widget.run.multiline ? 5 : 1,
      decoration: InputDecoration(hintText: L.t(widget.run.editorHintKey)),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(L.t('btn_cancel')),
      ),
      FilledButton(
        key: const Key('runner-open-keep'),
        onPressed: _keep,
        child: Text(L.t('runnerOpenKeep')),
      ),
    ],
  );

  void _keep() => Navigator.pop(context, _draft);
}
