import 'package:flutter/material.dart';

/// Шапка библиотеки «Россия-3» на основе новой квадратной иконки.
class Rossia3Header extends StatelessWidget {
  const Rossia3Header({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0C0C0C).withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFFCE00), width: 1.2),
        boxShadow: const [
          BoxShadow(color: Color(0x33000000), blurRadius: 12, offset: Offset(0, 4)),
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset(
              'assets/images/library_covers/rossia3_cover.webp',
              width: 72,
              height: 72,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'РОССИЯ-3',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                    color: Color(0xFFFFCE00),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Портал сетевой войны',
                  style: TextStyle(fontSize: 12, color: scheme.secondary),
                ),
                const SizedBox(height: 4),
                Text(
                  'rossia3.ru — офлайн-архив 2020 года',
                  style: TextStyle(fontSize: 11, color: scheme.outline),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
