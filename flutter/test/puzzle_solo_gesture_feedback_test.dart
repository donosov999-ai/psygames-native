// СУДОКУ-РЕЖИМЫ ТЭТХЭМА: ОТМЕТКА ТОЛЬКО ЗА ХОД С ОТВЕТОМ (SDK-04, отзывы 21.12.2026).
//
// 🔴 ПОВОД. В Solo простое ВЫДЕЛЕНИЕ клетки давало центральную зелёную галочку:
// жест считался «принятым» по смене КАДРА (`draw`), а выделение — это UI-апдейт
// движка (MOVE_UI_UPDATE), не ход. Теперь «принято» — только реальный ход
// (`statePos`) или итог (`status`): выделение и пометки не оцениваются, ввод
// цифры — один сигнал, победный ход — один, не два (второй был дублем из
// `_refresh` + точки ввода). И подпись заметок — «Пометки», как в Судоку.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/mistakes.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/shell/answer_feedback.dart';
import 'package:psygames_flutter/shell/aux_action.dart';
import 'package:psygames_flutter/shell/game_effect_audio.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/restart_scope.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Счётчик сигналов отклика: каждый звук — один «оценённый» ответ.
class _CountingSound implements GameSoundBackend {
  final plays = <GameSound>[];
  int get correct => plays.where((s) => s == GameSound.correct).length;
  int get wrong => plays.where((s) => s == GameSound.wrong).length;
  void reset() => plays.clear();
  @override
  Future<void> play(GameSound sound, double volume, bool Function() current) async {
    plays.add(sound);
  }
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final library = 'build/tatham/${TathamEngine.libraryName}';
  if (!File(library).existsSync()) {
    test('needs the host Tatham engine (tool/build_tatham.sh)', () {},
        skip: 'native test library was not built');
    return;
  }

  final sound = _CountingSound();

  setUpAll(() async {
    await L.load('ru');
    await PuzzleModes.load();
  });

  late SharedState state;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'psygames_active_profile': 'p'});
    state = await SharedState.open();
    GamePreset.clear();
    LevelLadder.newScreen();
    sound.reset();
  });

  tearDown(() {
    AnswerFeedback.backendFactory = () => null;
    GamePreset.clear();
  });

  Future<void> boot(WidgetTester t, String mode, {int seed = 20261221}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    AnswerFeedback.backendFactory = () => sound;
    await t.pumpWidget(MaterialApp(
      home: RestartScope(builder: (_) =>
          PuzzlesScreen(state: state, mode: mode, seed: seed, libraryPath: library)),
    ));
    await t.runAsync(() async {
      for (var i = 0; i < 80 && find.byKey(const Key('board')).evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 35));
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    expect(find.byKey(const Key('board')), findsOneWidget, reason: 'доска готова');
  }

  PuzzlePainter painterOf(WidgetTester t) {
    final paint = t.widget<CustomPaint>(
      find.descendant(of: find.byKey(const Key('board')), matching: find.byType(CustomPaint)).first,
    );
    return paint.painter! as PuzzlePainter;
  }

  /// Точка холста движка → точка экрана (обратное к `toEngine`, с учётом viewport).
  Offset Function(int x, int y) screenOf(WidgetTester t) {
    final painter = painterOf(t);
    final box = t.getRect(find.byKey(const Key('board')));
    final view = PuzzleViewport.fit(box.size, painter.engineSize, painter.viewport);
    return (x, y) => box.topLeft + view.origin + Offset(x * view.scale, y * view.scale);
  }

  /// Сетка Solo по кадру: колонки/строки и цифры «якорь текста → значение».
  ({List<int> xs, List<int> ys, Map<String, int> digits}) soloGrid(List<String> ops) {
    final frame = PuzzleFrame.parse(ops);
    final texts = frame.ops.whereType<OpText>()
        .where((o) => o.text.length == 1 && int.tryParse(o.text) != null)
        .toList();
    final xs = texts.map((o) => o.x).toSet().toList()..sort();
    final ys = texts.map((o) => o.y).toSet().toList()..sort();
    return (
      xs: xs,
      ys: ys,
      digits: {for (final o in texts) '${o.x},${o.y}': int.parse(o.text)},
    );
  }

  testWidgets('Solo: выделение клетки и выбор пометки — без оценки, ввод цифры — один сигнал',
      (t) async {
    await boot(t, 'Solo');
    final engine = PuzzlesScreen.debugEngine!;
    final solved = soloGrid(solvedFrame(engine)!);
    final deal = soloGrid(engine.draw());
    final toScreen = screenOf(t);
    final empties = [
      for (var r = 0; r < solved.ys.length; r++)
        for (var c = 0; c < solved.xs.length; c++)
          if (!deal.digits.containsKey('${solved.xs[c]},${solved.ys[r]}'))
            (x: solved.xs[c], y: solved.ys[r]),
    ];
    expect(empties, isNotEmpty, reason: 'в раздаче есть пустые клетки');
    final cell = empties.first;

    // Простое выделение клетки — UI-апдейт движка, а не ответ: ни галочки, ни крестика.
    sound.reset();
    final posBefore = engine.statePos;
    await t.tapAt(toScreen(cell.x, cell.y));
    await t.pump();
    expect(engine.statePos, posBefore, reason: 'премиса: выделение — не ход в истории');
    expect(find.byKey(const Key('answer-feedback-center-good')), findsNothing,
        reason: 'выделение не даёт зелёную галочку');
    expect(find.byKey(const Key('answer-feedback-center-bad')), findsNothing,
        reason: 'выделение не даёт красный крестик');
    expect(sound.correct + sound.wrong, 0, reason: 'выделение не оценивается');
    await t.pump(const Duration(milliseconds: 700));

    // Режим пометок и выбор клетки в нём — тоже без оценки ответа.
    await t.tap(find.byKey(const Key('puzzle-second-action')));
    await t.pump();
    sound.reset();
    await t.tapAt(toScreen(cell.x, cell.y));
    await t.pump();
    expect(engine.statePos, posBefore, reason: 'выбор пометки — не ход');
    expect(find.byKey(const Key('answer-feedback-center-good')), findsNothing);
    expect(find.byKey(const Key('answer-feedback-center-bad')), findsNothing);
    expect(sound.correct + sound.wrong, 0, reason: 'пометка не оценивает ответ');
    await t.tap(find.byKey(const Key('puzzle-second-action')));
    await t.pump(const Duration(milliseconds: 700));

    // Реальный ввод цифры — ровно один сигнал.
    await t.tapAt(toScreen(cell.x, cell.y));
    await t.pump();
    sound.reset();
    await t.tap(find.byKey(const Key('digit1')));
    await t.pump();
    expect(engine.statePos, greaterThan(posBefore), reason: 'цифра — ход');
    expect(find.byKey(const Key('answer-feedback-center-good')), findsOneWidget,
        reason: 'один центральный сигнал на ввод');
    expect(find.byKey(const Key('answer-feedback-center-bad')), findsNothing);
    expect(sound.correct, 1, reason: 'ровно один сигнал, не два');
    expect(sound.wrong, 0);
    await t.pump(const Duration(milliseconds: 700));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Solo: победный ход — один сигнал, не два', (t) async {
    await boot(t, 'Solo');
    final engine = PuzzlesScreen.debugEngine!;
    final solved = soloGrid(solvedFrame(engine)!);
    final deal = soloGrid(engine.draw());
    final empties = [
      for (var r = 0; r < solved.ys.length; r++)
        for (var c = 0; c < solved.xs.length; c++)
          if (!deal.digits.containsKey('${solved.xs[c]},${solved.ys[r]}'))
            (x: solved.xs[c], y: solved.ys[r], d: solved.digits['${solved.xs[c]},${solved.ys[r]}']!),
    ];
    expect(empties.length, greaterThan(1));
    // Все ходы, кроме последнего, — напрямую движку: проверяется отклик ЭКРАНА
    // только на победный ввод, остальное — подготовка позиции.
    final last = empties.last;
    for (final cell in empties.take(empties.length - 1)) {
      engine.pointer(cell.x, cell.y, 0);
      engine.pointer(cell.x, cell.y, 2);
      engine.key('0'.codeUnitAt(0) + cell.d);
    }
    expect(engine.status, 0, reason: 'до последнего хода партия не выиграна');

    final toScreen = screenOf(t);
    await t.tapAt(toScreen(last.x, last.y));
    await t.pump();
    sound.reset();
    await t.tap(find.byKey(Key('digit${last.d}')));
    await t.pump();
    expect(engine.status, 1, reason: 'последняя цифра выигрывает партию');
    expect(find.byKey(const Key('answer-feedback-center-good')), findsOneWidget);
    expect(find.byKey(const Key('answer-feedback-center-bad')), findsNothing);
    expect(sound.correct, 1, reason: 'победа — один сигнал: `_refresh` и ввод не дублируются');
    expect(sound.wrong, 0);
    await t.pump(const Duration(seconds: 2));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('заметки в клетке подписаны «Пометки» (Solo, Towers, Unequal, Keen, Undead)',
      (t) async {
    for (final mode in ['Solo', 'Towers', 'Unequal', 'Keen', 'Undead']) {
      await boot(t, mode);
      final second = find.byKey(const Key('puzzle-second-action'));
      expect(second, findsOneWidget, reason: '$mode: второе действие есть');
      final action = t.widget<AuxAction>(second);
      expect(action.label, L.t('sudokuPencilMode'),
          reason: '$mode: заметки в клетке — «Пометки», как в Судоку');
      expect(action.icon, Icons.edit_outlined, reason: '$mode: значок карандаша');
      await t.pumpWidget(const SizedBox());
      await t.pump();
    }
  });

  testWidgets('«Карта»: второе действие — штриховка области, подпись прежняя', (t) async {
    await boot(t, 'Map');
    final action = t.widget<AuxAction>(find.byKey(const Key('puzzle-second-action')));
    expect(action.label, L.t('puzzleSecondPencil'),
        reason: 'у «Карты» второй жест — пометка-штриховка целой области, не заметки в клетке');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Keen 4×4: ряд ввода на месте, цифра 4 работает', (t) async {
    await boot(t, 'Keen');
    final engine = PuzzlesScreen.debugEngine!;
    final digit4 = find.byKey(const Key('digit4'));
    expect(digit4, findsOneWidget,
        reason: 'отзыв 21.12.2026: «нет цифрового ввода» — на готовой доске 4×4 ряд виден');

    final box = t.getRect(find.byKey(const Key('board')));
    await t.tapAt(box.topLeft + Offset(box.width * .3, box.height * .3));
    await t.pump();
    final pos = engine.statePos;
    sound.reset();
    await t.tap(digit4);
    await t.pump();
    expect(engine.statePos, greaterThan(pos), reason: 'цифра 4 уходит движку ходом');
    expect(engine.status, 0, reason: 'одна цифра партию не завершает');
    expect(sound.correct, 1, reason: 'реальный ввод — один сигнал');
    expect(sound.wrong, 0);
    await t.pump(const Duration(milliseconds: 700));
    await t.pumpWidget(const SizedBox());
  });
}
