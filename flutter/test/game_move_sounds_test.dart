import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/card_solitaire/klondike.dart' hide Column;
import 'package:psygames_flutter/games/card_solitaire/screen.dart';
import 'package:psygames_flutter/games/sort_tubes/board.dart';
import 'package:psygames_flutter/games/sort_tubes/screen.dart';
import 'package:psygames_flutter/games/sort_tubes/water_pour.dart';
import 'package:psygames_flutter/games/sudoku/screen.dart';
import 'package:psygames_flutter/shell/answer_feedback.dart';
import 'package:psygames_flutter/shell/game_effect_audio.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_sound_family.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/klondike_taps.dart';

/// 🔴 У ХОДА СВОЙ ЗВУК (Денис, 02.01.2027: «поднять уровень озвучки и действий в играх»): взял, перенёс,
/// положил, собрал. Пробы играют пальцем и слушают, что сыграл бы телефон.
class _Ear implements GameSoundBackend {
  final heard = <GameSound>[];
  @override
  Future<void> play(GameSound sound, double volume, bool Function() current) async => heard.add(sound);
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Ear ear;
  setUp(() {
    GamePreset.clear();
    ear = _Ear();
    final was = AnswerFeedback.backendFactory;
    AnswerFeedback.backendFactory = () => ear;
    addTearDown(() => AnswerFeedback.backendFactory = was);
  });

  Future<void> boot(WidgetTester tester, String route, Map<String, Object> saved, Widget Function(SharedState) screen,
      Finder ready) async {
    tester.view
      ..physicalSize = const Size(780, 1688)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await L.load('ru');
      SharedPreferences.setMockInitialValues(saved);
      final state = await SharedState.open();
      await tester.pumpWidget(MaterialApp(home: GameSoundScope(state: state, route: route, child: screen(state))));
      for (var i = 0; i < 80 && ready.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pump();
    final start = find.byKey(const Key('game-start'));
    if (start.evaluate().isNotEmpty) await tester.tap(start);
    await tester.pump();
    ear.heard.clear();
  }

  Future<List<GameSound>> after(WidgetTester tester, Finder tap, [Duration wait = const Duration(milliseconds: 20)]) async {
    ear.heard.clear();
    await tester.tap(tap);
    await tester.pump();
    await tester.pump(wait);
    // Очередь звука заведена при загрузке, в настоящем времени: поддельные часы её не крутят.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    return [...ear.heard];
  }

  testWidgets('пробирки: взял, переливает, налил, собрал сосуд; отказ — ошибка', (tester) async {
    await boot(tester, '/games/water-sort', const {},
        (s) => SortTubesScreen(state: s, gameId: 'water_sort', title: 'Проба', skin: TubeSkin.water), find.byType(TubesField));
    Finder tube(int i) => find.byKey(ValueKey('tube-$i'));
    final pour = TubeTransfer.duration + const Duration(milliseconds: 700);
    for (final (from, to) in [(0, 3), (1, 4), (1, 3), (2, 1)]) {
      expect(await after(tester, tube(from)), [GameSound.selection], reason: 'взял $from');
      expect(await after(tester, tube(to), pour), [GameSound.transfer, GameSound.landing], reason: '$from → $to');
    }
    await after(tester, tube(2));
    expect(await after(tester, tube(3), pour), [GameSound.transfer, GameSound.group], reason: 'сосуд собран');
  });

  testWidgets('судоку: выбрал клетку, верно, ошибка, закрыл строку', (tester) async {
    await boot(tester, '/games/sudoku', const {'psygames_sudoku_level___shared__': '5'}, (s) => SudokuScreen(state: s),
        find.byKey(const Key('cell_0_0')));
    int at(int r, int c) {
      final t = find.descendant(of: find.byKey(Key('cell_${r}_$c')), matching: find.byType(Text));
      return t.evaluate().isEmpty ? 0 : int.tryParse(tester.widget<Text>(t.first).data ?? '') ?? 0;
    }

    final given = [for (var r = 0; r < 9; r++) [for (var c = 0; c < 9; c++) at(r, c)]];
    final answer = [for (final row in given) [...row]];
    bool solve() {
      for (var r = 0; r < 9; r++) {
        for (var c = 0; c < 9; c++) {
          if (answer[r][c] != 0) continue;
          for (var v = 1; v <= 9; v++) {
            final free = Iterable<int>.generate(9).every((i) =>
                answer[r][i] != v && answer[i][c] != v && answer[r ~/ 3 * 3 + i ~/ 3][c ~/ 3 * 3 + i % 3] != v);
            if (!free) continue;
            answer[r][c] = v;
            if (solve()) return true;
            answer[r][c] = 0;
          }
          return false;
        }
      }
      return true;
    }

    expect(solve(), isTrue);
    final row = Iterable<int>.generate(9).firstWhere((r) => given[r].where((v) => v == 0).length > 1);
    final empty = [for (var c = 0; c < 9; c++) if (given[row][c] == 0) c];
    final wait = AnswerFeedback.hold + const Duration(milliseconds: 100);
    for (final c in empty) {
      expect(await after(tester, find.byKey(Key('cell_${row}_$c'))), [GameSound.selection]);
      if (c == empty.first) {
        final wrong = answer[row][c] % 9 + 1;
        expect(await after(tester, find.byKey(Key('digit$wrong')), wait), [GameSound.wrong]);
      }
      final heard = await after(tester, find.byKey(Key('digit${answer[row][c]}')), wait);
      if (c == empty.last) {
        expect(heard, [GameSound.group], reason: 'строка закрыта');
      } else {
        expect(heard, hasLength(1));
        expect(heard.single, isIn([GameSound.correct, GameSound.group]), reason: 'цифра могла закрыть столбец');
      }
    }
  });

  testWidgets('косынка: колода, карта на столбец, карта в дом', (tester) async {
    await boot(tester, '/games/card-solitaire', const {'psygames_active_profile': 'free'},
        (s) => CardSolitaireScreen(state: s), find.byKey(const Key('klondike-stock')));
    Klondike board() => tester.widget<KlondikeBoard>(find.byType(KlondikeBoard)).game;
    int home(Klondike g) => g.foundations.fold(0, (sum, n) => sum + n);
    final met = <GameSound>{};
    for (final tap in klondikeTapPath(board())!) {
      final was = board().copy();
      ear.heard.clear();
      await playKlondikeTap(tester, board(), tap);
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      final want = tap == null
          ? GameSound.transfer
          : was.tapTargets(tap.source)[tap.target].target is ToFoundation
          ? GameSound.group
          : GameSound.landing;
      expect(ear.heard, hasLength(tap == null ? 1 : tap.target + 1));
      expect(ear.heard.last, want, reason: '$tap, в доме ${home(was)} → ${home(board())}');
      met.add(want);
      if (met.length == 3) break;
    }
    expect(met, {GameSound.transfer, GameSound.landing, GameSound.group});
  });
}
