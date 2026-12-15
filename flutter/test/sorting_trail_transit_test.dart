import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/goods_sort/board.dart';
import 'package:psygames_flutter/games/goods_sort/screen.dart';
import 'package:psygames_flutter/games/sort_tubes/board.dart';
import 'package:psygames_flutter/games/sort_tubes/model.dart';
import 'package:psygames_flutter/games/sorting_hub/trail_task.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _hostId = 'sorting_transit_test';
const _open = Key('sorting-test-open');
const _captureDir = String.fromEnvironment('SORTING_TRAIL_CAPTURE');

class _TestEntry extends StatefulWidget {
  const _TestEntry(this.state, this.host, this.steps, {this.autoUntil = 0});
  final SharedState state;
  final LevelLadder host;
  final List<SortingTrailTask> steps;
  final int autoUntil;

  @override
  State<_TestEntry> createState() => _TestEntryState();
}

class _TestEntryState extends State<_TestEntry> {
  TransitOutcome? _last;

  Future<void> _run() async {
    while (mounted) {
      final task = widget.steps[widget.host.level - 1];
      final result = await LevelTransition.play(
        context,
        state: widget.state,
        host: widget.host,
        step: task.transit,
        buildGuest: task.buildGuest,
      );
      if (!mounted) return;
      setState(() => _last = result);
      if (result != TransitOutcome.passed ||
          widget.host.level > widget.autoUntil) {
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.steps[widget.host.level - 1].taskId),
          Text('${_last?.name ?? '-'}:${widget.host.level}'),
          TextButton(
            key: _open,
            onPressed: _run,
            child: const Text('Test trail entry'),
          ),
        ],
      ),
    ),
  );
}

Future<void> _ready(
  WidgetTester t,
  Finder field, {
  bool open = false,
  String? taskId,
}) async {
  bool ready() =>
      field.evaluate().isNotEmpty &&
      (taskId == null || GamePreset.str('trailTask') == taskId);
  await t.runAsync(() async {
    if (open) await t.tap(find.byKey(_open));
    for (var i = 0; i < 50; i++) {
      await t.pump(const Duration(milliseconds: 100));
      if (ready()) break;
      await Future<void>.delayed(const Duration(milliseconds: 15));
    }
  });
  expect(
    ready(),
    isTrue,
    reason: 'Expected the board for ${taskId ?? 'ordinary play'}',
  );
  await t.pumpAndSettle();
  final gotIt = find.text(L.t('ctaGotIt'));
  if (gotIt.evaluate().isNotEmpty) {
    await t.tap(gotIt);
    await t.pumpAndSettle();
  }
  expect(field, findsOneWidget);
}

Future<void> _tap(WidgetTester t, String from, String to) async {
  await t.tap(find.byKey(ValueKey(from)));
  await t.pump();
  await t.tap(find.byKey(ValueKey(to)));
  await t.pump();
}

List<TubeMove> _solution(TubeField field) {
  final queue = Queue<({TubeField field, List<TubeMove> path})>()
    ..add((field: field, path: []));
  final seen = {field.fieldKey()};
  while (queue.isNotEmpty) {
    final node = queue.removeFirst();
    if (node.field.isSolved) return node.path;
    for (final move in legalMoves(node.field)) {
      final next = sealDone(pour(node.field, move.from, move.to)!).field;
      if (seen.add(next.fieldKey())) {
        queue.add((field: next, path: [...node.path, move]));
      }
    }
  }
  throw StateError('Unsolvable tube board');
}

Future<void> _waitForResult(WidgetTester t, Finder result) async {
  for (var i = 0; i < 60 && result.evaluate().isEmpty; i++) {
    await t.pump(const Duration(milliseconds: 100));
    await t.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
  }
  await t.pumpAndSettle();
  expect(
    result,
    findsOneWidget,
    reason: 'Guest task: ${GamePreset.str('trailTask')}',
  );
}

Future<void> _capture(WidgetTester t, GlobalKey key, String file) async {
  if (_captureDir.isEmpty) return;
  await t.runAsync(() async {
    await Future.wait([
      for (final element in find.byType(Image).evaluate())
        precacheImage((element.widget as Image).image, element),
    ]).timeout(const Duration(seconds: 5));
    await t.pump();
    final image =
        await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary)
            .toImage(pixelRatio: 2);
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    File('$_captureDir/$file.png').writeAsBytesSync(png.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  late SharedState state;
  late SharedLevelStore store;
  late List<SortingTrailTask> steps;
  late List<Map<String, dynamic>> reports;

  setUpAll(() async {
    await L.load('ru');
    steps = await SortingTrailTask.load();
    if (_captureDir.isNotEmpty) {
      final font = File('/System/Library/Fonts/Supplemental/Arial.ttf')
          .readAsBytesSync();
      await (FontLoader(
        'SortingCapture',
      )..addFont(Future.value(font.buffer.asByteData()))).load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    }
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = await SharedState.open();
    store = SharedLevelStore(state);
    GamePreset.clear();
    LevelResult.effects = false;
    reports = [];
    SessionReport.sink = (raw) async =>
        reports.add(jsonDecode(raw) as Map<String, dynamic>);
  });
  tearDown(() {
    GamePreset.clear();
    LevelResult.effects = true;
    SessionReport.sink = null;
  });

  Future<LevelLadder> host() async {
    final ladder = LevelLadder(
      gameId: _hostId,
      store: store,
      lastLevel: steps.length,
    );
    await ladder.load();
    return ladder;
  }

  Future<void> mount(
    WidgetTester t,
    LevelLadder ladder, {
    GlobalKey? key,
    double width = 390,
    int autoUntil = 0,
  }) async {
    t.view.physicalSize = Size(width, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            fontFamily: _captureDir.isEmpty ? null : 'SortingCapture',
          ),
          home: _TestEntry(state, ladder, steps, autoUntil: autoUntil),
        ),
      ),
    );
  }

  testWidgets(
    'three real wins advance exactly once, then reopen at step four',
    (t) async {
      final key = GlobalKey();
      final ladder = await host();
      await mount(t, ladder, key: key, autoUntil: 3);
      final goods = find.byType(GoodsField);
      final tubes = find.byType(TubesField);
      await _ready(t, goods, open: true);
      expect(GamePreset.str('trailTask'), 'goods-sort/1');
      await _capture(t, key, '01-goods');
      for (final (from, index, to) in [
        (7, 1, 0),
        (5, 0, 2),
        (5, 0, 3),
        (7, 0, 9),
      ]) {
        await _tap(t, 'item-$from-$index', 'niche-$to');
      }
      for (final (expected, skin) in [
        ('water-sort/1', TubeSkin.water),
        ('ball-sort/1', TubeSkin.balls),
      ]) {
        await _ready(t, tubes, taskId: expected);
        expect(GamePreset.str('trailTask'), expected);
        final board = t.widget<TubesField>(tubes);
        expect(board.skin, skin);
        await _capture(
          t,
          key,
          skin == TubeSkin.water ? '02-water' : '03-balls',
        );
        for (final move in _solution(board.field)) {
          await _tap(t, 'tube-${move.from}', 'tube-${move.to}');
        }
        expect(t.widget<TubesField>(tubes).field.isSolved, isTrue);
      }
      await _waitForResult(t, find.text('passed:4'));
      expect(await store.readInt('$_hostId.level'), 4);
      expect((await ladder.stars()).keys.toSet(), {1, 2, 3});
      expect(reports, hasLength(3));
      for (final kind in ['goods_sort', 'water_sort', 'ball_sort']) {
        expect(await store.readInt('$kind.level'), isNull);
        expect(await store.readInt('$kind.best'), isNull);
      }
      await t.pumpWidget(const SizedBox());
      await mount(t, await host());
      expect(find.text('goods-sort/2'), findsOneWidget);
    },
  );

  testWidgets(
    'a real loss, reopening and leaving keep the same task and personal records',
    (t) async {
      final position = steps.indexWhere((x) => x.taskId == 'goods-sort/16') + 1;
      await store.writeInt('$_hostId.level', position);
      await store.writeInt('$_hostId.best', position);
      await store.writeInt('goods_sort.level', 22);
      await store.writeInt('goods_sort.best', 23);
      await store.writeStars('goods_sort', {21: 2});
      await state.set('psygames_goods_sort_set_${state.activeProfile}', 'food');
      final goods = find.byType(GoodsField);
      Future<void> ordinary() async {
        await t.pumpWidget(MaterialApp(home: GoodsSortScreen(state: state)));
        await _ready(t, goods);
        expect(t.widget<GoodsField>(goods).level.level, 22);
        expect(find.byKey(const Key('goods-set-pick')), findsOneWidget);
        await t.pumpWidget(const SizedBox());
      }

      await ordinary();
      await mount(t, await host(), width: 800);
      await _ready(t, goods, open: true);
      expect(t.widget<GoodsField>(goods).level.moveLimit, 26);
      expect(t.widget<GoodsField>(goods).board.cells[0], [39, 14, 21]);
      for (var i = 0; i < 13; i++) {
        await _tap(t, 'item-0-2', 'niche-1');
        await _tap(t, 'item-1-0', 'niche-0');
      }
      expect(find.text(L.t('outOfMovesRetry')), findsOneWidget);
      await _waitForResult(t, find.text('failed:$position'));
      await _ready(t, goods, open: true);
      expect(t.widget<GoodsField>(goods).board.cells[0], [39, 14, 21]);
      await _tap(t, 'item-0-2', 'niche-1');
      expect(t.widget<GoodsField>(goods).board.cells[1], [21]);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await _waitForResult(t, find.text('left:$position'));
      expect(await store.readInt('$_hostId.level'), position);
      expect(await store.readInt('goods_sort.level'), 22);
      expect(await store.readInt('goods_sort.best'), 23);
      expect(await store.readStars('goods_sort'), {21: 2});
      expect(
        state.get('psygames_goods_sort_set_${state.activeProfile}'),
        'food',
      );
      expect(reports, hasLength(1));
      await ordinary();
    },
  );
}
