import '../search_runner/level.dart';
import '../visual_search/model.dart' show createRng, vsErrorsAllowed;
import 'pilot_run.dart';

/// The same windows generated for the search trail, placed above a real 3D
/// road. The independent Visual Search pilot uses the intro shape-only band.
class VisualRunner extends GateRun {
  VisualRunner._(this.windows)
    : super(
        GateLesson(
          id: 735,
          goal: windows.length - vsErrorsAllowed,
          firstGate: 39,
          gap: 40,
          speed: 7,
          questions: [
            for (final row in windows) RunnerQuestion('⌕', labels, row.answer),
          ],
        ),
      );

  factory VisualRunner(String seed) {
    final rng = createRng('visual-runner:$seed');
    return VisualRunner._(
      List.unmodifiable([
        for (var i = 0; i < 4; i++) makeVisualSearchStation(1, rng),
      ]),
    );
  }

  static const labels = ['A', 'B', 'C'];
  final List<WindowsRow> windows;
  WindowsRow? get current =>
      road.nextRow < windows.length ? windows[road.nextRow] : null;
}
