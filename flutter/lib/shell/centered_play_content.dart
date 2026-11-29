import 'package:flutter/material.dart';

/// Play pieces stay centered when they fit. Accessibility text, a short
/// screen or a longer deal can scroll rather than clipping an active piece.
class CenteredPlayContent extends StatelessWidget {
  const CenteredPlayContent({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: box.hasBoundedHeight ? box.maxHeight : 0,
        ),
        child: Center(
          child: Padding(padding: padding ?? EdgeInsets.zero, child: child),
        ),
      ),
    ),
  );
}
