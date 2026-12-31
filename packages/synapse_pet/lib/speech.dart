import 'dart:async';

import 'package:flutter/material.dart';
import 'package:synapse_advisor/synapse_advisor.dart' show synapseLocale;

import 'src/care.dart';
import 'src/needs.dart';

/// Пузырь речи: хвостик смотрит на кота, фраза вырастает из него. Цвета даёт приложение, иначе — тема.
/// Без кнопок: одна фраза на окно, закрывать нечего.
class SynapseBubble extends StatelessWidget {
  const SynapseBubble({super.key, required this.text, this.color, this.border, this.style, this.tailBelow = false, this.maxWidth = 300});

  final String text;
  final Color? color, border;
  final TextStyle? style;

  /// Кот под пузырём: хвостик снизу. Иначе кот сверху и хвостик вверху.
  final bool tailBelow;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), scheme = theme.colorScheme;
    final bubble = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: CustomPaint(
        painter: _BubblePainter(color ?? scheme.surfaceContainerHighest, border ?? scheme.primary.withValues(alpha: .45), tailBelow),
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, tailBelow ? 10 : 10 + _BubblePainter.tail, 16, tailBelow ? 10 + _BubblePainter.tail : 10),
          child: Text(text, textAlign: TextAlign.center, style: style ?? theme.textTheme.bodyMedium?.copyWith(height: 1.3, fontWeight: FontWeight.w600)),
        ),
      ),
    );
    return Semantics(
      liveRegion: true,
      child: MediaQuery.disableAnimationsOf(context)
          ? bubble
          : TweenAnimationBuilder<double>(
              key: ValueKey(text),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutBack,
              child: bubble,
              builder: (_, v, child) => Opacity(
                opacity: v.clamp(0, 1),
                child: Transform.scale(scale: .7 + .3 * v, alignment: tailBelow ? Alignment.bottomCenter : Alignment.topCenter, child: child),
              ),
            ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  const _BubblePainter(this.fill, this.line, this.below);
  final Color fill, line;
  final bool below;
  static const tail = 9.0;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Rect.fromLTRB(0, below ? 0 : tail, size.width, below ? size.height - tail : size.height);
    final x = size.width / 2, edge = below ? box.bottom - 1 : box.top + 1, tip = below ? size.height : 0.0;
    final path = Path.combine(
      PathOperation.union,
      Path()..addRRect(RRect.fromRectAndRadius(box, const Radius.circular(16))),
      Path()
        ..moveTo(x - 10, edge)
        ..quadraticBezierTo(x - 2, edge, x + 3, tip)
        ..quadraticBezierTo(x + 4, edge, x + 10, edge)
        ..close(),
    );
    canvas
      ..drawPath(path, Paint()..color = fill)
      ..drawPath(
          path,
          Paint()
            ..color = line
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2);
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.fill != fill || old.line != line || old.below != below;
}

/// Шесть шкал потребностей, как в Симс: текут сами, почти пустая краснеет.
class SynapseNeedBars extends StatefulWidget {
  const SynapseNeedBars({super.key, required this.care, required this.locale, this.belly = 0, this.clock = DateTime.now, this.color, this.track, this.style, this.onTap});

  final SynapseCare care;
  final String locale;

  /// Сколько раз поел после лотка.
  final int belly;
  final DateTime Function() clock;
  final Color? color, track;
  final TextStyle? style;

  /// Нажали на шкалу: приложение может сразу покормить, умыть, погладить или открыть игру.
  final void Function(SynapseNeed need)? onTap;

  @override
  State<SynapseNeedBars> createState() => _SynapseNeedBarsState();
}

class _SynapseNeedBarsState extends State<SynapseNeedBars> {
  // Шкала шириной в сто точек пустеет за сутки: раз в полминуты движение уже видно, а чаще незачем.
  late final _tick = Timer.periodic(const Duration(seconds: 30), (_) {
    if (mounted && TickerMode.valuesOf(context).enabled) setState(() {});
  });

  @override
  void initState() {
    super.initState();
    _tick;
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), now = widget.clock(), locale = synapseLocale(widget.locale);
    final style = widget.style ?? theme.textTheme.labelMedium!;
    Widget bar(SynapseNeed n) {
      final v = widget.care.need(n, now, belly: widget.belly), low = v < SynapseNeed.lowAt;
      final full = low
          ? const Color(0xffe5484d)
          : v < .55
              ? const Color(0xfff0a72e)
              : widget.color ?? const Color(0xff35b37e);
      return Semantics(
        button: widget.onTap != null,
        label: '${n.label(locale)} ${(v * 100).round()}%',
        excludeSemantics: true,
        child: InkWell(
          key: ValueKey('synapse-need-${n.name}'),
          onTap: widget.onTap == null ? null : () => widget.onTap!(n),
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(children: [
                  Text(n.emoji, style: style),
                  const SizedBox(width: 5),
                  Expanded(child: Text(n.label(locale), style: style.copyWith(color: low ? full : null), maxLines: 1, overflow: TextOverflow.ellipsis)),
                ]),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: Stack(children: [
                    Container(height: 9, color: widget.track ?? theme.colorScheme.onSurface.withValues(alpha: .13)),
                    AnimatedFractionallySizedBox(
                      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 700),
                      curve: Curves.easeOutCubic,
                      widthFactor: v < .02 ? .02 : v,
                      child: Container(height: 9, decoration: BoxDecoration(color: full, borderRadius: BorderRadius.circular(5))),
                    ),
                  ]),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(builder: (context, box) {
      // Крупный шрифт или узкая колонка: по две шкалы в ряд, иначе по три.
      final columns = box.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 300 ? 2 : 3;
      return Column(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < SynapseNeed.values.length; i += columns)
          Row(children: [for (final n in SynapseNeed.values.skip(i).take(columns)) Expanded(child: bar(n))]),
      ]);
    });
  }
}
