import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/sudoku/trail_plan.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';

const mark = LevelSectorLandmark(
  towerAsset: 'assets/trail_landmarks/meowdoku-tower.webp',
  guideAsset: 'assets/trail_landmarks/meowdoku-guide.webp',
  destination: 'Мяудоку',
);
const sectors = [
  LevelSector(from: 89, to: 92, name: 'Диагонали'),
  LevelSector(from: 93, to: 98, name: 'Кошки', landmark: mark),
];

Finder byKey(String id) => find.byKey(Key(id));

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await L.load('ru');
  });

  test(
    'the assets are bundled and the authored boundary is still 92→93',
    () async {
      for (final path in [mark.towerAsset, mark.guideAsset]) {
        expect((await rootBundle.load(path)).lengthInBytes, greaterThan(1000));
      }
      final plan = SudokuTrailPlan.decode(
        await rootBundle.loadString(SudokuTrailPlan.asset),
      );
      expect(plan.steps[91].route, '/games/sudoku');
      expect(plan.steps[92].route, '/games/cats');
    },
  );

  for (final reduced in [false, true]) {
    testWidgets(
      'arrival only at the sector boundary; reduced motion=$reduced',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(312, 568);
        addTearDown(t.view.reset);
        late BuildContext context;
        await t.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
              child: child!,
            ),
            home: Builder(
              builder: (c) {
                context = c;
                return const Scaffold(body: Text('board'));
              },
            ),
          ),
        );

        final tower = byKey('level-sector-landmark-93');
        final greeting = byKey('level-sector-greeting-93');
        final purpleCat = byKey('level-map-synapse');
        final journey = presentLevelJourney(
          context,
          unlock: (from: 92, to: 93, stars: 2),
          best: 93,
          last: 100,
          stars: const {89: 3},
          sectors: sectors,
        );
        await t.pump();
        await t.pump(const Duration(milliseconds: 220));
        expect(tower, findsOneWidget);
        expect(purpleCat, findsOneWidget);
        if (!reduced) expect(greeting, findsNothing);
        for (var i = 0; i < 24 && greeting.evaluate().isEmpty; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(greeting, findsOneWidget);
        expect(find.text('Дальше — Мяудоку'), findsOneWidget);
        expect(
          t.getRect(greeting).overlaps(t.getRect(byKey('level-node-92'))),
          isFalse,
        );
        expect(
          t.getRect(byKey('level-map')).contains(t.getCenter(greeting)),
          isTrue,
        );
        expect(t.takeException(), isNull);
        await t.pump(VictoryTrailTiming.destination);
        await t.pumpAndSettle();
        expect(await journey, isTrue);
        expect(greeting, findsNothing);

        final next = presentLevelJourney(
          context,
          unlock: (from: 93, to: 94, stars: 3),
          best: 94,
          last: 100,
          stars: const {},
          sectors: sectors,
        );
        for (var i = 0; i < 33; i++) {
          await t.pump(const Duration(milliseconds: 100));
          expect(greeting, findsNothing);
        }
        await t.pumpAndSettle();
        expect(await next, isTrue);
      },
    );
  }
}
