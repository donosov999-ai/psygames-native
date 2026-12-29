import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:practice_kit/practice_kit.dart';

/// Светящееся тело в движении вместо фигуры из палочек (Денис, 30.12.2026).
///
/// Кадры всех шагов: `--dart-define=BODY_SHOTS=<папка>`.
const _shots = String.fromEnvironment('BODY_SHOTS');

/// Покадровое движение «Подвижности»: `--dart-define=BODY_MOVIE=<папка>`.
const _movie = String.fromEnvironment('BODY_MOVIE');
const _frame = Key('frame');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Practices engine;
  final steps = <(String, String, Json)>[];
  setUpAll(() async {
    engine = Practices(
      jsonDecode(await rootBundle.loadString(practiceCatalogAsset)),
    );
    for (final set in bodyMotionSets) {
      for (final program in objects(
        objects(engine.catalog).firstWhere((s) => s['id'] == set)['programs'],
      )) {
        for (final step in objects(program['steps'])) {
          steps.add((set, program['id'], step));
        }
      }
    }
  });

  Future<void> show(
    WidgetTester t,
    (String, String, Json) step,
    double progress, {
    bool on = true,
    Color back = const Color(0xff0b1a35),
  }) => t.pumpWidget(
    MaterialApp(
      home: RepaintBoundary(
        key: _frame,
        child: ColoredBox(
          color: back,
          child: PracticeStage(
            engine: engine,
            bodyMotion: on,
            elapsed: 0,
            cues: [
              {
                'setId': step.$1,
                'programId': step.$2,
                'stepId': step.$3['id'],
                'title': '',
                'progress': progress,
              },
            ],
          ),
        ),
      ),
    ),
  );

  Future<ByteData> pixels(WidgetTester t, [String? save]) async {
    final b = t.renderObject<RenderRepaintBoundary>(find.byKey(_frame));
    return (await t.runAsync(() async {
      final i = await b.toImage();
      if (save != null) {
        final png = await i.toByteData(format: ui.ImageByteFormat.png);
        File(save).writeAsBytesSync(png!.buffer.asUint8List());
      }
      return (await i.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    }))!;
  }

  Future<void> loaded(WidgetTester t) async {
    for (var i = 0; i < 40; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await t.pump();
      final paint = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is BodyMotionPainter,
      );
      if ((t.widget<CustomPaint>(paint).painter! as BodyMotionPainter).image !=
          null) {
        return;
      }
    }
    fail('рисунок тела не загрузился');
  }

  testWidgets('на каждом шаге — тело, а не палочки; без ошибок рисования', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 440);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    expect(steps, hasLength(42));
    for (final step in steps) {
      for (final p in [0.0, .2, .4, .65, 1.0]) {
        await show(t, step, p);
        await loaded(t);
        expect(find.byType(PracticeArtwork), findsNothing);
        expect(t.takeException(), isNull);
        if (_shots.isNotEmpty) {
          await pixels(t, '$_shots/${step.$2}__${step.$3['id']}__$p.png');
        }
      }
    }
  });

  if (_movie.isNotEmpty) {
    testWidgets('кадры движения', (t) async {
      t.view.physicalSize = const Size(390, 440);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      for (final step in steps.where((s) => s.$1 == 'mobility')) {
        for (var i = 0; i < 80; i++) {
          await show(t, step, i / 80);
          await loaded(t);
          await pixels(
            t,
            '$_movie/${step.$3['id']}-${'$i'.padLeft(3, '0')}.png',
          );
        }
      }
    });
  }

  test('шаги с движением двигают тело, начало и конец — в покое', () {
    const points = [
      Offset(.335, .3),
      Offset(.665, .3),
      Offset(.5, .08),
      Offset(.7, .4),
      Offset(.1, .85),
      Offset(.36, 1.45),
      Offset(.64, 1.45),
    ];
    for (final step in steps) {
      final scene = bodyScene(step.$2, step.$3['id']);
      final ms = step.$3['durationMs'] as int;
      double shift(double progress) => points
          .map((p) => (moveBody(p, scene, progress, ms) - p).distance)
          .reduce((a, b) => a > b ? a : b);
      final name = '${step.$2}/${step.$3['id']}';
      expect(shift(0), lessThan(.001), reason: name);
      expect(shift(1), lessThan(.001), reason: name);
      if (![BodyMove.none, BodyMove.breathe].contains(scene.move)) {
        final most = [
          for (var i = 1; i < 40; i++) shift(i / 40),
        ].reduce((a, b) => a > b ? a : b);
        expect(most, greaterThan(.01), reason: name);
      }
    }
    // «Подвижность» двигается вся, кроме шагов отдыха.
    for (final step in steps.where((s) => s.$1 == 'mobility')) {
      final still = [
        BodyMove.none,
        BodyMove.breathe,
      ].contains(bodyScene(step.$2, step.$3['id']).move);
      expect(still, ['release', 'neutral', 'rest'].contains(step.$3['id']));
    }
  });

  testWidgets('без разрешения приложения вид прежний', (t) async {
    await show(t, steps.first, .3, on: false);
    expect(find.byType(PracticeArtwork), findsOneWidget);
    expect(find.byType(BodyMotionVisual), findsNothing);
  });
}
