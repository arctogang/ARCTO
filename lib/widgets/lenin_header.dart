import 'package:flutter/material.dart';

/// Шапка в оформлении imperium.lenin.ru: серая таблица-рамка,
/// заголовок ":ЛЕНИН:" и подпись "антикультурологический еженедельник".
class LeninHeader extends StatelessWidget {
  const LeninHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.onSurface, width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset(
              'assets/images/lenin_ui/leni-pol.gif.webp',
              width: 44,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'антикультурологический еженедельник',
                  style: TextStyle(fontSize: 11, color: scheme.outline),
                ),
                Text(
                  ':ЛЕНИН:',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                    color: scheme.error,
                  ),
                ),
                Text(
                  'imperium.lenin.ru — офлайн-копия',
                  style: TextStyle(fontSize: 11, color: scheme.primary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
