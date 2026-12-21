import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/feedback_installation.dart';
import 'package:psygames_flutter/shell/feedback_personal.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/supabase_rpc.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Фиктивные повторяющиеся hex-ключи — настоящие в пробах не печатаем.
const keyNzt =
    'abababababababababababababababababababababababababababababababab';
const keyFree =
    'cdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcdcd';

FeedbackInstallation vaultFor(String? key) {
  const scope = '00112233445566778899aabbccddeeff';
  return FeedbackInstallation(
    readScope: () async => scope,
    readVault: () async => key == null ? null : '$scope:$key',
    writeScope: (_) async => throw StateError('poll should not write'),
    writeVault: (_) async => throw StateError('poll should not write'),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'loads dialog and available fixes from one psygames_bugfix_my_reports call',
    () async {
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        'psygames_bugfix_author_key_nzt48': keyNzt,
      });
      final state = await SharedState.open();
      final calls = <(String, Map<String, Object?>)>[];
      final rpc = SupabaseRpc(
        state,
        transport: (url, headers, body) async {
          final fn = url.pathSegments.last;
          final args = (jsonDecode(body) as Map).cast<String, Object?>();
          calls.add((fn, args));
          return (
            status: 200,
            body: utf8.encode(
              jsonEncode([
                {
                  'id': 'r1',
                  'message': 'Моё обращение',
                  'dev_reply': 'Ответ команды',
                  'fixed_in_version': null,
                  'fix_note': null,
                },
                {
                  'id': 'r2',
                  'message': 'Второе обращение',
                  'fixed_in_version': '2.75.7',
                  'fix_note': 'Исправили переход',
                },
                {
                  'id': 'r3',
                  'message': 'Будущая починка',
                  'fixed_in_version': '2.99.0',
                  'fix_note': 'Ещё не вышло',
                },
                {
                  'id': 'r4',
                  'message': 'Починка без заметки',
                  'fixed_in_version': '2.75.7',
                  'fix_note': null,
                },
              ]),
            ),
          );
        },
      );

      final result = await fetchPersonalFeedback(
        state,
        '2.75.7',
        rpc: rpc,
        installation: vaultFor(keyNzt),
      );
      expect(calls, hasLength(1));
      expect(calls.single.$1, 'psygames_bugfix_my_reports');
      expect(calls.single.$2, containsPair('p_author_key', keyNzt));
      expect(calls.single.$2, containsPair('p_limit', 60));
      // Диалог — все строки; фиксы — только заметки не новее установленной версии.
      expect(result.dialog, hasLength(4));
      expect(result.fixed.map((r) => r['id']), ['r2']);
      expect(result.fixed.single['fix_note'], 'Исправили переход');
    },
  );

  test('profiles use the same key; another installation uses its own key and no legacy RPC', () async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
      'psygames_bugfix_author_key_nzt48': keyNzt,
      'psygames_bugfix_author_key_free': keyFree,
    });
    final state = await SharedState.open();
    final usedKeys = <String>[];
    final rpc = SupabaseRpc(
      state,
      transport: (url, headers, body) async {
        usedKeys.add((jsonDecode(body) as Map)['p_author_key'] as String);
        throw const SocketException('offline');
      },
    );
    expect(
      (await fetchPersonalFeedback(
        state,
        '2.75.7',
        rpc: rpc,
        installation: vaultFor(keyNzt),
      )).isEmpty,
      isTrue,
    );
    await state.set('psygames_active_profile', 'free');
    expect(
      (await fetchPersonalFeedback(
        state,
        '2.75.7',
        rpc: rpc,
        installation: vaultFor(keyNzt),
      )).isEmpty,
      isTrue,
    );
    expect(
      (await fetchPersonalFeedback(
        state,
        '2.75.7',
        rpc: rpc,
        installation: vaultFor(keyFree),
      )).isEmpty,
      isTrue,
    );
    // Обрыв сети — одна повторная попытка через второй адрес с тем же ключом.
    expect(usedKeys, [keyNzt, keyNzt, keyNzt, keyNzt, keyFree, keyFree]);

    // Нет ключа активного профиля — пусто без сети.
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
    });
    final withoutKey = await SharedState.open();
    var called = false;
    final noNetwork = SupabaseRpc(
      withoutKey,
      transport: (url, headers, body) async {
        called = true;
        throw const SocketException('must not call');
      },
    );
    expect(
      (await fetchPersonalFeedback(
        withoutKey,
        '2.75.7',
        rpc: noNetwork,
        installation: vaultFor(null),
      )).isEmpty,
      isTrue,
    );
    expect(called, isFalse);
  });

  test('a malformed stored key never reaches the network', () async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
      'psygames_bugfix_author_key_nzt48': 'not-a-key',
    });
    final state = await SharedState.open();
    var called = false;
    final rpc = SupabaseRpc(
      state,
      transport: (url, headers, body) async {
        called = true;
        throw const SocketException('must not call');
      },
    );
    expect(
      (await fetchPersonalFeedback(
        state,
        '2.75.7',
        rpc: rpc,
        installation: vaultFor('not-a-key'),
      )).isEmpty,
      isTrue,
    );
    expect(called, isFalse);
  });
}
