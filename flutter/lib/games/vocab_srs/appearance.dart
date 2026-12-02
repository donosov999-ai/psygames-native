import 'package:flutter/material.dart';

enum SrsAppearance {
  kids,
  adult;

  static const ink = Color(0xff181625);
  static const _folder = 'assets/language_design';

  Decoration backdrop(Brightness brightness) => BoxDecoration(
    color: this == kids ? const Color(0xffe1ccff) : const Color(0xfff5dfb8),
    image: DecorationImage(
      image: AssetImage('$_folder/$name-background.webp'),
      fit: BoxFit.cover,
      colorFilter: brightness == Brightness.dark
          ? const ColorFilter.mode(Color(0x8f151329), BlendMode.srcOver)
          : null,
    ),
  );

  Widget prompt(
    BuildContext context, {
    required Widget child,
    bool character = false,
    bool compact = false,
  }) {
    final theme = Theme.of(context);
    final cat = this == kids && character;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (cat)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ExcludeSemantics(
              child: Transform.translate(
                offset: const Offset(0, 6),
                child: Image.asset(
                  '$_folder/cat.webp',
                  width: 132,
                  height: 72,
                  fit: BoxFit.contain,
                  key: const Key('srs-kids-cat'),
                ),
              ),
            ),
          ),
        DecoratedBox(
          key: ValueKey('srs-prompt-$name'),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            image: DecorationImage(
              image: AssetImage('$_folder/$name.webp'),
              fit: BoxFit.fill,
            ),
          ),
          child: Padding(
            padding: compact
                ? const EdgeInsets.symmetric(horizontal: 14, vertical: 9)
                : const EdgeInsets.fromLTRB(25, 21, 25, 24),
            child: Theme(
              data: theme.copyWith(
                textTheme: theme.textTheme.apply(
                  bodyColor: ink,
                  displayColor: ink,
                ),
                iconButtonTheme: IconButtonThemeData(
                  style: IconButton.styleFrom(foregroundColor: ink),
                ),
              ),
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: ink),
                child: child,
              ),
            ),
          ),
        ),
      ],
    );
  }

  static Widget option({
    required String label,
    required VoidCallback? onPressed,
  }) => Stack(
    fit: StackFit.passthrough,
    children: [
      Positioned.fill(
        child: ClipRect(
          child: ExcludeSemantics(
            child: Transform.scale(
              scaleX: 1.06,
              scaleY: 1.43,
              child: Image.asset('$_folder/answer.webp', fit: BoxFit.fill),
            ),
          ),
        ),
      ),
      FilledButton(
        key: Key('vocab-option-$label'),
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 56),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          disabledForegroundColor: Colors.white,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        child: Text(label, textAlign: TextAlign.center),
      ),
    ],
  );
}
