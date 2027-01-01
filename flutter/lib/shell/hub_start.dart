import 'package:flutter/material.dart';

import 'game_colors.dart';
import 'l10n.dart';

/// Вход в тропу или забеги из шапки раздела.
typedef HubWay = ({
  String route,
  String title,
  int level,

  /// Сколько пройдено до ближайшей вехи, от нуля до единицы.
  double part,
  Widget art,
  VoidCallback open,
});

/// ШАПКА РАЗДЕЛА (выбор Дениса 01.01.2027): тропы рядом, забеги полосой под ними.
///
/// Вместо плашки с названием, которое уже стоит в заголовке экрана, — то, ради чего сюда
/// заходят: продолжить тропу или забег одним касанием. Тропа одна — забеги встают рядом с ней.
class HubStart extends StatelessWidget {
  const HubStart({
    super.key,
    required this.trails,
    required this.runs,
    required this.colors,
    this.action,
  });

  final List<HubWay> trails;
  final List<HubWay> runs;
  final List<Color> colors;

  /// Настройка раздела: выбор языка. Рядом с тропой, если она одна и без забегов («Языки»),
  /// иначе полосой снизу («Слова», «Слух»).
  final Widget? action;

  static const _gold = ChromePilot.controlGold;
  static const _line = ChromePilot.hubLine;

  /// Цвета разделов бывают светлыми, а надписи белые: темним до читаемого контраста.
  static Color readable(Color color) {
    var dark = color;
    while (1.05 / (dark.computeLuminance() + .05) < 4.5) {
      dark = Color.lerp(dark, Colors.black, .08)!;
    }
    return dark;
  }

  @override
  Widget build(BuildContext context) {
    final beside = trails.length == 1 && runs.isNotEmpty;
    final top = [...trails, if (beside) runs.first];
    final under = beside ? runs.skip(1) : runs;
    final actionBeside = top.length == 1 ? action : null;
    return Material(
      key: const ValueKey('hub-start'),
      type: MaterialType.transparency,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [for (final color in colors) readable(color)],
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
          ),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, way) in top.indexed) ...[
                    if (index > 0)
                      const VerticalDivider(
                        width: 1,
                        color: _line,
                        indent: 12,
                        endIndent: 12,
                      ),
                    Expanded(child: _half(context, way)),
                  ],
                  if (actionBeside != null) ...[
                    const VerticalDivider(
                      width: 1,
                      color: _line,
                      indent: 12,
                      endIndent: 12,
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(11),
                        child: actionBeside,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            for (final way in under) ...[
              const Divider(height: 1, color: _line, indent: 12, endIndent: 12),
              _strip(context, way),
            ],
            if (action case final button? when actionBeside == null) ...[
              const Divider(height: 1, color: _line, indent: 12, endIndent: 12),
              Padding(
                padding: const EdgeInsets.fromLTRB(11, 8, 11, 9),
                child: button,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _tap(HubWay way, Widget child) => Semantics(
    button: true,
    label: '${way.title}, ${L.t('level')} ${way.level}',
    excludeSemantics: true,
    child: InkWell(
      key: ValueKey('hub-card-${way.route}'),
      borderRadius: BorderRadius.circular(18),
      onTap: way.open,
      child: child,
    ),
  );

  Widget _half(BuildContext context, HubWay way) {
    return _tap(
      way,
      Padding(
        padding: const EdgeInsets.all(11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: SizedBox.square(
                    key: ValueKey('hub-icon-${way.route}'),
                    dimension: 50,
                    child: way.art,
                  ),
                ),
                _play(40),
              ],
            ),
            // Имя под картинкой, а не между ней и кнопкой: там оно рвалось на узких телефонах.
            const SizedBox(height: 8),
            _text(way.title, 15, FontWeight.w700, lines: 2),
            const Spacer(),
            const SizedBox(height: 10),
            _bar(way.part),
            const SizedBox(height: 6),
            _level(way),
          ],
        ),
      ),
    );
  }

  Widget _strip(BuildContext context, HubWay way) {
    // Узкий телефон или крупный шрифт: полоска уступает место названию.
    final tight =
        MediaQuery.sizeOf(context).width < 390 ||
        MediaQuery.textScalerOf(context).scale(15) > 17;
    return _tap(
      way,
      Padding(
        padding: const EdgeInsets.fromLTRB(11, 8, 11, 9),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox.square(
                key: ValueKey('hub-icon-${way.route}'),
                dimension: 38,
                child: way.art,
              ),
            ),
            const SizedBox(width: 10),
            if (tight)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _text(way.title, 15, FontWeight.w700, lines: 2),
                    const SizedBox(height: 2),
                    _level(way),
                  ],
                ),
              )
            else ...[
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 130),
                child: _text(way.title, 15, FontWeight.w700),
              ),
              const SizedBox(width: 12),
              Expanded(child: _bar(way.part)),
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 90),
                child: _level(way),
              ),
            ],
            const SizedBox(width: 10),
            _play(34),
          ],
        ),
      ),
    );
  }

  Widget _level(HubWay way) => _text(
    '${L.t('level')} ${way.level}',
    12,
    FontWeight.w500,
    color: ChromePilot.hubSoftText,
  );

  Widget _text(
    String text,
    double size,
    FontWeight weight, {
    int lines = 1,
    Color color = Colors.white,
  }) => Text(
    text,
    maxLines: lines,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: 1.15,
    ),
  );

  Widget _bar(double part) => ClipRRect(
    borderRadius: BorderRadius.circular(3),
    child: LinearProgressIndicator(
      value: part.clamp(.04, 1),
      minHeight: 6,
      backgroundColor: ChromePilot.hubTrack,
      color: _gold,
    ),
  );

  Widget _play(double size) => DecoratedBox(
    decoration: BoxDecoration(
      color: ChromePilot.hubPlay,
      shape: BoxShape.circle,
      border: Border.all(color: _gold, width: 2),
    ),
    child: SizedBox.square(
      dimension: size,
      child: Icon(
        Icons.play_arrow_rounded,
        color: Colors.white,
        size: size * .62,
      ),
    ),
  );
}
