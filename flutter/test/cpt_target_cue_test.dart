import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/cpt/model.dart';
import 'package:psygames_flutter/games/cpt/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 🔴 CPT: ВСЮ ПАРТИЮ ВИДНО, КАКАЯ БУКВА — МИШЕНЬ (отчёт ed52d291, 02.01.2027: «не очевидно»).
void main() {
  setUpAll(() => L.load('ru'));

  Future<String> cue(WidgetTester t, CptLevel params) async {
    await t.pumpWidget(MaterialApp(home: Scaffold(body: CptTargetCue(params))));
    final texts = t.widgetList<Text>(find.descendant(of: find.byType(CptTargetCue), matching: find.byType(Text)));
    final arrow = find.byIcon(Icons.arrow_forward_rounded).evaluate().isNotEmpty;
    return '${texts.map((w) => w.data).join('|')}${arrow ? '|→' : ''}';
  }

  testWidgets('строка называет мишень по правилу каждого уровня', (t) async {
    final kinds = <String>{};
    for (var level = 1; level <= cptMaxLevel; level++) {
      final p = CptLevel.of(level);
      final seen = await cue(t, p);
      expect(seen, contains('Мишень: '), reason: 'уровень $level');
      expect(seen, contains(p.target), reason: 'уровень $level');
      expect(seen.contains('→'), p.mode == CptMode.ax, reason: 'уровень $level: «A, потом ${p.target}»');
      kinds.add('${p.mode.name} ${p.colorRule}');
    }
    expect(kinds.length, greaterThanOrEqualTo(3), reason: 'проверены все правила: $kinds');
  });

  testWidgets('строка стоит на экране всю партию', (t) async {
    t.view..devicePixelRatio = 1..physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({'language': 'ru', 'psygames_active_profile': 'nzt48'});
    final state = await SharedState.open();
    await t.pumpWidget(MaterialApp(home: CptScreen(state: state)));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(CptTargetCue), findsNothing);
    await t.tap(find.text(L.t('start')).last);
    await t.pump(const Duration(milliseconds: 300));
    final top = t.getTopLeft(find.byType(CptTargetCue));
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 150));
      expect(t.getTopLeft(find.byType(CptTargetCue)), top, reason: 'не прыгает и не пропадает');
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
  });
}
