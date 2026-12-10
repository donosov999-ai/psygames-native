import 'dart:convert';

import 'ability_wallet.dart';
import 'l10n.dart';
import 'shared_state.dart';
import 'shop_model.dart';

typedef ShopActionResult = ({String? note, List<String> changed});

/// A single writer for in-app shop actions, using the existing profile wallet
/// and inventory keys. The web companion is notified only after a commit.
class ShopActions {
  ShopActions(this.state, this.data);

  final SharedState state;
  final ShopData data;

  static const tokensKey = 'psygames_tokens_v1';
  static const wagerKey = 'psygames_wager_v1';
  static const streakKey = 'psygames_streak_v1';
  static const soundKey = 'psygames_sound_pack';
  static const petKey = 'psygames_pet_acc';
  static final _running = Expando<bool>();

  Future<ShopActionResult> perform(
    String action, {
    String? id,
    required String profile,
    required DateTime today,
  }) async {
    if (_running[state] == true || state.activeProfile != profile) {
      return _silent;
    }
    _running[state] = true;
    try {
      final change = _plan(action, id, profile, today);
      if (change.writes.isEmpty) {
        return (note: change.note, changed: const <String>[]);
      }
      final previous = {for (final k in change.writes.keys) k: state.get(k)};
      final attempted = <String>[];
      try {
        for (final entry in change.writes.entries) {
          attempted.add(entry.key);
          await _save(entry.key, entry.value);
        }
      } catch (_) {
        // Preferences do not offer a multi-key transaction. Compensate a failed
        // write, without rolling back an intervening change from another owner.
        for (final key in attempted.reversed) {
          if (state.get(key) != change.writes[key]) continue;
          try {
            await _save(key, previous[key]);
          } catch (_) {
            // Surface failure; never report the purchase as confirmed.
          }
        }
        return (note: L.t('shopSaveIssue'), changed: attempted);
      }
      return (note: change.note, changed: change.writes.keys.toList());
    } finally {
      _running[state] = false;
    }
  }

  static const ShopActionResult _silent = (note: null, changed: []);
  Future<void> _save(String key, String? value) =>
      value == null ? state.remove(key) : state.set(key, value);

  ({String? note, Map<String, String?> writes}) _plan(
    String action,
    String? id,
    String profile,
    DateTime today,
  ) {
    final unlockedKey = 'psygames_cosmetics_unlocked_$profile';
    final equippedKey = 'psygames_cosmetics_equipped_$profile';
    final unlocked = _json(state.get(unlockedKey));
    final owned = unlocked is List
        ? unlocked.cast<Object?>()
        : const <Object?>[];
    final writes = <String, String?>{};
    String? note;
    ({String? note, Map<String, String?> writes}) noWrite([String? msg]) =>
        (note: msg, writes: const {});
    num? pay(Object? amount) {
      if (amount is! num || !amount.isFinite || amount <= 0) return null;
      final wallet = _read(tokensKey), available = _number(wallet[profile]);
      if (available < amount) return null;
      wallet[profile] = available - amount;
      writes[tokensKey] = jsonEncode(wallet);
      return amount;
    }

    final day = '${today.year}-${today.month}-${today.day}';

    switch (action) {
      case 'buyAbility':
        final item = _find(data.abilities, id);
        if (item == null || id == null) return noWrite();
        final abilities = _read(AbilityWallet.key),
            bag = _map(abilities[profile]);
        final have = _number(bag[id]);
        if (have >= _number(item['max'])) return noWrite(L.t('abilityFull'));
        final cost = pay(item['cost']);
        if (cost == null) return noWrite(L.t('needMoreTokens'));
        bag[id] = have + 1;
        abilities[profile] = bag;
        writes[AbilityWallet.key] = jsonEncode(abilities);
        note =
            '${L.f('abilitySpentNote', {'n': '$cost'})} · ${L.t(item['nameKey']! as String)} ×${have + 1}';
      case 'buy':
        final item = _find(data.cosmetics, id);
        if (item == null || id == null || owned.contains(id)) return noWrite();
        final type = item['type'], value = item['value'];
        if ((const {'theme', 'background', 'badge'}.contains(type) &&
                value == profile) ||
            (type == 'digits' && value == data.digitDefault(profile))) {
          return noWrite();
        }
        final cost = pay(item['cost']);
        if (cost == null) return noWrite(L.t('needMoreTokens'));
        writes[unlockedKey] = jsonEncode([...owned, id]);
        note =
            '${L.f('abilitySpentNote', {'n': '$cost'})} · ${item['profileName'] ?? L.t(item['nameKey']! as String)}';
      case 'toggle':
        final item = _find(data.cosmetics, id);
        if (item == null || id == null || !owned.contains(id)) return noWrite();
        final type = item['type']! as String;
        final value = item['value']! as String;
        if (type == 'pet' || type == 'sound') {
          final key = type == 'pet' ? petKey : soundKey;
          writes[key] = state.get(key) == value ? null : value;
        } else {
          final equipped = _read(equippedKey);
          if (equipped[type] == id) {
            equipped.remove(type);
          } else {
            equipped[type] = id;
          }
          writes[equippedKey] = jsonEncode(equipped);
        }
      case 'wager':
        final wagers = _read(wagerKey);
        if (wagers.containsKey(profile)) return noWrite();
        final stake = pay(data.wager['stake']);
        if (stake == null) return noWrite(L.t('needMoreTokens'));
        wagers[profile] = {
          'stake': stake,
          'start': day,
          'lastSeen': day,
          'daysDone': 1,
        };
        writes[wagerKey] = jsonEncode(wagers);
        note =
            '${L.t('wagerTitle')}: −$stake ⭐ · ${L.f('wagerDay', {'d': '1', 't': '${data.wager['days']}'})}';
      case 'useShield':
        const key = 'streak_shield';
        final streaks = _read(streakKey), streak = _map(streaks[profile]);
        final broken = _map(streak['broken']);
        if (broken['at'] != day) return noWrite(L.t('abilityStreakIntact'));
        final abilities = _read(AbilityWallet.key),
            bag = _map(abilities[profile]);
        final have = _number(bag[key]);
        if (have < 1) return noWrite(L.t('abilityNoneLeft'));
        final restored = _number(broken['len']) + 1;
        bag[key] = have - 1;
        streak.remove('broken');
        streak['streak'] = restored;
        streaks[profile] = streak;
        abilities[profile] = bag;
        writes[AbilityWallet.key] = jsonEncode(abilities);
        writes[streakKey] = jsonEncode(streaks);
        note = L.f('abilityStreakRestored', {'n': '$restored'});
      default:
        return noWrite();
    }
    return (note: note, writes: writes);
  }

  Map<String, Object?> _read(String key) => _map(_json(state.get(key)));
}

Object? _json(String? raw) {
  try {
    return raw == null ? null : jsonDecode(raw);
  } on FormatException {
    return null;
  }
}

Map<String, Object?> _map(Object? raw) =>
    raw is Map ? Map<String, Object?>.from(raw) : {};
num _number(Object? raw) => raw is num && raw.isFinite ? raw : 0;
Map<String, Object?>? _find(List<Map<String, Object?>> rows, String? id) {
  for (final row in rows) {
    if (row['id'] == id) return row;
  }
  return null;
}
