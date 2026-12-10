import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/ability_wallet.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/shop_actions.dart';
import 'package:psygames_flutter/shell/shop_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

final day = DateTime(2026, 12, 10);
const profile = 'nzt48';
Map values(SharedState state, String key) => jsonDecode(state.get(key)!) as Map;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedState state;
  late ShopData data;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': profile,
      'language': 'ru',
      ShopActions.tokensKey:
          '{"nzt48":1240,"kids":7000,"@daily-checkin:nzt48":20261210}',
    });
    await L.load('ru');
    state = await SharedState.open();
    data = await ShopData.load();
  });

  test('simultaneous purchases debit once, and the saved ability is visible after reopening', () async {
    final service = ShopActions(state, data);
    final results = await Future.wait([
      service.perform(
        'buyAbility',
        id: AbilityWallet.sudokuHint,
        profile: profile,
        today: day,
      ),
      ShopActions(state, data).perform(
        'buyAbility',
        id: AbilityWallet.sudokuHint,
        profile: profile,
        today: day,
      ),
    ]);
    expect(results.first.changed, [ShopActions.tokensKey, AbilityWallet.key]);
    expect(results.last.changed, isEmpty);
    final reopened = await SharedState.open();
    expect(values(reopened, ShopActions.tokensKey), {
      'nzt48': 1090,
      'kids': 7000,
      '@daily-checkin:nzt48': 20261210,
    });
    expect(AbilityWallet(reopened).count(AbilityWallet.sudokuHint), 1);
    expect(
      await AbilityWallet(reopened).spend(AbilityWallet.sudokuHint),
      isTrue,
    );
    expect(AbilityWallet(reopened).count(AbilityWallet.sudokuHint), 0);
  });

  test(
    'a cosmetic cannot be equipped before purchase or purchased twice',
    () async {
      final service = ShopActions(state, data);
      Future<ShopActionResult> action(String name) => service.perform(
        name,
        id: 'accent_gold',
        profile: profile,
        today: day,
      );
      expect((await action('toggle')).changed, isEmpty);
      expect((await action('buy')).changed, hasLength(2));
      expect((await action('buy')).changed, isEmpty);
      expect(values(state, ShopActions.tokensKey)[profile], 340);
      expect(jsonDecode(state.get('psygames_cosmetics_unlocked_$profile')!), [
        'accent_gold',
      ]);
      await action('toggle');
      expect(
        values(state, 'psygames_cosmetics_equipped_$profile')['accent'],
        'accent_gold',
      );
      await action('toggle');
      expect(values(state, 'psygames_cosmetics_equipped_$profile'), isEmpty);
    },
  );

  test(
    'stale profile, insufficient funds, and full wallet cannot debit',
    () async {
      final service = ShopActions(state, data);
      expect(
        (await service.perform(
          'buyAbility',
          id: 'sudoku_hint',
          profile: 'kids',
          today: day,
        )).changed,
        isEmpty,
      );
      expect(
        (await service.perform(
          'buyAbility',
          id: 'streak_shield',
          profile: profile,
          today: day,
        )).note,
        L.t('needMoreTokens'),
      );
      await state.set(AbilityWallet.key, '{"nzt48":{"sudoku_hint":10}}');
      expect(
        (await service.perform(
          'buyAbility',
          id: 'sudoku_hint',
          profile: profile,
          today: day,
        )).note,
        L.t('abilityFull'),
      );
      expect(values(state, ShopActions.tokensKey)[profile], 1240);
    },
  );

  test('wager placed once uses the existing record format', () async {
    final service = ShopActions(state, data);
    expect(
      (await service.perform('wager', profile: profile, today: day)).changed,
      hasLength(2),
    );
    expect(
      (await service.perform('wager', profile: profile, today: day)).changed,
      isEmpty,
    );
    expect(values(state, ShopActions.tokensKey)[profile], 940);
    expect(values(state, ShopActions.wagerKey)[profile], {
      'stake': 300,
      'start': '2026-12-10',
      'lastSeen': '2026-12-10',
      'daysDone': 1,
    });
  });

  test(
    'shield repairs a broken streak only on that day and does not award points',
    () async {
      final service = ShopActions(state, data);
      await state.set(AbilityWallet.key, '{"nzt48":{"streak_shield":1}}');
      await state.set(
        ShopActions.streakKey,
        '{"nzt48":{"last":"2026-12-10","streak":1,"awardedToday":15,"broken":{"at":"2026-12-10","len":8}}}',
      );
      expect(
        (await service.perform(
          'useShield',
          profile: profile,
          today: DateTime(2026, 12, 11),
        )).changed,
        isEmpty,
      );
      await service.perform('useShield', profile: profile, today: day);
      expect(AbilityWallet(state).count('streak_shield'), 0);
      expect(values(state, ShopActions.streakKey)[profile], {
        'last': '2026-12-10',
        'streak': 9,
        'awardedToday': 15,
      });
      expect(values(state, ShopActions.tokensKey)[profile], 1240);
    },
  );

  test('a failed inventory write restores the debit', () async {
    final rejecting = _RejectGrant(await SharedPreferences.getInstance());
    final result = await ShopActions(
      rejecting,
      data,
    ).perform('buyAbility', id: 'sudoku_hint', profile: profile, today: day);
    expect(result.note, L.t('shopSaveIssue'));
    expect(values(rejecting, ShopActions.tokensKey)[profile], 1240);
    expect(AbilityWallet(rejecting).count('sudoku_hint'), 0);
  });
}

class _RejectGrant extends SharedState {
  _RejectGrant(super.prefs);

  @override
  Future<void> set(String key, String value) => key == AbilityWallet.key
      ? Future.error(StateError('simulated wallet failure'))
      : super.set(key, value);
}
