import 'package:flutter/material.dart';

/// The same character represents a region in play, previews and lessons.
class CatToken extends StatelessWidget {
  const CatToken({super.key, required this.size, required this.region});

  static const _portraits = [
    'ginger',
    'tuxedo',
    'calico',
    'lilac',
  ];

  final double size;
  final int region;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/cats/${_portraits[region % _portraits.length]}.webp',
    width: size,
    height: size,
    fit: BoxFit.contain,
    semanticLabel: '🐱',
  );
}
