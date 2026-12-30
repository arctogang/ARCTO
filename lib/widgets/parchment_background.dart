import 'package:flutter/material.dart';

/// Матрица инверсии цветов — превращает светлый пергамент со звёздной
/// картой в его тёмный "негатив" для тёмной темы, без отдельной
/// тёмной версии картинки.
const _invertColorsMatrix = <double>[
  -1, 0, 0, 0, 255,
  0, -1, 0, 0, 255,
  0, 0, -1, 0, 255,
  0, 0, 0, 1, 0,
];

/// Фон с картой звёздного неба, поверх которого лежит полупрозрачная
/// пергаментная подложка для читаемости текста. В тёмной теме фон
/// показывается инвертированным по цвету.
class ParchmentBackground extends StatelessWidget {
  final Widget child;

  const ParchmentBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final background = Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            'assets/images/background.webp',
            fit: BoxFit.cover,
          ),
        ),
        Positioned.fill(
          child: Container(
            color: const Color(0xFFF7EFDD).withValues(alpha: 0.72),
          ),
        ),
      ],
    );

    return Stack(
      children: [
        Positioned.fill(
          child: isDark
              ? ColorFiltered(
                  colorFilter: const ColorFilter.matrix(_invertColorsMatrix),
                  child: background,
                )
              : background,
        ),
        child,
      ],
    );
  }
}