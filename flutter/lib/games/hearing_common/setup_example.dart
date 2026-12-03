import 'package:flutter/material.dart';

/// Passive example of the answer field. Never mounts a sound controller.
class HearingSetupExample extends StatelessWidget {
  const HearingSetupExample({
    super.key,
    required this.prompt,
    required this.options,
  });

  final String prompt;
  final Widget options;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: box.maxWidth,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.hearing, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(prompt, textAlign: TextAlign.center),
              ),
              options,
            ],
          ),
        ),
      ),
    ),
  );
}
