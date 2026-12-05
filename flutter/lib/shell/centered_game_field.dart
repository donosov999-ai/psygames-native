import 'package:flutter/material.dart';

/// Centers compact gameplay content in the space allocated by GameShell.
/// On short screens, or with larger text, the same content scrolls from the
/// top instead of shrinking hit targets or running into the controls below.
class CenteredGameField extends StatelessWidget {
  const CenteredGameField({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
  });

  CenteredGameField.list({
    super.key,
    required List<Widget> children,
    this.padding = EdgeInsets.zero,
    CrossAxisAlignment crossAxisAlignment = CrossAxisAlignment.center,
  }) : child = Column(
         mainAxisSize: MainAxisSize.min,
         crossAxisAlignment: crossAxisAlignment,
         children: children,
       );

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      primary: false,
      padding: padding,
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}
