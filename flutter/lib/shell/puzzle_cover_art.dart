import 'package:flutter/material.dart';

/// Stable artwork bindings for the logic collection. No user-visible labels,
/// launch arguments, or progress keys are derived from this table.
abstract final class PuzzleCoverArt {
  static const directory = 'assets/hub_art/puzzle_covers';

  static const routes = <String, String>{
    '/games/strip-magnets': '106',
    '/games/anagrams?mode=linked-grid': '110',
    '/games/mobile-balance': '119',
    '/games/anagrams?mode=honeycomb': '134',
    '/games/broken-calculator': '136',
    '/games/rolling-maze': '140',
    '/games/tent-pairs': '022',
    '/games/colored-mines': '063',
    '/games/tower-product': '077',
    '/games/program-robot': '061',
    '/games/counting-circles': '642-circles',
    '/games/tower-minimax': '047',
    '/games/square-gardens': '086',
    '/games/sudoku-flame-path': 'wsc-01',
    '/games/sudoku-pinocchio': 'wsc-02',
    '/games/sudoku-creasing': 'wsc-03',
    '/games/sudoku-alternating-stripes': 'wsc-04',
    '/games/sudoku-clone': 'wsc-05-clone',
    '/games/sudoku-anti-clone': 'wsc-05-anti',
    '/games/word-connections': '028',
    '/games/semantic-sort?mode=odd-word': '039',
    '/games/anagrams?mode=links': '052',
    '/games/matchstick-math': '010',
    '/games/number-triplets': '088',
    '/games/logical-fleet': '002',
    '/games/pentomino': '009',
    '/games/card-layout': '084',
    '/games/navigator-hex-rally': '104',
    '/games/spatial-pyramid': '107',
    '/games/navigator-column-maze': '115',
    '/games/spatial-cuboid-snakes': '118',
    '/games/navigator-dice-route': '126',
    '/games/spatial-hex-reassembly': '130',
    '/games/spatial-counted-loop': '131',
    '/games/cube-face-route': '132',
    '/games/spatial-polyhedron-fly': '137',
    '/games/spatial-slide-pipe': '138',
    '/games/spatial-hidden-snake': '005',
    '/games/spatial-keypad-swap': '008',
    '/games/spatial-prime-snakes': '024',
    '/games/spatial-symmetric-line': '033',
    '/games/flip-switch-panel': '035',
    '/games/cube-marked-route': '036',
    '/games/spatial-section-snake': '045',
    '/games/navigator-stone-route': '056',
    '/games/spatial-honeycomb-loops': '059',
    '/games/navigator-hex-cycle': '067',
    '/games/spatial-striped-snake': '070',
    '/games/spatial-marked-hex-loop': '074',
    '/games/spatial-hex-arrows': '076',
    '/games/spatial-unique-route': '080',
    '/games/spatial-arrow-loop': '089',
    '/games/navigator-jump-sums': '090',
    '/games/spatial-cube-number-loop': '092',
    '/games/spatial-city-wall': '095',
    '/games/spatial-robot-loop': '099',
    '/games/spatial-triangle-cuts': '007',
    '/games/spatial-four-winds': '011',
    '/games/spatial-fewest-cuts': '017',
    '/games/spatial-pinball': '020',
    '/games/spatial-polygon-corners': '023',
    '/games/spatial-weather-vanes': '025',
    '/games/spatial-clock-sectors': '030',
    '/games/spatial-four-lamps': '038',
    '/games/spatial-similar-cuts': '041',
    '/games/spatial-five-rings': '042',
    '/games/spatial-triangle-labels': '051',
    '/games/spatial-digit-reassembly': '054',
    '/games/spatial-distances': '057',
    '/games/spatial-ten-pieces': '094',
    '/games/honeycomb-differences': '001',
    '/games/product-search': '003',
    '/games/abc-second': '004',
    '/games/cross-sums': '012',
    '/games/number-location': '015',
    '/games/nurikabe': '016',
    '/games/abc-diagonal': '027',
    '/games/magic-edge-sums': '029',
    '/games/square-differences': '046',
    '/games/exact-differences': '050',
    '/games/figure-differences': '058',
    '/games/jigsaw-latin': '060',
    '/games/street-map': '081',
    '/games/abc-hexagon': '083',
    '/games/letter-kakuro': '093',
    '/games/grid-ribbons': '096',
    '/games/rain-clouds': '105',
    '/games/easy-sums': '113',
    '/games/magic-pieces': '124',
    '/games/hex-kakuro': '135',
  };

  static String path(String id) => '$directory/$id.webp';

  static String? forRoute(String route) => switch (routes[route]) {
    final id? => path(id),
    null => null,
  };
}

/// Decorative square thumbnail. Its adjacent text/tooltip remains the
/// accessible name. The icon is kept if the raster cannot be decoded.
class PuzzleCover extends StatelessWidget {
  const PuzzleCover(this.id, {super.key, this.size = 28, this.fallback});

  final String id;
  final double size;
  final Widget? fallback;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(6),
    child: Image.asset(
      PuzzleCoverArt.path(id),
      key: ValueKey('puzzle-cover-$id'),
      width: size,
      height: size,
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) =>
          fallback ??
          SizedBox.square(
            dimension: size,
            child: const Icon(Icons.extension, size: 18),
          ),
    ),
  );
}

class PuzzleCoverLabel extends StatelessWidget {
  const PuzzleCoverLabel(this.id, this.title, {super.key, this.size = 26});

  final String id;
  final String title;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      PuzzleCover(id, size: size),
      const SizedBox(width: 8),
      Flexible(
        child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
      ),
    ],
  );
}
