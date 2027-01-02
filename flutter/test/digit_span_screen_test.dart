import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/setup_controls.dart';
import 'package:psygames_flutter/games/digit_span/model.dart';
import 'package:psygames_flutter/games/digit_span/screen.dart';
import 'package:psygames_flutter/shell/ability_wallet.dart';
import 'package:psygames_flutter/shell/app_haptics.dart';
import 'package:psygames_flutter/shell/demo_lesson.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/preset_cap.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/voice.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/settings_fit.dart';

/// Голос без сети и без системы: записывает сказанное, «есть ли голос» — по флагу.
class _FakeVoice implements VoiceBackend {
  _FakeVoice({this.system = true});
  final bool system;
  final spoken = <String>[];

  @override
  Future<bool> playUrl(String url, double rate) async => false;

  @override
  Future<bool> speakSystem(String text, String bcp47, double rate) async {
    if (!system) return false;
    spoken.add(text);
    return true;
  }

  @override
  Future<bool> hasSystemVoice(String bcp47) async => system;

  @override
  Future<void> cancel() async {}
}

/// 🔴 «ЦИФРОВОЙ РЯД» ИГРАЕТСЯ НАЖАТИЯМИ, РЯД ЧИТАЕТСЯ С ЭКРАНА (или слышится подставным голосом).
///
/// Подсмотреть ряд в модели значило бы пройти пробу и при сломанном показе. Отчёт уровня
/// перехватывается: метки веба, details, длительность в секундах, лестница по способу подачи.
void main() {
  late SharedState state;
  late _FakeVoice voiceDevice;
  final sent = <Map<String, dynamic>>[];
  final stringsJson = jsonDecode(File('assets/l10n/digit_span.json').readAsStringSync()) as Map<String, dynamic>;

  setUpAll(() async {
    await L.load('ru');
    await LevelRules.load();
  });

  tearDown(() {
    gameWallMs = () => DateTime.now().millisecondsSinceEpoch;
    GamePreset.clear();
    SessionReport.sink = null;
  });

  Future<void> boot(
    WidgetTester tester, {
    int level = 1,
    Map<String, String> prefs = const {},
    Map<String, String>? preset,
    bool voice = true,
    int seed = 5,
  }) async {
    // Паузы показа идут на игровых часах — им нужно поддельное время пробы.
    gameWallMs = () => tester.binding.clock.now().millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({
      SharedState.levelKey('digit_span', 'nzt48'): '$level',
      // Проба читает ряд по цифре с экрана — это ЯВНЫЙ выбор «по одной цифре» (без него умолчание — весь ряд сразу).
      dsDeliveryKey('nzt48'): 'screen',
      // Карточки правил уровня проба уже «видела»: они ложатся в спокойный момент и закрыли бы поле.
      for (final k in ['reverse', 'surprise_dir']) LevelRules.seenKey('digit_span', k): '1',
      ...prefs,
    });
    state = await SharedState.open();
    sent.clear();
    SessionReport.sink = (json) async => sent.add(jsonDecode(json) as Map<String, dynamic>);
    if (preset != null) GamePreset.set(preset);
    voiceDevice = _FakeVoice(system: voice);
    // Линейный конгруэнтный поток на ЦЕЛОМ состоянии. На дроби (x = (x·9301 + 49297) % 233280 / 233280)
    // он сходится к ≈0,22, и все цифры ряда выходили «2»: на таком ряду «прямо», «наоборот» и «по
    // возрастанию» неразличимы, и проба обратного ввода ничего не доказывала (01.10.2026).
    var st = seed;
    double rng() {
      st = (st * 9301 + 49297) % 233280;
      return st / 233280;
    }
    await tester.pumpWidget(MaterialApp(
      home: DigitSpanScreen(
        key: UniqueKey(),
        state: state,
        rng: rng,
        voice: VoiceLayer(backend: voiceDevice, soundOn: () => true),
        strings: DsStrings.fromJson(stringsJson, L.locale),
      ),
    ));
    for (var i = 0; i < 6; i++) {
      await tester.pump();
    }
  }

  String text(WidgetTester tester, String key) {
    final f = find.byKey(Key(key));
    return f.evaluate().isEmpty ? '' : tester.widget<Text>(f).data ?? '';
  }

  bool hud(String key, String value) => find
      .byWidgetPredicate((w) => w is Semantics && w.properties.label == '${L.t(key)}: $value')
      .evaluate()
      .isNotEmpty;

  bool inputOpen(WidgetTester tester) {
    final f = find.byKey(const Key('ds-key-1'));
    return f.evaluate().isNotEmpty && tester.widget<OutlinedButton>(f).onPressed != null;
  }

  Future<void> pumpUntil(WidgetTester tester, bool Function() ok, {int maxMs = 20000}) async {
    for (var t = 0; t < maxMs && !ok(); t += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(ok(), isTrue, reason: 'не дождались за $maxMs мс');
  }

  /// Смотреть показ по одной цифре, пока не откроется ввод. Повтор цифры подряд законен, поэтому
  /// новая цифра засчитывается только после пустого кадра — так её различает и человек.
  Future<List<int>> watch(WidgetTester tester) async {
    final seen = <int>[];
    var afterGap = true;
    for (var t = 0; t < 30000 && !inputOpen(tester); t += 50) {
      final txt = text(tester, 'ds-digit').trim();
      if (txt.isEmpty) {
        afterGap = true;
      } else {
        if (afterGap) seen.add(int.parse(txt));
        afterGap = false;
      }
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(inputOpen(tester), isTrue, reason: 'ввод не открылся');
    return seen;
  }

  Future<void> type(WidgetTester tester, List<int> digits) async {
    for (final d in digits) {
      await tester.tap(find.byKey(Key('ds-key-$d')));
      await tester.pump();
    }
  }

  /// Ввести ряд и дождаться проверки; `wrong` — сломать первую цифру.
  Future<void> answer(WidgetTester tester, List<int> expected, {bool wrong = false}) async {
    final typed = [...expected];
    if (wrong) typed[0] = (typed[0] + 1) % 10;
    await type(tester, typed);
    await tester.pump(const Duration(milliseconds: dsSubmitDelayMs + 10));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump();
    }
  }

  for (final wrong in [false, true]) {
    testWidgets('Числа блоками: автономный зачёт, ошибка=$wrong', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(312, 680);
      addTearDown(tester.view.reset);
      final haptics = <Object?>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await boot(tester, level: 7, prefs: {hapticKey: wrong ? 'false' : 'true'});
      final choice = find.byKey(const Key('ds-delivery-chunked'));
      await tester.ensureVisible(choice);
      await tester.tap(choice);
      await settle(tester);
      expect(text(tester, 'ds-setup-digit'), dsChunked(dsChunkedExample));
      await tester.tap(find.byKey(const Key('ds-start')));
      await settle(tester);
      final shown = text(tester, 'ds-digit');
      expect(shown, '207 · 461');
      final digits = RegExp(r'[0-9]').allMatches(shown)
          .map((m) => int.parse(m.group(0)!)).toList();
      expect(inputOpen(tester), isFalse);
      final zero = find.byKey(const Key('ds-key-0'));
      final zeroBefore = tester.getRect(zero);
      await pumpUntil(tester, () => find.byKey(const Key('ds-holding')).evaluate().isNotEmpty);
      expect(text(tester, 'ds-digit').trim(), isEmpty);
      expect(inputOpen(tester), isFalse);
      await pumpUntil(tester, () => inputOpen(tester));
      expect(tester.getRect(zero), zeroBefore);
      final order = [...digits];
      if (wrong) {
        order[0] = digits[1];
        order[1] = digits[0];
      }
      haptics.clear();
      await type(tester, order.take(2).toList());
      expect(haptics, wrong ? isEmpty : equals(List.filled(2, 'HapticFeedbackType.selectionClick')));
      expect(sent, isEmpty, reason: 'ввод префикса не оценивается');
      await tester.tap(find.byKey(const Key('ds-key-erase')));
      await tester.pump();
      await type(tester, order.skip(1).toList());
      await tester.pump(const Duration(milliseconds: dsSubmitDelayMs + 10));
      await settle(tester);
      expect(sent, hasLength(1));
      expect(sent.single['mode'], 'chunked');
      expect(sent.single['details']['delivery'], 'chunked');
      final bankKey = SharedState.levelKey(dsChunkedLadderId, state.activeProfile);
      expect(state.get(bankKey) ?? '1', wrong ? '1' : '2');
      expect(state.get(SharedState.levelKey('digit_span', state.activeProfile)), '7');
      expect(state.get(dsDeliveryKey(state.activeProfile)), 'chunked');
      if (wrong) {
        expect(haptics, isEmpty);
        expect(text(tester, 'ds-result'), '${L.t('label_was')}: ${digits.join()}');
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(MaterialApp(home: DigitSpanScreen(
        state: state,
        voice: VoiceLayer(backend: voiceDevice, soundOn: () => true),
        strings: DsStrings.fromJson(stringsJson, L.locale),
      )));
      await settle(tester);
      expect(tester.widget<ChoiceChip>(choice).selected, isTrue);
      expect(hud('level', wrong ? '1' : '2'), isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('🔴 уровень — лесенка длин: верно → длиннее, две ошибки на длине → конец; отчёт метками веба',
      (tester) async {
    await boot(tester, level: 1);
    expect(text(tester, 'ds-level-what'), L.t('typeAsShown'));
    await tester.tap(find.byKey(const Key('ds-start')));
    await tester.pump();
    // Длина растёт после ДВУХ верных рядов подряд (13.11.2026; было — после каждого): 4, 4, 5, 5, затем 6.
    for (final (len, grows) in [(4, false), (4, true), (5, false), (5, true)]) {
      final seen = await watch(tester);
      expect(seen.length, len, reason: 'ряд длины $len');
      expect(hud('lengthLabel', '$len'), isTrue);
      await answer(tester, seen);
      expect(text(tester, 'ds-result'), grows ? L.t('msg_correct_level_up') : L.t('hud_correct'),
          reason: 'подпись «+1» — только когда длина взяла шаг');
      await tester.pump(const Duration(milliseconds: dsNextRowMs + 10));
    }
    final first6 = await watch(tester);
    expect(first6.length, 6);
    await answer(tester, first6, wrong: true);
    expect(text(tester, 'ds-result'), '${L.t('label_was')}: ${first6.join()}', reason: 'ошибка показывает, каким был ряд');
    await tester.pump(const Duration(milliseconds: dsNextRowMs + 10));
    final second6 = await watch(tester);
    expect(second6.length, 6, reason: 'после ошибки длина та же');
    await answer(tester, second6, wrong: true);
    await settle(tester);
    expect(find.byKey(const Key('level-result-next')), findsOneWidget);
    expect(hud('level', '2'), isTrue, reason: 'хотя бы один верный ряд — уровень взят');
    final s = sent.single;
    expect('${s['game_type']} ${s['difficulty']} / ${s['mode']}', 'digit_span forward / start6');
    expect(s['details'], {
      'level': 1, 'maxSpan': 5, 'correctRounds': 4, 'finalLength': 6, 'direction': 'forward', 'delivery': 'screen',
    });
    expect('${s['score']} ${s['errors']}', '50 2');
    expect(s['time_seconds'] as int, inInclusiveRange(20, 120), reason: 'секунды партии, а не отметка времени');
    expect(state.get(dsPersonalBestKey), '5', reason: 'рекорд L1 экраном — под ключом веб-таблицы');
    expect(hud('personalBest', '5'), isTrue);
  });

  testWidgets('две ошибки на первой длине — уровень не взят, лестница стоит', (tester) async {
    await boot(tester, level: 3);
    await tester.tap(find.byKey(const Key('ds-start')));
    await tester.pump();
    for (var i = 0; i < 2; i++) {
      final seen = await watch(tester);
      expect(seen.length, LevelParams.of(3).startLen);
      await answer(tester, seen, wrong: true);
      await tester.pump(const Duration(milliseconds: dsNextRowMs + 10));
    }
    await settle(tester);
    expect(hud('level', '3'), isTrue);
    expect(find.text(L.t('retry')), findsOneWidget);
    expect(sent.single['details']['correctRounds'], 0);
    expect(state.get(dsPersonalBestKey), isNull, reason: 'рекорд — только с первого уровня');
  });

  /// Партия «4, 4 верно → длина 5; 5, 5 ошибка → конец, уровень взят» — по экрану, как человек.
  Future<void> playPassedRound(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('ds-start')));
    await tester.pump();
    for (final wrong in [false, false, true, true]) {
      final seen = await watch(tester);
      await answer(tester, seen, wrong: wrong);
      await tester.pump(const Duration(milliseconds: dsNextRowMs + 10));
    }
    await settle(tester);
  }

  String walletJson(int n) => jsonEncode({'nzt48': {'practice_run': n}});

  testWidgets('🔴 пробный заход: заявлен до старта → уровень, отчёт, рекорд не тронуты, списана одна штука', (tester) async {
    await boot(tester, level: 1, prefs: {AbilityWallet.key: walletJson(2)});
    expect(find.byKey(const Key('practice-run-switch')), findsOneWidget, reason: 'переключатель на экране настройки');
    expect(find.textContaining(L.f('abilityInWallet', {'n': '2'})), findsOneWidget, reason: 'остаток виден до траты');
    await tapSetupControl(tester, find.byKey(const Key('practice-run-switch')));
    await tester.pump();
    expect(find.text(L.t('abilityPracticeOn')), findsOneWidget);
    await playPassedRound(tester);
    expect(find.byKey(const Key('level-result')), findsOneWidget, reason: 'партия дошла до конца');
    expect(find.byKey(const Key('practice-run-spent')), findsOneWidget, reason: 'на итоге — «никуда не записана»');
    expect(sent, isEmpty, reason: 'отчёта о партии нет');
    expect(state.get(SharedState.levelKey('digit_span', 'nzt48')), '1', reason: 'уровень не поднят, хотя ряд пройден');
    expect(state.get(dsPersonalBestKey), isNull, reason: 'рекорд не записан');
    expect(AbilityWallet(state).count('practice_run'), 1, reason: 'списана ровно одна');
  });

  testWidgets('без пробного захода та же партия — зачётная: отчёт есть, уровень вырос, штуки целы', (tester) async {
    await boot(tester, level: 1, prefs: {AbilityWallet.key: walletJson(2)});
    await playPassedRound(tester);
    expect(find.byKey(const Key('practice-run-spent')), findsNothing);
    expect(sent, hasLength(1));
    expect(AbilityWallet(state).count('practice_run'), 2);
    expect(state.get(SharedState.levelKey('digit_span', 'nzt48')), '2', reason: 'уровень взят');
  });

  testWidgets('нет ни одной штуки — строки нет; в шаге зарядки её нет и с запасом', (tester) async {
    await boot(tester, level: 1);
    expect(find.byKey(const Key('practice-run-switch')), findsNothing, reason: 'нечего включать — настройки не удлиняем');
    await tester.pumpWidget(const SizedBox());
    await boot(tester, level: 1, preset: {'wu': '1'}, prefs: {AbilityWallet.key: walletJson(2)});
    expect(find.byKey(const Key('practice-run-switch')), findsNothing, reason: 'шаг зарядки пробным не бывает');
  });

  bool chipOn(WidgetTester tester, String d) => tester.widget<ChoiceChip>(find.byKey(Key('ds-delivery-$d'))).selected;

  testWidgets('the selected delivery and its level are previewed without speech or a live row', (tester) async {
    await boot(tester, level: 3, prefs: {
      SharedState.levelKey('digit_span_all', 'nzt48'): '7',
      SharedState.levelKey('digit_span_voice', 'nzt48'): '2',
    });
    expect(find.byKey(const Key('digit-span-setup-3-screen')), findsOneWidget);
    expect(text(tester, 'ds-setup-digit').length, 1);
    await tapSetupControl(tester, find.byKey(const Key('ds-delivery-all')));
    await settle(tester);
    expect(find.byKey(const Key('digit-span-setup-7-all')), findsOneWidget);
    expect(text(tester, 'ds-setup-digit').split(' '), hasLength(LevelParams.of(7).startLen));
    await tapSetupControl(tester, find.byKey(const Key('ds-delivery-voice')));
    await settle(tester);
    expect(find.byKey(const Key('digit-span-setup-2-voice')), findsOneWidget);
    expect(find.byKey(const Key('ds-setup-listening')), findsOneWidget);
    expect(find.byKey(const Key('ds-digit')), findsNothing);
    await tester.pump(const Duration(seconds: 6));
    expect(voiceDevice.spoken, isEmpty);
    expect(sent, isEmpty);
    await tester.tap(find.byKey(const Key('ds-start')));
    await tester.pump();
    expect(find.byKey(const Key('ds-setup-listening')), findsNothing);
    await pumpUntil(tester, () => voiceDevice.spoken.isNotEmpty);
    expect(find.byKey(const Key('ds-listening')), findsOneWidget);
  });

  testWidgets('🔴 умолчание — «весь ряд сразу»: без выбора игрока ряд целиком на экране; свой выбор запоминается (13.11)',
      (tester) async {
    // '' — выбора игрока нет (в boot по умолчанию стоит явное «по одной цифре» для остальных проб).
    await boot(tester, level: 1, prefs: {dsDeliveryKey('nzt48'): ''});
    expect(chipOn(tester, 'all'), isTrue, reason: 'выбора нет — отмечено «весь ряд сразу»');
    expect(chipOn(tester, 'screen'), isFalse);
    await tester.tap(find.byKey(const Key('ds-start')));
    await tester.pump();
    final row = text(tester, 'ds-digit');
    expect(row.split(' ').length, LevelParams.of(1).startLen, reason: 'весь ряд сразу, а не одна цифра: «$row»');
    await tester.pumpWidget(const SizedBox());

    // Игрок выбирает «по одной цифре» сам — выбор уходит в хранилище профиля…
    await boot(tester, level: 1, prefs: {dsDeliveryKey('nzt48'): ''});
    await tapSetupControl(tester, find.byKey(const Key('ds-delivery-screen')));
    await settle(tester);
    expect(state.get(dsDeliveryKey('nzt48')), '', reason: 'выбор до старта — черновик');
    await tester.tap(find.byKey(const Key('ds-start')));
    await tester.pump();
    expect(state.get(dsDeliveryKey('nzt48')), 'screen', reason: 'явный выбор сохранён на старте');
    await tester.pumpWidget(const SizedBox());

    // …и после «перезапуска» (новый экран на том же хранилище) умолчание его не затирает.
    await boot(tester, level: 1, prefs: {dsDeliveryKey('nzt48'): 'screen'});
    expect(chipOn(tester, 'screen'), isTrue);
    expect(chipOn(tester, 'all'), isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('зарядка визуально показывает весь ряд, даже если личный режим по одной цифре', (tester) async {
    await boot(tester, preset: {'wu': '1', 'progress': '1', 'auto': '1'});
    await pumpUntil(tester, () => text(tester, 'ds-digit').trim().isNotEmpty);
    final row = text(tester, 'ds-digit').split(' ').map(int.parse).toList();
    expect(row, hasLength(LevelParams.of(1).startLen));
    await tester.pump(const Duration(milliseconds: 1200));
    expect(text(tester, 'ds-digit'), row.join(' '));
  });

  testWidgets('🔴 «весь ряд разом»: ряд целиком, своя лестница, рекорд не пишется', (tester) async {
    await boot(tester, level: 1, prefs: {SharedState.levelKey('digit_span_all', 'nzt48'): '2'});
    await tapSetupControl(tester, find.byKey(const Key('ds-delivery-all')));
    await settle(tester);
    expect(hud('level', '2'), isTrue, reason: 'у способа подачи своя лестница');
    await tester.tap(find.byKey(const Key('ds-start')));
    await tester.pump();
    final row = text(tester, 'ds-digit');
    final digits = row.split(' ').map(int.parse).toList();
    expect(digits.length, LevelParams.of(2).startLen, reason: 'весь ряд на экране сразу: «$row»');
    await tester.pump(Duration(milliseconds: allAtOnceMs(digits.length, LevelParams.of(2).gapMs) - 100));
    expect(text(tester, 'ds-digit'), row, reason: 'ряд держится столько же, сколько шёл бы по одной');
    await pumpUntil(tester, () => inputOpen(tester));
    await answer(tester, digits);
    await tester.pump(const Duration(milliseconds: dsNextRowMs + 10));
    final next = text(tester, 'ds-digit').split(' ').map(int.parse).toList();
    await pumpUntil(tester, () => inputOpen(tester));
    await answer(tester, next, wrong: true);
    await tester.pump(const Duration(milliseconds: dsNextRowMs + 10));
    final again = text(tester, 'ds-digit').split(' ').map(int.parse).toList();
    await pumpUntil(tester, () => inputOpen(tester));
    await answer(tester, again, wrong: true);
    await settle(tester);
    expect(sent.single['game_type'], 'digit_span', reason: 'статистика — под игрой, а не под лестницей');
    expect(sent.single['details']['delivery'], 'all');
    expect(state.get(SharedState.levelKey('digit_span_all', 'nzt48')), '3', reason: 'взята своя лестница');
    expect(state.get(SharedState.levelKey('digit_span', 'nzt48')), '1', reason: 'экранная лестница не тронута');
    expect(state.get(dsPersonalBestKey), isNull, reason: 'рекорд — только экраном по одной');
  });

  testWidgets('🔴 голосом: цифры звучат по порядку, на поле — «слушайте», своя лестница', (tester) async {
    await boot(tester, level: 1);
    await tapSetupControl(tester, find.byKey(const Key('ds-delivery-voice')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('ds-start')));
    await tester.pump();
    expect(find.byKey(const Key('ds-listening')), findsOneWidget);
    expect(find.byKey(const Key('ds-digit')), findsNothing, reason: 'голосом — смотреть не на что');
    await pumpUntil(tester, () => inputOpen(tester));
    final heard = voiceDevice.spoken.map(int.parse).toList();
    expect(heard.length, 4, reason: 'L1 — четыре цифры');
    await answer(tester, heard);
    expect(text(tester, 'ds-result'), L.t('hud_correct'), reason: 'первый из двух верных подряд: длина ещё не растёт');
    // Первый уровень, но голосом: в рекорд партия не идёт — ни в шапку, ни в память.
    expect(hud('personalBest', '—'), isTrue, reason: 'голосовая партия рекорд не двигает даже на экране');
    voiceDevice.spoken.clear();
    await tester.pump(const Duration(milliseconds: dsNextRowMs + 10));
    await pumpUntil(tester, () => inputOpen(tester));
    expect(voiceDevice.spoken.length, 4, reason: 'после ОДНОГО верного ряда длина та же');
    await answer(tester, voiceDevice.spoken.map(int.parse).toList());
    expect(text(tester, 'ds-result'), L.t('msg_correct_level_up'), reason: 'второй верный подряд — длина растёт');
    for (var i = 0; i < 2; i++) {
      voiceDevice.spoken.clear();   // ДО перехода: первая цифра нового ряда звучит сразу
      await tester.pump(const Duration(milliseconds: dsNextRowMs + 10));
      await pumpUntil(tester, () => inputOpen(tester));
      expect(voiceDevice.spoken.length, 5, reason: 'после двух верных рядов — на цифру длиннее');
      await answer(tester, voiceDevice.spoken.map(int.parse).toList(), wrong: true);
    }
    await settle(tester);
    expect(sent.single['details']['delivery'], 'voice');
    expect(state.get(SharedState.levelKey('digit_span_voice', 'nzt48')), '2', reason: 'взята голосовая лестница');
    expect(state.get(dsPersonalBestKey), isNull, reason: 'рекорд — только экраном по одной');
  });

  testWidgets('🔴 голоса нет — честная заглушка, голос не выбрать; шаг с голосом идёт экраном', (tester) async {
    await boot(tester, level: 1, voice: false);
    expect(find.byKey(const Key('ds-voice-warning')), findsOneWidget);
    expect(find.text(stringsJson['ru']['voiceNoVoice'] as String), findsOneWidget);
    expect(tester.widget<ChoiceChip>(find.byKey(const Key('ds-delivery-voice'))).onSelected, isNull);
    await tester.pumpWidget(const SizedBox());
    await boot(tester, level: 1, voice: false, preset: {'wu': '1', 'delivery': 'voice'});
    final seen = await watch(tester);
    expect(seen.length, capPresetByLevel(want: 4, atLevel: 4, atTop: false), reason: 'партия идёт экраном');
    await tester.tap(find.byTooltip(L.t('restart')));
    await tester.pump();
  });

  testWidgets('🔴 L11: обратный ввод — задом наперёд', (tester) async {
    await boot(tester, level: 11);
    expect(text(tester, 'ds-level-what'), L.t('typeReversed'));
    await tester.tap(find.byKey(const Key('ds-start')));
    await tester.pump();
    final seen = await watch(tester);
    expect(find.text(L.t('typeReversed')), findsOneWidget);
    await answer(tester, seen.reversed.toList());
    expect(text(tester, 'ds-result'), L.t('hud_correct'), reason: 'первый верный ряд — длина ещё не растёт');
    await tester.tap(find.byTooltip(L.t('restart')));
    await tester.pump();
  });

  testWidgets('🔴 L15: направление объявляется ПОСЛЕ показа; перед вводом — удержание', (tester) async {
    await boot(tester, level: 15);
    expect(text(tester, 'ds-level-what'), L.t('lr_digit_span_surprise_dir_rule'));
    await tester.tap(find.byKey(const Key('ds-start')));
    await tester.pump();
    expect(find.byKey(const Key('ds-dir-reveal')), findsNothing, reason: 'во время показа направление неизвестно');
    final seen = <int>[];
    var afterGap = true;
    for (var t = 0; t < 30000 && find.byKey(const Key('ds-holding')).evaluate().isEmpty; t += 50) {
      final txt = text(tester, 'ds-digit').trim();
      if (txt.isEmpty) {
        afterGap = true;
      } else {
        if (afterGap) seen.add(int.parse(txt));
        afterGap = false;
      }
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byKey(const Key('ds-holding')), findsOneWidget, reason: 'выше потолка — удержание');
    expect(inputOpen(tester), isFalse, reason: 'на удержании клавиши погашены');
    await pumpUntil(tester, () => inputOpen(tester), maxMs: LevelParams.of(15).holdMs + 200);
    final revealed = text(tester, 'ds-dir-reveal');
    final names = {
      L.t('directionForward'): Direction.forward,
      L.t('directionBackward'): Direction.backward,
      stringsJson['ru']['directionAscending'] as String: Direction.ascending,
    };
    expect(names.keys, contains(revealed), reason: 'объявлено одно из трёх направлений');
    await answer(tester, expectedDigits(seen, names[revealed]!));
    expect(text(tester, 'ds-result'), L.t('hud_correct'), reason: 'первый верный ряд — длина ещё не растёт');
    await tester.tap(find.byTooltip(L.t('restart')));
    await tester.pump();
  });

  testWidgets('🔴 шаг зарядки: стартует сам, темп и направление из шага, метки шага, лестница стоит', (tester) async {
    await boot(tester,
        level: 7, preset: {'wu': '1', 'diff': 'medium', 'mode': 'ascending', 'startLen': '5', 'pace': 'slow', 'delivery': 'screen'});
    expect(find.byKey(const Key('ds-start')), findsNothing, reason: 'шаг стартует сам');
    // Темп «медленно»: цифра держится 1000 мс, следующая — через 1600.
    final first = text(tester, 'ds-digit').trim();
    expect(first, isNotEmpty, reason: 'первая цифра — сразу');
    await tester.pump(const Duration(milliseconds: 900));
    expect(text(tester, 'ds-digit').trim(), first);
    await tester.pump(const Duration(milliseconds: 200));
    expect(text(tester, 'ds-digit').trim(), isEmpty, reason: 'через секунду погасла');
    final rest = await watch(tester);
    final seen = [int.parse(first), ...rest];
    expect(seen.length, capPresetByLevel(want: 5, atLevel: LevelParams.of(1).startLen, atTop: false));
    expect(find.text(stringsJson['ru']['typeAscending'] as String), findsOneWidget);
    await answer(tester, expectedDigits(seen, Direction.ascending), wrong: true);
    await tester.pump(const Duration(milliseconds: dsNextRowMs + 10));
    final again = await watch(tester);
    await answer(tester, again, wrong: true);
    await settle(tester);
    final s = sent.single;
    expect('${s['difficulty']} / ${s['mode']}', 'medium / ascending', reason: 'метки шага «Оценки»/зарядки');
    expect(s['details']['level'], 1, reason: 'шаг играет правила первого уровня');
    expect(state.get(SharedState.levelKey('digit_span', 'nzt48')), '7', reason: 'шаг личный уровень не двигает');
  });

  testWidgets('🔴 интерфейс на английском — подписи из словарей, ни одной русской буквы', (tester) async {
    await L.load('en');
    addTearDown(() => L.load('ru'));
    await boot(tester, level: 15, voice: false);
    String screenText() => find.byType(Text).evaluate().map((e) => (e.widget as Text).data ?? '').join(' | ');
    expect(RegExp(r'[А-Яа-яЁё]').hasMatch(screenText()), isFalse, reason: 'настройки: ${screenText()}');
    await tester.tap(find.byKey(const Key('ds-start')));
    await tester.pump();
    await pumpUntil(tester, () => inputOpen(tester));
    expect(RegExp(r'[А-Яа-яЁё]').hasMatch(screenText()), isFalse, reason: 'ввод: ${screenText()}');
    await tester.tap(find.byTooltip(L.t('restart')));
    await tester.pump();
  });

  testWidgets('«Показать решение»: ряд раскрыт, партия не записана', (tester) async {
    await boot(tester, level: 2);
    await tester.tap(find.byKey(const Key('ds-start')));
    await tester.pump();
    final seen = await watch(tester);
    await type(tester, [seen.first]);
    await tester.tap(find.byTooltip(L.t('puzzleShowSolution')));
    await tester.pump();
    expect(text(tester, 'ds-result'), '${L.t('label_was')}: ${seen.join()}');
    await tester.pump(const Duration(seconds: 5));
    expect(sent, isEmpty);
    expect(hud('level', '2'), isTrue);
  });

  testWidgets('стереть — убирает последнюю набранную цифру', (tester) async {
    await boot(tester, level: 1);
    await tester.tap(find.byKey(const Key('ds-start')));
    await tester.pump();
    final seen = await watch(tester);
    await type(tester, [seen[0], (seen[1] + 1) % 10]);
    await tester.tap(find.byKey(const Key('ds-key-erase')));
    await tester.pump();
    expect(text(tester, 'ds-typed'), '${seen[0]}•••');
    await answer(tester, seen.sublist(1));
    expect(text(tester, 'ds-result'), L.t('hud_correct'), reason: 'первый верный ряд — длина ещё не растёт');
    await tester.tap(find.byTooltip(L.t('restart')));
    await tester.pump();
  });

  testWidgets('разбор открывается до партии', (tester) async {
    await boot(tester, level: 1);
    await tester.tap(find.byKey(const Key('game-lesson')));
    await tester.pumpAndSettle();
    expect(find.byType(DemoCard), findsWidgets);
    expect(digitSpanLessonTrials().map((t) => t.rule).toList(), [L.t('teachSpanChunks'), L.t('teachSpanBackward')]);
  });

  test('🔴 разбор: ряды из генератора игры, показанный ответ засчитывает сама игра, куски — те же цифры', () {
    final trials = digitSpanLessonTrials();
    final dirs = [Direction.forward, Direction.backward];
    expect(trials.length, dirs.length);
    for (var i = 0; i < trials.length; i++) {
      final t = trials[i];
      final row = (t.art! as DsRowView).text;
      final seq = row.split(' ').map(int.parse).toList();
      expect(seq.length, greaterThanOrEqualTo(6), reason: 'ряд разбора — длины, на которой приём нужен');
      expect(t.sub!.replaceAll(' · ', ''), seq.join(), reason: 'куски — те же цифры в том же порядке');
      expect(t.sub!.split(' · ').every((g) => g.length >= 2 && g.length <= 4), isTrue, reason: 'куски по 2–4: «${t.sub}»');
      final s = DigitSpanSession(level: 1, isPreset: false, direction: dirs[i], startLen: seq.length)..sequence = seq;
      for (final ch in t.answer!.split('')) {
        s.enter(int.parse(ch));
      }
      expect(s.rowCorrect, isTrue, reason: 'пример ${i + 1}: «${t.answer}» игра засчитывает как верный ответ');
    }
    expect(dsChunked([7, 2, 9, 4, 1, 8, 3]), '729 · 4183', reason: 'одинокая цифра хвоста прилипает к последнему куску');
    expect(dsChunked([7, 2, 9, 4, 1, 8]), '729 · 418');
  });

  testWidgets('разбор показывает ряд и что набрать', (tester) async {
    await boot(tester, level: 1);
    await tester.tap(find.byKey(const Key('game-lesson')));
    await tester.pumpAndSettle();
    final first = digitSpanLessonTrials().first;
    expect(find.text((first.art! as DsRowView).text), findsWidgets, reason: 'ряд виден в карточке разбора — полем самой игры');
    expect(find.text(first.sub!), findsWidgets, reason: 'и его куски');
  });

  testWidgets('уход с экрана посреди показа гасит таймеры', (tester) async {
    await boot(tester, level: 5);
    await tester.tap(find.byKey(const Key('ds-start')));
    await tester.pump(const Duration(milliseconds: 100));
    // Без прокрутки времени: таймер, переживший экран, проба поймает сама — «Timer is still pending».
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('🔴 настройка влезает в 360×640 по-английски и по-русски: «Начать» видна, ничего за краем (ae1d918b)',
      (tester) async {
    await expectSettingsFit(tester, () => boot(tester, level: 15), where: 'digit-span L15 (направление после показа)');
  });

  testWidgets('🔴 партия на 360×640: органы ответа целиком на экране (или в прокрутке поля), не меньше 48×48 (приёмка 6596a00d)',
      (tester) async {
    await expectPlayFit(tester, () async {
      await boot(tester, level: 15);
      await tester.tap(find.byKey(const Key('ds-start')));
      await pumpUntil(tester, () => inputOpen(tester));
    }, where: 'digit-span L15, ввод');
    await tester.pumpWidget(const SizedBox());
  });

  // Отзыв 0ff51b76 (iPhone 430 pt, 2.56.24): «клава мелкая». Ряд из трёх клавиш занимал 52 % ширины.
  for (final w in [360.0, 430.0]) {
    testWidgets('🔴 клавиши ответа на ${w.toInt()} pt: каждая ≥ 96 pt в ширину, ряд из трёх ≥ 75 % ширины (0ff51b76)',
        (tester) async {
      tester.view.physicalSize = Size(w, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await boot(tester, level: 1);
      await tester.tap(find.byKey(const Key('ds-start')));
      await pumpUntil(tester, () => inputOpen(tester));
      final one = tester.getRect(find.byKey(const Key('ds-key-1')));
      final three = tester.getRect(find.byKey(const Key('ds-key-3')));
      expect(one.width, greaterThanOrEqualTo(96), reason: 'клавиша «1»: $one');
      expect(one.height, greaterThanOrEqualTo(48), reason: 'высота клавиши $one');
      expect((three.right - one.left) / w, greaterThanOrEqualTo(0.75), reason: 'ряд $one … $three на $w pt');
      expect(three.right, lessThanOrEqualTo(w), reason: 'ряд не вылезает за экран');
      await tester.pumpWidget(const SizedBox());
    });
  }
}
