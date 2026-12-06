import 'package:psygames_flutter/shell/lesson_player.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/aux_action.dart';
import 'package:psygames_flutter/games/scholars_mate/check.dart';
import 'package:psygames_flutter/games/scholars_mate/deck.dart';
import 'package:psygames_flutter/games/scholars_mate/ladder.dart';
import 'package:psygames_flutter/games/scholars_mate/motifs.dart';
import 'package:psygames_flutter/games/scholars_mate/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/restart_scope.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ЭКРАН «ДЕТСКОГО МАТА» — ПАРТИЯ НАЖАТИЯМИ (шаг 5 переезда, 30.09.2026).
///
/// Корпус подаётся с диска, часы поддельные, колода повторимая: проба знает,
/// какие позиции придут, и играет их касаниями клеток — как человек.
void main() {
  final corpus = ScholarsCorpus.fromJson(
    jsonDecode(File('assets/scholars_mate/puzzles.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  var clock = 0;

  setUp(() async {
    // Названия и вопросы — ключи словаря; без него на экране были бы ключи.
    await L.load('ru');
    SharedPreferences.setMockInitialValues({});
    clock = 0;
  });

  Future<SharedState> open(
    WidgetTester tester, {
    int seed = 1,
    Map<String, Object> prefs = const {},
    bool restartScope = false,
  }) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    if (prefs.isNotEmpty) SharedPreferences.setMockInitialValues(prefs);
    final state = await SharedState.open();
    await tester.pumpWidget(
      MaterialApp(
        home: restartScope
            // Как в приложении: любую игру оболочка открывает в RestartScope (hybrid_app.dart).
            ? RestartScope(
                builder: (_) => ScholarsMateScreen(
                  state: state,
                  corpus: corpus,
                  clock: () => clock,
                  seed: seed,
                ),
              )
            : ScholarsMateScreen(
                state: state,
                corpus: corpus,
                clock: () => clock,
                seed: seed,
              ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    return state;
  }

  /// Тик экрана — раз в 100 мс; двигаем и поддельные часы, и таймеры.
  Future<void> wait(WidgetTester tester, int ms) async {
    clock += ms;
    await tester.pump(const Duration(milliseconds: 250));
  }

  Future<void> play(WidgetTester tester, ScholarsPuzzle p, String uci) async {
    final white = sideToMove(p) == 'w';
    for (final sq in [uci.substring(0, 2), uci.substring(2, 4)]) {
      await tester.tap(
        find.byKey(Key('sm-${scholarsSquareIndex(sq, whiteBottom: white)}')),
      );
      await tester.pump();
    }
  }

  String text(WidgetTester tester, String key) =>
      tester.widget<Text>(find.byKey(Key(key))).data ?? '';

  Future<void> showStarterLesson(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('game-lesson')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final lesson = tester.widget<LessonPlayerScreen>(find.byType(LessonPlayerScreen));
    expect(lesson.steps, isNotEmpty);
    await tester.tap(find.byKey(const Key('lesson-next')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('lesson-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('level-result-score')), findsNothing);
  }

  testWidgets('soft start pilot: lesson then independent full round', (tester) async {
    GamePreset.set({'chessStartPilot': '1'});
    addTearDown(GamePreset.clear);
    await open(tester);
    await showStarterLesson(tester);
    await tester.tap(find.byKey(const Key('sm-start')));
    await tester.pump();
    expect(text(tester, 'sm-count'), endsWith('1/8'));
    final deck = scholarsStarterDeck(buildDeck(corpus, 1, seed: 1));
    expect(deck.first.fen, isNot(scholarsStarterExample.fen));
    int pieces(ScholarsPuzzle p) => RegExp(r'[pnbrqkPNBRQK]').allMatches(p.fen.split(' ').first).length;
    expect(deck.take(6).map(pieces), [3, 5, 9, 15, 21, 27]);
    expect(deck.skip(6).map((p) => p.fen), buildDeck(corpus, 1, seed: 1).skip(6).map((p) => p.fen));
    for (final seed in [1, 2, 3, 4, 5, 6, 7, 8]) {
      final bridge = scholarsStarterDeck(buildDeck(corpus, 1, seed: seed));
      for (final puzzle in bridge.take(6)) {
        expect(check(puzzle, puzzle.solutions.single).mated, isTrue, reason: puzzle.fen);
        expect(sideToMove(puzzle), sideToMove(bridge.last));
      }
    }
    for (final puzzle in deck) {
      await wait(tester, 900);
      await play(tester, puzzle, puzzle.solutions.first);
      expect(text(tester, 'sm-verdict'), contains('✓'));
      await wait(tester, 600);
    }
    await tester.pump(const Duration(milliseconds: 300));
    expect(text(tester, 'sm-solved'), endsWith('8/8'));
    await tester.tap(find.byKey(const Key('level-result-next')));
    await tester.pump(const Duration(milliseconds: 400));
    final regular = buildDeck(corpus, 2, seed: 1).first;
    await play(tester, regular, regular.solutions.first);
    expect(text(tester, 'sm-verdict'), contains('✓'));
  });

  testWidgets(
    'настройка → «Начать» → верный ход касаниями → следующая позиция',
    (tester) async {
      await open(tester);
      expect(find.byKey(const Key('sm-mode')), findsOneWidget);
      expect(
        text(tester, 'sm-bank'),
        contains('31350'),
        reason: 'все пять видов, как в вебе',
      );
      await tester.tap(find.byKey(const Key('sm-start')));
      await tester.pump();
      final deck = buildDeck(corpus, 1, seed: 1);
      expect(text(tester, 'sm-count'), endsWith('1/${deck.length}'));
      await wait(tester, 800);
      await play(tester, deck.first, deck.first.solutions.first);
      expect(text(tester, 'sm-verdict'), contains('✓'));
      await wait(tester, 600);
      expect(text(tester, 'sm-count'), endsWith('2/${deck.length}'));
      expect(text(tester, 'sm-verdict').trim(), isEmpty);
    },
  );

  testWidgets('🔴 подход целиком: итог с медианой, ступень выросла', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('sm-start')));
    await tester.pump();
    final deck = buildDeck(corpus, 1, seed: 1);
    for (final p in deck) {
      await wait(tester, 900);
      await play(tester, p, p.solutions.first);
      await wait(tester, 600);
    }
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const Key('level-result-stars')), findsOneWidget);
    expect(
      text(tester, 'sm-median'),
      contains('0.9'),
      reason: 'медиана времени первого касания',
    );
    expect(
      text(tester, 'sm-solved'),
      endsWith('${deck.length}/${deck.length}'),
    );
    final next = find.descendant(
      of: find.byKey(const Key('level-result-next')),
      matching: find.byType(Text),
    );
    expect(
      tester.widget<Text>(next).data,
      contains('2'),
      reason: 'дальше — вторая ступень',
    );
  });

  testWidgets(
    '🔴 карта уровней — в паузе партии (общий каркас): с достигнутым выше 1 пункт есть',
    (tester) async {
      await open(
        tester,
        restartScope: true,
        prefs: {
          'psygames_active_profile': 'nzt48',
          'psygames_scholars_mate_level_nzt48': '3',
          'psygames_scholars_mate_best_nzt48': '5',
        },
      );
      await tester.tap(find.byKey(const Key('sm-start')));
      await tester.pump();
      await wait(tester, 300);
      await tester.tap(find.byIcon(Icons.pause));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(L.t('levelMap')), findsOneWidget);
    },
  );

  testWidgets('🔴 пауза останавливает игровые часы', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('sm-start')));
    await tester.pump();
    await wait(tester, 1000);
    await tester.tap(find.byIcon(Icons.pause));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    // Минута в паузе — время позиции стоять обязано.
    for (var i = 0; i < 5; i++) {
      await wait(tester, 12000);
    }
    await tester.tap(find.byKey(const Key('pause-resume')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await wait(tester, 0);
    final left = double.parse(text(tester, 'sm-count').split(' ').first);
    expect(
      left,
      closeTo(levelParams(1).seconds - 1.0, 0.3),
      reason: 'минута паузы не съела время',
    );
    expect(
      text(tester, 'sm-verdict').trim(),
      isEmpty,
      reason: 'и промаха по времени нет',
    );
  });

  testWidgets('подсказка появляется на половине времени', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('sm-start')));
    await tester.pump();
    await wait(tester, 500);
    // «Подсказка» в нижнем тулбаре есть всегда, до половины времени — неактивна (ряд не прыгает).
    expect(
      tester.widget<AuxAction>(find.byKey(const Key('sm-hint'))).onPressed,
      isNull,
    );
    await wait(tester, levelParams(1).seconds * 500);
    expect(
      tester.widget<AuxAction>(find.byKey(const Key('sm-hint'))).onPressed,
      isNotNull,
    );
    await tester.tap(find.byKey(const Key('sm-hint')));
    await tester.pump();
    expect(find.byKey(const Key('sm-hint-used')), findsOneWidget);
  });

  testWidgets('без единого касания подход не считается — назад в настройку', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('sm-start')));
    await tester.pump();
    final deck = buildDeck(corpus, 1, seed: 1);
    for (var i = 0; i < deck.length; i++) {
      await wait(tester, levelParams(1).seconds * 1000 + 50);
      await wait(tester, 1500);
    }
    await wait(tester, 100);
    expect(find.byKey(const Key('sm-start')), findsOneWidget);
    expect(find.byKey(const Key('level-result-stars')), findsNothing);
  });

  testWidgets('режим «узор» показывает имя узора и не двигает лестницу', (
    tester,
  ) async {
    final state = await open(tester);
    final levelKey = 'psygames_scholars_mate_level_${state.activeProfile}';
    final before = state.get(levelKey);
    final motif = corpus.namedMotifs.first;
    await tester.tap(find.byKey(const Key('sm-mode')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining(L.t(motifKey[motif]!)).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sm-start')));
    await tester.pump();
    expect(text(tester, 'sm-question'), L.t('scholarsMateAsk'));
    final deck = buildNamedDeck(corpus, motif, 1, seed: 1);
    final first = deck.first;
    expect(first.motif, isNotNull, reason: 'у позиции пула записан узор');
    expect(text(tester, 'sm-motif'), L.t(motifKey[first.motif]!));
    for (final p in deck) {
      await wait(tester, 900);
      await play(tester, p, p.solutions.first);
      await wait(tester, 600);
    }
    await tester.pump();
    expect(find.byKey(const Key('level-result-next')), findsOneWidget);
    expect(find.byKey(const Key('level-result-stars')), findsNothing);
    expect(state.get(levelKey), before);
  });

  testWidgets(
    '«обычно»: медиана пяти последних подходов ступени, в ключе веба',
    (tester) async {
      await open(
        tester,
        prefs: {'psygames_scholars_medians_1': '[1000,1200,1100]'},
      );
      await tester.tap(find.byKey(const Key('sm-start')));
      await tester.pump();
      final deck = buildDeck(corpus, 1, seed: 1);
      for (final p in deck) {
        await wait(tester, 900);
        await play(tester, p, p.solutions.first);
        await wait(tester, 600);
      }
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      // Прошлые 1000, 1200, 1100 и этот 900 → медиана 1050 → «1.1», как в вебе.
      expect(
        text(tester, 'sm-median'),
        contains(L.f('scholarsUsually', {'n': '4'})),
      );
      expect(text(tester, 'sm-median'), endsWith('1.1 ${L.t('secShort')}'));
    },
  );

  testWidgets('на ступени, где открывается узор, он назван на карточке', (
    tester,
  ) async {
    await open(tester, prefs: {'psygames_scholars_mate_level_nzt48': '6'});
    expect(find.byKey(const Key('sm-new-motif')), findsOneWidget);
    expect(
      text(tester, 'sm-new-motif'),
      contains(L.t(motifKey['queenKnight']!)),
    );
  });
}
