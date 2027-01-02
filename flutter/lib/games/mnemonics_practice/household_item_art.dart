import '../../shell/hub_art.dart';

const _drawnItems = {
  'book',
  'cup',
  'lamp',
  'boat',
  'bell',
  'kite',
  'crown',
  'clock',
  'camera',
  'feather',
  'shell',
  'compass',
  'violin',
  'pencil',
  'hourglass',
  'mushroom',
  'boot',
  'candle',
  'cactus',
  'ring',
  'umbrella',
  'scissors',
  'fork',
  'teapot',
  'strawhat',
  'mirror',
  'violet',
  'lemon',
  'walnut',
  'spoon',
  'ladder',
  'suitcase',
  'backpack',
  'brick',
  'honeyjar',
  'anchor',
  'envelope',
  'chair',
  'wateringcan',
};

/// The household practice reuses the authored item IDs, labels and colors.
/// Ranked Memory Palace continues to draw its original shape cues.
String? householdPracticeItemAsset(String id) {
  const directory = HubArt.championshipDirectory;
  return switch (id) {
    'apple' => '${directory}recall-apple.webp',
    'key' => '${directory}recall-key.webp',
    'leaf' => '${directory}recall-sprig.webp',
    _ when _drawnItems.contains(id) => '${directory}household-$id.webp',
    _ => null,
  };
}
