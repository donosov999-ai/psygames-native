/// ФИШКИ ДЛЯ ГОЛОВОЛОМОК БЕЗ СВОИХ КАРТИНОК: цветной предмет с буквой или числом, полоса «сколько из скольких»,
/// стрелка, подпись. Общие для «Сортировки» и «Пространства», чтобы одинаковые вещи выглядели одинаково.
///
/// 🔴 ПОВОД. 02.01.2027: 32 новые игры рисовали поле строкой текста и кнопками «№ 1», «№ 2» — анкета, а не игра.
/// Цвет всегда дублируется буквой, числом или значком: различать только по цвету нельзя.
library;

import 'package:flutter/material.dart';

import 'game_colors.dart';
import 'game_play_surface.dart';

abstract final class PieceHues {
  static const _all = [
    ...BlockMaterialPalette.classicPieces,
    ...FallingPiecePalette.numbers,
  ];
  static const ink = WorldLoopPalette.pearlLight;
  static Color of(int index) => _all[index % _all.length];
}

String pieceLetter(int index) => String.fromCharCode(65 + index);

/// Предмет: буква, число или значок на цветной плашке. [ghost] — место, где он был или будет.
class PuzzlePiece extends StatelessWidget {
  const PuzzlePiece({
    super.key,
    this.hue = 0,
    this.text,
    this.icon,
    this.width = 44,
    this.height = 44,
    this.round = false,
    this.ghost = false,
    this.ring = false,
    this.child,
  });

  final int hue;
  final String? text;
  final IconData? icon;
  final double width, height;
  final bool round, ghost, ring;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final roles = GamePlaySurface.boardOf(context);
    final color = PieceHues.of(hue);
    final ink = ghost ? roles.onCell.withValues(alpha: .7) : PieceHues.ink;
    final side = width < height ? width : height;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: ghost ? Color.lerp(roles.cell, color, .14) : null,
        gradient: ghost
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color.lerp(color, PieceHues.ink, .18)!, color],
              ),
        borderRadius: BorderRadius.circular(round ? side / 2 : side * .22),
        border: Border.all(
          color: ring
              ? roles.selected
              : ghost
              ? color.withValues(alpha: .6)
              : Color.lerp(color, StencilMaterialPalette.shadow, .25)!,
          width: ring ? 3.5 : 1.4,
        ),
        boxShadow: ghost
            ? null
            : [
                BoxShadow(
                  color: StencilMaterialPalette.shadow.withValues(alpha: .22),
                  blurRadius: 3,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Center(
        child:
            child ??
            (icon != null
                ? Icon(icon, color: ink, size: side * .6)
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      text ?? '',
                      style: TextStyle(
                        color: ink,
                        fontSize: side * .5,
                        height: 1,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  )),
      ),
    );
  }
}

/// Пустое место: пунктира в Flutter нет, поэтому тихая рамка и точка.
class PuzzleSlot extends StatelessWidget {
  const PuzzleSlot({
    super.key,
    this.width = 44,
    this.height = 44,
    this.round = false,
    this.active = false,
    this.child,
  });

  final double width, height;
  final bool round, active;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final roles = GamePlaySurface.boardOf(context);
    final side = width < height ? width : height;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: active ? roles.selectionFill : roles.cellAlt,
        borderRadius: BorderRadius.circular(round ? side / 2 : side * .22),
        border: Border.all(
          color: active ? roles.selected : roles.boardLine,
          width: active ? 2.5 : 1.4,
        ),
      ),
      child: child == null ? null : Center(child: child),
    );
  }
}

/// Плита под часть поля.
class PuzzlePlate extends StatelessWidget {
  const PuzzlePlate({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(10),
    this.active = false,
    this.tint,
  });

  final Widget child;
  final EdgeInsets padding;
  final bool active;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final roles = GamePlaySurface.boardOf(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: tint == null
            ? roles.cell
            : Color.lerp(roles.cell, tint, .16),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active ? roles.selected : tint ?? roles.boardLine,
          width: active ? 2.5 : 1.4,
        ),
      ),
      child: child,
    );
  }
}

/// Короткая подпись над частью поля.
class PuzzleCaption extends StatelessWidget {
  const PuzzleCaption(this.text, {super.key, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    spacing: 6,
    children: [
      if (icon != null) Icon(icon, size: 18),
      Flexible(
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
    ],
  );
}

/// Сколько сделано из нужного: до восьми — отметками, больше — полосой; число рядом всегда.
class PuzzleProgress extends StatelessWidget {
  const PuzzleProgress(
    this.done,
    this.target, {
    super.key,
    this.icon = Icons.check_circle,
    this.limit = false,
  });

  final int done, target;
  final IconData icon;

  /// Это не цель, а потолок: лишнее красное.
  final bool limit;

  @override
  Widget build(BuildContext context) {
    final roles = GamePlaySurface.boardOf(context);
    final full = limit && done > target ? roles.wrong : roles.correct;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 4,
      children: [
        if (target <= 8)
          for (var i = 0; i < (limit && done > target ? done : target); i++)
            Icon(
              icon,
              size: 22,
              color: i < done ? full : roles.onCell.withValues(alpha: .22),
            )
        else
          SizedBox(
            width: 180,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: (done / target).clamp(0, 1).toDouble(),
                minHeight: 12,
                color: full,
                backgroundColor: roles.cellAlt,
              ),
            ),
          ),
        const SizedBox(width: 4),
        Text(
          '$done / $target',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ],
    );
  }
}

/// Большая кнопка со значком: ход, который нельзя показать самим предметом.
class PuzzleKeyFace extends StatelessWidget {
  const PuzzleKeyFace({super.key, this.icon, this.text, this.height = 56, this.hue});

  final IconData? icon;
  final String? text;
  final double height;
  final int? hue;

  @override
  Widget build(BuildContext context) {
    final roles = GamePlaySurface.boardOf(context);
    final ink = hue == null ? roles.onCell : PieceHues.ink;
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: hue == null ? roles.selectionFill : PieceHues.of(hue!),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: roles.boardLine, width: 1.4),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 6,
        children: [
          if (icon != null) Icon(icon, size: 26, color: ink),
          if (text != null)
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  text!,
                  style: TextStyle(
                    color: ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
