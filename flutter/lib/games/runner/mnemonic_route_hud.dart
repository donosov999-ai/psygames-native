import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../faces_names/face_painter.dart';
import '../faces_names/model.dart';
import '../memory_palace/model.dart';
import '../memory_palace/screen.dart' show PalaceItemShape;
import 'mnemonic_route_runner.dart';

class MnemonicRouteHud extends StatelessWidget {
  const MnemonicRouteHud({
    super.key,
    required this.run,
    required this.ink,
    this.onNextPage,
  });

  final MnemonicRouteRunner run;
  final Color ink;
  final VoidCallback? onNextPage;

  Text _line(String label, {String? id, double size = 15}) => Text(
    label,
    key: id == null ? null : ValueKey(id),
    textAlign: TextAlign.center,
    style: TextStyle(color: ink, fontSize: size, fontWeight: FontWeight.w700),
  );

  @override
  Widget build(BuildContext context) => switch (run) {
    final MemoryPalaceRunner palace => _palace(palace),
    final FacesNamesRunner faces => _faces(faces),
    _ => const SizedBox.shrink(),
  };

  Widget _palace(MemoryPalaceRunner palace) {
    final s = palace.session;
    final phase = s.phase;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _line(
          palace.t(switch (phase) {
            MemoryPalacePhase.route => 'routeTitle',
            MemoryPalacePhase.place => 'placeTitle',
            MemoryPalacePhase.study => 'studyTitle',
            MemoryPalacePhase.recallForward => 'forward',
            MemoryPalacePhase.transition => 'transitionTitle',
            MemoryPalacePhase.recallReverse => 'reverse',
            _ => 'title',
          }),
          id: 'runner-palace-phase',
        ),
        if (palace.landmark case final locus?)
          _line(
            '${locus.order}. ${locus.title(palace.locale)}',
            id: 'runner-palace-landmark',
            size: 19,
          ),
        if (phase == MemoryPalacePhase.study)
          for (final (index, id) in s.finalizedPlacements!.indexed)
            _palacePair(
              s.round.loci[index].title(palace.locale),
              s.round.item(id)!,
              palace.locale,
            ),
        if (phase == MemoryPalacePhase.place || palace.recalling)
          Wrap(
            textDirection: TextDirection.ltr,
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 3,
            children: [
              for (final item in palace.laneItems)
                Row(
                  key: ValueKey('runner-palace-object-${item.id}'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PalaceItemShape(item: item, size: 19),
                    const SizedBox(width: 3),
                    _line(item.title(palace.locale), size: 12),
                  ],
                ),
            ],
          ),
        if (palace.recalling && palace.pageCount > 1)
          TextButton(
            key: const Key('runner-palace-page'),
            style: TextButton.styleFrom(foregroundColor: ink),
            onPressed: palace.canChangePage ? onNextPage : null,
            child: Text(
              '${L.t('runnerPalaceObjects')} ${palace.page + 1}/${palace.pageCount}',
            ),
          ),
      ],
    );
  }

  Widget _palacePair(String landmark, PalaceItem item, String locale) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      PalaceItemShape(item: item, size: 19),
      const SizedBox(width: 5),
      Flexible(child: _line('$landmark · ${item.title(locale)}', size: 13)),
    ],
  );

  Widget _portrait(FacesNamesRunner faces, Person person, double size) =>
      SyntheticFaceView(
        key: ValueKey('runner-faces-portrait-${person.id}'),
        face: person.face,
        size: size,
        label: faces.library.portrait(faces.locale, person.id),
      );

  Widget _faces(FacesNamesRunner faces) {
    final session = faces.session;
    final phase = session.phase;
    final profile = faces.profile;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _line(
          faces.t(switch (phase) {
            FacesNamesPhase.study => 'study',
            FacesNamesPhase.interference => 'interferenceBody',
            FacesNamesPhase.recognition => 'recognitionPrompt',
            FacesNamesPhase.nameRecall => 'namePrompt',
            FacesNamesPhase.factRecall => 'factPrompt',
            _ => 'title',
          }),
          id: 'runner-faces-phase',
        ),
        if (phase == FacesNamesPhase.interference)
          if (session.currentPrompt case final q?)
            _line('${q.left} + ${q.right}', id: 'runner-faces-sum', size: 25),
        if (phase == FacesNamesPhase.recognition)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            textDirection: TextDirection.ltr,
            children: [
              for (final (index, person) in faces.portraits.indexed)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _portrait(faces, person, 90),
                    _line(FacesNamesRunner.signs[index]),
                  ],
                ),
            ],
          ),
        if (profile != null) ...[
          _portrait(faces, profile, 100),
          if (phase == FacesNamesPhase.study ||
              phase == FacesNamesPhase.factRecall)
            _line(faces.name(profile), id: 'runner-faces-study-name'),
          if (phase == FacesNamesPhase.study)
            _line(
              faces.library.factText(faces.locale, profile.factId),
              size: 13,
            ),
        ],
      ],
    );
  }
}
