import 'package:flutter/material.dart';

/// Шапка библиотеки книги «Четвертая политическая теория».
class DuginHeader extends StatelessWidget {
  const DuginHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.primary, width: 1.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset(
              'assets/images/library_covers/dugin4pt_cover.webp',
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
                Text(
                  'ЧЕТВЕРТАЯ ПОЛИТИЧЕСКАЯ ТЕОРИЯ',
                  style: TextStyle(
                    fontSize: 18,
                    height: 1.15,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Александр Дугин · книга по главам',
                  style: TextStyle(fontSize: 12, color: scheme.secondary),
                ),
                const SizedBox(height: 2),
                Text(
                  'Россия и политические идеи XXI века · 2009',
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
