import 'dart:math' as math;

import 'rng.dart';
import 'task.dart';

class PrismOption {
  const PrismOption(this.cap, this.band, {required this.isMatch});

  final String cap;
  final List<String> band;
  final bool isMatch;
}

class PrismNetTask implements MentalRotationTask {
  const PrismNetTask({
    required this.top,
    required this.bottom,
    required this.band,
    required this.topAt,
    required this.bottomAt,
    required this.options,
    required this.correctIdx,
  });

  final String top;
  final String bottom;
  final List<String> band;
  final int topAt;
  final int bottomAt;
  final List<PrismOption> options;

  int get faceCount => band.length + 2;

  @override
  TaskKind get kind => TaskKind.net;

  @override
  final int correctIdx;
}

/// The assembled drawing uses the near edges of the same regular polygon.
List<int> visiblePrismSides(int sides) => [
  for (var i = 0; i < sides; i++)
    if (math.cos(2 * math.pi * i / sides) > 1e-8) i,
];

String prismViewKey(String cap, List<String> band) =>
    [cap, for (final side in visiblePrismSides(band.length)) band[side]].join();

List<String> _rotateBand(List<String> band, int by) => [
  ...band.skip(by),
  ...band.take(by),
];

/// Folding the rectangular strip preserves its cyclic order. From the other
/// end the order reverses. Score only the labels the drawing actually shows.
Set<String> legalPrismViews(String top, String bottom, List<String> band) => {
  for (var i = 0; i < band.length; i++) ...[
    prismViewKey(top, _rotateBand(band, i)),
    prismViewKey(bottom, _rotateBand(band.reversed.toList(), i)),
  ],
};

PrismNetTask buildPrismNetTask(int sides, int stage, Rng rng) {
  final marks = shuffle(rng, 'ABCDEFGHIJ'.substring(0, sides + 2).split(''));
  final band = marks.sublist(2);
  final truth = _rotateBand(
    band,
    stage == 1 ? 0 : randomInt(rng, 1, sides - 1),
  );
  final visible = visiblePrismSides(sides);
  final legal = legalPrismViews(marks[0], marks[1], band);
  final seen = {prismViewKey(marks[0], truth)};
  final options = [PrismOption(marks[0], truth, isMatch: true)];

  // Early answers include obvious mismatches. Later answers share the cap
  // and differ only by a swap involving at least one visible side.
  if (stage <= 2) {
    final swapped = [...truth]..[0] = marks[0];
    options.add(PrismOption(truth.first, swapped, isMatch: false));
    seen.add(prismViewKey(truth.first, swapped));
  }
  final swaps = [
    for (final i in visible)
      for (var j = 0; j < sides; j++)
        if (j != i) (i, j),
  ];
  final count = stage == 4 ? 4 : 3;
  for (final (i, j) in shuffle(rng, swaps)) {
    if (options.length == count) break;
    final wrong = [...truth];
    wrong[i] = truth[j];
    wrong[j] = truth[i];
    final key = prismViewKey(marks[0], wrong);
    if (!legal.contains(key) && seen.add(key)) {
      options.add(PrismOption(marks[0], wrong, isMatch: false));
    }
  }
  if (options.length != count) throw StateError('Insufficient prism options');
  final mixed = shuffle(rng, options);
  return PrismNetTask(
    top: marks[0],
    bottom: marks[1],
    band: band,
    topAt: stage == 1 ? 0 : randomInt(rng, 1, sides - 1),
    bottomAt: stage < 3 ? 0 : randomInt(rng, 1, sides - 1),
    options: mixed,
    correctIdx: mixed.indexWhere((option) => option.isMatch),
  );
}
