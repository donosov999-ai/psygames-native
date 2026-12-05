/// ПАРТИЯ «ПАР СЛОВ» ИГРАЕТСЯ НАЖАТИЯМИ.
///
/// Ядро знает правила, но не знает, проходим ли круг пальцем: показываются ли
/// пары, перемешан ли правый столбец, закрывается ли пара по двум нажатиям и
/// доходит ли заход до итога.
library;

import 'dart:io';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/word_pairs/model.dart';
import 'package:psygames_flutter/games/word_pairs/screen.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_time_strip.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedState state;
  late WordPairsContent content;

  setUpAll(() {
    content = WordPairsContent.fromJsonStrings(
      File('assets/word-pairs.json').readAsStringSync(),
      File('assets/vocab/translation-vocab.json').readAsStringSync(),
    );
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = await SharedState.open();
  });

  /// ⚠️ У каждого захода СВОЙ ключ. Без него `pumpWidget` переиспользует прежнее
  /// состояние экрана: партия остаётся старой, кнопки «Начать» на экране уже нет,
  /// и проба падает не там, где ищет.
  Future<void> boot(WidgetTester tester, {int attempt = 0}) async {
    await tester.pumpWidget(
      MaterialApp(
        home: WordPairsScreen(
          key: ValueKey('boot-$attempt'),
          state: state,
          content: content,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  List<String> keysStarting(WidgetTester tester, String prefix) {
    final found = <String>[];
    for (final widget in tester.allWidgets) {
      final key = widget.key;
      if (key is ValueKey<String> &&
          key.value.startsWith(prefix) &&
          !found.contains(key.value)) {
        found.add(key.value);
      }
    }
    return found;
  }

  testWidgets('настройка показывает игровые карточки для выбранного режима без расхода слов', (tester) async {
    await boot(tester);
    final before = state.snapshot();
    Finder preview(String mode) => find.byWidgetPredicate(
      (w) => w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('wp-setup-1-$mode-'),
    );
    Finder cards(String mode) => find.descendant(
      of: preview(mode),
      matching: find.byIcon(Icons.arrow_forward),
    );
    expect(cards('random'), findsNWidgets(2));
    final translation = find.byKey(const Key('wp-mode-translation'));
    await tester.ensureVisible(translation);
    await tester.tap(translation);
    await tester.pump();
    expect(preview('random'), findsNothing);
    expect(cards('translation'), findsNWidgets(2));
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(GameTimeStrip), findsNothing);
    expect(find.byKey(const Key('wp-check')), findsNothing);
    expect(state.snapshot(), before);
  });

  for (final warmup in [false, true]) {
    testWidgets(
      '🔴 круг проходится пальцем: показ → соединение → итог (зарядка: $warmup)',
      (tester) async {
        final savedClock = gameWallMs;
        final savedSink = SessionReport.sink;
        final reports = <Map<String, dynamic>>[];
        gameWallMs = () => tester.binding.clock.now().millisecondsSinceEpoch;
        SessionReport.sink = (body) async =>
            reports.add(jsonDecode(body) as Map<String, dynamic>);
        if (warmup) GamePreset.set({'wu': '1', 'pairCount': '4'});
        addTearDown(() {
          GamePreset.clear();
          gameWallMs = savedClock;
          SessionReport.sink = savedSink;
        });
        await boot(tester);
        final strip = find.byKey(const Key('game-time-strip'));
        if (!warmup) {
          expect(strip, findsNothing);
          await tester.tap(find.byKey(const ValueKey('wp-start')));
        }
        await tester.pump();
        await tester.pump(const Duration(seconds: 2));
        if (warmup) {
          expect(strip, findsNothing, reason: 'preset memorization is untimed');
        } else {
          GameTimeProgress progress() => tester.widget<GameTimeStrip>(strip).progress;
          final beforeHold = progress().elapsedMs;
          expect(beforeHold, 2000);
          final release = holdGame();
          addTearDown(release);
          await tester.pump(const Duration(seconds: 30));
          expect(progress().elapsedMs, beforeHold);
          release();
          await tester.pump(const Duration(milliseconds: 400));
          expect(progress().elapsedMs, beforeHold + 400);
        }

        // Показ: пары видны, и ждать таймер не обязательно.
        expect(find.byKey(const ValueKey('wp-check')), findsOneWidget);
        final arrows = find.byIcon(Icons.arrow_forward);
        expect(arrows, findsNWidgets(4));
        final fieldCenter = tester
            .getCenter(find.byKey(const Key('game-field')))
            .dx;
        for (var i = 0; i < 4; i++) {
          expect(tester.getCenter(arrows.at(i)).dx, closeTo(fieldCenter, 0.5));
        }
        await tester.tap(find.byKey(const ValueKey('wp-check')));
        await tester.pump();
        expect(strip, findsNothing);

        final lefts = keysStarting(tester, 'wp-left-');
        final rights = keysStarting(tester, 'wp-right-');
        expect(lefts, hasLength(4), reason: 'первый уровень — четыре пары');
        expect(rights, hasLength(4));

        // Соединяем верно: левое i-й пары с её же правым словом.
        for (var i = 0; i < lefts.length; i += 1) {
          final pairId = int.parse(lefts[i].split('-').last);
          await tester.tap(find.byKey(ValueKey(lefts[i])));
          await tester.pump();
          final right = rights.firstWhere(
            (r) => r == 'wp-right-${_rightOf(tester, pairId)}',
            orElse: () => rights.first,
          );
          await tester.tap(find.byKey(ValueKey(right)));
          await tester.pump();
        }

        await tester.pumpAndSettle();
        expect(reports.single['time_seconds'], greaterThanOrEqualTo(2));
        expect(
          find.byKey(const Key('level-result-next')),
          findsOneWidget,
        );
      },
    );
  }

  testWidgets('🔴 правый столбец перемешан, а не повторяет порядок показа', (
    tester,
  ) async {
    // Совпадение порядка означало бы, что пары читаются построчно — без памяти.
    var sameOrder = 0;
    for (var attempt = 0; attempt < 6; attempt += 1) {
      SharedPreferences.setMockInitialValues({});
      state = await SharedState.open();
      await boot(tester, attempt: attempt);
      await tester.tap(find.byKey(const ValueKey('wp-start')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('wp-check')));
      await tester.pump();
      final lefts = keysStarting(tester, 'wp-left-');
      final rights = keysStarting(tester, 'wp-right-');
      final inOrder = [
        for (var i = 0; i < lefts.length; i += 1)
          'wp-right-${_rightOf(tester, int.parse(lefts[i].split('-').last))}',
      ];
      if (const ListEquality().equals(rights, inOrder)) sameOrder += 1;
    }
    expect(
      sameOrder,
      lessThan(6),
      reason: 'шесть раз подряд тот же порядок — это не перемешивание',
    );
  });
}

/// Правое слово пары по её номеру — читаем из живого дерева.
String _rightOf(WidgetTester tester, int pairId) {
  for (final widget in tester.allWidgets) {
    if (widget is WordPairsScreen) continue;
  }
  final state = tester.state<State<WordPairsScreen>>(
    find.byType(WordPairsScreen),
  );
  // ignore: invalid_use_of_protected_member
  final session = (state as dynamic).session as WordPairsSession?;
  return session!.pairs.firstWhere((p) => p.id == pairId).right;
}

class ListEquality {
  const ListEquality();
  bool equals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i += 1) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
