import 'package:flutter/material.dart';

/// Шапка в оформлении golovinfond.ru: чёрная панель с золотой рамкой,
/// заголовок "Евгений ГОЛОВИН", девиз сайта и портрет справа.
class GolovinHeader extends StatelessWidget {
  const GolovinHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0B0803).withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.primary, width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Евгений ГОЛОВИН',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Тот, кто идет против дня,\nне должен бояться ночи',
                  style: TextStyle(fontSize: 12, color: scheme.secondary),
                ),
                const SizedBox(height: 4),
                Text(
                  'golovinfond.ru — офлайн-копия',
                  style: TextStyle(fontSize: 11, color: scheme.outline),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset(
              'assets/images/golovin_ui/EVG-header2.jpg.webp',
              width: 72,
              height: 72,
              fit: BoxFit.cover,
            ),
          ),
        ],
      ),
    );
  }
}
