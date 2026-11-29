import '../../shell/hub_screen.dart';

/// Groups from the approved numbered review. Only their hub entries merge:
/// workouts and saves still use the original game routes and level keys.
const countingModeGroups = [
  HubModeGroup('countingGroupShade', [
    '/games/puzzles?mode=Mosaic', // 08
    '/games/puzzles?mode=Pattern', // 09 (Nonogram)
  ]),
  HubModeGroup('countingGroupPartition', [
    '/games/puzzles?mode=Rectangles', // 14
    '/games/puzzles?mode=Palisade', // 15
  ]),
];
