import '../../shell/l10n.dart';
import '../sort_tubes/board.dart';
import 'road_theme.dart';

enum TubeRunnerMode {
  water(TubeSkin.water, 731, '/games/water-sort-runner', waterRoadTheme),
  balls(TubeSkin.balls, 732, '/games/ball-sort-runner', ballsRoadTheme),
  nuts(TubeSkin.nuts, 733, '/games/nut-sort-runner', nutsRoadTheme);

  const TubeRunnerMode(this.skin, this.roadId, this.route, this.theme);
  final TubeSkin skin;
  final int roadId;
  final String route;
  final RunnerRoadTheme theme;

  String get title => switch (this) {
    water => L.t('runnerPilotWater'),
    balls => L.t('runnerPilotBalls'),
    nuts => L.t('runnerPilotNuts'),
  };

  String get description => switch (this) {
    water => L.t('runnerPilotWaterDesc'),
    balls => L.t('runnerPilotBallsDesc'),
    nuts => L.t('runnerPilotNutsDesc'),
  };

  String get sourceLabel => switch (this) {
    water => L.t('runnerWaterSource'),
    balls => L.t('runnerBallsSource'),
    nuts => L.t('runnerNutsSource'),
  };

  String get transferLabel =>
      this == water ? L.t('runnerWaterPoured') : L.t('runnerTubeMoved');
  String get undoLabel =>
      this == water ? L.t('runnerWaterUndo') : L.t('runnerTubeUndo');

  String? assetFor(PieceColor piece) => switch (this) {
    water => null,
    balls => 'assets/balls/glossy-${piece.piece}.webp',
    nuts => 'assets/nuts/nut-${piece.piece}.webp',
  };
}
