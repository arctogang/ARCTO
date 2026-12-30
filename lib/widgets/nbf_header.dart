import 'package:flutter/material.dart';

/// Шапка «Черного фронта» в стиле schwarz-front.ru: флаг НБФ, красная
/// рамка на чёрном, заголовок Impact и жёлтая цитата бегущей строки.
class NbfHeader extends StatelessWidget {
  const NbfHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isDark ? Colors.black : Colors.white,
        border: Border.all(color: scheme.primary, width: 2),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Image.asset(
                'assets/images/nbf_ui/flag.jpg',
                width: 88,
                height: 60,
                fit: BoxFit.cover,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ЧЕРНЫЙ ФРОНТ',
                      style: TextStyle(
                        fontFamily: 'Impact',
                        fontSize: 24,
                        height: 1.0,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'НАЦИОНАЛ-БОЛЬШЕВИСТСКИЙ ФРОНТ',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'nbf.org.ru · schwarz-front.ru',
                      style: TextStyle(fontSize: 11, color: scheme.outline),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Традиция и Революция',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.bold,
              color: isDark ? const Color(0xFFFFFF00) : scheme.secondary,
            ),
          ),
        ],
      ),
    );
  }
}
