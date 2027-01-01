import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/game_pet.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/pet_cat.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/synapse/synapse_feed.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:synapse_pet/synapse_pet.dart' show SynapseBubble;

/// Окно победы: радостный Синапс игрока и кубок рядом (вариант «А», Денис 30.12.2026).
void main() {
  const cat = Key('level-result-win-synapse');
  const cup = Key('level-result-trophy');

  setUpAll(() => L.load('ru'));
  setUp(() {
    PetCatBody.motionless = true;
    LevelResult.autoAdvance = false;
    LevelResult.effects = false;
    GamePreset.clear();
  });
  tearDown(() => PetCatBody.motionless = false);

  Future<SharedState> show(
    WidgetTester t, {
    Map<String, Object> saves = const {},
    bool passed = true,
    bool aurora = true,
    double text = 1,
    TextDirection direction = TextDirection.ltr,
    Size size = const Size(402, 874),
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues(saves);
    final state = await SharedState.open();
    PetHost.bind(state, state, 'http://127.0.0.1:1', const AlwaysStoppedAnimation(0));
    addTearDown(() => PetHost.unbind(state));
    await t.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)),
          child: Directionality(
            textDirection: direction,
            child: aurora ? AuroraFrame(theme: Theme.of(context), child: child!) : child!,
          ),
        ),
        home: Scaffold(
          body: LevelResult(passed: passed, level: 3, score: '9 / 10', onNext: () {}),
        ),
      ),
    );
    await t.pump();
    return state;
  }

  for (final aurora in [true, false]) {
    testWidgets('победа: Синапс игрока по центру, кубок у лап (Aurora: $aurora)', (t) async {
      final state = await show(t, aurora: aurora);
      final body = t.widget<PetCatBody>(
        find.descendant(of: find.byKey(cat), matching: find.byType(PetCatBody)),
      );
      expect(body.motion, 'happy');
      expect(body.state, same(state), reason: 'вид берётся из памяти игрока, а не общий');
      expect(find.byKey(cup), findsOneWidget);
      expect(t.getSize(find.byKey(cat)).width, greaterThan(t.getSize(find.byKey(cup)).width * 2));
      expect(t.getCenter(find.byKey(cat)).dx, closeTo(402 / 2, 1));
      expect(t.getCenter(find.byKey(cup)).dx, greaterThan(t.getCenter(find.byKey(cat)).dx));
    });
  }

  for (final (name, saves) in [
    ('питомец выключен', {'psygames_pet_on': 'false'}),
    ('выбран робот', {'psygames_pet_skin': 'robot'}),
  ]) {
    testWidgets('$name: остаётся один кубок', (t) async {
      await show(t, saves: saves);
      expect(find.byKey(cat), findsNothing);
      expect(find.byKey(cup), findsOneWidget);
    });
  }

  testWidgets('поражение: ни радостного кота, ни кубка', (t) async {
    await show(t, passed: false);
    expect(find.byKey(cat), findsNothing);
    expect(find.byKey(cup), findsNothing);
  });

  for (final aurora in [true, false]) {
    testWidgets('узкий экран, крупный шрифт, справа налево: всё помещается (Aurora: $aurora)', (t) async {
      await show(
        t,
        aurora: aurora,
        text: 1.5,
        direction: TextDirection.rtl,
        size: const Size(312, 600),
      );
      expect(t.takeException(), isNull);
      final body = t.getRect(find.byKey(cat));
      expect(body.height, lessThanOrEqualTo(600 * .16 + .01));
      expect(body.left, greaterThanOrEqualTo(0));
      expect(body.right, lessThanOrEqualTo(312));
      expect(t.getCenter(find.byKey(cup)).dx, lessThan(body.center.dx));
    });
  }

  group('Синапс говорит в окне итога', () {
    const words = Key('level-result-synapse-words'), plain = Key('level-result-encouragement');
    String text(WidgetTester t) => t.widget<SynapseBubble>(find.byKey(words)).text;

    for (final passed in [true, false]) {
      testWidgets(passed ? 'победа: фраза из 999, пересборка её не меняет' : 'поражение: своя фраза и кот рядом', (t) async {
        final state = await show(t, passed: passed);
        await t.pump(const Duration(milliseconds: 500));
        final line = text(t);
        expect(find.byKey(plain), findsNothing);
        expect(t.getTopLeft(find.byKey(words)).dy, greaterThan(t.getBottomLeft(find.byKey(passed ? cat : const Key('level-result-retry-synapse'))).dy - 1));
        t.element(find.byType(LevelResult)).markNeedsBuild();
        await t.pump(const Duration(seconds: 1));
        expect(text(t), line);
        expect(state.get(SynapseFeed.talkKey('free')), isNotNull, reason: 'сказанное запомнено');
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('двадцать окон подряд — двадцать разных фраз', (t) async {
      final seen = <String>{};
      var memory = <String, Object>{};
      for (var i = 0; i < 20; i++) {
        final state = await show(t, passed: i.isEven, saves: memory);
        await t.pump(const Duration(milliseconds: 500));
        expect(seen.add(text(t)), isTrue, reason: text(t));
        memory = {
          for (final k in [SynapseFeed.talkKey('free'), SynapseFeed.runKey('free')]) k: state.get(k)!,
        };
      }
    });

    testWidgets('кнопки не прыгают, когда фраза появилась; крупный шрифт на узком экране влезает', (t) async {
      await show(t, passed: false, size: const Size(320, 640), text: 1.6);
      await t.pump(const Duration(milliseconds: 500));
      expect(t.takeException(), isNull);
      final r = t.getRect(find.byKey(words));
      expect(r.left >= 0 && r.right <= 320, isTrue, reason: '$r');
    });

    testWidgets('Робот и выключенный питомец: фраз Синапса нет', (t) async {
      for (final saves in [{'psygames_pet_skin': 'robot'}, {'psygames_pet_on': 'false'}]) {
        await show(t, saves: saves);
        await t.pump(const Duration(milliseconds: 500));
        expect(find.byKey(words), findsNothing);
      }
    });
  });
}
