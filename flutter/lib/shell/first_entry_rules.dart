library;

import 'package:flutter/material.dart';

import 'game_clock.dart';
import 'game_preset.dart';
import 'game_rules.dart';
import 'level_ladder.dart';
import 'shared_state.dart';

/// ПРАВИЛО САМО ПОКАЗЫВАЕТСЯ ПРИ ПЕРВОМ ВХОДЕ В ИГРУ — ОДИН РАЗ, У ВСЕХ ИГР.
///
/// 🔴 ПОВОД, 25.12.2026 (решение Дениса «чини все»). Отзыв efaf5286: «Морской бой» открылся шагом, и
/// человек не понял, что делать. Правило лежало вторым пунктом под шапочкой; само оно всплывало у 2 из
/// 158 адресов. Окно открывает то же действие, что пункт «Правила», — второго текста здесь нет.
///
/// Кому не показываем: тем, кто в игре уже дальше первого уровня. Ступень тропы — исключение: уровень
/// там назначает тропа, и он ничего не говорит о том, знаком ли человек с игрой.
class FirstEntryRules extends StatefulWidget {
  const FirstEntryRules({
    super.key,
    required this.state,
    required this.open,
    required this.hudLevel,
    required this.home,
    required this.blocked,
    required this.child,
  });

  final SharedState? state;

  /// Действие пункта «Правила»; `null` — показывать нечего.
  final VoidCallback? open;

  /// Уровень из показателей экрана; `null` — экран его не показывает.
  final int? hudLevel;

  /// Экран перед партией. Уровня он может не знать — тогда решает сама игра.
  final bool home;

  /// Экран сейчас откроет своё окно правила уровня: два окна подряд не показываем.
  final bool blocked;
  final Widget child;

  static String seenKey(String gameId) => 'psygames_rules_seen_$gameId';

  @override
  State<FirstEntryRules> createState() => _FirstEntryRulesState();
}

class _FirstEntryRulesState extends State<FirstEntryRules> {
  VoidCallback? _release;
  bool _pending = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Окно закрыли — экран снова верхний, часы партии идут дальше.
    if (ModalRoute.isCurrentOf(context) ?? true) _resume();
    _schedule();
  }

  @override
  void didUpdateWidget(FirstEntryRules old) {
    super.didUpdateWidget(old);
    _schedule();
  }

  @override
  void dispose() {
    _resume();
    super.dispose();
  }

  void _resume() {
    _release?.call();
    _release = null;
  }

  String? _due() {
    final state = widget.state;
    final id = GameRules.gameIdOf(GameRules.currentRoute);
    if (state == null || id == null || widget.open == null) return null;
    return state.get(FirstEntryRules.seenKey(id)) == null ? id : null;
  }

  void _schedule() {
    if (_pending || _release != null || _due() == null) return;
    _pending = true;
    // Второй кадр: на первом экран ещё не прочитал сохранённый уровень.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _check());
      WidgetsBinding.instance.ensureVisualUpdate();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _check() {
    _pending = false;
    if (!mounted || _release != null) return;
    final id = _due();
    if (id == null || !(ModalRoute.isCurrentOf(context) ?? true)) return;
    final level = widget.hudLevel ?? LevelLadder.current?.level;
    if (widget.home && level == null) return;
    widget.state!.set(FirstEntryRules.seenKey(id), '1');
    // Окно правила уровня откроется само и скажет то же — второе подряд не нужно.
    if (widget.blocked || !GamePreset.isTransit && (level ?? 1) > 1) return;
    _release = holdGame();
    widget.open!();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
